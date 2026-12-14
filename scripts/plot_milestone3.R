script <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", script[1L]))))
source(file.path(root, "R", "arena_helpers.R"))
source(file.path(root, "R", "report_layout.R"))
args <- commandArgs(TRUE)
refresh <- identical(args, "--refresh-counts")
if (refresh) args <- character()
if (length(args) > 2L || "--refresh-counts" %in% args) {
  stop("Usage: Rscript scripts/plot_milestone3.R [--refresh-counts | input [output.pdf]]")
}
input <- if (length(args)) args[1L] else file.path(root, "data/processed/arena_analysis.rds")
output <- if (length(args) == 2L) args[2L] else file.path(root, "outputs/milestone3.pdf")
aggregate_path <- file.path(root, "data", "shared", "milestone3_figure_counts.csv")
if (!grepl("\\.pdf$", output, ignore.case = TRUE)) stop("Output must be a PDF file.")
if (file.exists(input)) {
  arena <- if (grepl("\\.csv$", input, ignore.case = TRUE)) read.csv(input) else readRDS(input)
  required <- c("focal_left", "focal_win", "is_tie", "model_pair", "week_utc")
  if (!all(required %in% names(arena)) || nrow(arena) == 0L || anyNA(arena[required])) {
    stop("Expected nonempty prepared Arena data with complete plotting variables.")
  }
  binary <- c("focal_left", "focal_win", "is_tie")
  if (!all(vapply(arena[binary], function(x) all(x %in% 0:1), logical(1))) ||
      any(arena$focal_win == 1L & arena$is_tie == 1L)) {
    stop("Invalid prepared outcome or position codes.")
  }
  side <- factor(arena$focal_left, levels = c(1, 0), labels = c("Left (A)", "Right (B)"))
  vote <- factor(ifelse(arena$is_tie == 1L, "Tie", ifelse(arena$focal_win == 1L,
                                                         "Focal win", "Opponent win")),
                 levels = c("Focal win", "Opponent win", "Tie"))
  counts <- table(vote, side)
  n <- colSums(counts)
  if (any(n == 0L)) stop("Both orientations are required.")
  strata <- orientation_table(arena, c("model_pair", "week_utc"))
  overlap <- strata$both_orientations
  tall <- as.data.frame(counts)
  names(tall) <- c("category", "group", "n")
  tall$figure <- "vote"
  tall$category <- as.character(tall$category)
  tall$group <- as.character(tall$group)
  tall <- tall[c("figure", "category", "group", "n")]
  tall <- rbind(tall, data.frame(
    figure = "overlap", category = rep(c("Pair-week groups", "Battles"), each = 2),
    group = rep(c("Both sides", "One side"), 2),
    n = c(sum(overlap), sum(!overlap), sum(strata$n[overlap]), sum(strata$n[!overlap]))
  ))
  if (refresh) write.csv(tall, aggregate_path, row.names = FALSE)
} else if (!refresh && !length(args) && file.exists(aggregate_path)) {
  tall <- read.csv(aggregate_path)
} else {
  stop("Prepared data missing. Run scripts/prepare_arena.R first.")
}
if (nrow(tall) != 10L || anyNA(tall) || !is.numeric(tall$n) ||
    any(!is.finite(tall$n) | tall$n < 0 | tall$n != floor(tall$n)) ||
    anyDuplicated(tall[c("figure", "category", "group")])) stop("Invalid figure counts.")
votes <- subset(tall, figure == "vote")
votes$category <- factor(votes$category, levels = c("Focal win", "Opponent win", "Tie"))
votes$group <- factor(votes$group, levels = c("Left (A)", "Right (B)"))
counts <- xtabs(n ~ category + group, data = votes)
n <- colSums(counts)
if (any(n == 0L)) stop("Both orientations are required.")
share <- sweep(counts, 2L, n, "/") * 100
groups <- subset(tall, figure == "overlap")
groups$category <- factor(groups$category, levels = c("Pair-week groups", "Battles"))
groups$group <- factor(groups$group, levels = c("Both sides", "One side"))
overlap_counts <- xtabs(n ~ category + group, data = groups)
if (anyNA(votes) || anyNA(groups) || nrow(votes) != 6L || nrow(groups) != 4L ||
    any(rowSums(overlap_counts) == 0) || sum(n) != sum(overlap_counts["Battles", ])) {
  stop("Counts do not describe a consistent set of battles and pair-week groups.")
}
coverage <- 100 * prop.table(overlap_counts, 1L)

