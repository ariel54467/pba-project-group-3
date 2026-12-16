# Run from the project root: Rscript scripts/prepare_arena.R
# Full workflow: install.packages(c("arrow", "fixest", "commonmark"))
# Nothing in this project stages, commits, pushes, scrapes, or collects new votes.

project_config <- list(
  raw_file = "data/raw/arena.parquet",
  processed_dir = "data/processed",
  report_dir = "outputs/precommit",
  min_observations = 300L,
  max_missing_fraction = 0.05,
  max_file_bytes = 100000000,
  min_per_orientation = 20L,
  question_type = "causal",
  question = paste(
    "Among recorded anonymous English single-turn Chatbot Arena comparisons,",
    "does displaying a model's response on the left rather than the right",
    "increase its probability of being selected as the sole winner?"
  ),
  comparison = paste(
    "Compare the same focal model against the same opponent when the focal",
    "model appears on the left versus the right, accounting for calendar week.",
    "The focal model is the first model name in bytewise alphabetical order,",
    "chosen without using position, answer characteristics, or the vote."
  ),
  outcome = "focal_win: 1 for a sole focal-model win; 0 for a loss or either tie category.",
  treatment = "focal_left: 1 when the focal model is model_a; 0 when it is model_b.",
  estimand = paste(
    "The left-minus-right difference in focal sole-win probability within model pairs",
    "and weeks that have both orientations. Each group contributes in proportion to",
    "its left count times its right count divided by its total count.",
    "A causal interpretation requires the assumptions below."
  ),
  proposed_method = paste(
    "Fit a linear probability model with model-pair-by-week fixed effects,",
    "one row per battle and standard errors clustered by anonymized judge group.",
    "Sensitivity checks vary prompt handling, clustering, minimum counts,",
    "time periods, focal-model definition and calendar granularity.",
    "Do not control for answer length/formatting in the primary position model",
    "because answers are generated after assignment. Retain all tie votes."
  ),
  identification = paste(
    "Requires a verified side-assignment mechanism independent of potential votes",
    "within model pair and period, and correct mapping of model_a/model_b to left/right.",
    "Pair/week controls and balance checks cannot themselves prove randomization.",
    "Selection into voting, the released dataset, and single-turn conversations",
    "must not create position-dependent selection. The release lacks non-voters,",
    "so that assumption is not directly testable. Browser layout/device is unobserved."
  ),
  # Set these only after recording actual evidence in the notes below.
  # They are deliberately not inferred from a balanced sample or a small p-value.
  historical_assignment_verified = FALSE,
  historical_assignment_notes = paste(
    "FastChat on April 25 (48e0eee) and June 9 (edde0ff) sampled without replacement",
    "using unequal weights. Pair orientations could have different probabilities.",
    "June 10 (833d650) introduced symmetric weights for each ordered pair and its reverse.",
    "The July 18 release scripts (ff9d8d2) preserve A/B order and map left/right votes to model_a/model_b.",
    "The first recorded Guanaco vote falls on the same date as the June 10 code change.",
    "This supports the timeline but cannot verify deployment for every comparison. See README for sources."
  ),
  novelty_review_complete = TRUE,
  novelty_notes = paste(
    "Zheng et al. (2023), section 3.3 and appendix D.1, study order bias in LLM judges.",
    "Arena also reports position bias in later Battles in Direct votes.",
    "Our contribution is a within-pair, within-week analysis of recorded 2023 human votes.",
    "We make no claim of priority. See the literature links in README."
  ),
  selection_assumptions_reviewed = TRUE,
  selection_notes = paste(
    "Position could affect whether people vote or continue chatting. Release filters and",
    "removal of repeated IDs can also select battles. Non-voters and device layout are",
    "unobserved. Limit inference to recorded, eligible battles with overlap. The analysis",
    "cannot establish the absence of selection bias."
  ),
  # Scope: the public course materials, not permission to redistribute raw records.
  sharing_review_complete = TRUE,
  sharing_notes = paste(
    "The public course submission includes code, documentation, student IDs and ten aggregate counts.",
    "Prompts have CC BY 4.0 terms and model outputs have CC BY-NC 4.0 terms.",
    "Direct outputs are also subject to model-specific terms. Obtain the source through LMSYS,",
    "keep all individual records local and never attempt re-identification.",
    "This review covers aggregate sharing only."
  ),
  source_url = "https://huggingface.co/datasets/lmsys/chatbot_arena_conversations",
  source_paper = "https://arxiv.org/html/2306.05685v4",
  assignment_source = "https://www.lmsys.org/blog/2023-05-03-arena/",
  historical_code = paste0(
    "https://github.com/lm-sys/FastChat/blob/",
    "833d65032a715240a3978f4a8f08e7a496c83cb1/",
    "fastchat/serve/gradio_block_arena_anony.py#L165-L230"
  ),
  release_code = paste0(
    "https://github.com/lm-sys/FastChat/commit/",
    "ff9d8d2dddfe43f835d33b4523eda6173f1fd815"
  ),
  source_checked_date = "2026-12-14",
  source_attribution = paste(
    "LMSYS; Zheng et al. (2023), Judging LLM-as-a-Judge with MT-Bench and Chatbot Arena.",
    "Prompts: CC-BY-4.0. Model outputs: CC-BY-NC-4.0, per the dataset card."
  ),
  acquisition = paste(
    "Use the original LMSYS Hugging Face dataset, accept its access conditions",
    "yourself, download the train Parquet file, and save it as data/raw/arena.parquet.",
    "No Kaggle mirror, scraping, survey, experiment, or LLM labeling is used."
  ),
  ethics = paste(
    "The study could help improve evaluation interfaces; overgeneralized findings",
    "could unfairly affect model rankings or encourage interface manipulation.",
    "Do not identify users or quote potentially sensitive conversation content.",
    "The subset excludes prompts, responses, original question IDs, and original",
    "judge labels. Integer grouping IDs are pseudonyms, not guaranteed anonymity.",
    "Results concern this 2023 volunteer sample, not current model quality or all users."
  )
)
