# Data dictionary and provenance

The six UTF-8 CSVs describe Greater London for September 2025 entry. The walk uses one population-weighted point per lower layer super output area (LSOA), 669 state-funded school sites and a 4.5 km/h baseline. Time limits are inclusive. One of the 4,994 origins, Hillingdon 001E (E01002482), returned no paths. It remains unresolved on the public map and is excluded from these tables. A zero school count records no returned walk within a limit.

## areas.csv · 4,993 rows

| Field | Definition |
| --- | --- |
| `id`, `borough` | 2021 LSOA code and London local authority. |
| `x`, `y` | Public ONS population-weighted centroid, British National Grid easting and northing in metres (EPSG 27700). These points represent entire areas. |
| `density` | Mid-2025 residents per square kilometre, based on generalised 2021 area boundaries. |
| `idaci_score`, `quint` | 2025 Income Deprivation Affecting Children Index score and national fifth. Q1 is the most deprived fifth in England. |
| `wt` | Proxy for residents entering Year 7, one sixth of the age-10 population plus five sixths of age 11 at mid-year. The weights sum to 99,711.17. A zero-weight area contributes to counts and neighbour definitions but drops out of weighted regressions. |
| `supply` | Number of candidate school sites within 2,250 metres straight-line distance. |
| `t1`, `t3`, `t4` | Whole minutes to the first, third and fourth schools by modelled walking time. |
| `n`, `m` | Number reached in 30 minutes among all candidates and mixed non-selective schools respectively. |
| `max25`, `max10`, `no_gap` | Numbers reached in 30 minutes with at most 25%, 10% and 0% of first preferences unmet at each school. |
| `mixed_no_gap` | Number meeting both the mixed non-selective criterion and the zero-gap criterion in 30 minutes. |

The centrality covariate is distance in kilometres to grid point (530000, 180000). In the SLX models, a unit of deprivation is 0.10 and a unit of distance is 5 km. Neighbour averages use equal weights. The spatial intervals describe sensitivity to correlated observations and are not causal estimates.

## membership.csv and sets.csv · 1,002 areas and 428 distinct sets

`membership.csv` links each qualifying `id` to one `trio`. The code assigns an arbitrary label to an unordered set of schools. A repeated label indicates identical membership. The labels do not encode school identifiers. The area determines the third and fourth walking times. Areas sharing a label have identical school totals.

`sets.csv` has one row per `trio`. The columns `first`, `first_offers` and `offers` sum all first preferences, first-preference offers and all offers respectively over the three schools. The unmet share is 100 × (first − first_offers) / first. The denominator includes applicants from every origin. The number of schools with any unmet first preferences is `gaps`. Fields `mixed`, `faith` and `selective` count mixed non-selective schools, schools with a recorded religious character and academically selective schools. No indicator establishes an individual child's eligibility.

## scenarios.csv · 8,991 area and scenario combinations

Each `frame` and `budget` pair has its own exact-three sample. Derive repetition **inside each pair**. Labels have no cross-scenario meaning. Each row gives the LSOA `id`, set label `trio`, whether the fourth is within five extra minutes (`by_five`, 1 for yes) and the pooled unmet first-preference percentage (`gap_rate`). An area may qualify at several budgets. The all-school frame uses eight time limits. The other frames use 30 minutes.

| Frame | Candidates or speed |
| --- | --- |
| `all` | All candidates, including schools within the 15 km buffer outside Greater London. |
| `mixed` | Mixed non-selective schools only. |
| `london` | Schools inside Greater London. |
| `single_code` | Schools linked to one admissions reporting code. |
| `speed4`, `speed5` | All candidates, rerouted at 4 or 5 km/h. |

## speeds.csv and benchmark.csv

- `speeds.csv` contains 14,979 rows. For each `id` and `speed` (4, 4.5 or 5 km/h), `n` and `m` give 30-minute counts as defined above. Times were rerouted independently at each speed. The two 4.5 km/h runs agreed through 60 minutes.
- `benchmark.csv` contains 4,658 resolved London LSOAs with unchanged 2011 and 2021 boundaries. `jts_min` and `jts_n30` are the Department for Transport's 2019 nearest-school walking time and mean count within 30 minutes. The official model aggregates smaller areas, so counts can be fractional. Cap the study count at ten before comparison. The benchmark tests geographical patterns, not actual journeys.

## Sources and acknowledgements

- Office for National Statistics (ONS), [2021 population-weighted LSOA centroids](https://www.arcgis.com/home/item.html?id=ce789f97d0194b39a284d48ef1293b11), [2021 boundaries](https://geoportal.statistics.gov.uk/) (BSC V4), [exact-fit lookup V3](https://geoportal.statistics.gov.uk/datasets/cbfe64cc03d74af982c1afec639bafd1) and [mid-2025 small-area population estimates](https://www.ons.gov.uk/peoplepopulationandcommunity/populationandmigration/populationestimates/datasets/lowersuperoutputareamidyearpopulationestimates). See [ONS geography attribution](https://www.ons.gov.uk/methodology/geography/licences).
- Ministry of Housing, Communities and Local Government, [English indices of deprivation 2025](https://www.gov.uk/government/statistics/english-indices-of-deprivation-2025), File 7, IDACI score and decile.
- Department for Education, [Get Information about Schools](https://www.get-information-schools.service.gov.uk/) and [applications and offers 2025/26](https://explore-education-statistics.service.gov.uk/find-statistics/primary-and-secondary-school-applications-and-offers/2025-26), school-level table of 7 October 2025. Only aggregate candidate counts and trio totals appear here.
- Department for Transport, [Journey time statistics 2019](https://www.gov.uk/government/statistical-data-sets/journey-time-statistics-data-tables-jts), table JTS0503, secondary schools, walking. [Method notes](https://www.gov.uk/government/publications/journey-time-statistics-guidance/journey-time-statistics-notes-and-definitions-2019).
- Contains National Statistics data © Crown copyright and database right 2024. Contains OS data © Crown copyright and database right 2024. Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/). Credit the named sources and preserve applicable notices.
- Street data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL](https://opendatacommons.org/licenses/odbl/1-0/), via [Geofabrik](https://download.geofabrik.de/europe/united-kingdom/england/), 1 January 2025. Only derived walking summaries are distributed. Network and source data licences are separate from the code.
