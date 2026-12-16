
# Run: Rscript tests/test.R
# Tests use synthetic data and never read or print real conversation content.
script_arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1L]), winslash = "/")))
source(file.path(root, "R", "arena_helpers.R"), encoding = "UTF-8")

# Swapping slots preserves the focal model and winner but reverses treatment.
original <- derive_position("alpha", "beta", "model_a")
swapped <- derive_position("beta", "alpha", "model_b")
stopifnot(original$focal_model == swapped$focal_model,
          original$model_pair == swapped$model_pair,
          original$focal_win == swapped$focal_win,
          original$focal_left == 1L, swapped$focal_left == 0L)
ties <- derive_position(c("alpha", "beta"), c("beta", "alpha"), c("tie", "tie (bothbad)"))
stopifnot(all(ties$focal_win == 0L), all(ties$is_tie == 1L),
          all(is.na(ties$a_win_decisive)), identical(ties$is_both_bad, c(0L, 1L)))
stopifnot(inherits(try(derive_position("alpha", "beta", "unexpected"), silent = TRUE), "try-error"))

# Markdown inside code is not a prose heading or list.
code_only <- answer_features("```python\n# comment\n- fake list\n```\nPlain text.")
stopifnot(code_only[["has_heading"]] == 0L, code_only[["has_list"]] == 0L,
          code_only[["code_blocks"]] == 1L, code_only[["paragraphs"]] == 1L)
markdown <- answer_features("# Title\r\n\r\n- item\r\n2. next\r\n\r\n~~~r\r\nx <- 1\r\n~~~")
stopifnot(markdown[["has_heading"]] == 1L, markdown[["has_list"]] == 1L,
          markdown[["code_blocks"]] == 1L, markdown[["paragraphs"]] == 2L,
          count_words("Don't count punctuation!!!") == 3L,
          count_words("\u00e9lan \u4e2d\u6587 123") == 3L,
          answer_features("")[["words"]] == 0L)
wide_fence <- answer_features("````\n```\n# still code\n````\n1. real list")
stopifnot(wide_fence[["code_blocks"]] == 1L, wide_fence[["has_heading"]] == 0L,
          wide_fence[["has_list"]] == 1L)

conversation <- function(prompt = "Shared prompt", answer = "A useful answer") {
  data.frame(role = c("user", "assistant"), content = c(prompt, answer))
}
stopifnot(valid_single_turn(conversation()), !valid_single_turn(conversation(answer = " ")),
          !valid_single_turn(data.frame(content = "missing role")))

# Exercise duplicates, empty answers, mismatched prompts, metadata, and ties.
n <- 9L
fixture <- data.frame(
  question_id = c("good", "tie", "duplicate", "duplicate", "empty", "mismatch", "two_turn", "hidden", "foreign"),
  model_a = rep("alpha", n), model_b = rep("beta", n),
  winner = c("model_a", "tie (bothbad)", rep("model_b", n - 2L)),
  judge = rep("source_user", n), turn = c(rep(1L, 6), 2L, 1L, 1L),
  anony = c(rep(TRUE, 7), FALSE, TRUE), language = c(rep("English", 8), "French"),
  tstamp = rep(1682899200, n), stringsAsFactors = FALSE
)
fixture$conversation_a <- replicate(n, conversation(), simplify = FALSE)
fixture$conversation_b <- replicate(n, conversation(), simplify = FALSE)
fixture$conversation_a[[5]] <- conversation(answer = NA_character_)
fixture$conversation_b[[6]] <- conversation(prompt = "Different prompt")
result <- prepare_arena(fixture)
stopifnot(nrow(result$data) == 2L, result$repeated_id_rows == 2L,
          identical(result$data$focal_win, c(1L, 0L)),
          result$data$is_tie[2] == 1L,
          sum(result$flow$removed) + nrow(result$data) == n,
          length(unique(result$data$prompt_group)) == 1L,
          !any(c("question_id", "judge", "conversation_a", "conversation_b") %in% names(result$data)),
          identical(rownames(result$data), c("1", "2")),
          nrow(processed_codebook(result$data)) == ncol(result$data))
