# Replot selected results using only the two public analysis tables.
# Run after the data checks. 'out' names the results directory.
draw_figures <- function(areas, trios, out) {
  stopifnot(!anyDuplicated(areas$id), !anyDuplicated(trios$id),
            setequal(areas$id[areas$n == 3], trios$id),
            all(trios$shared %in% 0:1), all(is.finite(trios$gap_rate)),
            all(trios$t4 > 30), all(trios$t3 <= 30))
  groups <- list(trios[trios$shared == 1, ], trios[trios$shared == 0, ])
  names(groups) <- c("Repeated trio", "Unique trio")
  colours <- c("#AC461C", "#00695F")
  ink <- "#113537"
  muted <- "#486362"
  rule <- "#D1DEDA"
  pct <- function(x, digits = 1) sprintf("%.*f%%", digits, x)
  count <- function(x) format(x, big.mark = ",", trim = TRUE)

  # Lay out the pages in points, measured from the top left.
  if (!dir.exists(out)) dir.create(out, recursive = TRUE)
  pdf(file.path(out, "figures.pdf"), width = 11, height = 7.25,
      title = "How far is the fourth school? Selected results",
      useDingbats = FALSE, pointsize = 12)
  on.exit(dev.off(), add = TRUE)
  par(mar = rep(0, 4), xaxs = "i", yaxs = "i", lend = "butt")
  label <- function(x, y, s, size = 11, colour = ink, align = 0, bold = FALSE,
                    family = "sans") {
    text(x, y, s, adj = c(align, .5), col = colour, cex = size / 12,
         family = family, font = if (bold) 2 else 1)
  }
  page <- function(k, title, subtitle, note) {
    plot.new()
    plot.window(xlim = c(0, 792), ylim = c(522, 0))
    label(35, 30, "GREATER LONDON    /    YEAR 7 ENTRY    /    SEPTEMBER 2025",
          10, colours[2], bold = TRUE)
    label(756, 30, sprintf("%02d   /   03", k), 10, muted, 1)
    label(34, 67, title, 26, family = "serif")
    label(35, 98, subtitle, 12, muted)
    segments(35, 445, 756, 445, col = rule)
    label(35, 464, note, 10.5, muted)
    label(35, 493, "Yiyang Gao   /   How far is the fourth school?   /   Working paper", 10, muted)
    label(756, 493, "29 December 2026", 10, muted, 1)
  }
  # Each indicator compares the modelled walking time with an inclusive limit.
  grid_pct <- function(x1, x2, bottom, top) {
    to_y <- function(p) bottom - (bottom - top) * p / 100
    ticks <- seq(0, 100, 20)
    segments(x1, to_y(ticks), x2, to_y(ticks), col = rule)
    label(x1 - 10, to_y(ticks), pct(ticks, 0), 10, muted, 1)
    to_y
  }

  # Figure 2A. Weight by the estimated population entering Year 7.
  page(1, "How many children can walk to at least three schools?",
       sprintf("Estimated coverage across %s neighbourhoods at a walking speed of 4.5 km/h.",
               count(nrow(areas))),
       "The groups use national fifths of the Income Deprivation Affecting Children Index. Each area is weighted by its estimated cohort.")
  minutes <- 15:60
  samples <- list(areas[areas$quint == 1, ], areas, areas[areas$quint == 5, ])
  labels <- c("Most deprived fifth", "All London", "Least deprived fifth")
  pens <- c(colours[1], ink, colours[2])
  styles <- c("solid", "44", "6242")
  x <- function(t) 80 + (t - 15) * 10
  y <- grid_pct(x(15), x(60), 380, 145)
  ticks <- seq(15, 60, 5)
  label(x(ticks), 396, ticks, 10, muted, .5)
  label(x(37.5), 420, "Walking time limit (minutes)", 11, ink, .5)
  segments(x(30), y(0), x(30), y(100), lty = 3, col = muted)
  label(566, 143, "AT 30 MINUTES", 10, muted, bold = TRUE)
  for (i in seq_along(samples)) {
    d <- samples[[i]]
    reach <- vapply(minutes, function(t) {
      100 * weighted.mean(d$t3 <= t, d$wt)
    }, numeric(1))
    p <- reach[minutes == 30]
    lines(x(minutes), y(reach), lwd = 2.5, lty = styles[i], col = pens[i])
    points(x(30), y(p), pch = 21, col = "white", bg = pens[i], cex = 1.2)
    row <- 177 + 78 * (i - 1)
    segments(566, row, 601, row, col = pens[i], lty = styles[i], lwd = 2.5)
    label(610, row, labels[i], 11, ink)
    label(610, row + 26, pct(p, 2), 19, pens[i], bold = TRUE)
  }

  # Main 30-minute comparison in Figure 5. Average the pooled trio rate
  # across neighbourhoods, giving every neighbourhood the same weight.
  page(2, "Similar admissions pressure, different walks",
       sprintf("Exactly three schools are within 30 minutes in %s areas. A repeated trio occurs in more than one area.",
               count(nrow(trios))),
       "Each area counts once. First preferences and offers refer to all applicants to the three schools, irrespective of where they live.")
  gap <- vapply(groups, function(g) mean(g$gap_rate), numeric(1))
  late <- vapply(groups, function(g) 100 * mean(g$t4 > 35), numeric(1))
  comparison <- function(top, title, p) {
    label(35, top, title, 15, bold = TRUE)
    label(756, top, sprintf("Difference   %+.2f percentage points", p[1] - p[2]),
          11, muted, 1)
    x <- function(v) 200 + 14.5 * v
    rows <- top + c(38, 75)
    segments(x(0), top + 19, x(0), top + 94, col = muted)
    at <- seq(0, 35, 5)
    segments(x(at), top + 19, x(at), top + 94, col = rule)
    label(x(at), top + 108, pct(at, 0), 10, muted, .5)
    for (i in 1:2) {
      label(35, rows[i], sprintf("%s (%s)", names(groups)[i], count(nrow(groups[[i]]))), 11)
      rect(x(0), rows[i] - 11, x(p[i]), rows[i] + 11, border = NA, col = colours[i])
      label(x(p[i]) + 8, rows[i], pct(p[i], 2), 12, colours[i], bold = TRUE)
    }
  }
  comparison(148, "Mean share of unmet first preferences", gap)
  comparison(303, "Areas with no fourth school within 35 minutes", late)

  # Figure 6. Select the largest range in the fourth walk within a single
  # trio. The named borough and results are read from the data.
  spread <- tapply(trios$t4, as.character(trios$trio), function(v) diff(range(v)))
  key <- names(spread)[which.max(spread)]
  example <- trios[as.character(trios$trio) == key, ]
  example <- example[order(example$t4, example$t3, example$id), ]
  stopifnot(length(unique(example$borough)) == 1L)
  page(3, "How far is the fourth school?",
       sprintf("In %s, %d areas share the same three schools within 30 minutes. Walks to a fourth school take %d to %d minutes.",
               example$borough[1], nrow(example), min(example$t4), max(example$t4)),
       "The example has the widest range of fourth-school walking times within a single trio. It illustrates variation within a group.")
  label(35, 141, "Areas reaching a fourth school", 14, bold = TRUE)
  label(420, 141, paste("One shared trio in", example$borough[1]), 14, bold = TRUE)
  x <- function(t) 78 + (t - 30) * 14.5
  y <- grid_pct(x(30), x(50), 377, 199)
  segments(x(35), y(0), x(35), y(100), col = muted, lty = 3)
  ticks <- seq(30, 50, 5)
  label(x(ticks), 394, ticks, 10, muted, .5)
  label(x(40), 418, "Walking time limit (minutes)", 11, ink, .5)
  for (i in 1:2) {
    g <- groups[[i]]
    times <- 30:50
    p <- vapply(times, function(t) 100 * mean(g$t4 <= t), numeric(1))
    at35 <- p[times == 35]
    style <- c("44", "solid")[i]
    lines(x(times), y(p), type = "s", lty = style, lwd = 2.3, col = colours[i])
    points(x(35), y(at35), pch = 21, col = "white", bg = colours[i], cex = 1.1)
    left <- c(36, 212)[i]
    segments(left, 169, left + 22, 169, col = colours[i], lty = style, lwd = 2.3)
    label(left + 28, 169, paste(names(groups)[i], pct(at35), 'at 35 min'), 10, colours[i], bold = TRUE)
  }
  label(x(35), 186, "35 min", 9.5, muted, .5)

  x <- function(t) 506 + (t - 15) * 5
  rows <- seq(201, 374, length.out = nrow(example))
  ticks <- seq(20, 60, 10)
  segments(x(ticks), 191, x(ticks), 382, col = rule)
  segments(x(30), 191, x(30), 382, col = muted, lty = 3)
  label(x(ticks), 394, ticks, 10, muted, .5)
  label(x(40), 418, "Walk from each area (minutes)", 11, ink, .5)
  label(422, rows, example$id, 10, muted)
  segments(x(example$t3), rows, x(example$t4), rows, col = "#8EA4A1", lwd = 1.7)
  for (i in 1:2) {
    left <- c(426, 581)[i]
    pen <- c(ink, colours[1])[i]
    shape <- c(16, 18)[i]
    points(left, 169, col = pen, pch = shape)
    label(left + 11, 169, c("Third school", "Fourth school")[i], 10.5, pen, bold = TRUE)
    points(x(example[[c("t3", "t4")[i]]]), rows, col = pen, pch = shape)
  }
  invisible(file.path(out, "figures.pdf"))
}