# Give small segments a column outside the bar. For two small segments,
# print the entire distribution in legend order instead of overlapping labels.
bars <- function(values, y, names, colors) {
  for (i in seq_len(nrow(values))) {
    label(44, y[i], names[i], 10, TRUE)
    edges <- 148 + 3.53 * c(0, cumsum(values[i, ]))
    for (j in seq_len(ncol(values))) {
      rect(edges[j], y[i] - 14, edges[j + 1], y[i] + 14, col = colors[j], border = NA)
    }
    small <- values[i, ] < 11
    if (sum(small) > 1L) {
      label(551, y[i] + 20, paste(sprintf("%.1f%%", values[i, ]), collapse = " / "),
            8, TRUE, align = 1)
      next
    }
    for (j in seq_len(ncol(values))) {
      percent <- sprintf("%.1f%%", values[i, j])
      if (small[j]) {
        label(551, y[i], percent, 9.5, TRUE, align = 1)
      } else {
        label(mean(edges[c(j, j + 1)]), y[i], percent, 10, TRUE,
              if (j == 1L) "white" else ink, 0.5)
      }
    }
  }
}

write_report <- function() {
  start_report(output, 3, "Chatbot Arena: position and recorded votes")
  on.exit(dev.off())
  paragraph(116, paste("We compare anonymous English single-turn votes. The alphabetically first model in",
    "each pair is the focal model. Model A represents the left slot and Model B the right."), max_lines = 3)
  label(44, 186, "Figure 1. Vote shares by focal model position", 14, TRUE)
  colors <- c(teal, "#B6CFDC", "#EDCB8A")
  legend_x <- c(148, 254, 389)
  rect(legend_x, 207, legend_x + 10, 217, col = colors, border = NA)
  label(legend_x + 16, 212, c("Focal win", "Opponent win", "Either tie"), 9.5)
  bars(t(share), c(249, 291), paste0(c("Left", "Right"), " (", count_label(n), ")"), colors)
  paragraph(338, sprintf(paste("The focal model won %.2f%% of battles on the left and %.2f%% on the right.",
    "The pooled difference was %+.2f percentage points, calculated before rounding.",
    "Each side includes ties and both-bad votes in its denominator."),
    share[1, 1], share[1, 2], share[1, 1] - share[1, 2]), max_lines = 4)
  label(44, 435, "Figure 2. Coverage of both positions within a week", 14, TRUE)
  rect(legend_x[1:2], 457, legend_x[1:2] + 10, 467, col = colors[c(1, 3)], border = NA)
  label(legend_x[1:2] + 16, 462, c("Both sides", "One side only"), 9.5)
  bars(coverage, c(499, 541), c("Pair-week groups", "Battles"), colors[c(1, 3)])
  paragraph(585, sprintf(paste("In %s of %s model-pair-by-week groups, the focal model appeared on both sides.",
    "These groups contain %s of %s battles. The first bar weights each group equally.",
    "The second weights groups by their number of battles."),
    count_label(overlap_counts[1, 1]), count_label(sum(overlap_counts[1, ])),
    count_label(overlap_counts[2, 1]), count_label(sum(overlap_counts[2, ]))), max_lines = 4)
  label(44, 669, "Why this matters", 13, TRUE, teal)
  paragraph(695, paste("The pooled rates can reflect differences in which models faced each other.",
    "Only groups with both positions allow a comparison within the same matchup and week.",
    "Observing both positions alone cannot establish random assignment."), max_lines = 4)
}
write_report()
message("Wrote ", output)
