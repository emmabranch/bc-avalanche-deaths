# =============================================================================
# 03_read_avcan.R
# Read the two files compiled by Avalanche Canada for this project (request
# answered 9 December 2026), clean them, and build the analysis files:
#   - fatal incidents in BC, 2011/12 to 2025/26, with the forecast danger
#     rating for each incident's location and day
#   - forecast-days by danger rating (the denominators)
#
# Inputs (not in Git; Avalanche Canada data, no redistribution):
#   data-raw/avalanche-canada/output/bc_fatal_incidents_2011-2026.csv
#   data-raw/avalanche-canada/output/bc_daily_danger_by_forecast_2011-2026.csv
#   data/forecast_bc_daily.csv  (from R/02_bc_regions.R, used only as a check)
#
# Terms agreed with Avalanche Canada (email, 9 December 2026): aggregate
# results only, no identifying details, no redistribution of the raw files,
# and credit to Avalanche Canada with links to the incident database and
# forecasts. The incident file has no names, narratives, or coordinates.
#
# Day convention (Avalanche Canada's): for day D, the rating for D from the
# latest forecast issued before noon on D, normally the one published the
# afternoon before. This is the forecast people would have read before
# setting out, so it is used for the main analysis.
#
# Outputs (not in Git):
#   data/incidents.csv        one row per fatal incident, with analysis flags
#   data/forecast_days.csv    one row per forecast per day, with analysis flags
#
# Run from the project folder, in Terminal:  Rscript R/03_read_avcan.R
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(stringr)
})

in_dir <- "data-raw/avalanche-canada/output"
danger_levels <- c("low", "moderate", "considerable", "high", "extreme")

# ---- Read ----------------------------------------------------------------------

inc_raw <- read_csv(file.path(in_dir, "bc_fatal_incidents_2011-2026.csv"), show_col_types = FALSE)
fc_raw  <- read_csv(file.path(in_dir, "bc_daily_danger_by_forecast_2011-2026.csv"), show_col_types = FALSE)

# ---- Shared definitions ------------------------------------------------------------

# Core window: 1 December to 18 April. Before 2022/23 the archive covers only
# these dates each season; from 2022/23 forecasts run from November to May.
# Using the same window every season keeps the seasons comparable. A
# sensitivity analysis uses every rated day instead.
in_core_window <- function(d) {
  md <- format(d, "%m-%d")
  md >= "12-01" | md <= "04-18"
}

# Period: Avalanche Canada forecast fixed regions until 2021/22, and areas
# drawn daily from smaller subregions from 2022/23, so regions are only
# comparable within a period.
period_of <- function(season) ifelse(season <= "2021/22", "fixed regions (2011/12 to 2021/22)",
                                     "flexible areas (2022/23 to 2025/26)")

# Parks Canada forecasts (Glacier, Banff-Yoho-Kootenay, Little Yoho). Little
# Yoho lies inside Banff, Yoho and Kootenay, so the two overlap; a sensitivity
# analysis drops all Parks Canada forecasts.
is_parks <- function(agency) agency %in% c("PkCan", "parks-byk", "parks-glacier")

# Activity labels for the site
activity_label <- function(x) {
  recode(x,
    "Snowmobiling"                      = "Snowmobiling",
    "Backcountry_Skiing/Snowboarding"   = "Backcountry skiing and snowboarding",
    "Mechanized_Skiing/Snowboarding"    = "Heli- and cat-skiing",
    "Out_of_Bounds_Skiing/Snowboarding" = "Out-of-bounds skiing and snowboarding",
    "Lift_Skiing_Open"                  = "Skiing at an open ski area",
    "Snowshoeing"                       = "Snowshoeing",
    "Mountaineering"                    = "Mountaineering",
    "Ice_Climbing"                      = "Ice climbing",
    "At_Outdoor_Worksite"               = "At an outdoor worksite",
    .default = str_replace_all(x, "_", " "))
}

# ---- Forecast-days (denominator) ---------------------------------------------------

