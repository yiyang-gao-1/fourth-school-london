# Rebuild walking times with your own inputs

The optional script starts from two prepared point files and a merged street network. It is separate from the analysis of the published summaries. The study coordinates, compiled graph, routing software and full journey matrices are not bundled. A run with different points or map extracts is a new analysis.

## Check the code

From the repository root, this test needs only base R. It exercises ID matching with reordered pairs, invalid points, zero minutes, missing results, duplicate pairs and time bounds.

```sh
Rscript --vanilla optional/route.R --check
```

## Prepare the inputs

Use the files you are authorised to process. Keep inputs, the output directory and the Java working files outside the repository and any synchronised folder. Start R in a fresh process with JDK 21 configured, R 4.5.2, r5r 2.5.0 and its dependencies, and a local R5 7.6 JAR. The script reserves a maximum Java heap of 7 GB and requests four routing threads. Allow additional RAM and disk space for R, a copy of the PBF and the compiled network.

- `origins.csv` and `schools.csv` require UTF-8 headers `id,lon,lat`. Use unique text IDs, longitude then latitude in WGS84 decimal degrees, with distinct ID sets for the two files. Additional columns are ignored. The script does not select schools. Supply one row for each eligible site and retain your own crosswalk from site IDs to school IDs if needed. It stops on duplicate school coordinates so that co-location can be reviewed.
- The study used 4,994 population-weighted centres of 2021 lower layer super output areas in London and 669 distinct registered sites with regular external Year 7 intake in September 2025, including candidates up to 15 km beyond Greater London. See the [working paper](https://yiyang-gao-1.github.io/fourth-school.pdf) for the inclusion rules. Individual addresses are unnecessary.
- `streets.osm.pbf` is a single prepared [OpenStreetMap](https://www.openstreetmap.org/copyright) file. The study used the 1 January 2025 [Geofabrik](https://download.geofabrik.de/europe/united-kingdom/england/) extracts for Greater London, Essex, Hertfordshire, Kent, Surrey, Buckinghamshire and Berkshire. Each extract retained ways tagged with at least one of `highway`, `public_transport`, `railway`, `route` or `platform` and at least one node in the inclusive bounds −0.88 to 0.68 longitude and 51.08 to 51.90 latitude. The merge kept referenced nodes and de-duplicated objects by OSM ID. Complete relations and elevation were not included. The study PBF had SHA-256 `813164484ba66375fcd94c8a761dbcc834a2955c505d3dac89f66b1d2eefa7b4`. Street data © OpenStreetMap contributors, ODbL.

## Run

Replace the example paths. Supply a **new output directory** as the fifth argument. The script stages only the PBF in its network directory. Try a small subset of known nearby points before committing to the full run.

```sh
Rscript --vanilla optional/route.R inputs/origins.csv inputs/schools.csv inputs/streets.osm.pbf software/r5.jar results-new
```

R5 checks for a walkable edge within 300 metres of each point. Inspect `snap.csv`, particularly offsets greater than 100 metres. A successful match cannot guarantee a usable route. Each batch routes up to 100 origins to every supplied destination. The reference clock is 08:00 on 16 September 2025 in London, with a one-minute window, 50th percentile, seed 20250916 and walking only.

| Output | Interpretation |
|---|---|
| `baseline_120.rds` | Main matrix at 4.5 km/h with a 120-minute limit. Rows are origin IDs and columns are destination IDs. Use `readRDS()` in R. |
| `origins.csv` | Flags origins with at least one returned baseline journey. The study excluded one unresolved origin from its primary totals. |
| `times_4.rds`, `times_4.5.rds`, `times_5.rds` | Independently rerouted sensitivity matrices with a 65-minute cap. Only use these within 60 minutes. The script checks the 4.5 km/h run against the baseline through minute 60. |
| `counts.csv` | Unweighted counts among resolved baseline origins. Each speed defines its own group with exactly three schools in 30 minutes. The final column counts members who reach a fourth by minute 35. |

Returned times are integer minutes. A reported zero stays zero. A missing value may indicate a journey outside the limit or a network failure. For thresholds within the search window, count only returned times at or below the limit. Never replace a missing time with a zero-minute journey. For the full study inputs, the baseline included 4,993 resolved origins, of which 1,002 reached exactly three candidates in 30 minutes and 729 of those reached a fourth by 35 minutes. These counts do not use cohort weights or estimate admission chances. The optional script does not rebuild school eligibility, weights or admissions data.

## Build the six analysis tables

The [main analysis](../README.md) uses the six tables already in the repository. This extra step documents their construction. It requires the complete study inputs prepared for the September 2025 sample. Rerouting from current downloads may give different results. Use matching historical releases and review the school and admissions links before making comparisons.

Run the following command with the directory holding three prepared tables, the directory of four routing matrices from the previous step, and a new destination.

```sh
Rscript --vanilla optional/prepare.R inputs results-new data-rebuilt
```

Keep the inputs and the output of this optional step outside a public checkout. Use ASCII column names, a full stop for decimals, and one record per ID. The two point tables may also contain the WGS84 columns needed by the router. Use British National Grid metres for all `x` and `y` columns.

- `origins.csv` needs `id,borough,x,y,density,idaci_score,idaci_decile,age10,age11` for all 4,994 origins. Use ONS mid-2025 single-year age counts and the 2025 national IDACI decile. Density is residents divided by the area of the 2021 BSC V4 polygon in square kilometres. Only the 4,993 resolved areas enter the analysis.
- `schools.csv` needs `id,x,y,first,first_offers,offers,mixed,faith,selective,london,single_code` for 669 sites. Use the same stable ID strings as in the matrix, without leading zeroes for numeric codes. The last five fields are 0/1 flags for mixed non-selective, recorded religious character, academically selective, inside London and a single DfE admissions reporting code. Collapse multiple reporting codes to the school before adding its counts. See the [definitions and sources](../DATA.md). These steps rely on the researcher's reviewed school crosswalk.
- `jts.csv` needs `id,jts_min,jts_n30` for the 4,658 unchanged, resolved areas. Match London records with CHGIND U and the same 2011 and 2021 code, then exclude the unresolved origin. The JTS0503 fields are `SSWalkt` and `SSWalk30n`.

Use locally generated, trusted RDS files. Every matrix must have named rows and columns. Labels for three-school sets are assigned in ascending origin order separately within each scenario. Only the six CSV files should be considered for sharing after review. Keep the underlying route matrices, school crosswalk and local graph out of Git.
