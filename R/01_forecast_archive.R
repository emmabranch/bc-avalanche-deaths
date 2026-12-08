# =============================================================================
# 01_forecast_archive.R
# Download the archived public avalanche forecasts from Avalanche Canada and
# build one row per forecast area per day, with the danger rating for that day
# in each elevation band (alpine, treeline, below treeline).
#
# These daily ratings give the denominator for the danger-level analysis:
# forecast area-days at each danger rating. They are area-days, not
# person-days; the number of people in avalanche terrain is not known.
#
# Source: Avalanche Canada public forecast API (documented at
# https://avalanche.ca/api-docs). The archive endpoint used here,
#   GET /forecasts/en/archive/{timestamp}
# returns every forecast product (Avalanche Canada, Parks Canada, and
# Kananaskis Country) that was valid at that moment. It needs a full ISO
# timestamp; a date alone returns an error.
#
# Terms: Avalanche Canada's Terms of Use require written consent to reproduce
# its material, and no open licence is stated. A data request was sent to
# Avalanche Canada on 6 December 2026. Until it is answered, this project is
# analysis only: the raw and cleaned files stay on this computer (data-raw/ and
# data/ are excluded from Git), and no forecast text or tables are published.
#
# Outputs (not in Git):
#   data-raw/forecast_archive/YYYY-MM-DD.json   one raw response per day
#   data/forecast_ratings_daily.csv             one row per area per day
#
# Run from the project folder, in Terminal:  Rscript R/01_forecast_archive.R
# The first run makes about 3,000 small requests, one every half second, so it
# takes roughly 30 minutes. Days already downloaded are reused, so it can be
# stopped and restarted. Days with no forecasts (summer) are saved as empty
# files so they are not requested again.
# =============================================================================

suppressPackageStartupMessages({
  library(httr2)
  library(jsonlite)
  library(dplyr)
  library(purrr)
  library(readr)
})

# ---- Settings ----------------------------------------------------------------

api_base  <- "https://avcan-services-api.prod.avalanche.ca"
raw_dir   <- "data-raw/forecast_archive"
out_file  <- "data/forecast_ratings_daily.csv"
pause_sec <- 0.5   # be polite to the server: at most two requests a second

# Seasons to request. Checks on 6 December 2026 found forecasts in this
# archive from the 2011/12 season to the 2022/23 season. Later dates returned
# nothing from this endpoint (verify whether newer seasons are archived
# elsewhere). Each season is requested from 1 October to 30 June; days outside
# the forecast season simply come back empty.
first_season <- 2011   # 2011/12
last_season  <- 2022   # 2022/23

# Optional quick test: set AV_TEST_DAYS=5 in Terminal to fetch only a few days
test_days <- suppressWarnings(as.integer(Sys.getenv("AV_TEST_DAYS", "")))

dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)

# ---- Dates to request --------------------------------------------------------

dates <- map(first_season:last_season, function(y) {
  seq(as.Date(sprintf("%d-10-01", y)), as.Date(sprintf("%d-06-30", y + 1)), by = "day")
}) |> do.call(what = c)

if (!is.na(test_days)) dates <- head(dates[format(dates, "%m") == "02"], test_days)

# ---- Download one day ----------------------------------------------------------
# The request asks for the forecasts valid at noon Pacific time (20:00 UTC in
# winter), so each day's file holds the forecast that applied during that day.

fetch_day <- function(d) {
  f <- file.path(raw_dir, paste0(format(d), ".json"))
  if (file.exists(f)) return(invisible(f))
  stamp <- paste0(format(d), "T20:00:00Z")
  resp <- request(api_base) |>
    req_url_path_append("forecasts", "en", "archive", stamp) |>
    req_user_agent("research script (portfolio analysis)") |>
    req_retry(max_tries = 4, backoff = ~ 5) |>
    req_error(is_error = function(r) FALSE) |>
    req_perform()
  if (resp_status(resp) != 200) {
    warning("No file saved for ", d, ": HTTP ", resp_status(resp))
    return(invisible(NULL))
  }
  writeLines(resp_body_string(resp), f)
  Sys.sleep(pause_sec)
  invisible(f)
}

