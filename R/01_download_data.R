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
# The committed data end on the morning of 2025-08-27: that is all NOAA's AWS mirror
# held for 2025 when they were built. If NOAA later extends its 2025 files, this cutoff
# keeps a rerun to the same period as the analysis.
CUTOFF <- as.POSIXct("2025-08-27 08:00:00", tz = "UTC")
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

# ---- 2. Download helpers -------------------------------------------------------
download_stations <- function(ids) {
  urls  <- sprintf("https://noaa-global-hourly-pds.s3.amazonaws.com/%d/%s.csv", YEAR, ids)
  files <- file.path("data/raw", paste0(ids, ".csv"))
  for (attempt in 1:3) {                       # small batches; retry failures
    todo <- which(!file.exists(files))
    for (batch in split(todo, ceiling(seq_along(todo) / 10))) {
      res <- curl::multi_download(urls[batch], files[batch], progress = FALSE, timeout = 300)
      bad <- res$destfile[!res$success | res$status_code != 200]
      invisible(file.remove(bad[file.exists(bad)]))
    }
  }
  files[file.exists(files)]
}

# ---- 3. Parse the fields we need ----------------------------------------------
# ISD packs several values into one comma-separated field, each with a quality code.
# Quality codes 2/3/6/7 mean "suspect" or "erroneous"; those values are set to NA.
BAD_QC <- c("2", "3", "6", "7")

part <- function(x, i) vapply(strsplit(x, ",", fixed = TRUE), `[`, "", i)

value <- function(field, i_value, i_qc, missing_code, scale = 1) {
  v  <- part(field, i_value)
  qc <- part(field, i_qc)
  out <- suppressWarnings(as.numeric(v)) / scale
  out[v %in% missing_code | qc %in% BAD_QC] <- NA
  out
}

read_station <- function(path) {
  d <- fread(path, colClasses = "character",
             select = c("STATION", "DATE", "LATITUDE", "LONGITUDE", "ELEVATION",
                        "REPORT_TYPE", "WND", "CIG", "VIS", "TMP", "DEW", "SLP"))
  d <- d[trimws(REPORT_TYPE) == "FM-15"]          # routine hourly METAR only
  if (nrow(d) == 0) return(NULL)

  wind_type <- part(d$WND, 3)                      # C = calm, V = variable
  out <- data.table(
    station    = d$STATION,
    time_utc   = as.POSIXct(d$DATE, format = "%Y-%m-%dT%H:%M:%S", tz = "UTC"),
    lat        = as.numeric(d$LATITUDE),
    lon        = as.numeric(d$LONGITUDE),
    elev_m     = as.numeric(d$ELEVATION),
    wind_dir   = value(d$WND, 1, 2, "999"),        # degrees
    wind_speed = value(d$WND, 4, 5, "9999", 10),   # m/s
    ceiling_m  = value(d$CIG, 1, 2, "99999"),      # 22000 = unlimited
    vis_m      = value(d$VIS, 1, 2, "999999"),
    temp_c     = value(d$TMP, 1, 2, "+9999", 10),
    dewpt_c    = value(d$DEW, 1, 2, "+9999", 10),
    slp_hpa    = value(d$SLP, 1, 2, "99999", 10)   # target
  )
  out[wind_type == "C", `:=`(wind_dir = 0, wind_speed = 0)]
  out[wind_type == "V", wind_dir := NA]

  # METARs are issued just before the hour (e.g. 14:51); assign each to the nearest
  # hour and keep one observation per station-hour.
  out[, time_utc := as.POSIXct(round(as.numeric(time_utc) / 3600) * 3600,
                               origin = "1970-01-01", tz = "UTC")]
  out <- out[time_utc < CUTOFF]
  unique(out, by = c("station", "time_utc"))
}

build <- function(stations, outfile) {
  files <- download_stations(stations$station)
  obs <- rbindlist(lapply(files, read_station))
  obs <- merge(obs, stations[, .(station, name, state)], by = "station")
  setcolorder(obs, c("station", "name", "state"))
  setorder(obs, station, time_utc)
  obs[, time_utc := format(time_utc, "%Y-%m-%d %H:%M:%S")]
  fwrite(obs, outfile)
  cat("Saved", nrow(obs), "station-hours from", uniqueN(obs$station), "stations to", outfile, "\n")
}

build(dev_stations,  "data/noaa_conus_2025_dev.csv.gz")
build(test_stations, "data/noaa_conus_2025_test.csv.gz")
