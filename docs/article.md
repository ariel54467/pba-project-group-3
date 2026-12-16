# Do chatbot replies win more often on the left?

Chatbot Arena voters chose between two anonymous replies. When we compared the same two models in the same week, we estimated about 2 fewer wins per 1,000 votes on the left. The difference was small and uncertain. **We found no clear advantage for either side.**

*National Tsing Hua University · Programming for Business Analytics · Group 3*

## Which reply gets your vote?

If you read English from left to right, you might read the left reply first and use it to judge the other one. We expected that first impression to favor the left. If so, screen layout could influence a model’s ranking.

[Zheng and colleagues](https://arxiv.org/html/2306.05685v4) found that automated judges often favored the first of two similar answers. Here we ask whether **human voters** favored the left reply in real conversations. Comparing each pair of models within a week helps separate position from the strength of the opponent and changes over time.

## Which votes did we count?

The [LMSYS Chatbot Arena dataset](https://huggingface.co/datasets/lmsys/chatbot_arena_conversations) contains **33,000 recorded votes**. Each row represents one vote on two replies to the same prompt. We kept 25,878 anonymous, English-language, single-turn comparisons across 20 models from April 24 to June 26, 2023 (UTC). We excluded repeated question IDs and incomplete exchanges.

For each pair we tracked the model whose name came first alphabetically. That rule let us pick a model without using its position or the vote. We counted only outright wins, but kept all 7,592 ties, including “both bad” votes, in the total.

## A small lead in the raw numbers

The model we tracked won **34.74% on the left** (4,415 of 12,710 votes) and **34.04% on the right** (4,483 of 13,168). Using unrounded rates, the gap was +0.69 percentage points. But a model can also win more often if it faces easier opponents.

![Left minus right in percentage points. The raw gap is +0.69 and the matched estimate is -0.17. All four 95% confidence intervals cross zero.](position-gap.svg)

*Figure 1. Dots show the difference in win rates. Lines show 95% confidence intervals. Zero means the two sides have the same win rate. The last three comparisons use the same 25,547 votes.*

We set aside 331 votes from matchups that appeared in only one order that week. The gap was still +0.60 points. Comparing the same pairs changed it to -0.29 points. Matching by week as well brought it to -0.17 points. The mix of opponents helps explain why the raw result looked different.

## What does the regression tell us?

Take the week of May 8. In battles against GPT-4, GPT-3.5 Turbo appeared on the left 48 times and on the right 44 times. We compared its win rates in those two positions. The regression combines 968 such comparisons, giving more weight to groups with many votes and a more even split between sides.

| Regression result | Estimate |
| --- | ---: |
| Outright win rate, left minus right | **-0.17 percentage points** |
| 95% confidence interval | -1.27 to +0.93 points |
| Clustered standard error | 0.56 points |
| Two-sided p-value | 0.760 |
| Recorded votes | 25,547 |

*Table 1. Each observation is one vote. The regression uses 25,547 votes from weeks when the same pair appeared in both orders.*

> For every 1,000 votes, the estimate amounts to about **2 fewer wins on the left**. The interval is compatible with about 13 fewer to 9 more wins. A small advantage for either side remains possible.

**Hypotheses.** Our two-sided test compared no difference in win rates (H₀) with a difference in either direction (H₁). At the 5% significance level, we could not reject H₀.

**Model.** Our linear probability regression gives each pair its own baseline win rate each week (pair-by-week fixed effects). To account for repeated voting, we clustered standard errors by 10,556 anonymized judge groups. A group can include more than one person.

## Does the conclusion hold up?

We repeated the analysis 2,000 times. Each time, we randomly drew judge groups with replacement, keeping each group’s votes together. This bootstrap gave a 95% interval of **-1.25 to +0.89 points**, which also includes zero.

All 8 other checks gave intervals that included zero. For example, requiring at least 20 appearances on each side per pair and week gave +0.60 points, with a wider interval of -0.85 to +2.05 points. With fewer votes, we had less precision.

<details>
<summary>See all 8 follow-up comparisons</summary>

| Check (votes) | Gap | 95% interval |
| --- | ---: | ---: |
| Group uncertainty by judge and prompt (25,547) | -0.17 | -1.27 to +0.93 |
| Keep first vote per prompt (20,597) | -0.29 | -1.51 to +0.92 |
| Drop all repeated prompts (18,283) | -0.54 | -1.83 to +0.75 |
| At least 20 votes per side (14,120) | +0.60 | -0.85 to +2.05 |
| Match by day (22,667) | -0.06 | -1.25 to +1.13 |
| Track the other model (25,547) | -0.28 | -1.40 to +0.84 |
| Before June 5 (21,665) | -0.03 | -1.20 to +1.15 |
| June 12 onward (2,413) | -2.34 | -6.13 to +1.45 |

*Table 2. Gaps and intervals are in percentage points. The first row changes how we calculate uncertainty. The next rows change the sample, time window or model we track. The final two rows exclude the week the sampling code changed. The smaller June sample leaves a wide range of possible differences.*

</details>

## What could still bias the comparison?

To conclude that position caused a change, we would have to assume that, within each pair and week, the side a model got was unrelated to how likely it was to win in either position. We would also need the decision to vote or continue chatting to leave the two sides comparable.

- **Who votes.** A user might keep chatting or leave without voting. If position influences that choice, the single-turn votes we see can give a misleading picture of all visitors.
- **How positions were assigned.** The [release code](https://github.com/lm-sys/FastChat/blob/ff9d8d2dddfe43f835d33b4523eda6173f1fd815/fastchat/serve/monitor/clean_battle_data.py#L90-L188) maps Model A to the left and B to the right. The [sampling code changed in June](https://github.com/lm-sys/FastChat/commit/833d65032a715240a3978f4a8f08e7a496c83cb1). We cannot verify the version used for every battle or the layout on each device.
- **What people read.** The voters saw different prompts and replies. The dataset cannot tell us which reply they read first. Results from these 2023 votes may differ on other platforms or with newer models.

## How to test position more directly

These votes cannot establish that moving a reply changes who wins. Reading the left reply first might matter little when one answer is much better. A platform could show the **same question and the same two replies** to different voters, randomly swapping sides. Keep display timing fixed, record the actual screen layout and track skipped votes. This would help separate position from answer quality and the decision to vote.

## Data, code and team

[View the project and all R code on GitHub](https://github.com/ariel54467/pba-project-group-3) · [Original dataset](https://huggingface.co/datasets/lmsys/chatbot_arena_conversations) · [Zheng et al. (2023)](https://arxiv.org/abs/2306.05685)

These summaries come from the [LMSYS release](https://www.lmsys.org/blog/2023-07-20-dataset/). The repository explains how to obtain the data, check the sample and regenerate the article.

- Ariel Arella Sugandik 何玉屏 / 112006269
- Malvin Julius 陳金富 / 112006270
- William Tanujaya 陳德偉 / 112006402
- Jonathan Neville 曹德榮 / 113006440
- Roderick Rudiyanto 李偉權 / 112006462

**AI assistance.** OpenAI Codex drafted the article text, generated the chart and tables from the R analysis, and wrote the article renderer and bootstrap check.
