# Run the R packages SiZer and MSinference on simulated curves.
#
#   Rscript runSiZerAndMSinference.R folder
#
# Called by compareWithSiZerAndMSinference.m and testAgainstRPackages.m. The folder holds
#   curves.csv     one curve per row, no header; evenly spaced points
#   noiseSD.csv    the SD of the noise, one value, the same for every point
# and receives
#   sizer.csv      curve, bandwidth, directions: the significant directions met from left to
#                  right at that bandwidth, as a string such as "+-+" ("0" if there are none)
#   msinference.csv   curve, direction (1 or -1), from, to (point numbers): the minimal
#                  intervals on which the trend is said to increase or decrease
#
# SiZer (Chaudhuri & Marron 1999) uses local straight lines, as in the paper (the package's
# own default is degree 2), and works out the noise from the curve itself.
# MSinference (Khismatullina & Vogt 2020) is given the noise SD. Its default grid takes every
# fifth point, meant for long series, so here every point is a location and the half-widths run
# in steps of one point from log(n)/n to 1/4, the limits used in the paper.

suppressPackageStartupMessages({
  library(SiZer)
  library(MSinference)
})

folder <- commandArgs(trailingOnly = TRUE)[1]
curves <- as.matrix(read.csv(file.path(folder, "curves.csv"), header = FALSE))
sigma <- scan(file.path(folder, "noiseSD.csv"), quiet = TRUE)
n <- ncol(curves)
position <- (1:n) / n
alpha <- 0.05

# SiZer codes its map 1 (increase), -1 (decrease), 0 (neither) and 2 (too little data).
directions_met <- function(states) {
  states <- states[states %in% c(-1, 1)]
  if (length(states) == 0) return("0")
  paste(ifelse(rle(states)$values > 0, "+", "-"), collapse = "")
}

sizer_rows <- function(i) {
  map <- SiZer(position, curves[i, ], degree = 1)
  stopifnot(!anyNA(map$slopes))   # directions_met would drop a missing value and report nothing found
  data.frame(curve = i, bandwidth = map$h.grid, directions = apply(map$slopes, 1, directions_met))
}

# The cut-off depends only on the number of points and the grid, so it is simulated once.
set.seed(1)
grid <- construct_grid(n, u_grid = position, h_grid = seq(ceiling(log(n)), floor(n / 4)) / n)
quantiles <- compute_quantiles(n, grid = grid, deriv_order = 1, sim_runs = 5000, probs = 1 - alpha)
cut_off <- quantiles$quant[2, 1]

msinference_rows <- function(i) {
  tested <- compute_statistics(curves[i, ], sigma = sigma, grid = grid, deriv_order = 1)$gset_with_vals
  tolerance <- 1e-9
  inside <- tested$u - tested$h >= -tolerance & tested$u + tested$h <= 1 + tolerance
  found <- tested[inside & tested$vals_cor > cut_off, ]
  rows <- NULL
  for (direction in c(1, -1)) {
    same <- found[sign(found$vals) == direction, ]
    if (nrow(same) == 0) next
    shortest <- compute_minimal_intervals(data.frame(startpoint = same$u - same$h, endpoint = same$u + same$h))
    rows <- rbind(rows, data.frame(curve = i, direction = direction,
      from = pmax(1, ceiling(shortest$startpoint * n - tolerance)),
      to = floor(shortest$endpoint * n + tolerance)))
  }
  rows
}

write.csv(do.call(rbind, lapply(seq_len(nrow(curves)), sizer_rows)),
  file.path(folder, "sizer.csv"), row.names = FALSE)
ms <- do.call(rbind, lapply(seq_len(nrow(curves)), msinference_rows))
if (is.null(ms)) ms <- data.frame(curve = integer(), direction = integer(), from = integer(), to = integer())
write.csv(ms, file.path(folder, "msinference.csv"), row.names = FALSE)
