# =============================================================================
# 05_banner.R
# Make the home page hero background: one stripe per week in the core window
# (December 1 to April 18) of each season, 2011/12 to 2025/26, coloured by the
# average alpine danger rating across BC that week, from neon yellow (low)
# through orange to dark brown (high). Weeks run in order from season to
# season, so a stormy spell shows as a dark band.
#
# Input:  data/forecast_days.csv (made by R/03_read_avcan.R; not in Git)
# Output: figures/banner_stripes.png (a picture of weekly averages, not a table
#         of the data; in Git so the site can show it)
#
# Run from the project folder, in Terminal:  Rscript R/05_banner.R
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
})

fd <- readr::read_csv("data/forecast_days.csv", show_col_types = FALSE)
dir.create("figures", showWarnings = FALSE)

# Danger levels as scores (low 1 to extreme 5), averaged over all rated
# forecast-days (regions or areas) in each week of the core window. Weeks are
# counted from December 1 within each season, so no week spans two seasons.
levels_num <- c(low = 1, moderate = 2, considerable = 3, high = 4, extreme = 5)
weekly <- fd |>
  filter(core_window, rated) |>
  mutate(score = levels_num[danger_alp],
         start = as.Date(paste0(substr(season, 1, 4), "-12-01")),
         week  = as.integer(date - start) %/% 7) |>
  group_by(season, week) |>
  summarise(score = mean(score), .groups = "drop") |>
  arrange(season, week) |>
  mutate(i = row_number())

# Same colours as the danger levels on the site (R/site_helpers.R), as a
# continuous ramp from low (1) to high (4); weekly averages above 4 do not occur.
banner <- ggplot(weekly, aes(x = i, y = 1, fill = score)) +
  geom_tile(width = 1) +
  scale_fill_gradientn(colours = c("#E6FF00", "#FF8C1A", "#A84000", "#4A1C00"),
                       values = scales::rescale(c(1, 2, 3, 4)), limits = c(1, 4),
                       oob = scales::squish, guide = "none") +
  scale_x_continuous(expand = c(0, 0)) +
  scale_y_continuous(expand = c(0, 0)) +
  theme_void()

ggsave("figures/banner_stripes.png", banner, width = 16, height = 6, dpi = 150)
message("Saved figures/banner_stripes.png (", nrow(weekly), " weeks)")
