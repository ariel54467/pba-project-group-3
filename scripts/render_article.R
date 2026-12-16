# Generate the same article as GitHub Markdown and self-contained HTML.
# Run after prepare_arena.R and analysis_milestone4.R. No network access.
script <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", script[1L]))))
if (!requireNamespace("commonmark", quietly = TRUE)) stop('Install with install.packages("commonmark")')
for (file in c("project_config.R", "arena_helpers.R", "arena_analysis.R")) {
  source(file.path(root, "R", file), encoding = "UTF-8")
}
read_text <- function(path) readLines(file.path(root, path), encoding = "UTF-8", warn = FALSE)
read_table <- function(path) read.csv(file.path(root, path), stringsAsFactors = FALSE)
repo <- "https://github.com/ariel54467/pba-project-group-3"
n_label <- function(x) format(x, big.mark = ",", trim = TRUE, scientific = FALSE)
pp <- function(x) sprintf("%+.2f", x)

# Never substitute unreviewed conclusions or write row-level data to docs/.
x <- readRDS(file.path(root, project_config$processed_dir, "arena_analysis.rds"))
validate_battles(x)
eligible <- overlap_sample(x)
flow <- read_table(file.path(project_config$report_dir, "cleaning_flow.csv"))
counts <- read_table("data/shared/milestone3_figure_counts.csv")
cells <- orientation_table(x, c("model_pair", "week_utc"))
models <- read_table("outputs/milestone4/milestone4_sensitivity.csv")
headline <- read_table("outputs/milestone4/milestone4_estimates.csv")
labels <- c("Pooled, all cleaned battles", "Pooled, overlap sample", "Model pair only",
            "Focal response shown on the left")
rows <- models[match(labels, models$result), ]
est <- rows$estimate_percentage_points
lo <- rows$ci_lower_percentage_points
hi <- rows$ci_upper_percentage_points
min_side <- project_config$min_per_orientation
dense <- models[models$result == sprintf("At least %d per side", min_side), ]
checks <- models[!models$result %in% labels, ]
example <- subset(x, model_pair == "gpt-3.5-turbo vs gpt-4" & week_utc == "2023-05-08")
stopifnot(
  valid_shared_counts(counts, x, cells),
  identical(range(x$date_utc), c("2023-04-24", "2023-06-26")),
  tail(flow$remaining, 1) == nrow(x), all(models$status == "Estimated"),
  !anyNA(rows), nrow(dense) == 1L, nrow(checks) == 8L,
  all(rows$observations == c(nrow(x), rep(nrow(eligible), 3))),
  all(headline == rows[4, names(headline)]),
  length(unique(example$focal_left)) == 2L
)
# Recompute the two descriptive gaps and the fixed-effect coefficient from counts.
gap <- function(d) 100 * (mean(d$focal_win[d$focal_left == 1]) - mean(d$focal_win[d$focal_left == 0]))
within_gap <- function(d, group) {
  z <- d$focal_left - ave(d$focal_left, group)
  100 * sum(z * d$focal_win) / sum(z^2)
}
computed <- c(gap(x), gap(eligible), within_gap(eligible, eligible$model_pair),
              within_gap(eligible, eligible$pair_period))
if (max(abs(computed - est)) > 1e-7) stop("Stale estimates. Rebuild the analysis.")
boot <- bootstrap_position(eligible)
stopifnot(abs(boot$estimate - est[4]) < 1e-7)
if (!all(est[1:2] > 0 & est[3:4] < 0) || any(models$ci_lower_percentage_points > 0) ||
    any(models$ci_upper_percentage_points < 0) || headline$p_value < 0.05 ||
    boot$lower > 0 || boot$upper < 0 ||
    dense$ci_upper_percentage_points - dense$ci_lower_percentage_points <= hi[4] - lo[4]) {
  stop("Results changed. Review the interpretation in article/template.md before publishing.")
}

# Use the public roster from the project README.
roster <- grep("^[-] .* / [0-9]{9}$", read_text("README.md"), value = TRUE)
stopifnot(length(roster) == 5L)
left <- x$focal_left == 1
check_labels <- c("Cluster by judge and prompt", "First occurrence per prompt", "Unique prompts only",
                  sprintf("At least %d per side", min_side), "Model pair by UTC day",
                  "Reverse focal model", "Weeks before 2023-06-05", "Weeks from 2023-06-12")
