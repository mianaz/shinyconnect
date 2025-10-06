#' Deploy an Application to Shiny Server
#'
#' Deploy a Shiny application, R Markdown document, or Plumber API
#' to a Shiny Server you control (any host you can SSH into)
#'
#' @param appDir Directory containing the application
#' @param appName Name for the application (used in URL)
#' @param appTitle Optional title for the application
#' @param forceUpdate Force update even if app exists
#' @param launch Launch browser after deployment
#' @param server Server address (hostname or IP)
#' @param port SSH port (default: 22)
#' @param username SSH username for deployment
#' @param keyfile Path to SSH private key file
#' @param remotePath Base path on server for apps (default: "/srv/shiny-server")
#' @param publicBaseUrl Optional public base URL used to build the printed app URL
#'   (e.g., "https://your.domain"). If NULL, falls back to https://<server>/.
#' @param reloadCommand Optional command to reload Shiny Server (or your process
#'   manager). If NULL, shinyconnect tries sensible defaults; failures are non-fatal.
#'
#' @export
deployApp <- function(appDir = ".",
                      appName = NULL,
                      appTitle = NULL,
                      forceUpdate = FALSE,
                      launch = TRUE,
                      server = getOption("shinyconnect.server"),
                      port = getOption("shinyconnect.port", 22),
                      username = getOption("shinyconnect.username"),
                      keyfile = getOption("shinyconnect.keyfile"),
                      remotePath = getOption("shinyconnect.remotePath", "/srv/shiny-server"),
                      publicBaseUrl = getOption("shinyconnect.public_base_url"),
                      reloadCommand = getOption("shinyconnect.reload_command")) {
  
  # Validate inputs
  if (!dir.exists(appDir)) {
    stop("appDir '", appDir, "' does not exist")
  }
  
  if (is.null(username)) {
    stop("SSH username is required. Set it with options(shinyconnect.username = 'your-username')")
  }
  if (is.null(server)) {
    stop("Server is required. Set it with options(shinyconnect.server = 'your-server') or via setAccount().")
  }
  
  # Infer app name if not provided
  if (is.null(appName)) {
    appName <- basename(normalizePath(appDir))
    appName <- gsub("[^[:alnum:]_-]", "-", appName)
  }
  
  # Check if app name is valid
  if (!grepl("^[a-zA-Z0-9_-]+$", appName)) {
    stop("appName must contain only letters, numbers, hyphens, and underscores")
  }
  
  cli::cli_h1("Deploying {appName} to Shiny Server")
  
  # Create bundle
  cli::cli_progress_step("Creating application bundle")
  bundlePath <- createBundle(appDir)
  on.exit(unlink(bundlePath), add = TRUE)
  
  # Upload bundle
  cli::cli_progress_step("Uploading bundle to server")
  uploadBundle(bundlePath, appName, server, port, username, keyfile, remotePath)
  
  # Ensure packages are installed on the server
  cli::cli_progress_step("Installing required packages on server")
  deps <- tryCatch(detectDependencies(appDir), error = function(e) character())
  installPackagesRemote(appName, deps, server, port, username, keyfile, remotePath)

  # Configure on server (permissions, reload)
  cli::cli_progress_step("Configuring application on server")
  configureApp(appName, server, port, username, keyfile, remotePath, reloadCommand = reloadCommand)
  
  # Save deployment record
  saveDeploymentRecord(appDir, appName, server, username)
  
  cli::cli_progress_done()
  
  # Construct app URL
  if (!is.null(publicBaseUrl) && nzchar(publicBaseUrl)) {
    base <- gsub("/+$", "", publicBaseUrl)
    appUrl <- paste0(base, "/", appName, "/")
  } else if (!is.null(server) && nzchar(server)) {
    appUrl <- paste0("https://", server, "/", appName, "/")
  } else {
    appUrl <- paste0("/", appName, "/")
  }
  cli::cli_alert_success("Application deployed successfully!")
  cli::cli_alert_info("URL: {.url {appUrl}}")
  
  if (launch) {
    utils::browseURL(appUrl)
  }
  
  invisible(list(
    name = appName,
    url = appUrl,
    server = server
  ))
}