structured <- data.frame(a = c(1, 2))
structured$nested <- data.frame(b = c(NA_real_, 3))
stopifnot(identical(row_missing(structured), c(TRUE, FALSE)))
orientation <- orientation_table(rbind(original, swapped), "model_pair")
stopifnot(orientation$left == 1L, orientation$right == 1L, orientation$both_orientations)
message("All synthetic preparation and position-coding checks passed.")

source(file.path(root, "R", "arena_analysis.R"), encoding = "UTF-8")
if (!requireNamespace("fixest", quietly = TRUE)) stop('Install "fixest" to run regression checks.')

expect_error <- function(expr, pattern) {
  message <- tryCatch({ force(expr); "" }, error = conditionMessage)
  stopifnot(grepl(pattern, message, fixed = TRUE))
}

# Two weeks with 50 observations per side each and a known difference of 40 pp.
weeks <- rep(c("2023-05-01", "2023-06-12"), each = 100)
toy <- data.frame(
  focal_left = rep(0:1, each = 50, times = 2),
  focal_win = rep(c(rep(1:0, c(10, 40)), rep(1:0, c(30, 20))), 2),
  is_tie = 0L, model_pair = "alpha vs beta", date_utc = weeks, week_utc = weeks,
  judge_group = 1:200, prompt_group = c(1:199, 1)
)
validate_battles(toy)
expect_error(validate_battles(toy[0, ]), "nonempty")
expect_error(validate_battles(subset(toy, select = -judge_group)), "Missing analysis fields")
expect_error(validate_battles(transform(toy, judge_group = NA)), "judge_group")
expect_error(validate_battles(transform(toy, is_tie = 1)), "Invalid binary")
expect_error(validate_battles(transform(toy, focal_left = 2)), "Invalid binary")
expect_error(validate_battles(transform(toy, date_utc = "2023-05-04")), "UTC week")
expect_error(overlap_sample(toy, minimum = 51), "both sides")
expect_error(overlap_sample(subset(toy, focal_left == 1)), "both sides")
one_sided <- transform(toy[1, ], model_pair = "alpha vs gamma")
mixed <- rbind(toy, one_sided)
both <- overlap_sample(mixed)
stopifnot(nrow(both) == 200L)
expect_error(fit_position(transform(both, judge_group = 1)), "two judge")
expect_error(fit_position(transform(both, focal_win = 0)), "No variation")
m <- fit_position(both)
estimate <- position_result(m, both, "Main")
# Compare the fast grouped bootstrap to actual regressions on resampled votes.
# The same 100 judges each cast a vote in two weeks.
twice <- transform(both, judge_group = rep(1:100, 2))
boot <- bootstrap_position(twice, draws = 40L, seed = 713L)
set.seed(713L)
refits <- replicate(40L, {
  ids <- sample.int(100L, replace = TRUE)
  draw <- twice[c(ids, ids + 100L), ]
  100 * unname(coef(lm(focal_win ~ focal_left + pair_period, data = draw))["focal_left"])
})
stopifnot(abs(boot$estimate - 40) < 1e-8,
          max(abs(c(boot$lower, boot$upper) - quantile(refits, c(.025, .975)))) < 1e-8)
expect_error(bootstrap_position(transform(both, judge_group = 1)), "two judge")
checks <- sensitivity_results(toy, both, estimate, 20L)
stopifnot(abs(estimate$estimate_percentage_points - 40) < 1e-8,
          estimate$observations == 200, estimate$judge_groups == 200,
          estimate$ci_lower_percentage_points > 0,
          estimate$ci_lower_percentage_points < 40, estimate$ci_upper_percentage_points > 40,
          nrow(checks) == 12L, all(checks$status == "Estimated"),
          checks["first", "observations"] == 199L,
          checks["unique_only", "observations"] == 198L,
          checks["early", "observations"] == 100L, checks["late", "observations"] == 100L,
          abs(checks["reverse", "estimate_percentage_points"] - 40) < 1e-8)
