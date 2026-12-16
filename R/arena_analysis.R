# Each analysis keeps one observation per vote. Input is the prepared RDS.
validate_battles <- function(x) {
  binary <- c("focal_win", "focal_left", "is_tie")
  required <- c(binary, "model_pair", "week_utc", "date_utc", "judge_group", "prompt_group")
  if (!is.data.frame(x) || !nrow(x)) stop("Expected a nonempty prepared data frame.")
  absent <- setdiff(required, names(x))
  if (length(absent)) stop("Missing analysis fields: ", paste(absent, collapse = ", "))
  for (key in required) {
    v <- x[[key]]
    if (any(is_blank(v)) || (is.numeric(v) && any(!is.finite(v)))) {
      stop("Missing or nonfinite values in ", key)
    }
  }
  if (!all(vapply(x[binary], function(v) is.numeric(v) && all(v %in% 0:1), logical(1))) ||
      any(x$focal_win + x$is_tie > 1L)) stop("Invalid binary outcome, tie or position.")
  day <- as.Date(x$date_utc, format = "%Y-%m-%d")
  monday <- day - (as.integer(format(day, "%u")) - 1L)
  if (anyNA(day) || any(as.character(day) != x$date_utc) ||
      any(as.character(monday) != x$week_utc)) stop("Invalid date or UTC week.")
  invisible(TRUE)
}

# Recompute overlap after every change in sample or time unit.
overlap_sample <- function(x, period = "week_utc", minimum = 1L) {
  group <- interaction(x$model_pair, x[[period]], drop = TRUE)
  left <- ave(x$focal_left, group, FUN = sum)
  right <- ave(1L - x$focal_left, group, FUN = sum)
  keep <- left >= minimum & right >= minimum
  if (!any(keep)) stop("No model pairs meet the minimum count on both sides.")
  x$pair_period <- group
  x[keep, , drop = FALSE]
}

fit_position <- function(x, formula = focal_win ~ focal_left | pair_period,
                         clusters = ~judge_group) {
  if (length(unique(x$judge_group)) < 2L) stop("Need at least two judge groups.")
  if (length(unique(x$focal_win)) < 2L) stop("No variation in focal wins.")
  fit <- fixest::feols(formula, data = x, vcov = clusters)
  if (nobs(fit) != nrow(x) || !is.finite(coef(fit)["focal_left"])) {
    stop("The model dropped observations or could not estimate focal_left.")
  }
  fit
}

position_result <- function(fit, x, label) {
  interval <- as.numeric(confint(fit, "focal_left", level = 0.95))
  result <- data.frame(
    result = label,
    estimate_percentage_points = 100 * unname(coef(fit)["focal_left"]),
    standard_error_percentage_points = 100 * unname(fixest::se(fit)["focal_left"]),
    ci_lower_percentage_points = 100 * interval[1],
    ci_upper_percentage_points = 100 * interval[2],
    observations = nobs(fit),
    judge_groups = length(unique(x$judge_group)),
    p_value = unname(fixest::pvalue(fit)["focal_left"])
  )
  if (!all(is.finite(unlist(result[-1L])))) stop("Nonfinite regression statistics.")
  result
}

position_summary <- function(estimate, lower, upper) {
  direction <- if (round(estimate, 2) == 0) {
    "The estimated left-minus-right difference rounds to zero."
  } else {
    sprintf("The estimated sole-win rate was %.2f percentage points %s on the left.",
            abs(estimate), if (estimate > 0) "higher" else "lower")
  }
  evidence <- if (lower > 0) {
    "The 95% interval favors the left."
  } else if (upper < 0) {
    "The 95% interval favors the right."
  } else {
    "The 95% interval includes zero, so the data show no clear advantage for either side."
  }
  paste(direction, evidence)
}

# Resample whole judge groups so a judge's votes always travel together.
# Each draw refits the same pair-week slope using weighted counts. If a group
# loses one orientation in a draw, it supplies no information about the slope.
bootstrap_position <- function(x, draws = 2000L, seed = 4066L) {
  stopifnot("pair_period" %in% names(x), draws >= 2L)
  judge <- match(x$judge_group, unique(x$judge_group))
  n <- max(judge)
  if (n < 2L) stop("Need at least two judge groups.")
  group <- as.integer(factor(x$pair_period))
  indicators <- with(x, cbind(left = focal_left, right = 1 - focal_left,
                              left_wins = focal_left * focal_win,
                              right_wins = (1 - focal_left) * focal_win))
  slope <- function(weights) {
    totals <- rowsum(indicators * weights[judge], group, reorder = FALSE)
    l <- totals[, "left"]
    r <- totals[, "right"]
    # The within-group win-rate gap has weight l * r / (l + r).
    size <- pmax(l + r, 1)
    den <- sum(l * r / size)
    if (den == 0) stop("No pair-week overlap in bootstrap draw.")
    100 * sum((r * totals[, "left_wins"] - l * totals[, "right_wins"]) / size) / den
  }
  set.seed(seed)
  estimates <- replicate(draws, slope(tabulate(sample.int(n, n, replace = TRUE), nbins = n)))
  limits <- quantile(estimates, c(.025, .975), names = FALSE)
  list(estimate = slope(rep(1, n)), lower = limits[1], upper = limits[2],
       draws = draws, seed = seed)
}

# The date split excludes the week of the June 10 code change. Deployment is unknown.
sensitivity_results <- function(x, main, headline, minimum) {
  headline$status <- "Estimated"
  check <- function(label, sample, formula = focal_win ~ focal_left | pair_period,
                    clusters = ~judge_group) {
    tryCatch({
      model <- fit_position(sample, formula, clusters)
      transform(position_result(model, sample, label), status = "Estimated")
    }, error = function(e) {
      # A sparse subset must not suppress the valid headline or reuse its numbers.
      warning(label, " unavailable: ", conditionMessage(e), call. = FALSE)
      unavailable <- headline[NA_integer_, ]
      unavailable$result <- label
      unavailable$status <- conditionMessage(e)
      unavailable
    })
  }
  repeated <- duplicated(x$prompt_group) | duplicated(x$prompt_group, fromLast = TRUE)
  reversed <- transform(main, focal_left = 1L - focal_left,
                        focal_win = 1L - focal_win - is_tie)
  rbind(
    pooled = check("Pooled, all cleaned battles", x, focal_win ~ focal_left),
    overlap = check("Pooled, overlap sample", main, focal_win ~ focal_left),
    pair = check("Model pair only", main, focal_win ~ focal_left | model_pair),
    main = headline,
    clustered = check("Cluster by judge and prompt", main, clusters = ~judge_group + prompt_group),
    first = check("First occurrence per prompt", overlap_sample(x[!duplicated(x$prompt_group), ])),
    unique_only = check("Unique prompts only", overlap_sample(x[!repeated, ])),
    dense = check(sprintf("At least %d per side", minimum), overlap_sample(x, minimum = minimum)),
    daily = check("Model pair by UTC day", overlap_sample(x, "date_utc")),
    reverse = check("Reverse focal model", reversed),
    early = check("Weeks before 2023-06-05", main[main$week_utc < "2023-06-05", ]),
    late = check("Weeks from 2023-06-12", main[main$week_utc >= "2023-06-12", ])
  )
}
