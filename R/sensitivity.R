# Redefine the exact-three sample each time, including set frequencies.
scenario_summary <- function(a, z, cases, speeds) {
  stopifnot(!anyDuplicated(cases[c("frame","budget","id")]), all(cases$id %in% a$id),
            all(cases$by_five %in% 0:1), all(cases$gap_rate >= 0 & cases$gap_rate <= 100))
  blocks <- split(cases, list(cases$frame, cases$budget), drop = TRUE)
  result <- lapply(blocks, function(d) {
    rep_set <- duplicated(d$trio) | duplicated(d$trio, fromLast = TRUE)
    t <- d$budget[1]
    f <- d$frame[1]
    if (f == "all") {
      stopifnot(setequal(d$id, a$id[a$t3 <= t & a$t4 > t]),
                all(d$by_five == (a$t4[match(d$id,a$id)] <= t+5)))
      if (t == 30) {
        k <- match(d$id,z$id)
        stopifnot(all(d$trio == z$trio[k]), all(rep_set == z$shared[k]),
                  max(abs(d$gap_rate - z$gap_rate[k])) < 1e-8)
      }
    }
    if (f == "mixed") stopifnot(setequal(d$id, a$id[a$m == 3]))
    if (f %in% c("speed4","speed5"))
      stopifnot(setequal(d$id, speeds$id[speeds$n == 3 & speeds$speed == as.numeric(sub("speed","",f))]))
    late <- 100 * (1 - d$by_five)
    data.frame(frame = f, minutes = t, areas = nrow(d), repeated = sum(rep_set),
      unique_sets = sum(!rep_set), repeated_late = mean(late[rep_set]),
      unique_late = mean(late[!rep_set]), diff_pp = mean(late[rep_set]) - mean(late[!rep_set]),
      repeated_gap = mean(d$gap_rate[rep_set]), unique_gap = mean(d$gap_rate[!rep_set]))
  })
  do.call(rbind, result)
}

speed_summary <- function(a, speeds) {
  stopifnot(!anyDuplicated(speeds[c("id","speed")]), setequal(speeds$speed,c(4,4.5,5)))
  do.call(rbind, lapply(split(speeds,speeds$speed), function(d) {
    stopifnot(setequal(a$id,d$id))
    g <- a[match(d$id,a$id),]
    if (d$speed[1] == 4.5) stopifnot(all(d$n == g$n), all(d$m == g$m))
    data.frame(speed = d$speed[1], areas_three = sum(d$n >= 3),
      coverage = 100 * weighted.mean(d$n >= 3, g$wt),
      mixed = 100 * weighted.mean(d$m >= 3, g$wt),
      q1_below = sum(g$quint == 1 & d$n < 3))
  }))
}

# Keep baseline membership fixed when dropping boroughs or reweighting.
robustness <- function(z, emit) {
  row <- function(g, label, w) data.frame(unit = label, repeated = g$shared[1],
    unmet = weighted.mean(g$gap_rate, w), late = weighted.mean(g$late, w))
  emit(do.call(rbind,lapply(split(z,z$shared), function(g)
    rbind(row(g,"area",rep(1,nrow(g))), row(g,"cohort",g$wt), row(g,"set",1/g$copies)))),
    "weighting")
  omissions <- do.call(rbind,lapply(sort(unique(z$borough)), function(b) {
    d <- z[z$borough != b,]
    data.frame(omit = b, diff_pp = mean(d$late[d$shared == 1]) - mean(d$late[d$shared == 0]))
  }))
  emit(omissions,"omit_borough")
  # Standardise both groups to pooled cell sizes on their common support.
  cell <- interaction(z$borough,z$t3,drop = TRUE)
  counts <- table(cell,z$shared)
  support <- rowSums(counts > 0) == 2
  avg <- tapply(z$late,list(cell,z$shared),mean)
  std <- apply(avg[support,], 2, weighted.mean, w = rowSums(counts[support,]))
  matched <- data.frame(cells = sum(support), areas = sum(counts[support,]),
                        repeated = std["1"], unique_set = std["0"], row.names = NULL)
  emit(matched, "common_support")
  matched
}
