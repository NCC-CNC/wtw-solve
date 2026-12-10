# Run messages: printed to the console (unless --quiet) and appended to
# --logfile (when given), each line starting with the date and time.

# Start --logfile for this run: create its folder if missing, and replace the
# file with an empty one. Does nothing without --logfile.
#
# opt: parse_args()'s result
#
# Returns NULL invisibly.
start_log <- function(opt) {
  if (!is.null(opt$logfile)) {
    dir.create(dirname(opt$logfile), recursive = TRUE, showWarnings = FALSE)
    cat("", file = opt$logfile)
  }
  invisible(NULL)
}

# Log one message: "YYYY-MM-DD HH:MM:SS  text", the text being `...` pasted
# together.
#
# opt: parse_args()'s result (quiet and logfile)
# ...: the message, pasted with no separator
#
# Returns the line invisibly.
log_msg <- function(opt, ...) {
  line <- paste0(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "  ", ...)
  if (!opt$quiet) message(line)
  if (!is.null(opt$logfile)) {
    cat(line, "\n", file = opt$logfile, append = TRUE, sep = "")
  }
  invisible(line)
}

# Log the run's settings on one line: "settings: name value | ...", in
# parse_args()'s order. Unset (NULL) settings are left out; empty ones are
# "none"; named values are NAME=value, and several values are joined by ",".
#
# opt: parse_args()'s result
#
# Returns the line invisibly.
log_settings <- function(opt) {
  opt <- opt[!vapply(opt, is.null, logical(1))]
  value <- function(x) {
    if (!length(x)) {
      return("none")
    }
    x <- unlist(x)
    if (!is.null(names(x))) x <- paste0(names(x), "=", x)
    paste(x, collapse = ",")
  }
  log_msg(opt, "settings: ", paste(
    names(opt), vapply(opt, value, character(1)),
    collapse = " | "
  ))
}
