**Manu and Lorenzo**

# Filling the Gaps in Barometric Data

**DA 352 Final Project**

> Using the weather report issued at a U.S. airport weather station in a given hour, together with the pressure reported at the same hour by other nearby stations, we want to predict that station's sea-level pressure for that hour.

About 40% of hourly reports from U.S. airport stations are missing sea-level pressure (SLP). This project tests how well SLP can be estimated at stations the model has never seen, using:

- **Baselines:** the overall mean, the nearest station's pressure, and inverse-distance-weighted (IDW) interpolation
- **Linear benchmark:** ridge regression
- **Primary method:** random forest
- **Second method:** gradient boosting (XGBoost)

## Files

| File | Description |
|---|---|
| `DA352_FinalProject.qmd` | Quarto source: the full report with all code |
| `DA352_FinalProject.html` | Rendered report |
| `R/01_download_data.R` | Downloads and cleans the NOAA data |
| `data/noaa_conus_2025_dev.csv.gz` | 150 development stations (Jan–Aug 2025) |
| `data/noaa_conus_2025_test.csv.gz` | 80 separately sampled test stations (used once, for the final evaluation) |

## Data

NOAA Global Hourly – Integrated Surface Database (ISD), 2025, from the NOAA Open Data mirror on AWS (`s3://noaa-global-hourly-pds/2025/`). The station list comes from NOAA's `isd-history.csv`. Format documentation: https://www.ncei.noaa.gov/data/global-hourly/doc/isd-format-document.pdf

## Reproduce from scratch

These steps start from a new terminal in an empty folder and end with the full report, with every number recomputed. They were tested on macOS with R 4.6.1.

### 1. Install the tools (once)

- **R** 4.3 or newer: https://cloud.r-project.org
- **Quarto** (includes pandoc): https://quarto.org/docs/get-started/
- **git**: https://git-scm.com (on macOS, `xcode-select --install` also works)

Check that all three are on your path:

```bash
R --version
quarto --version
git --version
```

### 2. Download the project

```bash
git clone https://github.com/manuhalapeth/DA352_FinalProject.git
cd DA352_FinalProject
```

The two data files (`data/*.csv.gz`, about 13 MB) come with the repository, so no NOAA download is needed.

### 3. Install the R packages (once)

```bash
Rscript -e 'install.packages(c("data.table", "ggplot2", "patchwork", "glmnet", "ranger", "xgboost", "maps", "knitr", "rmarkdown", "curl"), repos = "https://cloud.r-project.org")'
```

### 4. Run the analysis and build the report

```bash
quarto render DA352_FinalProject.qmd
```

This runs every code chunk from the top (about 10 minutes on a laptop) and writes `DA352_FinalProject.html`, replacing the copy in the repository. Open it with `open DA352_FinalProject.html` (macOS) or by double-clicking it.

**Without Quarto**, R can build the same report, as long as pandoc is installed (`brew install pandoc`, or use RStudio, which includes it):

```bash
Rscript -e 'rmarkdown::render("DA352_FinalProject.qmd", rmarkdown::html_document(toc = TRUE, code_folding = "hide"))'
```

You can also open `DA352_FinalProject.qmd` in RStudio or VS Code and run each chunk with its ▶ button. Run R from the project folder: the code reads the data with paths relative to it.

### 5. Check the results

All randomness (station sampling, CV folds, forests and boosting) is seeded with 352, so the report's tables should match **Main results** below. The report's appendix prints the R and package versions used. A different version of `xgboost` or `ranger` can shift the last decimal place.

### Optional: rebuild the data from NOAA

```bash
Rscript R/01_download_data.R
```

This downloads the station list and the 230 stations' 2025 files from NOAA (about 1.1 GB, cached in `data/raw/`, which git ignores), then rewrites both `data/*.csv.gz` files. It takes about 10 minutes and needs the `curl` package. The script samples stations from NOAA's current `isd-history.csv`; if NOAA has changed that list since the data were built, the sample, and so the results, can differ. The committed data files are the exact snapshot behind the report. A rebuild from a clean folder on 2026-12-14 reproduced both files exactly.

## Main results (separately sampled test stations)

| Model | Test RMSE (hPa) | Test MAE (hPa) | Test R² |
|---|---|---|---|
| Overall mean | 6.89 | 5.06 | 0.00 |
| Nearest station | 2.48 | 1.55 | 0.870 |
| IDW interpolation | 2.13 | 1.35 | 0.904 |
| Ridge regression | 2.09 | 1.33 | 0.907 |
| Random forest | 2.10 | 1.33 | 0.907 |
| **Gradient boosting (selected by CV)** | **2.08** | **1.33** | **0.909** |

Almost all of the accuracy comes from neighboring stations' pressure. In station-grouped cross-validation, gradient boosting improved on IDW by 11%. On new stations the gain was 2.4%, with a bootstrap interval that includes zero, so the report recommends plain IDW interpolation with station-aware uncertainty intervals for gap-filling climate records.

## AI use disclosure

AI tools were used to iterate on ideas while we were deciding on the technical stack for this project.
