# Walk-only routing from user-supplied files. Run with Rscript --vanilla.
# See ROUTING.md for the input schema, provenance and interpretation.

fail <- function(...) stop(..., call. = FALSE)

check_points <- function(x, label) {
  cols <- c("id", "lon", "lat")
  if (!nrow(x) || !all(cols %in% names(x)) || anyDuplicated(names(x)))
    fail(label, " must have rows and unique headers including id, lon, lat")
  x <- x[cols]
  x$id <- trimws(as.character(x$id))
  if (anyNA(x$id) || any(!nzchar(x$id)) || anyDuplicated(x$id))
    fail(label, " has missing or duplicate IDs")
  for (k in c("lon", "lat")) {
    val <- suppressWarnings(as.numeric(x[[k]]))
    bound <- if (k == "lon") 180 else 90
    if (any(!is.finite(val)) || any(abs(val) > bound))
      fail(label, " has a missing or invalid ", k)
    x[[k]] <- val
  }
  x
}

read_points <- function(file, label) {
  x <- read.csv(file, colClasses = "character", check.names = FALSE,
                stringsAsFactors = FALSE, fileEncoding = "UTF-8")
  check_points(x, label)
}

# Fill by ID, never by the order of rows returned by R5. A missing record
# stays NA, whereas a returned zero is a valid engine result.
pack_minutes <- function(z, from, to, cap) {
  m <- matrix(NA_integer_, length(from), length(to), dimnames = list(from, to))
  if (!nrow(z)) return(m)
  if (!all(c("from_id", "to_id", "travel_time_p50") %in% names(z)))
    fail("Unexpected routing output schema")
  k <- cbind(match(z$from_id, from), match(z$to_id, to))
  if (anyNA(k) || anyDuplicated(k, MARGIN = 1L)) fail("Unknown or duplicate pair")
  minutes <- z$travel_time_p50
  if (!is.numeric(minutes) || any(is.nan(minutes)) ||
      any(minutes < 0 | minutes > cap | minutes != floor(minutes), na.rm = TRUE))
    fail("Invalid travel time")
  m[k] <- as.integer(minutes)
  m
}

self_check <- function() {
  bad <- function(expr) inherits(try(expr, silent = TRUE), "try-error")
  x <- data.frame(id = c("001", "002"), lon = c(1, 2), lat = c(3, 4))
  stopifnot(identical(check_points(x, "toy")$id, x$id),
            bad(check_points(x[c(1, 1), ], "toy")),
            bad(check_points(transform(x, lat = 100), "toy")),
            bad(check_points(transform(x, lon = NA), "toy")))
  z <- data.frame(from_id = rev(x$id), to_id = c("B", "A"), travel_time_p50 = c(30, 0))
  pack <- function(tab) pack_minutes(tab, x$id, c("A", "B"), 65L)
  m <- pack(z)
  stopifnot(m["001", "A"] == 0L, m["002", "B"] == 30L,
            is.na(m["002", "A"]), is.na(m["001", "B"]),
            all(is.na(pack(z[0, ]))), bad(pack(rbind(z, z))),
            bad(pack(transform(z, to_id = "X"))),
            bad(pack(transform(z, travel_time_p50 = 66))))
  message("Point validation, keyed assembly, zeros, missing values and bounds passed.")
}