sparse <- suppressWarnings(sensitivity_results(toy, both, estimate, 51L))
stopifnot(is.na(sparse["dense", "estimate_percentage_points"]),
          grepl("both sides", sparse["dense", "status"]),
          sparse["main", "observations"] == 200)
stopifnot(grepl("higher", position_summary(40, 32, 48)),
          grepl("favors the left", position_summary(40, 32, 48)),
          grepl("lower", position_summary(-20, -30, -10)),
          grepl("favors the right", position_summary(-20, -30, -10)),
          grepl("rounds to zero", position_summary(0, -1, 1)),
          grepl("includes zero", position_summary(-0.1, -1, 0)))

# Run the real scripts in a disposable checkout. Never touch project outputs.
scratch <- tempfile("arena test ")
for (folder in c("R", "scripts", "data/processed", "data/shared")) {
  dir.create(file.path(scratch, folder), recursive = TRUE)
}
files <- c("scripts/plot_milestone3.R", "scripts/analysis_milestone4.R", "data/shared/milestone3_figure_counts.csv",
           "R/arena_helpers.R", "R/arena_analysis.R", "R/report_layout.R", "R/project_config.R")
stopifnot(all(file.copy(file.path(root, files), file.path(scratch, files))))
run_script <- function(script, ...) {
  args <- shQuote(c(file.path(scratch, "scripts", script), ...))
  log <- system2(file.path(R.home("bin"), "Rscript"), args, stdout = TRUE, stderr = TRUE)
  if (!is.null(attr(log, "status"))) stop(paste(log, collapse = "\n"))
}
aggregate_path <- file.path(scratch, "data", "shared", "milestone3_figure_counts.csv")
before <- tools::md5sum(aggregate_path)
run_script("plot_milestone3.R")
stopifnot(file.exists(file.path(scratch, "outputs", "milestone3.pdf")))
custom <- file.path(scratch, "custom.csv")
write.csv(toy, custom, row.names = FALSE)
run_script("plot_milestone3.R", custom, file.path(scratch, "custom.pdf"))
stopifnot(identical(before, tools::md5sum(aggregate_path)), file.exists(file.path(scratch, "custom.pdf")))
saveRDS(toy, file.path(scratch, "data", "processed", "arena_analysis.rds"))
run_script("plot_milestone3.R", "--refresh-counts")
stopifnot(sum(subset(read.csv(aggregate_path), figure == "vote")$n) == nrow(toy))
run_script("analysis_milestone4.R")
out <- file.path(scratch, "outputs", "milestone4")
stopifnot(file.exists(file.path(out, "PBA_Group_3_Milestone_4.pdf")),
          abs(read.csv(file.path(out, "milestone4_estimates.csv"))$estimate_percentage_points - 40) < 1e-8,
          nrow(read.csv(file.path(out, "milestone4_sensitivity.csv"))) == 12L)
message("Regression, sensitivity, report and count protection checks passed.")

# Verify the figure counts against synthetic votes.
votes <- data.frame(focal_left = c(1, 1, 1, 0, 0, 0, 1), focal_win = c(1, 0, 0, 1, 0, 0, 1),
                    is_tie = c(0, 0, 1, 0, 0, 1, 0), model_pair = c(rep("a vs b", 6), "a vs c"),
                    week_utc = "2023-05-01")
groups <- orientation_table(votes, c("model_pair", "week_utc"))
shared <- read.csv(aggregate_path)
shared$n <- c(2, 1, 1, 1, 1, 1, 1, 1, 6, 1)
stopifnot(valid_shared_counts(shared, votes, groups),
          !valid_shared_counts(transform(shared, extra = 1), votes, groups),
          !valid_shared_counts(transform(shared, n = n + 1), votes, groups),
          !valid_shared_counts(rbind(shared, shared[1, ]), votes, groups))
message("Aggregate validation checks passed.")
