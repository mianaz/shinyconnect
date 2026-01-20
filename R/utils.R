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
  configDir <- rappdirs::user_config_dir("shinyconnect")

  # Ensure config directory exists with secure permissions (user-only access)
  if (!dir.exists(configDir)) {
    dir.create(configDir, recursive = TRUE, mode = "0700")
  }

  configDir
}

#' Validate SSH-related inputs
#'
#' Internal function to validate common SSH parameters to prevent injection attacks
#'
#' @param server Server address
#' @param username SSH username
#' @param port SSH port
#' @param appName Application name (optional)
#' @param remotePath Remote path (optional)
#' @keywords internal
validate_ssh_inputs <- function(server = NULL, username = NULL, port = NULL,
                                 appName = NULL, remotePath = NULL) {
  if (!is.null(server)) {
    if (!is.character(server) || length(server) != 1 || !grepl("^[a-zA-Z0-9._-]+$", server)) {
      stop("Invalid server address: must contain only alphanumeric characters, dots, hyphens, and underscores")
    }
  }

  if (!is.null(username)) {
    if (!is.character(username) || length(username) != 1 || !grepl("^[a-zA-Z0-9_-]+$", username)) {
      stop("Invalid username: must contain only alphanumeric characters, hyphens, and underscores")
    }
  }

  if (!is.null(port)) {
    if (!is.numeric(port) || port < 1 || port > 65535) {
      stop("Invalid port: must be a number between 1 and 65535")
    }
  }

  if (!is.null(appName)) {
    if (!is.character(appName) || length(appName) != 1 || !grepl("^[a-zA-Z0-9_-]+$", appName)) {
      stop("Invalid appName: must contain only alphanumeric characters, hyphens, and underscores")
    }
  }

  if (!is.null(remotePath)) {
    if (!is.character(remotePath) || length(remotePath) != 1 || grepl("[;|&`$]", remotePath)) {
      stop("Invalid remotePath: contains forbidden shell characters")
    }
  }

  invisible(TRUE)
}

#' Validate R package names
#'
#' @param packages Character vector of package names
#' @keywords internal
validate_package_names <- function(packages) {
  for (pkg in packages) {
    if (!grepl("^[a-zA-Z][a-zA-Z0-9.]*$", pkg)) {
      stop("Invalid package name '", pkg, "': R package names must start with a letter and contain only letters, numbers, and dots")
    }
  }
  invisible(TRUE)
}
