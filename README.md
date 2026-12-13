# Danger rated: avalanche deaths in BC

Who dies in avalanches in British Columbia, doing what, where, and on days of which forecast danger rating. An analysis of 94 fatal avalanche incidents (120 deaths) from 2011/12 to 2025/26, compared with the public avalanche forecast for the same day and place, with rates and rate ratios by danger level.

**Live site:** https://emmabranch.github.io/bc-avalanche-deaths/ (not yet published) · **More projects:** [github.com/emmabranch](https://github.com/emmabranch)

![Avalanche shovel crossed with an ice axe](images/motif.svg)

> This is a personal project. It is not affiliated with or endorsed by Avalanche Canada.

**Status:** draft complete; with Avalanche Canada for review before publishing.

## What it does

- Uses fatal avalanche incidents in BC, each matched by Avalanche Canada to the forecast danger rating for its location and day (the forecast people would have read before setting out).
- Calculates fatal incidents per 1,000 forecast-days at each alpine danger level, with exact Poisson 95% confidence intervals.
- Estimates rate ratios against moderate danger with Poisson regression (forecast-days as the offset, adjusted for season), a test for trend across danger levels, and a weekend rate ratio.
- Runs ten sensitivity analyses (elevation band, outcome, activities, months, agencies, and period) and exposure scenarios for the missing denominator, including an interactive what-if tool on the site.
- Describes incidents by activity, season, month, forecast region, slope aspect, and avalanche type.
- Reports aggregate results only. No names or identifying details of the people who died are used or shown.

## Data and licences

| Source | Use | Licence or terms |
|---|---|---|
| Avalanche Canada, [fatal avalanche incident database](https://incidents.avalanche.ca), compiled for this project | Fatal incidents in BC, 2011/12 to 2025/26, with the forecast rating for each | Used with Avalanche Canada's permission (December 2026): aggregate results only, no identifying details, no redistribution of the raw files, and credit with links to the incident database and forecasts. The raw files are not in this repository |
| Avalanche Canada, [forecast archive](https://avalanche.ca/forecasts), compiled for this project (includes Parks Canada forecasts) | Daily danger ratings for every forecast covering part of BC | As above |
| Avalanche Canada, forecast region boundaries 2011/12 to 2021/22 (approximate), sent for this project | Region map (`R/06_region_map.R`) | As above |
| Avalanche Canada public forecast API | An earlier download of the archive, kept as a check (R/01 and R/02) | As above |

- **Code:** MIT licence (see [`LICENSE`](LICENSE)).
- **Text, charts, and aggregate results (`results/`):** CC BY 4.0, credit Emma Branch. The underlying data belong to Avalanche Canada and are not covered by this licence. Credit them as "Data: Avalanche Canada (avalanche.ca)".

## How to reproduce

The raw files are not public. To reproduce the analysis, request the compiled incident and forecast files from Avalanche Canada (research@avalanche.ca) and place them in `data-raw/avalanche-canada/output/`. Then, in Terminal, from the project folder:

```bash
Rscript R/03_read_avcan.R    # clean the files and build data/incidents.csv and data/forecast_days.csv
Rscript R/04_models.R        # rates, rate ratios, trend, weekend effect, sensitivity analyses -> results/
Rscript R/05_banner.R        # home page hero stripes -> figures/banner_stripes.png
Rscript R/06_region_map.R    # region map boundaries and shares (needs the boundaries file in data-raw/avalanche-canada/regions/)
quarto render                # build the site into docs/
```

`R/01_forecast_archive.R` and `R/02_bc_regions.R` download and tidy the public forecast archive. They are only needed for the cross-check in `R/03`. Decisions about the data are logged in `notes/decisions.md`.

## Limitations

- The number of people in avalanche terrain on a given day is not known, so rates use forecast-days, not person-days. If fewer people go out on high-danger days, the risk to each person is higher than the rate ratios show.
- Fatal incidents are rare, so confidence intervals are wide, and extreme danger is too rare to analyze.
- Forecast areas are large, and from 2022/23 they are drawn daily, so regional comparisons stay within each period.
- 13 incidents had no forecast rating and are counted in descriptive results only.
- Incident records may change as investigations are completed.

## About me

I'm Emma Branch, an epidemiologist and data analyst in British Columbia, and a PhD candidate in Population and Public Health at the University of British Columbia. I've spent about 10 years working with health research data, including registry analytics, REDCap database design, data governance, and performance measurement. I mostly work in R, SAS, and SQL, and build reports and tools with Quarto, Shiny, leaflet, and Power BI. Lately I've been applying the same habits to environmental and ocean data, mostly because I like maps and fish.

[More projects](https://github.com/emmabranch) · [LinkedIn](https://www.linkedin.com/in/embranch/) · emma.branch@gmail.com
