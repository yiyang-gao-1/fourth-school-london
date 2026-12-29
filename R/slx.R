# Spatial lags of explanatory variables (SLX) and spatially robust contrasts.
# Coordinates are in metres in the British National Grid. Distances to the
# reference point are supplied in kilometres. The outcome is in percentage points.
slx <- function(a) {
  fields <- c("id", "borough", "x", "y", "wt", "density", "centre_km",
              "n", "idaci_score", "supply")
  a <- as.data.frame(a)[fields]
  stopifnot(nrow(a) > 8L, !anyNA(a), !anyDuplicated(a$id),
            all(a$density > 0), all(a$wt >= 0), any(a$wt > 0))

  # Build neighbourhoods and spline bases before removing zero-weight rows.
  # Stable ordering resolves any distance ties in input order.
  neighbours <- t(vapply(seq_len(nrow(a)), function(i) {
    d2 <- (a$x - a$x[i])^2 + (a$y - a$y[i])^2
    d2[i] <- Inf
    order(d2, method = "radix")[seq_len(8L)]
  }, integer(8L)))
  a$dep <- 10 * (a$idaci_score - 0.4)
  a$km <- (a$centre_km - 12) / 5
  a$den <- log(a$density)
  a$interaction <- a$dep * a$km
  for (v in c("dep", "den", "interaction", "supply")) {
    a[[paste0("W", v)]] <- rowMeans(matrix(a[[v]][neighbours], nrow(a)))
  }
  keep <- a$wt > 0
  w <- a$wt[keep]
  outcome <- 100 * (a$n[keep] >= 3)
  base <- ~ dep + interaction + splines::ns(km, 3) + splines::ns(den, 3) +
    Wdep + Winteraction + Wden + factor(borough)
  specifications <- list(
    SLX = base,
    SLX_supply = update(base, ~ . + splines::ns(supply, 3) + Wsupply)
  )

  fit_contrasts <- function(f) {
    X <- model.matrix(f, a)[keep, , drop = FALSE]
    fit <- lm.wfit(X, outcome, w)
    stopifnot(fit$rank == ncol(X))
    # At 17 km the scaled distance is one. The joint contrast changes
    # both the area's own deprivation and its neighbours' mean deprivation.
    L <- matrix(0, ncol(X), 4L,
                dimnames = list(colnames(X), c("own_interaction",
                  "neighbour_interaction", "own_17", "joint_17")))
    L["interaction", c(1, 3, 4)] <- 1
    L["Winteraction", c(2, 4)] <- 1
    L["dep", 3:4] <- 1
    L["Wdep", 4] <- 1
    scores <- X * (w * fit$residuals)
    list(b = drop(crossprod(L, fit$coefficients)),
         S = scores %*% solve(crossprod(X, X * w)) %*% L)
  }
  fits <- lapply(specifications, fit_contrasts)

  # Apply the product of triangular kernels on easting and northing.
  # Both models share spatial weights. Work row by row to limit memory.
  x <- a$x[keep]
  y <- a$y[keep]
  S <- cbind(fits[[1]]$S, fits[[2]]$S)
  rows <- list()
  for (h in c(2000, 5000, 10000)) {
    H <- matrix(0, nrow(S), ncol(S))
    for (j in seq_along(x)) {
      dx <- abs(x - x[j])
      dy <- abs(y - y[j])
      i <- which(dx < h & dy < h)
      kernel <- (1 - dx[i] / h) * (1 - dy[i] / h)
      H[j, ] <- colSums(kernel * S[i, , drop = FALSE])
    }
    for (k in seq_along(fits)) {
      b <- fits[[k]]$b
      cols <- 4L * (k - 1L) + 1:4
      V <- crossprod(fits[[k]]$S, H[, cols, drop = FALSE])
      se <- sqrt(diag(V))
      test <- drop(crossprod(b[1:2], solve(V[1:2, 1:2], b[1:2])))
      rows[[length(rows) + 1L]] <- data.frame(
        model = names(fits)[k], bandwidth = h, term = names(b), estimate = b,
        se = se, lo = b - 1.96 * se, hi = b + 1.96 * se,
        joint_interaction_p = pchisq(test, df = 2, lower.tail = FALSE),
        row.names = NULL
      )
    }
  }
  ans <- do.call(rbind, rows)
  ans <- ans[order(match(ans$model, names(fits)), ans$bandwidth), ]
  rownames(ans) <- NULL
  ans
}
