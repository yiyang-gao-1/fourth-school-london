# How far is the fourth school?

**Walking access and admissions pressure in London**  
Yiyang Gao · Working paper of 29 December 2026 · September 2025 Year 7 entry

[Working paper (PDF)](https://yiyang-gao-1.github.io/fourth-school.pdf) · [Interactive map](https://yiyang-gao-1.github.io/portfolio.html#transport) · [Research summary](https://yiyang-gao-1.github.io/research.html#school-access) · [Download v1.0.0 (ZIP)](https://github.com/yiyang-gao-1/fourth-school-london/archive/refs/tags/v1.0.0.zip)

**Archived code and data** · [Zenodo DOI 10.5281/zenodo.25759282](https://doi.org/10.5281/zenodo.25759282) · [GitHub release v1.0.0](https://github.com/yiyang-gao-1/fourth-school-london/releases/tag/v1.0.0)

Imagine that three schools are within a half-hour walk and one becomes unavailable. How long would the walk to a fourth take? This repository reproduces the main walking results from six small tables. It covers 4,993 London neighbourhoods with resolved journeys. A fourth school is a potential substitute. The analysis cannot predict offers to individual children.

## Run the analysis

Download and extract the ZIP. Open a terminal in the folder containing `run.R`. Use a standard installation of R, tested with R 4.5.2. The main analysis uses only packages shipped with R, including `splines`. It runs offline without Java, Python, a spatial database or package installation.

```sh
Rscript --vanilla run.R
```

Open `results/figures.pdf` for three charts and `results/table_2.csv` for the central comparison. A successful run reports **85 numeric checks passed**. Review `results/checks.csv` for every target and tolerance. An existing output folder is protected. To run again, supply a new path, for example `Rscript --vanilla run.R results-again`. The checks refer to this paper's sample and will flag a different input vintage.

To verify the six inputs on macOS before running the analysis, use `shasum -a 256 -c data/SHA256SUMS` from the same folder. On Linux, use `sha256sum -c data/SHA256SUMS`.

## What to look for

There were 1,002 areas with exactly three candidate schools within 30 minutes. A repeated trio means that at least one other area could reach the identical set of three schools. Of the 1,002 areas, 191 had a unique combination, although individual schools could still appear elsewhere.

| Measure | Repeated trio | Unique trio | Difference in percentage points (95% spatial interval) |
| --- | ---: | ---: | ---: |
| Areas | 811 | 191 | |
| Mean unmet share of first preferences | 24.34% | 24.17% | 0.17 (−2.94 to 3.28) |
| Fourth walk over 35 minutes | 30.09% | 15.18% | 14.90 (8.16 to 21.64) |
| Median fourth walk | 34 min | 32 min | |

The school totals describe all applicants to the three schools. Each neighbourhood contributes once. Differences use unrounded values. For the intervals, the code groups regression scores by trio and applies a product of triangular distance weights with a 5 km bandwidth.

## From the paper to the results

| Paper | Files created by `run.R` | Operation |
| --- | --- | --- |
| Sections 4.1–4.2, Figure 2 | `time_budgets.csv`, `walking_speeds.csv` | Recalculate coverage from travel times and independent speed runs. |
| Section 4.3, Figure S1 | `benchmark.csv` | Compare walks with 2019 Department for Transport estimates for 4,658 unchanged areas. |
| Section 4.4, Table 1 | `table_1.csv`, `gradients.csv`, `moran.csv`, `slx.csv` | Estimate weighted coverage, spatial concentration and how the deprivation gradient changes with distance. |
| Sections 4.6–4.8, Table 2 | `table_2.csv`, `trio_models.csv` | Recover repeated sets, compare pressure and fourth walks, fit spatially robust contrasts. |
| Sensitivity analyses | `weighting.csv`, `omit_borough.csv`, `common_support.csv`, `scenarios.csv` | Vary the weights, area sample, time limit, walking speed or school set. |
| Figures 2, 5 and 6 | `figures.pdf` | Redraw selected results, including the 12 Hounslow areas with a 40–63 minute range. |

**Rounding in Section 4.7.** The London estimate for the zero-gap scenario is 22.95446682%, or **23.0%** to one decimal place. See the London row of `table_1.csv` and the [revision history](CHANGELOG.md).

## Optional extensions

- **Local spatial tests.** Run `Rscript --vanilla optional/local.R local-results` with a C++17 compiler. The script writes three CSVs for four, eight and twelve nearest neighbours. With eight neighbours, 85 of the 294 priority areas meet the Benjamini–Hochberg threshold and 12 meet Benjamini–Yekutieli. It uses 49,999 conditional draws for each area and 9,999 global permutations. The compiler defaults to `c++`. Set `CXX` to a single compiler executable if needed.
- **From points to walks.** See [routing instructions](optional/ROUTING.md) for R5, the input contracts, and preparation of the six tables. The standalone command `Rscript --vanilla optional/route.R --check` tests keyed matrix assembly without Java or external data.

## Scope and attribution

The main run starts from area and trio summaries. The R modules consolidate the original R and Python analyses. They do not rebuild the historical school register, the street network, the school crosswalk or the external benchmark matching. Individual schools cannot be removed from the summaries to repeat the leave-one-school-out diagnostic. The route audits, the incomplete public transport pilot in Table 3 and the original map artwork are outside this release.

The repository includes no pupil records, school identifiers, origin–destination matrix, network files or timetables.

## Licence and citation

The [MIT licence](LICENSE) applies to Yiyang Gao’s original R and C++ code and accompanying software documentation. Keep the copyright and licence notice with copies or substantial portions of the software. The six data tables, source datasets, third-party material, working paper and map fall outside this licence. See [data dictionary, sources and rights](DATA.md) for source-specific terms and acknowledgements.

**Software and replication data**  
Gao, Y. (2026). *How far is the fourth school? R code and replication data for walking access and admissions pressure in London* (Version 1.0.0) [Computer software]. Zenodo. [https://doi.org/10.5281/zenodo.25759282](https://doi.org/10.5281/zenodo.25759282)

Use this version DOI to cite the exact files used in the paper. The [all-versions DOI](https://doi.org/10.5281/zenodo.25759281) follows the latest release archived on Zenodo.

**Working paper**  
Gao, Y. (2026). [*How far is the fourth school? Walking access and admissions pressure in London*](https://yiyang-gao-1.github.io/fourth-school.pdf). Working paper, 29 December. This paper has not been peer reviewed.
