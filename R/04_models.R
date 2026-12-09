# =============================================================================
# 04_models.R
# Rates and rate ratios of fatal avalanche incidents by forecast danger rating,
# a test for trend, the weekend effect, and sensitivity analyses.
#
# Design: ecological. The unit is the forecast-day (one published forecast on
# one day). The outcome is the number of fatal incidents; the offset is the
# number of forecast-days. The number of people in avalanche terrain is not
# known, so these are rates per forecast-day, not per person (see the
# exposure scenarios at the end, and the Methods page).
#
# Inputs (not in Git): data/incidents.csv, data/forecast_days.csv
#                      (from R/03_read_avcan.R)
# Outputs (aggregate results only, so they can be published):
#   results/rates_by_danger.csv       crude rates with exact Poisson 95% CIs
#   results/rate_ratios.csv           adjusted rate ratios, main and sensitivity
#   results/trend_tests.csv           test for trend across danger levels
#   results/weekend.csv               weekend versus weekday rate ratio
#   results/exposure_scenarios.csv    rate ratios under assumed exposure patterns
#
# Run from the project folder, in Terminal:  Rscript R/04_models.R
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tidyr)
  library(purrr)
  library(stringr)
  library(MASS, include.only = "glm.nb")
})

dir.create("results", showWarnings = FALSE)
danger_levels <- c("low", "moderate", "considerable", "high", "extreme")
# Extreme is excluded from the models: 23 forecast-days and no incidents.
model_levels  <- c("moderate", "low", "considerable", "high")   # moderate first = reference

fd  <- read_csv("data/forecast_days.csv", show_col_types = FALSE)
inc <- read_csv("data/incidents.csv", show_col_types = FALSE)

# Highest rating across the three elevation bands (sensitivity analysis)
highest <- function(a, t, b) {
  m <- pmax(match(a, danger_levels), match(t, danger_levels), match(b, danger_levels), na.rm = TRUE)
  danger_levels[m]
}
fd  <- fd  |> mutate(danger_max = highest(danger_alp, danger_tln, danger_btl))
inc <- inc |> mutate(danger_max = highest(danger_alp, danger_tln, danger_btl))

# Consistent names for the fixed regions (2011/12 to 2021/22), for the
# region-adjusted sensitivity analysis. Names vary slightly in the archive.
harmonise_region <- function(x) {
  k <- str_to_lower(str_replace_all(x, "[^A-Za-z]", ""))
  case_when(
    k %in% c("seatosky")                                   ~ "Sea to Sky",
    k %in% c("kootenayboundary")                           ~ "Kootenay Boundary",
    k %in% c("lizardrange", "lizardflathead")              ~ "Lizard-Flathead",
    k %in% c("northcolumbiacariboos", "cariboos")          ~ "Cariboos",
    k %in% c("northcolumbiamonasheesselkirks", "northcolumbia") ~ "North Columbia",
    k %in% c("southcoastinland", "southcoast")             ~ "South Coast",
    TRUE ~ x
  )
}

# ---- Helper: aggregate, fit, and tidy one analysis ---------------------------------
# band:  which rating column to use
# fd_f, inc_f: filters for the forecast-days and incidents in this analysis
# adjust: covariates besides danger level ("season", or "season + region")
# outcome: "incidents" or "deaths"

fit_rr <- function(label, band = "danger_alp", fd_f = fd, inc_f = inc,
                   adjust = "season", outcome = "incidents", offset_weight = NULL) {
  grp <- c("danger", setdiff(str_split(adjust, " \\+ ")[[1]], "1"))   # "1" = no adjustment
  den <- fd_f |> mutate(danger = .data[[band]]) |>
    filter(danger %in% model_levels) |>
    count(across(all_of(grp)), name = "days")
  num <- inc_f |> mutate(danger = .data[[band]]) |>
    filter(danger %in% model_levels) |>
    group_by(across(all_of(grp))) |>
    summarise(incidents = n(), deaths = sum(fatalities), .groups = "drop")
  dat <- den |> left_join(num, by = grp) |>
    mutate(across(c(incidents, deaths), ~ coalesce(.x, 0)),
           danger = factor(danger, levels = model_levels),
           y = .data[[outcome]])
  # Exposure scenario: people per forecast-day relative to moderate days
  w <- if (is.null(offset_weight)) 1 else unname(offset_weight[as.character(dat$danger)])
  dat$log_exp <- log(dat$days * w)

  f <- as.formula(paste("y ~ danger +", adjust, "+ offset(log_exp)"))
  m <- glm(f, family = poisson, data = dat)
  # Overdispersion check: Pearson chi-square / residual df. If above 1.5, use
  # a negative binomial model instead.
  disp <- if (m$df.residual > 0) sum(residuals(m, type = "pearson")^2) / m$df.residual else NA_real_   # NA when the model is saturated
  model_type <- "Poisson"
  if (!is.na(disp) && disp > 1.5) {
    m <- glm.nb(f, data = dat)
    model_type <- "negative binomial"
  }
  est <- coef(summary(m))
  ci  <- suppressMessages(confint.default(m))   # Wald 95% CIs on the log scale
  tibble(analysis = label, model = model_type, dispersion = round(disp, 2),
         danger = c("low", "considerable", "high"),
         events = map_dbl(c("low", "considerable", "high"), ~ sum(dat$y[dat$danger == .x])),
         forecast_days = map_dbl(c("low", "considerable", "high"), ~ sum(dat$days[dat$danger == .x])),
         ref_events = sum(dat$y[dat$danger == "moderate"]),
         rr  = exp(est[paste0("danger", c("low", "considerable", "high")), "Estimate"]),
         lcl = exp(ci[paste0("danger", c("low", "considerable", "high")), 1]),
         ucl = exp(ci[paste0("danger", c("low", "considerable", "high")), 2]))
}

