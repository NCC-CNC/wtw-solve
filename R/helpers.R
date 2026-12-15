# Values for an error message, cut short when there are many: the unique
# values, comma-separated, the first 10 only, then a count of all of them.
#
# x: the values
#
# Returns a single string, e.g. "a, b, c" or "a, ..., j, ... (12 in all)".
subset_values <- function(x) {
  x <- unique(x)
  paste0(
    paste(utils::head(x, 10), collapse = ", "),
    if (length(x) > 10) paste0(", ... (", length(x), " in all)")
  )
}

# A value as text: "none" when empty, otherwise its elements comma-separated,
# named ones as NAME=value.
#
# x: the value (a vector or list)
#
# Returns a single string, e.g. "none", "a,b" or "A=0.3,B=0.5".
format_value <- function(x) {
  if (!length(x)) {
    return("none")
  }
  x <- unlist(x)
  if (!is.null(names(x))) x <- paste0(names(x), "=", x)
  paste(x, collapse = ",")
}

# The row names of a matrix or data frame, always as a character vector.
#
# x: the matrix or data frame
#
# Returns rownames(x), or character(0) when it has none (as for a matrix with
# no rows).
parse_row_names <- function(x) {
  out <- rownames(x)
  if (is.null(out)) character(0) else out
}

# A path made absolute. normalizePath() only does this on Windows for a path
# that doesn't exist yet; elsewhere it returns the path as given.
#
# path: the path, absolute or relative to the working directory
#
# Returns the absolute path, normalized, with "/" separators.
absolute_path <- function(path) {
  path <- path.expand(path)
  if (!grepl("^([A-Za-z]:)?[/\\\\]", path)) path <- file.path(getwd(), path)
  normalizePath(path, "/", mustWork = FALSE)
}
