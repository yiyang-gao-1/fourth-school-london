# Study-specific reduction. Only needed to rebuild inputs from authorised sources.
# Run Rscript --vanilla optional/prepare.R INPUTS ROUTES NEW_DATA
options(stringsAsFactors = FALSE, scipen = 999)
args <- commandArgs(TRUE)
if (length(args) != 3L || file.exists(args[3]))
  stop("Supply an input folder, a routing folder and a new output folder")
get_csv <- function(name) read.csv(file.path(args[1], paste0(name, ".csv")))
origins <- get_csv("origins")
schools <- get_csv("schools")
jts <- get_csv("jts")
stopifnot(nrow(origins) == 4994, nrow(schools) == 669, nrow(jts) == 4658,
          !anyDuplicated(origins$id), !anyDuplicated(schools$id), !anyDuplicated(jts$id),
          !anyNA(origins$id), !anyNA(schools$id), !anyNA(jts$id),
          all(schools$first > 0), all(schools$offers > 0), all(schools$first_offers >= 0),
          all(schools$first_offers <= pmin(schools$offers, schools$first)))
for (f in c("mixed", "faith", "selective", "london", "single_code"))
  stopifnot(all(schools[[f]] %in% 0:1), length(schools[[f]]) == 669)
o <- origins[order(origins$id), ]
s <- schools[order(schools$id), ]
gap <- s$first - s$first_offers
load_routes <- function(file, cap) {
  w <- readRDS(file.path(args[2], file))
  stopifnot(is.matrix(w), is.numeric(w), identical(dim(w), c(4994L, 669L)),
            setequal(rownames(w), o$id), setequal(colnames(w), s$id),
            all(is.na(w) | (w >= 0 & w <= cap & w == floor(w))))
  w[o$id, as.character(s$id), drop = FALSE]
}
full <- load_routes("baseline_120.rds", 120)
ok <- rowSums(!is.na(full)) > 0
stopifnot(identical(o$id[!ok], "E01002482"))
a <- o[ok, ]
w <- full[ok, ]
# No school or admissions identifiers are carried forward. Codes have meaning
# only inside the relevant sample. Matching uses unordered sets of columns.
members <- function(mask) {
  stopifnot(all(rowSums(mask) == 3))
  keys <- apply(mask, 1, function(row) paste(which(row), collapse = "-"))
  sprintf("T%04d", match(keys, unique(keys)))
}
count <- function(keep) rowSums(w[, keep, drop = FALSE] <= 30, na.rm = TRUE)
ranked <- t(apply(w, 1, function(x) sort(x)[c(1,3,4)]))
supply <- rowSums(outer(a$x, s$x, "-")^2 + outer(a$y, s$y, "-")^2 <= 2250^2)
areas <- data.frame(a[c("id","borough","x","y","density","idaci_score")],
                    wt = (a$age10 + 5 * a$age11) / 6, quint = ceiling(a$idaci_decile / 2),
                    supply = supply, t1 = ranked[,1], t3 = ranked[,2], t4 = ranked[,3],
                    n = count(s$offers > 0), m = count(s$mixed == 1),
                    max25 = count(4 * gap <= s$first), max10 = count(10 * gap <= s$first),
                    no_gap = count(gap == 0), mixed_no_gap = count(s$mixed == 1 & gap == 0))
stopifnot(!anyNA(areas), all(jts$id %in% a$id))
i <- areas$n == 3
base <- w[i, , drop = FALSE] <= 30 & !is.na(w[i, , drop = FALSE])
link <- data.frame(id = a$id[i], trio = members(base))
one <- !duplicated(link$trio)
sums <- base[one, , drop = FALSE] %*%
  as.matrix(data.frame(s[c("first","first_offers","offers","mixed","faith","selective")],
                       gaps = as.integer(gap > 0)))
sets <- data.frame(trio = link$trio[one], sums)
# A different budget can change both membership and repetition. Save only
# the set code, area, fourth-walk indicator and pooled rate for each test.
scenario <- function(frame, budget, mat, keep) {
  mask <- !is.na(mat) & mat <= budget
  mask[, !keep] <- FALSE
  take <- rowSums(mask) == 3
  x <- mask[take, , drop = FALSE]
  visits <- rowSums(mat[take, keep, drop = FALSE] <= budget + 5, na.rm = TRUE)
  data.frame(frame, budget, id = a$id[take], trio = members(x),
             by_five = as.integer(visits >= 4), gap_rate = 100 * drop(x %*% gap) / drop(x %*% s$first))
}
everyone <- s$offers > 0
cases <- lapply(c(15,20,25,30,35,40,45,60), function(t) scenario("all", t, w, everyone))
for (name in c("mixed","london","single_code"))
  cases[[length(cases)+1]] <- scenario(name, 30, w, s[[name]] == 1)
speeds <- list()
trim <- function(x) { x[!is.na(x) & x > 60] <- NA; x }
for (speed in c(4, 4.5, 5)) {
  mat <- load_routes(paste0("times_", speed, ".rds"), 65)
  if (speed == 4.5) stopifnot(isTRUE(all.equal(trim(mat), trim(full), check.attributes = FALSE)))
  mat <- mat[ok, , drop = FALSE]
  speeds[[length(speeds)+1]] <- data.frame(id = a$id, speed,
    n = rowSums(mat <= 30, na.rm = TRUE),
    m = rowSums(mat[, s$mixed == 1] <= 30, na.rm = TRUE))
  if (speed != 4.5) cases[[length(cases)+1]] <- scenario(paste0("speed", speed), 30, mat, everyone)
}
stopifnot(dir.create(args[3], recursive = TRUE))
save_csv <- function(d, name) write.csv(d, file.path(args[3], paste0(name, ".csv")), row.names = FALSE)
save_csv(areas, "areas")
save_csv(link, "membership")
save_csv(sets, "sets")
save_csv(do.call(rbind, cases), "scenarios")
save_csv(do.call(rbind, speeds), "speeds")
save_csv(jts[order(jts$id), c("id","jts_min","jts_n30")], "benchmark")
