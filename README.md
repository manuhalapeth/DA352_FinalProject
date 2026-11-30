# Filling the Gaps in Barometric Data

**DA 352 Final Project: Manu Halapeth**

> Using the weather report issued at a U.S. airport weather station in a given hour, together with the pressure reported at the same hour by other nearby stations, I want to predict that station's sea-level pressure for that hour.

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
