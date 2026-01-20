#' Set Server Account
#'
#' Configure connection details for your Shiny Server
#'
#' @param username SSH username for the server
#' @param server Server IP address or hostname
#' @param port SSH port (default: 22)
#' @param keyfile Path to SSH private key file (default: "~/.ssh/id_rsa")
#' @param remotePath Base path for applications on server (default: "/srv/shiny-server")
#' @param publicBaseUrl Optional public base URL for app URLs (e.g., "https://your.domain")
#' @param reloadCommand Optional command to reload Shiny Server (or your process manager)
#'
#' @export
#' @examples
#' \dontrun{
#' setAccount(
#'   username = "deploy",
#'   server = "example.com",
#'   keyfile = "~/.ssh/id_rsa"
#' )
#' }
setAccount <- function(username,
                       server = NULL,
                       port = 22,
                       keyfile = "~/.ssh/id_rsa",
                       remotePath = "/srv/shiny-server",
                       publicBaseUrl = NULL,
                       reloadCommand = NULL) {

  if (missing(username)) {
    stop("Username is required")
  }

 # Validate username to prevent injection attacks
  if (!is.character(username) || length(username) != 1 || !grepl("^[a-zA-Z0-9_-]+$", username)) {
    stop("Invalid username: must contain only alphanumeric characters, hyphens, and underscores")
  }

  # Validate server if provided
  if (!is.null(server) && nzchar(server)) {
    if (!is.character(server) || length(server) != 1 || !grepl("^[a-zA-Z0-9._-]+$", server)) {
      stop("Invalid server address: must contain only alphanumeric characters, dots, hyphens, and underscores")
    }
  }

  # Validate port
  if (!is.numeric(port) || port < 1 || port > 65535) {
    stop("Invalid port: must be a number between 1 and 65535")
  }

  # Validate remotePath - no shell metacharacters
  if (!is.character(remotePath) || length(remotePath) != 1 || grepl("[;|&`$]", remotePath)) {
    stop("Invalid remotePath: contains forbidden shell characters")
  }

  # Validate publicBaseUrl if provided - must be a valid URL pattern
  if (!is.null(publicBaseUrl) && nzchar(publicBaseUrl)) {
    if (!grepl("^https?://[a-zA-Z0-9._-]+(:[0-9]+)?(/.*)?$", publicBaseUrl)) {
      stop("Invalid publicBaseUrl: must be a valid HTTP/HTTPS URL")
    }
  }

  # Validate reloadCommand if provided - only allow safe system commands
  if (!is.null(reloadCommand) && nzchar(reloadCommand)) {
    safePatterns <- c(
      "^(sudo\\s+(-n\\s+)?)?systemctl\\s+(reload|restart)\\s+shiny-server$",
      "^(sudo\\s+(-n\\s+)?)?service\\s+shiny-server\\s+(reload|restart)$",
      "^(sudo\\s+(-n\\s+)?)?/etc/init\\.d/shiny-server\\s+(reload|restart)$"
    )
    if (!any(vapply(safePatterns, function(p) grepl(p, reloadCommand), logical(1)))) {
      stop("Invalid reloadCommand: only standard systemctl/service reload commands are allowed for security")
    }
  }

  # Validate keyfile exists if provided
  keyfile <- normalizePath(path.expand(keyfile), mustWork = FALSE)
  if (!file.exists(keyfile)) {
    stop("SSH key file not found: ", keyfile)
  }
  
  # Set options
  options(
    shinyconnect.username = username,
    shinyconnect.server = server,
    shinyconnect.port = port,
    shinyconnect.keyfile = keyfile,
    shinyconnect.remotePath = remotePath,
    shinyconnect.public_base_url = publicBaseUrl,
    shinyconnect.reload_command = reloadCommand
  )
  
  # Save to config file for persistence
  configDir <- get_config_dir()
  if (!dir.exists(configDir)) {
    dir.create(configDir, recursive = TRUE)
  }
  
  config <- list(
    username = username,
    server = server,
    port = port,
    keyfile = keyfile,
    remotePath = remotePath,
    publicBaseUrl = publicBaseUrl,
    reloadCommand = reloadCommand
  )
  
  configFile <- file.path(configDir, "config.json")
  jsonlite::write_json(config, configFile, auto_unbox = TRUE, pretty = TRUE)

  # Set secure file permissions (user read/write only) on config file
  # This protects credentials from other users on the system
  Sys.chmod(configFile, mode = "0600")
  
  cli::cli_alert_success("Account configured successfully")
  cli::cli_alert_info("Configuration saved to {configFile}")
  
  # Test connection
  if (!is.null(server) && nzchar(server)) {
    cli::cli_progress_step("Testing SSH connection...")
    testConnection(server, port, username, keyfile)
    cli::cli_progress_done()
  }
  
  invisible(TRUE)
}

#' Get Account Information
#'
#' Retrieve current account configuration
#'
#' @return List with account details
#' @export
getAccount <- function() {
  # First check options
  account <- list(
    username = getOption("shinyconnect.username"),
    server = getOption("shinyconnect.server"),
    port = getOption("shinyconnect.port"),
    keyfile = getOption("shinyconnect.keyfile"),
    remotePath = getOption("shinyconnect.remotePath"),
    publicBaseUrl = getOption("shinyconnect.public_base_url"),
    reloadCommand = getOption("shinyconnect.reload_command")
  )
  
  # If not in options, try loading from config file
  if (is.null(account$username)) {
    configFile <- file.path(get_config_dir(), "config.json")
    if (file.exists(configFile)) {
      account <- jsonlite::read_json(configFile)
      # Set options for current session
      options(
        shinyconnect.username = account$username,
        shinyconnect.server = account$server,
        shinyconnect.port = account$port,
        shinyconnect.keyfile = account$keyfile,
        shinyconnect.remotePath = account$remotePath,
        shinyconnect.public_base_url = account$publicBaseUrl,
        shinyconnect.reload_command = account$reloadCommand
      )
    }
  }
  
  account
}

#' Test SSH Connection
#'
#' @param server Server address
#' @param port SSH port
#' @param username SSH username
#' @param keyfile Path to SSH key file
#' @keywords internal
testConnection <- function(server, port, username, keyfile) {
  if (!requireNamespace("ssh", quietly = TRUE)) {
    cli::cli_alert_warning("Cannot test connection: 'ssh' package not installed")
    return(FALSE)
  }
  
  tryCatch({
    # Include port in host string if not default
    host <- if (port != 22) {
      paste0(username, "@", server, ":", port)
    } else {
      paste0(username, "@", server)
    }
    
    session <- ssh::ssh_connect(
      host = host,
      keyfile = keyfile,
      verbose = FALSE
    )
    ssh::ssh_disconnect(session)
    cli::cli_alert_success("SSH connection successful")
    TRUE
  }, error = function(e) {
    cli::cli_alert_danger("SSH connection failed: {e$message}")
    FALSE
  })
}
