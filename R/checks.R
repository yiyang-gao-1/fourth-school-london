# Reference values from the archived numerical outputs used for the paper.
# The tests run after estimation. The targets never enter a fitted model.
check_results <- function(a,z,t1,t2,slopes,moran,jts,speed,models,scenarios,common,interaction_results) {
  check <- function(label, actual, expected, tolerance = 1e-6) {
    stopifnot(length(actual) == length(expected), all(is.finite(actual)))
    if (length(label) == 1 && length(expected) > 1)
      label <- paste(label, seq_along(expected))
    data.frame(test = label, actual = as.numeric(actual), expected, tolerance,
               pass = abs(actual - expected) <= tolerance, row.names = NULL)
  }
  raw <- t2[match(c("first_per_offer","gap_rate","all_gap","late"),t2$measure),]
  adj <- subset(models, term == "shared" & outcome == "late" & metres == 5000)
  base <- subset(scenarios, frame == "all")
  switches <- tapply(z$t4 <= 35,z$trio, function(v) any(v) && !all(v))
  span <- tapply(z$t4,z$trio, function(v) diff(range(v)))
  hounslow <- z[z$trio == names(which.max(span)), ]
  stopifnot(all(hounslow$borough == "Hounslow"))
  sl <- subset(interaction_results, bandwidth == 5000 & term == "own_17")
  rbind(
    check("Slope at 17 km",sl$estimate,c(-1.37263673,-0.23554393)),
    check("Joint interaction p-value",sl$joint_interaction_p,c(0.00856636,0.54399541)),
    check("Estimated cohort", sum(a$wt), 99711.16666667),
    check("Areas reaching three", sum(a$n >= 3), 3526),
    check("Areas reaching four", sum(a$n >= 4), 2524),
    check("Third walk exactly 30 minutes",sum(a$t3 == 30),210),
    check("Priority areas",sum(a$quint == 1 & a$n < 3),294),
    check("Estimated coverage by group",t1$all,
          c(68.43884,77.06428,68.58963,64.73823,64.47647,55.51703),1e-5),
    check("Mixed coverage by group", t1$mixed,
          c(51.36486,65.68516,56.98515,44.89804,33.94555,27.94681),1e-5),
    check("No gap coverage",t1$no_gap[1],22.95446682),
    check("IDACI slope",slopes$slope,c(3.49520620,-0.00321394)),
    check("IDACI spatial SE",slopes$se,c(0.78465939,0.62676311)),
    check("Moran I",moran$moran_i,c(0.85739051,0.60070882)),
    check("DfT rank correlation",jts$spearman,c(0.88906253,0.90495952)),
    check("DfT within-borough correlation",jts$pearson_within,c(0.88885654,0.87140702)),
    check("Speed coverage",speed$coverage,c(53.93110,68.43884,79.75369),1e-5),
    check("Areas by group", c(sum(z$shared),sum(1-z$shared)),c(811,191)),
    check("All distinct trios",length(unique(z$trio)),428),
    check("Cross-borough trios",sum(tapply(z$borough,z$trio,function(v) length(unique(v)) > 1)),24),
    check("Fourth by 35",sum(z$t4 <= 35),729),
    check("Fourth over 35",c(sum(z$late[z$shared==1])/100,sum(z$late[z$shared==0])/100),c(244,29)),
    check("Gap count distribution",tabulate(z$gaps+1,4),c(82,266,363,291)),
    check("Table 2 differences",raw$difference,c(0.01033534,0.17350180,-4.22398822,14.90306712)),
    check("Table 2 lower bounds",raw$lower,c(-0.04457373,-2.93522676,-12.98867865,8.16174908)),
    check("Table 2 upper bounds",raw$upper,c(0.06524442,3.28223036,4.54070220,21.64438516)),
    check("Table 2 medians",c(t2$repeated[7:8],t2$unique_set[7:8]),c(34,8,32,5)),
    check("Adjusted late differences",adj$estimate[match(c("composition","geography"),adj$model)],
          c(15.29636160,9.82584628)),
    check("Budget contrasts",base$diff_pp[order(base$minutes)],
          c(8.80992431,20.10941948,15.24330927,14.90306712,18.31605529,20.13389740,23.88682746,5.71428571)),
    check("Other contrasts",scenarios$diff_pp[match(c("mixed","london","single_code","speed4","speed5"),scenarios$frame)],
          c(17.15537825,16.29303922,14.51071145,22.25133841,17.03844513)),
    check("Common support",c(common$cells,common$areas,common$repeated,common$unique_set),
          c(103,564,35.82524204,13.47517730)),
    check("Trios straddling 35 minutes",sum(switches),96),
    check("Hounslow range",c(nrow(hounslow),range(hounslow$t4)),c(12,40,63)))
}
