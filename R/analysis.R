# All percentages are on a 0-100 scale. Area counts have no cohort weights.
read_data <- function(folder) {
  read <- function(filename) {
    z <- read.csv(file.path(folder, paste0(filename, ".csv")), stringsAsFactors = FALSE)
    if (anyNA(z)) stop("Unexpected missing values in ", filename)
    z
  }
  a <- read("areas")
  link <- read("membership")
  combos <- read("sets")
  stopifnot(nrow(a) == 4993, !anyDuplicated(a$id), !"E01002482" %in% a$id,
            all(a$wt >= 0), all(a$quint %in% 1:5), all(a$idaci_score >= 0 & a$idaci_score <= 1),
            all(a$t1 <= a$t3 & a$t3 <= a$t4), all((a$n >= 3) == (a$t3 <= 30)),
            all((a$n >= 4) == (a$t4 <= 30)), all(a$m <= a$n), all(a$no_gap <= a$n),
            nrow(link) == 1002, !anyDuplicated(link$id), setequal(a$id[a$n == 3], link$id),
            !anyDuplicated(combos$trio), setequal(link$trio, combos$trio),
            all(combos$first > 0 & combos$offers > 0), all(combos$gaps %in% 0:3),
            all(combos$first_offers >= 0 & combos$first_offers <= pmin(combos$first, combos$offers)))
  a <- a[order(a$id), ]
  a$centre_km <- sqrt((a$x - 530000)^2 + (a$y - 180000)^2) / 1000
  z <- merge(merge(a, link, by = "id"), combos, by = "trio")
  z <- z[order(z$id), ]
  z$copies <- as.integer(table(z$trio)[z$trio])
  z$shared <- as.integer(z$copies > 1)
  z$first_per_offer <- z$first / z$offers
  z$gap_rate <- 100 * (z$first - z$first_offers) / z$first
  z$all_gap <- 100 * (z$gaps == 3)
  z$late <- 100 * (z$t4 > 35)
  list(a = a, z = z, scenarios = read("scenarios"), speed = read("speeds"), jts = read("benchmark"))
}

cover <- function(a) {
  groups <- c(list(London = a), split(a, paste0("Q", a$quint)))
  rows <- lapply(names(groups), function(key) {
    g <- groups[[key]]
    pct <- function(x) 100 * weighted.mean(x, g$wt)
    data.frame(group = key, areas = nrow(g), entrants = sum(g$wt),
      supply = weighted.mean(g$supply, g$wt), one = pct(g$n >= 1), all = pct(g$n >= 3),
      four = pct(g$n >= 4), mixed = pct(g$m >= 3), no_gap = pct(g$no_gap >= 3),
      mixed_no_gap = pct(g$mixed_no_gap >= 3), max25 = pct(g$max25 >= 3),
      max10 = pct(g$max10 >= 3), areas_three_or_more = sum(g$n >= 3))
  })
  do.call(rbind, rows)
}

# Group scores by the unordered trio before applying a separable Bartlett
# covariance kernel to its mean location. Distances are in BNG metres.
trio_models <- function(z) {
  design <- list(raw = ~ shared,
    composition = ~ shared + factor(quint) + factor(borough) + log(density) +
      centre_km + mixed + faith + selective)
  design$geography <- update(design$composition, ~ . + t3 + supply)
  design$pressure <- update(design$geography, ~ . + gap_rate)
  pos <- aggregate(z[c("x","y")], list(trio = z$trio), mean)
  windows <- c(2000,5000,10000)
  kernels <- lapply(windows, function(h) {
    k <- function(x) pmax(1 - abs(outer(x, x, "-")) / h, 0)
    k(pos$x) * k(pos$y)
  })
  rows <- list()
  for (model in names(design)) {
    X <- model.matrix(design[[model]], z)
    outcomes <- if (model %in% c("raw","composition"))
      c("first_per_offer","gap_rate","all_gap","late") else "late"
    fit <- lm.fit(X, as.matrix(z[outcomes]))
    stopifnot(fit$rank == ncol(X))
    for (term in intersect(c("shared","gap_rate"), colnames(X))) {
      score <- drop(X %*% solve(crossprod(X))[,term]) * matrix(fit$residuals, nrow(z))
      u <- rowsum(score, z$trio)
      stopifnot(identical(rownames(u), pos$trio))
      b <- matrix(fit$coefficients, nrow = ncol(X))[match(term, colnames(X)), ]
      for (j in seq_along(windows)) {
        se <- sqrt(diag(crossprod(u, kernels[[j]] %*% u)))
        rows[[length(rows)+1L]] <- data.frame(model, term, outcome = outcomes,
          metres = windows[j], estimate = b, se, lower = b - 1.96*se, upper = b + 1.96*se)
      }
    }
  }
  do.call(rbind, rows)
}

