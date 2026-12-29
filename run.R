# From the repository root use Rscript --vanilla run.R [new-results-directory].
options(stringsAsFactors = FALSE, scipen = 999)
args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 1L) stop("Supply at most one output directory")
out <- if (length(args)) args[1] else "results"
if (file.exists(out)) stop("Choose a new output directory. Existing results are preserved.")
if (!file.exists("data/areas.csv")) stop("Run from the top level of the extracted repository")
for (file in c("analysis.R","slx.R","sensitivity.R","figures.R","checks.R"))
  source(file.path("R",file), encoding = "UTF-8")

message("Reading the six tables and checking their keys")
d <- read_data("data")
a <- d$a
z <- d$z
stopifnot(dir.create(out, recursive = TRUE))
emit <- function(tab, name) {
  write.csv(tab, file.path(out, paste0(name,".csv")), row.names = FALSE, na = "")
}
message("Calculating coverage, spatial gradients and the official benchmark comparison")
table1 <- cover(a)
emit(table1, "table_1")
curve <- do.call(rbind,lapply(10:60, function(t) data.frame(minutes = t,
  areas_three = sum(a$t3 <= t), weighted_one = 100*weighted.mean(a$t1 <= t,a$wt),
  weighted_three = 100*weighted.mean(a$t3 <= t,a$wt),
  weighted_four = 100*weighted.mean(a$t4 <= t,a$wt))))
emit(curve, "time_budgets")
slopes <- gradients(a)
emit(slopes, "gradients")
moran <- spatial_pattern(a)
emit(moran, "moran")
interaction_results <- slx(a)
emit(interaction_results, "slx")
jts <- benchmark(a,d$jts)
emit(jts, "benchmark")
message("Reconstructing three-school sets and fitting the spatial models")
models <- trio_models(z)
emit(models, "trio_models")
table2 <- table_two(z,models)
emit(table2, "table_2")
speed <- speed_summary(a,d$speed)
emit(speed,"walking_speeds")
scenarios <- scenario_summary(a,z,d$scenarios,d$speed)
emit(scenarios, "scenarios")
common <- robustness(z,emit)
checks <- check_results(a,z,table1,table2,slopes,moran,jts,speed,models,scenarios,common,interaction_results)
emit(checks, "checks")
if (!all(checks$pass)) {
  print(checks[!checks$pass,])
  stop("Replication checks failed. See checks.csv")
}
draw_figures(a,z,out)
# Deliberately omit filesystem paths, account names and environment variables.
writeLines(c(R.version.string, R.version$platform, paste("Locale", Sys.getlocale("LC_NUMERIC"))),
           file.path(out, "environment.txt"))
print(table2, digits = 5, row.names = FALSE)
cat(sprintf("\n%d numeric checks passed. Results saved in %s\n", nrow(checks),out))
