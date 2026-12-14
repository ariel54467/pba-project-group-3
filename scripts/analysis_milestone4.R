# Run with Rscript from any directory.
script <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", script[1L]))))
for (file in c("project_config.R", "arena_helpers.R", "arena_analysis.R", "report_layout.R")) {
  source(file.path(root, "R", file), encoding = "UTF-8")
}

if (!requireNamespace("fixest", quietly = TRUE)) {
  stop('Install the regression package first: install.packages("fixest")')
}
input <- file.path(root, project_config$processed_dir, "arena_analysis.rds")
if (!file.exists(input)) stop("Prepared battles missing. Run scripts/prepare_arena.R first.")
arena <- readRDS(input)
validate_battles(arena)
analysis_data <- overlap_sample(arena)
main_model <- fit_position(analysis_data)
headline <- position_result(main_model, analysis_data, "Focal response shown on the left")
results <- sensitivity_results(arena, analysis_data, headline, project_config$min_per_orientation)
out <- file.path(root, "outputs", "milestone4")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
write_csv(headline, file.path(out, "milestone4_estimates.csv"))
write_csv(results, file.path(out, "milestone4_sensitivity.csv"))
saveRDS(main_model, file.path(out, "milestone4_model.rds"))
writeLines(capture.output(sessionInfo()), file.path(out, "sessionInfo.txt"))

interval_label <- function(x) {
  sprintf("[%.2f, %.2f]", x$ci_lower_percentage_points, x$ci_upper_percentage_points)
}

write_report <- function(path, data, result, checks) {
  start_report(path, 4, "Does screen position affect human preference?")
  on.exit(dev.off())
  label(44, 113, "CHATBOT ARENA    /    ANONYMOUS ENGLISH SINGLE-TURN VOTES", 9, TRUE, teal)
  label(551, 113, paste(min(data$date_utc), "to", max(data$date_utc), "UTC"), 9, FALSE, muted, 1)
  label(44, 151, "Difference in sole-win rates", 14, TRUE)
  label(551, 151, "Left minus right in percentage points (pp)", 9.5, FALSE, muted, 1)
  rect(44, 170, 551, 195, col = ink, border = NA)
  rect(44, 195, 551, 225, col = light, border = NA)
  label(54, 183, "Comparison", 10, TRUE, "white")
  cols <- c(234, 292, 404, 465, 540)
  label(cols, 183, c("Estimate", "SE", "95% interval", "p-value", "Battles"), 10, TRUE, "white", 1)
  label(54, 210, "Within pair and week", 10, TRUE)
  label(cols, 210, c(sprintf("%+.2f", result$estimate_percentage_points),
                     sprintf("%.2f", result$standard_error_percentage_points),
                     interval_label(result), format.pval(result$p_value, digits = 3, eps = 0.001),
                     count_label(result$observations)), 10.5, TRUE, teal, 1)
  paragraph(248, position_summary(result$estimate_percentage_points,
                                  result$ci_lower_percentage_points,
                                  result$ci_upper_percentage_points), max_lines = 3)
  label(44, 308, "How the comparison works", 14, TRUE)
  paragraph(333, paste("The alphabetically first model in each pair is the focal model.",
    "It scores 1 for a sole win and 0 for a loss, tie or both-bad vote.",
    "Model A represents the left slot and Model B the right."), max_lines = 3)
  paragraph(387, sprintf(paste("The linear probability model uses %s model-pair-by-week fixed effects.",
    "Each group contains both orientations. Standard errors are clustered by %s anonymized judge groups."),
    count_label(length(unique(data$pair_period))), count_label(result$judge_groups)), max_lines = 3)
  label(44, 450, "How the estimate changes", 14, TRUE)
  label(551, 450, "Selected comparisons", 9.5, FALSE, muted, 1)
  rect(44, 466, 551, 488, col = ink, border = NA)
  label(54, 477, "Sample or adjustment", 9.5, TRUE, "white")
  x <- c(333, 418, 540)
  label(x, 477, c("Battles", "Gap (pp)", "95% interval (pp)"), 9.5, TRUE, "white", 1)
  rows <- checks[c("pooled", "overlap", "pair", "clustered", "unique_only", "dense"), ]
  for (i in seq_len(nrow(rows))) {
    y <- 500 + (i - 1) * 22
    if (i %% 2 == 0) rect(44, y - 11, 551, y + 11, col = light, border = NA)
    label(54, y, rows$result[i], 10)
    if (is.na(rows$observations[i])) {
      label(540, y, "Unavailable (see sensitivity CSV)", 9, color = muted, align = 1)
    } else {
      label(x, y, c(count_label(rows$observations[i]), sprintf("%+.2f", rows$estimate_percentage_points[i]),
                    interval_label(rows[i, ])), 10, align = 1)
    }
  }
  label(44, 655, "Limits on interpretation", 14, TRUE)
  paragraph(680, paste("FastChat changed its model sampling code in June 2023. Deployment dates and the",
    "complete export procedure remain unverified. Position could also influence whether people vote or",
    "continue chatting. The estimate describes recorded votes and cannot isolate a purely visual effect."),
    max_lines = 4)
}

report <- file.path(out, "PBA_Group_3_Milestone_4.pdf")
write_report(report, analysis_data, headline, results)
message(sprintf("Left minus right: %+.3f pp, 95%% CI %s, N = %d",
                headline$estimate_percentage_points, interval_label(headline), headline$observations))
message("Wrote ", report)