todo <- dates[!file.exists(file.path(raw_dir, paste0(format(dates), ".json")))]
message(length(dates), " days in range; ", length(todo), " still to download.")
walk(seq_along(todo), function(i) {
  if (i %% 100 == 0) message("  ", i, " of ", length(todo), " (", todo[i], ")")
  fetch_day(todo[i])
})

# ---- Flatten to one row per area per day -------------------------------------------
# Each product carries ratings for its issue day and the next one or two days.
# Only the rating for the requested day is kept.
#
# The archive returns the most recent product for every area, even when it was
# issued weeks earlier (outside the forecast season, or for areas forecast only
# a few days a week). Such a product has no rating for the requested day, so
# that area-day is marked "none" (no forecast in force) rather than given an
# old rating. Checked 8 December 2026: these rows are almost all in October,
# November, May, and June, or in areas with part-week bulletins. A rating's date is stored as a
# UTC timestamp near midday local time, so its date part is the local date.

rating_value <- function(x) if (is.null(x$rating$value)) NA_character_ else x$rating$value

read_day <- function(f) {
  d <- as.Date(sub("\\.json$", "", basename(f)))
  txt <- readLines(f, warn = FALSE)
  if (length(txt) == 0 || !nzchar(paste(txt, collapse = ""))) return(NULL)
  prods <- fromJSON(paste(txt, collapse = "\n"), simplifyVector = FALSE)
  if (length(prods) == 0) return(NULL)
  map_dfr(prods, function(p) {
    rep <- p$report
    day <- keep(rep$dangerRatings, ~ as.Date(substr(.x$date$value, 1, 10)) == d)
    r <- if (length(day) > 0) day[[1]]$ratings else NULL
    tibble(
      date        = d,
      area_id     = p$area$id %||% NA_character_,
      area_name   = p$area$name %||% rep$title %||% NA_character_,
      owner       = p$owner$value %||% NA_character_,
      product_id  = p$id %||% NA_character_,
      date_issued = rep$dateIssued %||% NA_character_,
      rating_alp  = if (is.null(r)) NA_character_ else rating_value(r$alp),
      rating_tln  = if (is.null(r)) NA_character_ else rating_value(r$tln),
      rating_btl  = if (is.null(r)) NA_character_ else rating_value(r$btl)
    )
  })
}

files <- file.path(raw_dir, paste0(format(dates), ".json"))
files <- files[file.exists(files)]
daily <- map_dfr(files, read_day) |>
  mutate(season = ifelse(as.integer(format(date, "%m")) >= 7,
                         paste0(format(date, "%Y"), "/", as.integer(format(date, "%y")) + 1),
                         paste0(as.integer(format(date, "%Y")) - 1, "/", format(date, "%y")))) |>
  relocate(season, .after = date) |>
  # forecast_status: "rated" (a danger rating applies that day), "norating"
  # (the forecast was issued but said there was no rating, for example early or
  # late season), or "none" (no forecast covered that day)
  mutate(forecast_status = case_when(
    is.na(rating_alp)          ~ "none",
    rating_alp == "norating"   ~ "norating",
    TRUE                       ~ "rated"
  )) |>
  arrange(date, area_name)

write_csv(daily, out_file)

# ---- Checks printed to the console --------------------------------------------------

message("\nSaved ", nrow(daily), " area-days to ", out_file)
message("Seasons and areas:")
print(daily |> group_by(season) |>
        summarise(first = min(date), last = max(date), days = n_distinct(date),
                  areas = n_distinct(area_name), .groups = "drop"), n = Inf)
message("Forecast status by month (rated area-days are the ones analysed):")
print(daily |> count(month = format(date, "%m"), forecast_status) |>
        tidyr::pivot_wider(names_from = forecast_status, values_from = n, values_fill = 0), n = Inf)
message("Alpine ratings on rated area-days:")
print(daily |> filter(forecast_status == "rated") |> count(rating_alp, sort = TRUE))