table_two <- function(z, models) {
  measures <- c("first_per_offer","gap_rate","all_gap","late")
  values <- function(g) c(areas = nrow(g), sets = length(unique(g$trio)), colMeans(g[measures]),
                         median_fourth = median(g$t4), median_increment = median(g$t4 - g$t3))
  repeated <- values(z[z$shared == 1, ])
  unique_set <- values(z[z$shared == 0, ])
  raw <- subset(models, model == "raw" & metres == 5000 & term == "shared")
  j <- match(names(repeated), raw$outcome)
  difference <- repeated - unique_set
  difference[1:2] <- NA
  stopifnot(max(abs(difference[measures] - raw$estimate[match(measures,raw$outcome)])) < 1e-7)
  data.frame(measure = names(repeated), repeated, unique_set, difference,
             lower = raw$lower[j], upper = raw$upper[j], row.names = NULL)
}

# Compare the city-wide gradient with the within-borough gradient. The
# within model centres both variables by their weighted borough means.
gradients <- function(a) {
  d <- a[a$wt > 0, ]
  w <- d$wt
  demean <- function(v) v - ave(v*w, d$borough, FUN = sum) / ave(w, d$borough, FUN = sum)
  x <- 10 * d$idaci_score
  y <- 100 * (d$n >= 3)
  X <- cbind(London = x - weighted.mean(x,w), within = demean(x))
  Y <- cbind(London = y - weighted.mean(y,w), within = demean(y))
  denom <- colSums(w * X^2)
  beta <- colSums(w * X * Y) / denom
  u <- sweep(w * X * (Y - sweep(X,2,beta,"*")), 2, denom, "/")
  # Evaluate one row at a time to avoid materialising a city-wide square matrix.
  h <- 5000
  v <- numeric(2)
  for (i in seq_len(nrow(d))) {
    dx <- abs(d$x - d$x[i])
    dy <- abs(d$y - d$y[i])
    j <- which(dx < h & dy < h)
    v <- v + u[i,] * colSums(u[j,,drop = FALSE] * ((1-dx[j]/h)*(1-dy[j]/h)))
  }
  se <- sqrt(v)
  data.frame(model = names(beta), areas = nrow(d), slope = beta, se,
             lower = beta - 1.96*se, upper = beta + 1.96*se)
}

spatial_pattern <- function(a) {
  kn <- t(vapply(seq_len(nrow(a)), function(i) {
    d <- (a$x - a$x[i])^2 + (a$y - a$y[i])^2
    d[i] <- Inf
    order(d, method = "radix")[1:8]
  }, integer(8)))
  lag8 <- function(x) rowMeans(matrix(x[kn], nrow(a)))
  moran <- function(x) {
    y <- x - mean(x)
    sum(y * lag8(y)) / sum(y*y)
  }
  data.frame(variable = c("n", "idaci_score"), neighbours = 8,
             moran_i = c(moran(a$n), moran(a$idaci_score)))
}

benchmark <- function(a, jts) {
  stopifnot(nrow(jts) == 4658, !anyDuplicated(jts$id), all(jts$id %in% a$id))
  d <- merge(a, jts, by = "id")
  centre <- function(x) x - ave(x, d$borough, FUN = mean)
  compare <- function(name, x, y) data.frame(measure = name, areas = length(x),
    spearman = cor(x,y,method = "spearman"), pearson_within = cor(centre(x),centre(y)),
    mean_absolute_difference = mean(abs(x-y)))
  rbind(compare("nearest", d$jts_min, d$t1), compare("count", d$jts_n30, pmin(d$n, 10)))
}
