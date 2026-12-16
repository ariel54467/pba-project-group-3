# How to check the screen-position result

Did the same chatbot win more often when voters saw it on the left? This NTHU team project follows a model across both screen positions and compares its outright win rate. The [article](article.md) explains the design and shows the [estimates with uncertainty intervals](position-gap.svg).

| Comparison | Votes | Left minus right |
| --- | ---: | ---: |
| All eligible votes | 25,878 | +0.69 percentage points |
| Same pair of models in the same week, observed in both orders | 25,547 | −0.17 percentage points (95% CI −1.27 to +0.93) |

The first comparison pools different matchups. A model could therefore appear stronger on one side simply because it faced easier opponents there. The second comparison accounts for the opponent and the week. Its interval allows a small advantage for either side.

## Follow the calculation in R

1. Inspect the [aggregate counts](../data/shared/milestone3_figure_counts.csv) alongside the [codebook](../data/shared/milestone3_codebook.md). Ties count in the denominator. An outright win contributes one to the numerator.
2. Open the [analysis functions](../R/arena_analysis.R) to inspect how the project compares the same model pair within the same week. The [analysis script](../scripts/analysis_milestone4.R) produces the estimates and sensitivity results.
3. From the project root, run `Rscript tests/test.R` after installing the [documented R dependencies](../README.md#reproduce-the-project). The [tests](../tests/test.R) use synthetic votes, so this check works without downloading conversations.
4. For a full replication, follow the [data preparation and reproduction steps](../README.md#reproduce-the-project). The [rendering script](../scripts/render_article.R) turns the estimates into the published article and chart.