check_names <- c("Group uncertainty by judge and prompt", "Keep first vote per prompt",
                 "Drop all repeated prompts", sprintf("At least %d votes per side", min_side),
                 "Match by day", "Track the other model", "Before June 5", "June 12 onward")
stopifnot(setequal(checks$result, check_labels))
checks <- checks[match(check_labels, checks$result), ]
check_rows <- sprintf("| %s (%s) | %s | %s to %s |", check_names, n_label(checks$observations),
                      pp(checks$estimate_percentage_points), pp(checks$ci_lower_percentage_points),
                      pp(checks$ci_upper_percentage_points))
values <- list(
  raw = n_label(flow$remaining[1]), clean = n_label(nrow(x)),
  models = length(unique(c(x$model_a, x$model_b))), ties = n_label(sum(x$is_tie)),
  left_n = n_label(sum(left)), right_n = n_label(sum(!left)),
  left_wins = n_label(sum(x$focal_win[left])), right_wins = n_label(sum(x$focal_win[!left])),
  left_rate = sprintf("%.2f", 100 * mean(x$focal_win[left])),
  right_rate = sprintf("%.2f", 100 * mean(x$focal_win[!left])),
  pooled = pp(est[1]), overlap = pp(est[2]), pair = pp(est[3]), beta = pp(est[4]),
  matched = n_label(nrow(eligible)), excluded = n_label(nrow(x) - nrow(eligible)),
  groups = n_label(sum(cells$both_orientations)), judges = n_label(headline$judge_groups),
  example_left = sum(example$focal_left == 1), example_right = sum(example$focal_left == 0),
  lower = pp(lo[4]), upper = pp(hi[4]), p = sprintf("%.3f", headline$p_value),
  se = sprintf("%.2f", headline$standard_error_percentage_points),
  boot_n = n_label(boot$draws), boot_lower = pp(boot$lower), boot_upper = pp(boot$upper),
  check_rows = paste(check_rows, collapse = "\n"),
  per_thousand = round(abs(est[4]) * 10), lower_count = round(abs(lo[4]) * 10),
  upper_count = round(hi[4] * 10), checks = nrow(checks), min_side = min_side,
  dense = pp(dense$estimate_percentage_points), dense_lower = pp(dense$ci_lower_percentage_points),
  dense_upper = pp(dense$ci_upper_percentage_points), repo = repo, team = paste(roster, collapse = "\n")
)
md <- read_text("article/template.md")
for (key in names(values)) md <- gsub(paste0("{{", key, "}}"), values[[key]], md, fixed = TRUE)
if (any(grepl("{{", md, fixed = TRUE))) stop("Missing article value.")

