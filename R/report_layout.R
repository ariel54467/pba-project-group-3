# A4 page in points, with the origin at the upper left. Base R only.
ink <- "#142F42"
teal <- "#006E68"
muted <- "#415C6B"
light <- "#EBF4F3"
count_label <- function(x) format(x, big.mark = ",", trim = TRUE, scientific = FALSE)

label <- function(x, y, value, size = 10, bold = FALSE, color = ink, align = 0) {
  text(x, y, value, adj = c(align, 0.5), cex = size / 12, font = if (bold) 2 else 1,
       col = color)
}

# Wrap using rendered font widths, since character counts miss wide letters.
paragraph <- function(y, value, size = 10.5, color = ink, max_lines = 4L) {
  lines <- character()
  current <- ""
  for (word in strsplit(value, " ", fixed = TRUE)[[1L]]) {
    candidate <- trimws(paste(current, word))
    if (strwidth(candidate, cex = size / 12) > 503) {
      lines <- c(lines, current)
      current <- word
    } else current <- candidate
  }
  lines <- c(lines, current)
  if (length(lines) > max_lines) stop("Report text exceeds the allotted space: ", value)
  label(44, y + (seq_along(lines) - 1) * (size + 4), lines, size, color = color)
}

start_report <- function(path, milestone, title) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  pdf(path, width = 595 / 72, height = 842 / 72, family = "Helvetica",
      title = paste("PBA Group 3 |", title), useDingbats = FALSE)
  par(mar = rep(0, 4), xaxs = "i", yaxs = "i")
  plot.new()
  plot.window(xlim = c(0, 595), ylim = c(842, 0))
  label(44, 38, "NTHU    /    PROGRAMMING FOR BUSINESS ANALYTICS", 9, TRUE, teal)
  label(551, 38, paste("GROUP 3    /    MILESTONE", milestone), 9, TRUE, teal, 1)
  segments(44, 52, 551, 52, col = teal, lwd = 1.4)
  label(44, 83, title, 19, TRUE)
  segments(44, 765, 551, 765, col = teal)
  label(44, 782, "Source: LMSYS Chatbot Arena Conversations (2023)  |  huggingface.co/datasets/lmsys/chatbot_arena_conversations",
        8.3, color = muted)
  label(44, 802, "Student IDs    112006269    /    112006270    /    112006402    /    113006440    /    112006462",
        9, TRUE)
}
