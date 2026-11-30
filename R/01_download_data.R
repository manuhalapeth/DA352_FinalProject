# =============================================================================
# 01_download_data.R
# Builds the two data files used by DA352_FinalProject.qmd from public NOAA sources:
#   data/noaa_conus_2025_dev.csv.gz    150 randomly sampled stations (development)
#   data/noaa_conus_2025_test.csv.gz    80 *different* randomly sampled stations
#                                       (final test only; never used for development)
#
# Sources (public, no login needed):
#   * Station list:  https://www.ncei.noaa.gov/pub/data/noaa/isd-history.csv
#   * Hourly data:   NOAA Global Hourly / Integrated Surface Database (ISD), 2025,
#                    mirrored on AWS Open Data: s3://noaa-global-hourly-pds/2025/
#   * Format docs:   https://www.ncei.noaa.gov/data/global-hourly/doc/isd-format-document.pdf
#
# Run from the project folder:  Rscript R/01_download_data.R
# Takes ~10 minutes (raw CSVs are cached in data/raw/, which is not committed).
# =============================================================================

library(data.table)

set.seed(352)
N_DEV  <- 150
N_TEST <- 80
YEAR   <- 2025
LOWER_48 <- setdiff(c(state.abb, "DC"), c("AK", "HI"))

dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

# ---- 1. Choose stations ------------------------------------------------------
# Long-running airport (ASOS) stations in the contiguous US that are still active.
# Airport stations issue a routine hourly observation (METAR, report type FM-15).
hist <- fread("https://www.ncei.noaa.gov/pub/data/noaa/isd-history.csv",
              colClasses = "character")
setnames(hist, c("usaf", "wban", "name", "ctry", "state", "icao",
                 "lat", "lon", "elev", "begin", "end"))

candidates <- hist[ctry == "US" & state %in% LOWER_48 & icao != "" &
                   wban != "99999" & begin <= "20150101" & end >= "20250801"]
candidates[, station := paste0(usaf, wban)]
candidates <- unique(candidates, by = "station")
cat("Candidate stations:", nrow(candidates), "\n")

dev_stations  <- candidates[sample(.N, N_DEV)]
remaining     <- candidates[!station %in% dev_stations$station]
test_stations <- remaining[sample(.N, N_TEST)]          # disjoint from development