# Draw all intervals on a shared linear scale with a visible zero line.
draw_chart <- function(compact = FALSE) {
  limit <- ceiling(max(abs(c(lo, hi))))
  # Stack each interval below its label on small screens.
  width <- if (compact) 360 else 640
  height <- if (compact) 386 else 294
  layout <- if (compact) "compact" else "wide"
  pos <- function(z) round(if (compact) 180 + 152 * z / limit else 378 + 168 * z / limit, 2)
  axis <- seq(-limit, limit, length.out = 5)
  tick <- ifelse(axis > 0, paste0("+", axis), axis)
  names <- c("All eligible votes", "Matched votes", "Same model pair", "Same pair and week")
  colors <- c("#ac481e", "#ac481e", "#52657c", "#006b60")
  y <- if (compact) c(84, 156, 228, 300) else c(80, 128, 176, 224)
  label_y <- if (compact) y - 22 else y + 6
  axis_y <- if (compact) 346 else 274
  grid <- vapply(pos(axis), function(x_pos) {
    if (compact) paste(sprintf("M%s %d v30", x_pos, y - 15), collapse = " ")
    else sprintf("M%s 51 V250", x_pos)
  }, "")
  heading_y <- if (compact) 29 else 34
  c(
    sprintf('<svg xmlns="http://www.w3.org/2000/svg" class="%1$s" width="%2$d" height="%3$d" viewBox="0 0 %2$d %3$d" role="img" aria-labelledby="%1$s-title %1$s-desc">', layout, width, height),
    sprintf('<title id="%s-title">Difference in outright win rates, left minus right</title>', layout),
    paste0('<desc id="', layout, '-desc">', paste(sprintf("%s: %s points, 95%% interval %s to %s.",
          names, pp(est), pp(lo), pp(hi)), collapse = " "), '</desc>'),
    '<rect width="100%" height="100%" rx="12" fill="#f0f4f3"/>',
    '<g font-family="Arial, sans-serif" font-size="16" fill="#102d41">',
    if (compact) c(
      '<rect x="6" y="256" width="348" height="64" rx="6" fill="#ccece1"/>',
      '<text x="180" y="372" font-size="15" text-anchor="middle">Percentage points</text>'
    ) else c(
      '<rect x="6" y="201" width="628" height="46" rx="6" fill="#ccece1"/>',
      '<text x="16" y="34" font-weight="700">Comparison</text>',
      '<text x="624" y="34" text-anchor="end" font-weight="700">Gap</text>',
      '<text x="16" y="274" font-size="14">Percentage points</text>'
    ),
    sprintf('<text x="%s" y="%d" fill="#4e626e">Favors right</text>', pos(-limit), heading_y),
    sprintf('<text x="%s" y="%d" fill="#4e626e" text-anchor="end">Favors left</text>', pos(limit), heading_y),
    sprintf('<path d="%s" stroke="%s" stroke-width="%s"/>',
            grid, ifelse(axis == 0, "#314f5a", "#ccdad9"), ifelse(axis == 0, 2, 1)),
    sprintf('<text x="%s" y="%d" text-anchor="middle">%s</text>', pos(axis), axis_y, tick),
    sprintf('<text x="16" y="%d" font-weight="%d">%s</text>', label_y, c(400,400,400,700), names),
    sprintf('<path d="M%s %s H%s M%s %s v12 M%s %s v12" stroke="%s" stroke-width="2.6"/>',
            pos(lo), y, pos(hi), pos(lo), y-6, pos(hi), y-6, colors),
    sprintf('<circle cx="%s" cy="%d" r="6.5" fill="%s" stroke="white" stroke-width="1.4"/>',
            pos(est), y, colors),
    sprintf('<text x="%d" y="%d" fill="%s" text-anchor="end" font-size="18" font-weight="700">%s</text>',
            width - 16, label_y, colors, pp(est)),
    '</g></svg>'
  )
}
svg <- draw_chart()
html <- function(lines) commonmark::markdown_html(paste(lines, collapse = "\n"), extensions = "table")
title <- sub("^# ", "", md[1L])
intro <- grep("^## ", md)[1L]
figure <- grep("^!\\[", md)
footer <- grep("^## Data, code and team", md)
stopifnot(length(figure) == 1L, length(footer) == 1L, startsWith(md[figure + 2L], "*Figure 1."))
caption <- sub("^\\*(.*)\\*$", "\\1", md[figure + 2L])
page <- c(
  '<!doctype html>', '<html lang="en"><head><meta charset="utf-8">',
  '<meta name="viewport" content="width=device-width, initial-scale=1">',
  paste0('<title>', title, ' | NTHU Group 3</title>'),
  '<style>', read_text("article/style.css"), '</style></head><body>',
  '<article><header><div>',
  paste0('<nav><span>Chatbot Arena &nbsp; / &nbsp; 2023</span><a href="', repo,
         '">Project on GitHub &#8599;</a></nav>'),
  '<svg class="mark" aria-hidden="true" viewBox="0 0 130 100">',
  '<path fill="#a5f0d7" d="M13 4H66Q78 4 78 16V44Q78 56 66 56H35L17 70V56H13Q1 56 1 44V16Q1 4 13 4"/>',
  '<path fill="#f8b16a" d="M63 32H116Q128 32 128 44V72Q128 84 116 84H112V98L94 84H63Q51 84 51 72V44Q51 32 63 32"/>',
  '<path stroke="#102d41" stroke-linecap="round" stroke-width="8" d="M23 27h.1 M39 27h.1 M55 27h.1 M74 59h.1 M90 59h.1 M106 59h.1"/></svg>',
  html(md[seq_len(intro-1L)]), '</div></header><main>',
  html(md[intro:(figure-1L)]), '<figure>', svg, draw_chart(TRUE), '<figcaption>', caption, '</figcaption></figure>',
  html(md[(figure+3L):(footer-1L)]), '<footer>', html(md[footer:length(md)]),
  '</footer></main></article></body></html>'
)
out <- file.path(root, "docs")
dir.create(out, showWarnings = FALSE)
documents <- list("article.md" = md, "position-gap.svg" = svg, "index.html" = page)
for (path in names(documents)) {
  writeLines(enc2utf8(documents[[path]]), file.path(out, path), useBytes = TRUE)
}
message("Article written to docs/index.html and docs/article.md")
