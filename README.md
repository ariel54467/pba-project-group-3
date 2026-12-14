# PBA Final Project — Group 3

Programming for Business Analytics · National Tsing Hua University

## Team Members

- Ariel Arella Sugandik 何玉屏 / 112006269
- Malvin Julius 陳金富 / 112006270
- William Tanujaya 陳德偉 / 112006402
- Jonathan Neville 曹德榮 / 113006440
- Roderick Rudiyanto 李偉權 / 112006462

## Topic

Does Screen Position Affect Human Preference in Chatbot Arena?

## Question and result

Among recorded anonymous English single-turn Chatbot Arena battles, does placing a model on the left increase its probability of winning outright? We hypothesized a left advantage because English readers typically start on the left. The dataset does not record where people looked.

The focal model won **34.74%** on the left and **34.04%** on the right. The pooled gap was **+0.69 percentage points** using unrounded rates. Comparing the same matchup within the same UTC week gives **-0.17 percentage points** (judge-clustered SE 0.56, 95% CI -1.27 to +0.93, p = 0.760). These votes provide no clear evidence of a left advantage. Small differences in either direction remain plausible.

## Reproduce the project

1. Obtain the train Parquet file from [LMSYS Chatbot Arena Conversations](https://huggingface.co/datasets/lmsys/chatbot_arena_conversations) after accepting the dataset conditions. Save it as `data/raw/arena.parquet`, creating the folders as needed. The reviewed download was `train-00000-of-00001-cced8514c7ed782a.parquet` (MD5 `4f4eab82c1cfa06827c47704b5499252`).
2. In R, install the two dependencies. Tested with R 4.5.2, arrow 25.0.1 and fixest 0.14.2. Each analysis run records its session information locally.

```r
install.packages(c("arrow", "fixest"))
```

3. From the project root in a terminal, run the following commands. Regeneration replaces local outputs.

```sh
Rscript tests/test.R
Rscript scripts/prepare_arena.R
Rscript scripts/plot_milestone3.R
Rscript scripts/analysis_milestone4.R
```

| Script or file | Purpose |
| --- | --- |
| [tests/test.R](tests/test.R) | Synthetic preparation, regression and report checks without the dataset |
| [R/project_config.R](R/project_config.R) and [R/arena_helpers.R](R/arena_helpers.R) | Paths, design notes, cleaning, variable construction and codebooks |
| [scripts/prepare_arena.R](scripts/prepare_arena.R) | Write prepared files to `data/processed/` and diagnostics to `outputs/precommit/` |
| [plot_milestone3.R](scripts/plot_milestone3.R) | Build `outputs/milestone3.pdf` from prepared data or the [shared counts](data/shared/milestone3_figure_counts.csv). See the [figure codebook](data/shared/milestone3_codebook.md). |
| [R/arena_analysis.R](R/arena_analysis.R) and [analysis_milestone4.R](scripts/analysis_milestone4.R) | Fit the models and write a one-page PDF, estimates, sensitivity CSV, saved model and session details to `outputs/milestone4/` |
| [R/report_layout.R](R/report_layout.R) | Shared PDF layout, attribution and course student IDs |

The two analyses read `data/processed/arena_analysis.rds`. If you need a spreadsheet copy, run `Rscript scripts/prepare_arena.R --export-csv`. This also exports the vote counts, prompt balance and file sizes shown in `outputs/precommit/precommit_report.md`. Optional CSVs are snapshots and only refresh with this flag.

The default preparation run reports pending items. With `--strict`, it returns exit code 2 if any item is marked REVIEW or FAIL. Review the details in `outputs/precommit/checklist.csv`. The historical deployment, data-sharing conditions and available Git history require separate review.

## Sample and model

The [LMSYS release](https://huggingface.co/datasets/lmsys/chatbot_arena_conversations) contains 33,000 recorded votes. We removed 39 rows with repeated question IDs because votes or turns can differ for the same ID. Keeping an arbitrary occurrence could select a particular outcome. The English language filter removed 3,788 more rows, the single-turn rule removed 3,261 and the valid-exchange check removed 34. The English tag is machine-generated.

The 25,878 retained battles span April 24 to June 26, 2023 (UTC), 20 models, 190 pairs and 10,684 anonymized judge groups. A judge group may cover more than one person. We retain all 7,592 ties, including both-bad votes, since placement might affect whether a vote is decisive.

- **Focal model.** Choose the first model in bytewise alphabetical order independently of the vote and position.
- **Position.** `focal_left` equals 1 for Model A (left) and 0 for Model B (right).
- **Outcome.** `focal_win` equals 1 for a sole focal win and 0 for an opponent win or either tie category.
- **Regression.** Fit a linear probability model with a separate fixed effect for each model pair within each Monday-based UTC week. Cluster standard errors by judge group. Answer length and formatting are generated after assignment and excluded from the primary controls.

Of 1,160 pair-week groups, 968 contain both orientations. Excluding the other 331 battles leaves **25,547 votes from 10,556 judge groups**. The coefficient averages within-group left-minus-right differences with weights proportional to `left_count * right_count / total_count`. Larger and more balanced groups receive more weight.

## Sensitivity and interpretation

The unadjusted gap in the regression sample is +0.60 percentage points. Controlling for the model pair alone changes it to -0.29. Much of the pooled difference reflects which models faced each other.

[The analysis script](scripts/analysis_milestone4.R) writes `milestone4_sensitivity.csv` with the main result, three comparisons and eight exploratory checks. The checks use two-way clustering by judge and prompt, keep only the first occurrence of each prompt, exclude all repeated prompts, require 20 battles per side, compare within days, reverse the focal choice and examine two calendar periods. Prompt groups preserve case and normalize whitespace. Overlap is checked again after filtering. All eight intervals include zero. Requiring 20 battles per side gives +0.60 points (95% CI -0.85 to +2.05). This restriction changes the sample.

### Assignment and selection

[LMSYS described randomized battles](https://www.lmsys.org/blog/2023-05-03-arena/). The [April 25](https://github.com/lm-sys/FastChat/blob/48e0eeec3f80008d8ef4f2c9393358a2e0378eaf/fastchat/serve/gradio_block_arena_anony.py#L139-L145) and [June 9](https://github.com/lm-sys/FastChat/blob/edde0ffe80bc5172f980ee840b7138762b8e0940/fastchat/serve/gradio_block_arena_anony.py#L165-L209) FastChat snapshots use weighted draws without replacement. The two orders of a pair could have unequal probabilities. [June 10 code](https://github.com/lm-sys/FastChat/blob/833d65032a715240a3978f4a8f08e7a496c83cb1/fastchat/serve/gradio_block_arena_anony.py#L205-L230) gives both orders equal weights. The [June 24 cleaner](https://github.com/lm-sys/FastChat/blob/78fa7b4e5663b616b37ac5af1d92e4586f3dbcd8/fastchat/serve/monitor/clean_battle_data.py#L82-L85) maps left and right votes to Model A and B. The deployment schedule and complete export process remain unverified. The timing checks compare weeks before June 5 and from June 12 onward, omitting the week of the code change.

A causal reading requires assignment independent of potential votes within each pair-week and a correct mapping of slots. Unequal odds alone do not rule this out. Position may influence whether someone votes or continues chatting. Release and duplicate filters may also select battles. Non-voters, actual device layout and attention are unobserved. The estimate describes recorded votes and cannot isolate a purely visual effect from labels, timing or rendering.

[Zheng et al. (2023), section 3.3 and appendix D.1](https://arxiv.org/html/2306.05685v4) study position bias in automated judges. [Arena later reported position bias](https://arena.ai/company/leaderboard-changelog) for Battles in Direct. Our analysis focuses on human votes in the 2023 release and makes no priority claim.

## Public course repository

The repository is public and includes the required student IDs. Share code and aggregate results. Keep conversation text and individual records out of new commits. The dataset card lists CC BY 4.0 for prompts and CC BY-NC 4.0 for model outputs, with additional model-specific terms. Follow the source access conditions. The audit checks the current index and available history separately because ignoring a path does not remove earlier copies.
