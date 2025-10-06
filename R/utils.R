#' Check if rappdirs is available
#' @keywords internal
check_rappdirs <- function() {
  if (!requireNamespace("rappdirs", quietly = TRUE)) {
    stop("Package 'rappdirs' is required. Install it with: install.packages('rappdirs')")
  }
}

#' Get config directory
#' @keywords internal
get_config_dir <- function() {
  check_rappdirs()
  rappdirs::user_config_dir("shinyconnect")
}