# ---- Main analysis set -----------------------------------------------------------------
# Rated forecast-days and incidents in the core window (1 December to 18 April)

fd_main  <- fd  |> filter(core_window)
inc_main <- inc |> filter(rated, core_window)

# ---- 1. Crude rates with exact Poisson 95% CIs ----------------------------------------------

rates <- fd_main |> filter(danger_alp %in% danger_levels) |> count(danger_alp, name = "forecast_days") |>
  left_join(inc_main |> group_by(danger_alp) |>
              summarise(incidents = n(), deaths = sum(fatalities), .groups = "drop"),
            by = "danger_alp") |>
  mutate(across(c(incidents, deaths), ~ coalesce(.x, 0)),
         danger_alp = factor(danger_alp, levels = danger_levels)) |>
  arrange(danger_alp) |>
  rowwise() |>
  mutate(rate_per_1000 = 1000 * incidents / forecast_days,
         lcl = 1000 * poisson.test(incidents, forecast_days)$conf.int[1],
         ucl = 1000 * poisson.test(incidents, forecast_days)$conf.int[2]) |>
  ungroup()
write_csv(rates, "results/rates_by_danger.csv")

# ---- 2. Rate ratios: main analysis and sensitivity analyses ------------------------------------

rr <- bind_rows(
  fit_rr("Main: alpine rating, adjusted for season", fd_f = fd_main, inc_f = inc_main),
  fit_rr("Crude: alpine rating, no adjustment", fd_f = fd_main, inc_f = inc_main, adjust = "1"),
  fit_rr("Deaths instead of incidents", fd_f = fd_main, inc_f = inc_main, outcome = "deaths"),
  fit_rr("Treeline rating", band = "danger_tln", fd_f = fd_main, inc_f = inc_main),
  fit_rr("Highest rating across elevation bands", band = "danger_max", fd_f = fd_main, inc_f = inc_main),
  fit_rr("Heli- and cat-skiing excluded", fd_f = fd_main,
         inc_f = filter(inc_main, activity != "Mechanized_Skiing/Snowboarding")),
  fit_rr("Mid-winter only (December to March)",
         fd_f = filter(fd_main, as.integer(format(date, "%m")) %in% c(12, 1, 2, 3)),
         inc_f = filter(inc_main, as.integer(format(date, "%m")) %in% c(12, 1, 2, 3))),
  fit_rr("Every rated day (no seasonal window)", fd_f = fd, inc_f = filter(inc, rated)),
  fit_rr("Parks Canada forecasts excluded", fd_f = filter(fd_main, !parks),
         inc_f = filter(inc_main, !parks)),
  fit_rr("Fixed regions only (2011/12 to 2021/22), adjusted for season and region",
         fd_f = fd_main |> filter(season <= "2021/22") |> mutate(region = harmonise_region(forecast_region)),
         inc_f = inc_main |> filter(season <= "2021/22") |> mutate(region = harmonise_region(forecast_region)),
         adjust = "season + region"),
  fit_rr("Flexible areas only (2022/23 to 2025/26)", fd_f = filter(fd_main, season >= "2022/23"),
         inc_f = filter(inc_main, season >= "2022/23"))
)
write_csv(rr, "results/rate_ratios.csv")

# ---- 3. Test for trend across low, moderate, considerable, and high ----------------------------
# Danger level entered as a score (1 to 4), adjusted for season.

