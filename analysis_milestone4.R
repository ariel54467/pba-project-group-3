# Milestone 4: main regression and report

if (!requireNamespace("fixest", quietly = TRUE)) {
  stop('Install the regression package first: install.packages("fixest")')
}

arena <- readRDS("data/processed/arena_analysis.rds")

# Compare battles with the same model pair in the same week.
arena$pair_week <- interaction(arena$model_pair, arena$week_utc, drop = TRUE)
has_both_sides <- ave(
  arena$focal_left,
  arena$pair_week,
  FUN = function(x) length(unique(x)) == 2
)
analysis_data <- arena[as.logical(has_both_sides), ]

# Linear probability model with pair-by-week fixed effects.
# Standard errors are clustered by judge group.
main_model <- fixest::feols(
  focal_win ~ focal_left | pair_week,
  data = analysis_data,
  cluster = ~judge_group
)

estimate <- unname(coef(main_model)["focal_left"])
standard_error <- unname(fixest::se(main_model)["focal_left"])
confidence_interval <- as.numeric(confint(main_model, "focal_left", level = 0.95))

result <- data.frame(
  result = "Focal response shown on the left",
  estimate_percentage_points = 100 * estimate,
  standard_error_percentage_points = 100 * standard_error,
  ci_lower_percentage_points = 100 * confidence_interval[1],
  ci_upper_percentage_points = 100 * confidence_interval[2],
  observations = nrow(analysis_data)
)

dir.create("outputs/milestone4", recursive = TRUE, showWarnings = FALSE)
write.csv(result, "outputs/milestone4/milestone4_estimates.csv", row.names = FALSE)
saveRDS(main_model, "outputs/milestone4/milestone4_model.rds")

# Create the one-page PDF for eeclass.
pdf(
  "outputs/milestone4/PBA_Group_3_Milestone_4.pdf",
  width = 8.27,
  height = 11.69,
  family = "sans",
  bg = "white",
  title = "PBA Group 3 - Milestone 4"
)
par(mar = c(0, 0, 0, 0), family = "sans")
plot.new()

text(0.08, 0.94, "PBA Group 3 - Milestone 4", adj = 0, cex = 1.55, font = 2)
text(0.08, 0.905, "Does Screen Position Affect Human Preference in Chatbot Arena?",
     adj = 0, cex = 1.02)

text(0.08, 0.845, "Headline result", adj = 0, cex = 1.15, font = 2)

# Table header and borders
left <- 0.08
right <- 0.92
top <- 0.80
bottom <- 0.66
segments(left, top, right, top, lwd = 1.4)
segments(left, 0.745, right, 0.745, lwd = 0.8)
segments(left, bottom, right, bottom, lwd = 1.4)

cols <- c(0.09, 0.53, 0.67, 0.79, 0.91)
headers <- c("Comparison", "Estimate", "SE", "95% CI", "N")
for (i in seq_along(headers)) {
  text(cols[i], 0.77, headers[i], adj = if (i == 1) 0 else 1, cex = 0.88, font = 2)
}

values <- c(
  "Left rather than right",
  sprintf("%+.2f pp", 100 * estimate),
  sprintf("%.2f pp", 100 * standard_error),
  sprintf("[%.2f, %.2f]", 100 * confidence_interval[1], 100 * confidence_interval[2]),
  format(nrow(analysis_data), big.mark = ",")
)
for (i in seq_along(values)) {
  text(cols[i], 0.70, values[i], adj = if (i == 1) 0 else 1, cex = 0.9)
}

note <- paste0(
  "One row is one recorded Chatbot Arena comparison. The table uses ",
  format(nrow(analysis_data), big.mark = ","), " battles in ",
  format(length(unique(analysis_data$pair_week)), big.mark = ","),
  " model-pair-by-week groups with both screen orientations. The regression compares ",
  "the same model pair in the same week. Standard errors are clustered by judge group."
)
note_lines <- strwrap(note, width = 105)
text(0.08, 0.62, paste(note_lines, collapse = "\n"), adj = c(0, 1), cex = 0.82)

text(0.08, 0.525, "Interpretation", adj = 0, cex = 1.1, font = 2)
paragraph_1 <- paste0(
  "After comparing the same focal model and opponent in the same calendar week, showing the ",
  "focal response on the left is associated with a ", sprintf("%.2f", abs(100 * estimate)),
  " percentage-point lower probability of being the sole winner. This estimate is very small. ",
  "The 95% confidence interval runs from ", sprintf("%.2f", 100 * confidence_interval[1]),
  " to ", sprintf("%.2f", 100 * confidence_interval[2]),
  " percentage points, so the data are also consistent with a small advantage for either side."
)
p1_lines <- strwrap(paragraph_1, width = 105)
text(0.08, 0.49, paste(p1_lines, collapse = "\n"), adj = c(0, 1), cex = 0.88)

paragraph_2 <- paste0(
  "This is interesting because the pooled figure in Milestone 3 showed a 0.7 percentage-point ",
  "left advantage, but that pattern disappears in the like-for-like comparison. A causal ",
  "interpretation assumes that response position was assigned independently of potential votes ",
  "within each model pair and week, and that Model A and Model B correctly represent left and ",
  "right. Next, we plan to check repeated prompts and confirm the historical randomization procedure."
)
p2_lines <- strwrap(paragraph_2, width = 105)
text(0.08, 0.335, paste(p2_lines, collapse = "\n"), adj = c(0, 1), cex = 0.88)

text(0.08, 0.105,
     "Outcome: focal model is the sole winner (1 = yes, 0 = opponent win or tie).",
     adj = 0, cex = 0.76, col = "gray30")
text(0.08, 0.075,
     "Treatment: focal model appears on the left (1 = left, 0 = right).",
     adj = 0, cex = 0.76, col = "gray30")

invisible(dev.off())

cat("Milestone 4 estimate:", round(100 * estimate, 3), "percentage points\n")
cat("95% CI:", round(100 * confidence_interval[1], 3), "to",
    round(100 * confidence_interval[2], 3), "percentage points\n")
cat("Observations:", nrow(analysis_data), "\n")
cat("Wrote outputs/milestone4/PBA_Group_3_Milestone_4.pdf\n")