run <- function(args) {
  if (identical(args, "--check")) return(self_check())
  if (length(args) != 5L)
    fail("Supply origins.csv schools.csv streets.osm.pbf r5.jar NEW_DIRECTORY or --check")
  input <- normalizePath(args[1:4], mustWork = TRUE)
  if (any(dir.exists(input)) || any(file.info(input)$size <= 0) ||
      !grepl("[.]pbf$", input[3], ignore.case = TRUE) ||
      !grepl("[.]jar$", input[4], ignore.case = TRUE))
    fail("Expected two CSV files, a PBF and an R5 JAR")
  origins <- read_points(input[1], "Origins")
  schools <- read_points(input[2], "Schools")
  if (length(intersect(origins$id, schools$id)))
    fail("Use distinct sets of origin and destination IDs")
  if (anyDuplicated(schools[c("lon", "lat")]))
    fail("Check co-located school sites before counting alternatives")
  out <- args[5]
  if (file.exists(out)) fail("Supply a new output directory")
  Sys.setenv(TZ = "Europe/London")
  options(java.parameters = c("-Xmx7G", "-XX:ActiveProcessorCount=5"),
          r5r.r5jar = input[4])
  if (!requireNamespace("r5r", quietly = TRUE)) fail("Install r5r 2.5.0 first")
  if (packageVersion("r5r") != "2.5.0") fail("This script targets r5r 2.5.0")
  if (!dir.create(out, recursive = TRUE)) fail("Cannot create output directory")
  out <- normalizePath(out)
  graph <- file.path(out, "network")
  if (!dir.create(graph) || !file.copy(input[3], file.path(graph, "walk.osm.pbf")))
    fail("Could not stage the street network")
  net <- r5r::build_network(graph)
  pts <- rbind(origins, schools)
  snaps <- as.data.frame(r5r::find_snap(net, pts, radius = 300, mode = "WALK"))
  write.csv(snaps, file.path(out, "snap.csv"), row.names = FALSE)
  if (!all(c("found", "point_id") %in% names(snaps)) ||
      !setequal(snaps$point_id, pts$id) || anyDuplicated(snaps$point_id) ||
      !isTRUE(all(snaps$found))) fail("Review the points in snap.csv")
  departure <- as.POSIXct("2025-09-16 08:00:00", tz = "Europe/London")
  batches <- split(seq_len(nrow(origins)), ceiling(seq_len(nrow(origins)) / 100))
  calc <- function(speed, cap) {
    message("Walking at ", speed, " km/h, ", cap, " minute cap")
    m <- matrix(NA_integer_, nrow(origins), nrow(schools),
                dimnames = list(origins$id, schools$id))
    for (i in batches) {
      x <- origins[i, , drop = FALSE]
      z <- r5r::travel_time_matrix(
        net, x, schools, mode = "WALK", departure_datetime = departure,
        time_window = 1L, percentiles = 50L, walk_speed = speed,
        max_walk_time = cap, max_trip_duration = cap, max_rides = 3L,
        n_threads = 4L, progress = FALSE, seed = 20250916L
      )
      m[i, ] <- pack_minutes(z, x$id, schools$id, cap)
    }
    m
  }
  baseline <- calc(4.5, 120L)
  saveRDS(baseline, file.path(out, "baseline_120.rds"))
  keep <- rowSums(!is.na(baseline)) > 0L
  write.csv(data.frame(id = origins$id, resolved = keep),
            file.path(out, "origins.csv"), row.names = FALSE)
  if (!any(keep)) fail("No journeys returned. Check points and network coverage.")
  trim60 <- function(m) {
    m[!is.na(m) & m > 60L] <- NA_integer_
    m
  }
  summaries <- lapply(c(4.5, 4, 5), function(speed) {
    m <- calc(speed, 65L)
    if (speed == 4.5 && !identical(trim60(m), trim60(baseline)))
      fail("The two baseline runs disagree at or below 60 minutes")
    name <- switch(as.character(speed), "4" = "4", "4.5" = "4.5", "5" = "5")
    saveRDS(m, file.path(out, paste0("times_", name, ".rds")))
    n30 <- rowSums(m <= 30, na.rm = TRUE)
    n35 <- rowSums(m <= 35, na.rm = TRUE)
    data.frame(speed_kmh = speed, resolved_baseline = sum(keep),
               at_least_three_30 = sum(keep & n30 >= 3),
               exactly_three_30 = sum(keep & n30 == 3),
               fourth_by_35_among_three = sum(keep & n30 == 3 & n35 >= 4))
  })
  write.csv(do.call(rbind, summaries), file.path(out, "counts.csv"), row.names = FALSE)
  message("Completed. Check snap.csv and origins.csv before interpreting counts.csv.")
}

if (sys.nframe() == 0L) run(commandArgs(trailingOnly = TRUE))