trend_fit <- function(label, outcome = "incidents") {
  den <- fd_main |> filter(danger_alp %in% danger_levels[1:4]) |> count(danger_alp, season, name = "days")
  num <- inc_main |> filter(danger_alp %in% danger_levels[1:4]) |>
    group_by(danger_alp, season) |> summarise(incidents = n(), deaths = sum(fatalities), .groups = "drop")
  dat <- left_join(den, num, by = c("danger_alp", "season")) |>
    mutate(across(c(incidents, deaths), ~ coalesce(.x, 0)),
           score = match(danger_alp, danger_levels), y = .data[[outcome]])
  m <- glm(y ~ score + season + offset(log(days)), family = poisson, data = dat)
  s <- coef(summary(m))["score", ]
  tibble(analysis = label, rr_per_level = exp(s["Estimate"]),
         lcl = exp(s["Estimate"] - 1.96 * s["Std. Error"]),
         ucl = exp(s["Estimate"] + 1.96 * s["Std. Error"]), p_value = s["Pr(>|z|)"])
}
trend <- bind_rows(trend_fit("Incidents"), trend_fit("Deaths", "deaths"))
write_csv(trend, "results/trend_tests.csv")

# ---- 4. Weekend effect ------------------------------------------------------------------------
# Fatal incidents per forecast-day on Saturdays and Sundays against weekdays,
# adjusted for danger level and season. Statutory holidays are counted as
# weekdays (verify whether to add them).

wk_den <- fd_main |> filter(danger_alp %in% model_levels) |> count(weekend, danger_alp, season, name = "days")
wk_num <- inc_main |> filter(danger_alp %in% model_levels) |> count(weekend, danger_alp, season, name = "incidents")
wk <- left_join(wk_den, wk_num, by = c("weekend", "danger_alp", "season")) |>
  mutate(incidents = coalesce(incidents, 0L), danger_alp = factor(danger_alp, levels = model_levels))
m_wk <- glm(incidents ~ weekend + danger_alp + season + offset(log(days)), family = poisson, data = wk)
s_wk <- coef(summary(m_wk))["weekendTRUE", ]
weekend <- tibble(
  weekend_incidents = sum(wk$incidents[wk$weekend]), weekday_incidents = sum(wk$incidents[!wk$weekend]),
  weekend_days = sum(wk$days[wk$weekend]), weekday_days = sum(wk$days[!wk$weekend]),
  rr = exp(s_wk["Estimate"]), lcl = exp(s_wk["Estimate"] - 1.96 * s_wk["Std. Error"]),
  ucl = exp(s_wk["Estimate"] + 1.96 * s_wk["Std. Error"]), p_value = s_wk["Pr(>|z|)"])
write_csv(weekend, "results/weekend.csv")

# ---- 5. Exposure scenarios ---------------------------------------------------------------------
# What the rate ratios would be per person if fewer people went out on
# higher-danger days. Values are people per forecast-day relative to moderate
# days. They are assumptions for illustration, not data.

scenarios <- list(
  "No change in exposure (main analysis)"                  = c(low = 1,   moderate = 1, considerable = 1,   high = 1),
  "10% fewer on considerable days, 30% fewer on high days" = c(low = 1,   moderate = 1, considerable = 0.9, high = 0.7),
  "20% fewer on considerable days, 50% fewer on high days" = c(low = 1,   moderate = 1, considerable = 0.8, high = 0.5),
  "20% more on low days, 50% fewer on high days"           = c(low = 1.2, moderate = 1, considerable = 0.8, high = 0.5)
)
exposure <- imap_dfr(scenarios, ~ fit_rr(.y, fd_f = fd_main, inc_f = inc_main, offset_weight = .x))
write_csv(exposure, "results/exposure_scenarios.csv")

# ---- Console summary ---------------------------------------------------------------------------

fmt_rr <- function(d) d |> mutate(across(c(rr, lcl, ucl), ~ round(.x, 2)))
options(width = 200)
message("Crude rates per 1,000 forecast-days (exact 95% CI):")
print(rates |> mutate(across(c(rate_per_1000, lcl, ucl), ~ round(.x, 2))))
message("\nRate ratios against moderate (95% CI):")
print(fmt_rr(rr) |> dplyr::select(analysis, model, dispersion, danger, events, rr, lcl, ucl), n = Inf)
message("\nTrend per danger level:")
print(trend |> mutate(across(where(is.numeric), ~ signif(.x, 3))))
message("\nWeekend versus weekday:")
print(weekend |> mutate(across(where(is.numeric), ~ signif(.x, 3))))
message("\nExposure scenarios:")
print(fmt_rr(exposure) |> dplyr::select(analysis, danger, rr, lcl, ucl), n = Inf)
