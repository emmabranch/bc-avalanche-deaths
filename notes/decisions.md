# Decisions log

Decisions about the data and analysis, newest last.

## 2026-12-06: Analysis only

Avalanche Canada's Terms of Use require written consent to reproduce its material, and no open licence is stated. A data request was sent to research@avalanche.ca on 6 December 2026. Until it is answered, raw and cleaned data stay out of Git, and the site shows aggregate results only. No names or identifying details of the people who died are used or shown.

## 2026-12-08: Forecast archive

- Source: `GET /forecasts/en/archive/{timestamp}` on the Avalanche Canada forecast API, requested at noon Pacific time (20:00 UTC) for every day from October to June, 2011/12 to 2022/23.
- The archive returns each area's latest product even when it is weeks old. Only the rating for the requested day is kept. Area-days are labelled `rated`, `norating` (bulletin issued with no rating), or `none` (no forecast covered that day). Only `rated` area-days enter the denominators.
- Result: 55,065 area-days (8 November 2011 to 7 May 2023), of which 28,973 are rated.

## 2026-12-08: BC regions

- Kept every Avalanche Canada area inside BC, Glacier National Park, and Banff, Yoho and Kootenay National Parks (partly in Alberta; flagged as a limitation).
- Dropped Alberta-only areas, Yukon, Long Range Mountains, Little Yoho (inside Banff, Yoho and Kootenay), Whistler Blackcomb (inside Sea to Sky), and North Shore (one rated day).
- Harmonised renamed areas (for example North Columbia - Monashees & Selkirks to North Columbia). South Coast and South Coast Inland share the region "South Coast"; before 2016/17 they were one area.
- Avalanche Canada's areas are in the archive only up to 2021/22, so the main analysis covers 2011/12 to 2021/22 (11 seasons). Parks Canada areas continue into 2022/23 but are not used beyond 2021/22, to keep one consistent period.
- Unit: the forecast area as issued. Models adjust for region and season. Sensitivity analysis: collapse split areas to one region-day using the higher rating.
- Result: 22,711 rated BC area-days. Alpine ratings, 2011/12 to 2021/22: low 5.7%, moderate 38.6%, considerable 43.6%, high 12.0%, extreme 0.1%.
- 2019/20 has fewer rated days than other seasons (about 130 per area against about 150) because Avalanche Canada ended forecasting early for COVID-19: final forecast 28 March 2020, in effect to 30 March (CBC, 2020; avalanche.ca news). The data agree: last rated day 2020-03-30. Incidents after 30 March 2020 have no rating and are excluded from the danger-level analysis.

## 2026-12-09: Avalanche Canada files

- Avalanche Canada (Research Officer) approved the use on 9 December 2026: aggregate results only, no identifying details, no redistribution of the raw files, and credit with links to the incident database and forecasts. They compiled two files for 2011/12 to 2025/26: 94 fatal incidents in BC (120 deaths) matched to their forecast, and daily danger by forecast for every forecast covering part of BC.
- These files replace R/01 and R/02 as the main source. Their day convention (the forecast read the afternoon before) is used. Check: on 17,183 matched forecast-days, 99.7% have the same alpine rating as the noon archive download.
- Unit: the forecast-day as published (fixed regions to 2021/22; areas drawn daily from subregions from 2022/23). Regional comparisons are made within each period only.
- Core window: 1 December to 18 April, the dates the archive covers before 2022/23, applied to every season. All 81 rated incidents fall in it. Sensitivity analysis: every rated day.
- Not counted as danger days: norating, earlyseason, spring, and missing.
- 13 incidents have no rating (outside forecast regions or seasons, or on days missing from the archive, including six North Rockies snowmobiling incidents). They count in descriptive results only.
- Little Yoho overlaps Banff, Yoho and Kootenay. Both are kept as published; a sensitivity analysis drops all Parks Canada forecasts.

## 2026-12-11: Region map

- Avalanche Canada (Research Officer) confirmed on 11 December 2026 that publishing is fine and that a map of forecast regions is fine. They sent bc_forecast_regions_2011-2022.geojson: region boundaries by boundary period, with a note that boundaries changed several times and not every change is on record.
- R/06_region_map.R simplifies the boundaries (about 2 km) and joins them to the share of rated core-window forecast-days at considerable or higher, by region and season. Region-seasons with fewer than 30 rated days are left off the map.
- Incident counts on the map are totals for the whole fixed-region period only, never by season, so no shape describes a single incident.
