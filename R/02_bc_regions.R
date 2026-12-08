# =============================================================================
# 02_bc_regions.R
# Keep the forecast areas that cover British Columbia and give each one a
# consistent region name across seasons, so area-days can be compared over time.
#
# Why this is needed: the forecast archive (R/01_forecast_archive.R) covers all
# of Avalanche Canada's areas plus Parks Canada and Kananaskis Country, so it
# includes Alberta, Yukon, and Newfoundland. Several BC areas were renamed or
# split over the years (for example "North Columbia - Monashees & Selkirks"
# became "North Columbia" in 2016/17, and the South Coast was split into
# "South Coast" and "South Coast Inland").
#
# Decisions (8 December 2026; logged in notes/decisions.md):
#   - Kept: every Avalanche Canada area inside BC, Glacier National Park, and
#     Banff, Yoho and Kootenay National Parks (Yoho and Kootenay are in BC;
#     Banff is in Alberta, so this area's denominator is partly Alberta).
#   - Dropped: Alberta-only areas (Jasper, Waterton Lakes, Kananaskis Country),
#     Yukon, Long Range Mountains (Newfoundland), Little Yoho (a small area
#     inside Banff, Yoho and Kootenay, so keeping both would count the same
#     terrain twice), Whistler Blackcomb (inside Sea to Sky, forecast for two
#     seasons only), and North Shore (one rated day in the archive).
#   - The unit is the forecast area as issued. Where an area was split, the
#     two parts share one harmonised region, and the analysis adjusts for
#     region and season. A sensitivity analysis collapses split areas to one
#     region-day using the higher of the two ratings.
#   - Avalanche Canada's areas are in the archive up to 2021/22 only (its
#     2022/23 forecasts are not returned by this endpoint), so the main
#     analysis covers 2011/12 to 2021/22.
#
# Input:   data/forecast_ratings_daily.csv   (from R/01_forecast_archive.R)
# Output:  data/forecast_bc_daily.csv        one row per BC area per rated day
#
# Run from the project folder, in Terminal:  Rscript R/02_bc_regions.R
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tibble)
})

# ---- Lookup: archive area to harmonised BC region ------------------------------
# One row per area_name as it appears in the archive. region = the consistent
# name used on the site. keep = FALSE drops the area (reason given).

lookup <- tribble(
  ~area_name,                                ~region,                     ~keep, ~note,
  "Northwest Coastal",                       "Northwest Coastal",         TRUE,  "",
  "Northwest Inland",                        "Northwest Inland",          TRUE,  "",
  "Sea to Sky",                              "Sea to Sky",                TRUE,  "",
  "South Coast - Inland",                    "South Coast",               TRUE,  "covered South Coast and South Coast Inland until 2015/16",
  "South Coast",                             "South Coast",               TRUE,  "split from South Coast Inland in 2016/17",
  "South Coast Inland",                      "South Coast",               TRUE,  "split from South Coast in 2016/17",
  "Vancouver Island",                        "Vancouver Island",          TRUE,  "forecast in 2021/22 only",
  "North Columbia - Cariboos",               "Cariboos",                  TRUE,  "renamed Cariboos in 2016/17",
  "Cariboos",                                "Cariboos",                  TRUE,  "",
  "North Columbia - Monashees & Selkirks",   "North Columbia",            TRUE,  "renamed North Columbia in 2016/17",
  "North Columbia",                          "North Columbia",            TRUE,  "",
  "South Columbia",                          "South Columbia",            TRUE,  "",
  "Kootenay Boundary",                       "Kootenay Boundary",         TRUE,  "",
  "Purcells",                                "Purcells",                  TRUE,  "",
  "South Rockies",                           "South Rockies",             TRUE,  "",
  "Lizard Range",                            "Lizard-Flathead",           TRUE,  "renamed over time",
  "Lizard Range and Flathead",               "Lizard-Flathead",           TRUE,  "renamed over time",
  "Lizard-Flathead",                         "Lizard-Flathead",           TRUE,  "",
  "North Rockies",                           "North Rockies",             TRUE,  "forecast from 2019/20",
  "Glacier National Park",                   "Glacier National Park",     TRUE,  "Parks Canada",
  "Banff, Yoho and Kootenay National Parks", "Banff, Yoho and Kootenay",  TRUE,  "Parks Canada; Banff is in Alberta",
  "Little Yoho",                             NA,                          FALSE, "inside Banff, Yoho and Kootenay",
  "Whistler Blackcomb",                      NA,                          FALSE, "inside Sea to Sky; two seasons only",
  "North Shore",                             NA,                          FALSE, "one rated day",
  "Jasper National Park",                    NA,                          FALSE, "Alberta",
  "Waterton Lakes National Park",            NA,                          FALSE, "Alberta",
  "Kananaskis Country",                      NA,                          FALSE, "Alberta",
  "Yukon",                                   NA,                          FALSE, "Yukon",
  "Long Range Mountains",                    NA,                          FALSE, "Newfoundland"
)

# ---- Apply -------------------------------------------------------------------

daily <- read_csv("data/forecast_ratings_daily.csv", show_col_types = FALSE)

# Stop if the archive holds an area name the lookup does not cover
rated <- filter(daily, forecast_status == "rated")
unmatched <- setdiff(unique(rated$area_name), lookup$area_name)
if (length(unmatched) > 0) {
  stop("Area names not in the lookup: ", paste(unmatched, collapse = "; "))
}

danger_levels <- c("low", "moderate", "considerable", "high", "extreme")

bc <- rated |>
  inner_join(lookup, by = "area_name") |>
  filter(keep) |>
  mutate(across(c(rating_alp, rating_tln, rating_btl),
                ~ factor(.x, levels = danger_levels))) |>
  select(date, season, region, area_name, owner, date_issued,
         rating_alp, rating_tln, rating_btl)

write_csv(bc, "data/forecast_bc_daily.csv")

# ---- Checks printed to the console ------------------------------------------------

message("Kept ", nrow(bc), " rated BC area-days of ", nrow(rated), " rated area-days in the archive.")
message("Rated area-days by region and season:")
options(width = 200)
print(as.data.frame(table(bc$region, bc$season)) |>
        tidyr::pivot_wider(names_from = Var2, values_from = Freq))
message("Alpine rating, BC areas, 2011/12 to 2021/22:")
print(bc |> filter(season <= "2021/22") |> count(rating_alp) |>
        mutate(percent = round(100 * n / sum(n), 1)))
