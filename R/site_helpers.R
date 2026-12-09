# site_helpers.R
# Shared settings for the site pages: the danger-level colours, labels, and the
# credit line. Sourced at the top of each page after R/theme_eb.R.

# Danger-level colours, from the project palette: neon yellow (pop), neon
# orange (light), safety orange (main), a dark orange-brown, and ink. They run
# from light to dark, so the order still reads for colourblind readers and in
# greyscale. Every bar or point in these colours gets an ink outline, because
# neon yellow does not stand out from the paper background on its own.
danger_levels <- c("low", "moderate", "considerable", "high", "extreme")
danger_labels <- c(low = "Low", moderate = "Moderate", considerable = "Considerable",
                   high = "High", extreme = "Extreme")
danger_cols   <- c(low = "#E6FF00", moderate = "#FF8C1A", considerable = "#A84000",
                   high = "#4A1C00", extreme = "#111111")
# Text colour that reads on each fill
danger_ink    <- c(low = "#111111", moderate = "#111111", considerable = "#FFFFFF",
                   high = "#FFFFFF", extreme = "#FFFFFF")

credit_text <- "Data: Avalanche Canada (avalanche.ca). Analysis and chart: Emma Branch, CC BY 4.0."

fmt_n   <- function(x) format(round(x), big.mark = ",", trim = TRUE)
fmt_rr  <- function(x) sprintf("%.1f", x)
fmt_ci  <- function(l, u) paste0(sprintf("%.1f", l), " to ", sprintf("%.1f", u))
