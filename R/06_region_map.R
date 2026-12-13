# =============================================================================
# 06_region_map.R
# Prepare the forecast region map for the "Who, what, where" page: for each
# season in the fixed-region period (2011/12 to 2021/22), the share of rated
# forecast-days in the core window with an alpine rating of considerable or
# higher, by forecast region, plus simplified region boundaries.
#
# Inputs (not in Git; Avalanche Canada data, no redistribution of raw files):
#   data-raw/avalanche-canada/regions/bc_forecast_regions_2011-2022.geojson
#     (sent by Avalanche Canada, 11 December 2026; boundaries changed several
#     times and not every change is on record, so they are approximate)
#   data/forecast_days.csv   (from R/03_read_avcan.R)
#   data/incidents.csv       (from R/03_read_avcan.R)
# Outputs (not in Git; read by who.qmd):
#   data/region_map.geojson         simplified boundaries, one feature per
#                                   region and boundary period
#   data/region_season_share.csv    share of considerable-or-higher days by
#                                   region and season, and incident totals by
#                                   region for the whole period
#
# Run from the project folder, in Terminal:  Rscript R/06_region_map.R
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(sf)
})
sf_use_s2(FALSE)

seasons_fixed <- sprintf("%d/%02d", 2011:2021, 12:22)   # 2011/12 to 2021/22

# ---- Boundaries ---------------------------------------------------------------
# GeometryCollections (Sea to Sky) are reduced to their polygons. Boundaries are
# simplified to about 2 km in BC Albers (EPSG:3005), which is plenty for a
# province-wide map and keeps the page small.
reg <- st_read("data-raw/avalanche-canada/regions/bc_forecast_regions_2011-2022.geojson", quiet = TRUE) |>
  st_make_valid() |>
  st_collection_extract("POLYGON", warn = FALSE) |>
  group_by(forecast_region, first_season, last_season, boundary_note) |>
  summarise(.groups = "drop") |>
  st_transform(3005) |>
  st_simplify(dTolerance = 2000, preserveTopology = TRUE) |>
  st_transform(4326) |>
  mutate(id = paste(forecast_region, first_season, sep = " | "))

# Which boundary applies in each season
reg_season <- reg |>
  st_drop_geometry() |>
  rowwise() |>
  mutate(season = list(seasons_fixed[seasons_fixed >= first_season & seasons_fixed <= last_season])) |>
  tidyr::unnest(season) |>
  ungroup() |>
  select(id, forecast_region, season, boundary_note)

# ---- Share of considerable-or-higher days -----------------------------------
fd <- readr::read_csv("data/forecast_days.csv", show_col_types = FALSE)
share <- fd |>
  filter(startsWith(period, "fixed"), core_window, rated) |>
  group_by(forecast_region, season) |>
  summarise(days = n(),
            cons_plus = sum(danger_alp %in% c("considerable", "high", "extreme")),
            .groups = "drop") |>
  mutate(pct_cons_plus = 100 * cons_plus / days)

# ---- Incident totals by region, whole fixed period ------------------------------
# Totals only (never by season), so no map shape describes a single incident.
inc <- readr::read_csv("data/incidents.csv", show_col_types = FALSE)
inc_tot <- inc |>
  filter(startsWith(period, "fixed"), !is.na(forecast_region)) |>
  group_by(forecast_region) |>
  summarise(incidents_total = n(), deaths_total = sum(fatalities), .groups = "drop")

out <- reg_season |>
  inner_join(share, by = c("forecast_region", "season")) |>
  left_join(inc_tot, by = "forecast_region") |>
  mutate(across(c(incidents_total, deaths_total), ~ coalesce(.x, 0L)))

# Regions with forecast-days but no boundary, and boundaries with no days
missing_geom <- anti_join(share, reg_season, by = c("forecast_region", "season"))
if (nrow(missing_geom) > 0) {
  message("Region-seasons with no boundary (left off the map):")
  print(as.data.frame(missing_geom |> select(forecast_region, season, days)))
}

st_write(reg |> filter(id %in% out$id) |> select(id, forecast_region),
         "data/region_map.geojson", delete_dsn = TRUE, quiet = TRUE)
readr::write_csv(out, "data/region_season_share.csv")
message("Saved data/region_map.geojson (", n_distinct(out$id), " shapes) and data/region_season_share.csv (",
        nrow(out), " region-seasons)")
