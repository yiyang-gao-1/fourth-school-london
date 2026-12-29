# Run from the repository root with Rscript --vanilla optional/local.R NEW_OUTPUT
# Requires base R (>= 4.0) and a C++17 compiler on PATH. To select a
# compiler, set CXX to a single executable name or path without flags.
options(stringsAsFactors = FALSE)
args <- commandArgs(TRUE)
if (length(args) != 1L || !nzchar(args[1])) stop("Choose one new results directory")
out <- args[1]
if (file.exists(out)) stop("Output exists. Choose a new directory.")
if (!all(file.exists(c("data/areas.csv", "optional/permute.cpp"))))
  stop("Run from the top level of the repository")
compiler <- Sys.getenv("CXX", "c++")
if (!nzchar(Sys.which(compiler))) stop("Set CXX to a C++17 compiler executable")

# The row order fixes both the tie-breaking rule and the permutation stream.
d <- read.csv("data/areas.csv")[c("id", "x", "y", "idaci_score", "n", "quint")]
d <- d[order(d$id, method = "radix"), ]
priority <- d$quint == 1 & d$n < 3
stopifnot(nrow(d) == 4993L, !anyDuplicated(d$id), !anyNA(d), sum(priority) == 294)
B <- 49999L
sizes <- c(4L, 8L, 12L)
message("Finding the nearest population-weighted centroids in British National Grid metres")
kn <- t(vapply(seq_len(nrow(d)), function(i) {
  sq <- (d$x - d$x[i])^2 + (d$y - d$y[i])^2
  sq[i] <- Inf
  order(sq, method = "radix")[1:12]
}, integer(12)))

# R removes its session temporary directory at normal exit.
bin <- tempfile(fileext = if (.Platform$OS.type == "windows") ".exe" else "")
input <- tempfile()
output <- tempfile()
if (system2(compiler, c("-std=c++17", "-O3", "optional/permute.cpp", "-o", shQuote(bin))) != 0L)
  stop("The C++17 compiler failed")
writeLines(paste(nrow(d), B), input)
write.table(d[c("idaci_score", "n")], input, append = TRUE,
            row.names = FALSE, col.names = FALSE, quote = FALSE)
write.table(kn, input, append = TRUE, row.names = FALSE, col.names = FALSE, quote = FALSE)
message("Running 49,999 conditional permutations per area")
if (system2(bin, stdin = input, stdout = output) != 0L) stop("Permutation run failed")
r <- read.table(output, col.names = c("j", "k", "dep", "access"))
stopifnot(nrow(r) == nrow(d) * length(sizes))

# Population standard deviations, row-standardised weights and equal area weights.
std <- function(a) (a - mean(a)) / sqrt(mean((a - mean(a))^2))
x <- std(d$idaci_score)
z <- std(d$n)
lag_value <- function(a, k) rowMeans(matrix(a[kn[, seq_len(k)]], nrow(kn)))
quadrant <- function(a, b) paste0(ifelse(a > 0, "H", "L"), ifelse(b > 0, "H", "L"))

# Conditional on the focal value, the lag determines the two-sided test.
# The bivariate and access tests use the same p-values. The reverse test
# shares its p-values with deprivation. Adjust separately by lag and k.
local_stats <- lapply(sizes, function(h) {
  v <- r[r$k == h, ]
  stopifnot(identical(v$j, seq_len(nrow(d))))
  xx <- lag_value(x, h)
  zz <- lag_value(z, h)
  dep <- (1 + v$dep) / (B + 1)
  access <- (1 + v$access) / (B + 1)
  data.frame(id = d$id, k = h, priority = priority,
    lag_n = lag_value(d$n, h), lag_idaci = lag_value(d$idaci_score, h),
    I_dep = x * xx, I_access = z * zz, I_biv = x * zz, I_reverse = z * xx,
    dep_class = quadrant(x, xx), access_class = quadrant(z, zz),
    biv_class = quadrant(x, zz), reverse_class = quadrant(z, xx),
    p_dep = dep, p_access = access,
    bh_dep = p.adjust(dep, "BH"), bh_access = p.adjust(access, "BH"),
    by_dep = p.adjust(dep, "BY"), by_access = p.adjust(access, "BY"),
    bh_biv = p.adjust(access, "BH"), bh_reverse = p.adjust(dep, "BH"))
})
counts <- do.call(rbind, lapply(local_stats, function(v) {
  ll <- v$access_class == "LL" & v$bh_access <= .05
  hl <- v$biv_class == "HL" & v$bh_biv <= .05
  hl_by <- v$biv_class == "HL" & v$by_access <= .05
  reverse <- v$reverse_class == "LH" & v$bh_reverse <= .05
  data.frame(k = v$k[1], low_access = sum(ll),
    high_dep = sum(v$dep_class == "HH" & v$bh_dep <= .05),
    hl = sum(hl), hl_by = sum(hl_by), target_hl = sum(priority & hl),
    target_hl_by = sum(priority & hl_by), target_ll = sum(priority & ll),
    target_both = sum(priority & hl & reverse))
}))

# The global comparison independently permutes deprivation over all areas.
message("Running 9,999 global permutations for each neighbourhood size")
set.seed(169, kind = "Mersenne-Twister", sample.kind = "Rejection")
global <- do.call(rbind, lapply(sizes, function(k) {
  lag <- lag_value(z, k)
  observed <- mean(x * lag)
  null <- replicate(9999, mean(sample(x) * lag))
  data.frame(k = k, I = observed, p = (sum(abs(null) >= abs(observed)) + 1) / 10000)
}))
stopifnot(dir.create(out, recursive = TRUE))
emit <- function(tab, name) write.csv(tab, file.path(out, name), row.names = FALSE)
emit(do.call(rbind, local_stats), "lisa.csv")
emit(counts, "lisa_counts.csv")
emit(global, "global.csv")
print(counts, row.names = FALSE)
print(global, row.names = FALSE)

