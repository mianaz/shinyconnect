#' shinyconnect: Deploy R Applications to Shiny Server
#'
#' The shinyconnect package provides functions to deploy Shiny applications,
#' R Markdown documents, and Plumber APIs to your Shiny Server via SSH.
#'
#' @docType package
#' @name shinyconnect
#' @import cli
#' @import jsonlite
#' @importFrom utils tar packageVersion
#' @importFrom tools file_ext
NULL

.onLoad <- function(libname, pkgname) {
  # Load saved configuration if it exists
  tryCatch({
    configFile <- file.path(get_config_dir(), "config.json")
    if (file.exists(configFile)) {
      config <- jsonlite::read_json(configFile)
      options(
        shinyconnect.username = config$username,
        shinyconnect.server = config$server,
        shinyconnect.port = config$port,
        shinyconnect.keyfile = config$keyfile,
        shinyconnect.remotePath = config$remotePath,
        shinyconnect.public_base_url = config$publicBaseUrl,
        shinyconnect.reload_command = config$reloadCommand
      )
    }
  }, error = function(e) {
    # Silently ignore errors loading config
  })
}
