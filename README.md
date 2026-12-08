# Danger rated: avalanche deaths in BC

Who dies in avalanches in British Columbia, doing what, where, and on days of which forecast danger rating. An analysis of fatal avalanche incidents compared with the public avalanche forecast issued for the same day and region, with rate ratios by danger level, activity, and region.

**Live site:** https://emmabranch.github.io/bc-avalanche-deaths/ (not yet published) · **More projects:** [github.com/emmabranch](https://github.com/emmabranch)

![Avalanche shovel crossed with an ice axe](images/motif.svg)

> This is a personal project. It is not affiliated with or endorsed by Avalanche Canada.

**Status:** in progress. The site skeleton is in place; the analysis is waiting on a data request to Avalanche Canada.

## What it does (planned)

- Matches each fatal avalanche incident in BC to the forecast danger rating for its region and day.
- Calculates fatal incidents per 1,000 forecast area-days at each danger level, with rate ratios and 95% confidence intervals from Poisson or negative binomial models.
- Describes deaths by activity (for example snowmobiling, backcountry skiing, and mountaineering), region, avalanche problem type, aspect, and season.
- Tests for a weekend effect (rate ratio for Saturdays and Sundays against weekdays).
- Runs sensitivity analyses: alpine versus treeline ratings, excluding mechanized skiing, the forecast issued the evening before, mid-winter only, and an assumed exposure weighting for high-danger days.
- Reports aggregate results only. No names or identifying details of the people who died are used or shown.

## Data and licences

| Source | Use | Licence or terms |
|---|---|---|
| Avalanche Canada, fatal avalanche incident database | Fatal incidents | Avalanche Canada Terms of Use (no open licence). Analysis only, pending Avalanche Canada's reply to a data request: no tables reproduced, no data redistributed, and raw files are not in this repository |
| Avalanche Canada, avalanche forecast archive (public API) | Daily danger ratings by region and elevation band | As above |

- **Code:** MIT licence (see [`LICENSE`](LICENSE)).
- **Text and charts:** CC BY 4.0, credit Emma Branch. The underlying data belong to Avalanche Canada and are not covered by this licence.

## How to reproduce

To be added once the data pipeline is written. Raw files go to `data-raw/` and cleaned files to `data/`; both are excluded from Git.

## Limitations

- The number of people in avalanche terrain on a given day is not known, so rates use forecast area-days as the denominator, not person-days. Rate ratios by danger level therefore mix risk per person with differences in how many people go out.
- Incident records are preliminary and may change as investigations are completed.

## About me

I'm Emma Branch, an epidemiologist and data analyst in British Columbia, and a PhD candidate in Population and Public Health at the University of British Columbia. I've spent about 10 years working with health research data, including registry analytics, REDCap database design, data governance, and performance measurement. I mostly work in R, SAS, and SQL, and build reports and tools with Quarto, Shiny, leaflet, and Power BI. Lately I've been applying the same habits to environmental and ocean data, mostly because I like maps and fish.

[More projects](https://github.com/emmabranch) · [LinkedIn](https://www.linkedin.com/in/embranch/) · emma.branch@gmail.com