forecast_days <- fc_raw |>
  mutate(
    period      = period_of(season),
    parks       = is_parks(agency),
    core_window = in_core_window(date),
    # "norating", "earlyseason", and "spring" are not danger ratings; Avalanche
    # Canada advises leaving them out when counting days by danger level
    rated       = danger_alp %in% danger_levels,
    across(c(danger_alp, danger_tln, danger_btl), ~ factor(.x, levels = danger_levels)),
    weekday     = format(date, "%u"),            # 1 = Monday, 7 = Sunday
    weekend     = weekday %in% c("6", "7")
  )

# ---- Incidents ----------------------------------------------------------------------

incidents <- inc_raw |>
  mutate(
    period       = period_of(season),
    activity_lab = activity_label(activity),
    core_window  = in_core_window(date),
    rated        = danger_alp %in% danger_levels,
    across(c(danger_alp, danger_tln, danger_btl, danger_at_start_zone_band),
           ~ factor(.x, levels = danger_levels)),
    weekend      = format(date, "%u") %in% c("6", "7"),
    month        = factor(month.abb[as.integer(format(date, "%m"))], levels = month.abb)
  ) |>
  # Flag the agency of the matched forecast, from the daily file
  left_join(distinct(forecast_days, forecast_id, parks), by = "forecast_id") |>
  mutate(parks = coalesce(parks, FALSE))

# Every rated incident should match its forecast row (Avalanche Canada checked
# this; check again here)
check <- incidents |>
  filter(rated) |>
  left_join(forecast_days |> select(forecast_id, date, fc_alp = danger_alp),
            by = c("forecast_id", "date"))
n_mismatch <- sum(is.na(check$fc_alp) | check$fc_alp != check$danger_alp)
if (n_mismatch > 0) warning(n_mismatch, " rated incidents do not match their forecast row")

write_csv(incidents, "data/incidents.csv")
write_csv(forecast_days, "data/forecast_days.csv")

# ---- Checks printed to the console --------------------------------------------------

message("Incidents: ", nrow(incidents), "; deaths: ", sum(incidents$fatalities),
        "; rated: ", sum(incidents$rated), "; rated and in the core window: ",
        sum(incidents$rated & incidents$core_window),
        "; rated incidents not matching their forecast row: ", n_mismatch)

message("\nMain analysis: rated forecast-days and incidents in the core window, by alpine rating")
main_fd  <- forecast_days |> filter(rated, core_window) |> count(danger_alp, name = "forecast_days")
main_inc <- incidents |> filter(rated, core_window) |>
  group_by(danger_alp) |> summarise(incidents = n(), deaths = sum(fatalities), .groups = "drop")
print(full_join(main_fd, main_inc, by = "danger_alp") |>
        mutate(across(c(incidents, deaths), ~ coalesce(.x, 0L)),
               incidents_per_1000_days = round(1000 * incidents / forecast_days, 2)))

# Compare Avalanche Canada's ratings (forecast read the afternoon before) with
# the ratings from R/01 and R/02 (forecast in force at noon), for the fixed
# region seasons. Region names differ slightly between the two, so they are
# compared after removing punctuation and spaces.
if (file.exists("data/forecast_bc_daily.csv")) {
  norm <- function(x) str_to_lower(str_replace_all(x, "[^A-Za-z]", ""))
  mine <- read_csv("data/forecast_bc_daily.csv", show_col_types = FALSE) |>
    transmute(date, key = norm(area_name), noon_alp = rating_alp)
  cmp <- forecast_days |>
    filter(rated, season <= "2021/22") |>
    transmute(date, key = norm(forecast_region), prev_alp = as.character(danger_alp)) |>
    inner_join(mine, by = c("date", "key"))
  message("\nCheck against the noon archive download: ", nrow(cmp), " forecast-days matched; ",
          round(100 * mean(cmp$prev_alp == cmp$noon_alp), 1),
          "% have the same alpine rating. Some differences are expected, because ",
          "the two use different forecast issues for some days.")
}
