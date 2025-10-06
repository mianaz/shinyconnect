#' Save Deployment Record
#'
#' @param appDir Directory containing the application
#' @param appName Name of the application
#' @param server Server address
#' @param username SSH username
#' @keywords internal
saveDeploymentRecord <- function(appDir, appName, server, username) {
  recordDir <- file.path(appDir, "shinyconnect")
  if (!dir.exists(recordDir)) {
    dir.create(recordDir, recursive = TRUE)
  }
  
  record <- list(
    appName = appName,
    server = server,
    username = username,
    deployedAt = Sys.time(),
    version = as.character(utils::packageVersion("shinyconnect"))
  )
  
  recordFile <- file.path(recordDir, paste0(appName, ".json"))
  jsonlite::write_json(record, recordFile, auto_unbox = TRUE, pretty = TRUE)
  
  cli::cli_alert_info("Deployment record saved to {recordFile}")
}

#' Load Deployment Record
#'
#' @param appDir Directory containing the application
#' @param appName Name of the application (optional)
#' @return List with deployment information or NULL
#' @export
loadDeploymentRecord <- function(appDir, appName = NULL) {
  recordDir <- file.path(appDir, "shinyconnect")
  
  if (!dir.exists(recordDir)) {
    return(NULL)
  }
  
  if (is.null(appName)) {
    # Find the most recent deployment
    recordFiles <- list.files(recordDir, pattern = "\\.json$", full.names = TRUE)
    if (length(recordFiles) == 0) {
      return(NULL)
    }
    
    # Get the most recently modified file
    recordFile <- recordFiles[which.max(file.mtime(recordFiles))]
  } else {
    recordFile <- file.path(recordDir, paste0(appName, ".json"))
    if (!file.exists(recordFile)) {
      return(NULL)
    }
  }
  
  jsonlite::read_json(recordFile)
}

#' List Deployments
#'
#' List all deployments for an application directory
#'
#' @param appDir Directory containing the application
#' @return Data frame with deployment information
#' @export
listDeployments <- function(appDir = ".") {
  recordDir <- file.path(appDir, "shinyconnect")
  
  if (!dir.exists(recordDir)) {
    return(data.frame(
      appName = character(),
      server = character(),
      username = character(),
      deployedAt = character(),
      stringsAsFactors = FALSE
    ))
  }
  
  recordFiles <- list.files(recordDir, pattern = "\\.json$", full.names = TRUE)
  
  if (length(recordFiles) == 0) {
    return(data.frame(
      appName = character(),
      server = character(),
      username = character(),
      deployedAt = character(),
      stringsAsFactors = FALSE
    ))
  }
  
  records <- lapply(recordFiles, jsonlite::read_json)
  
  data.frame(
    appName = vapply(records, `[[`, character(1), "appName"),
    server = vapply(records, `[[`, character(1), "server"),
    username = vapply(records, `[[`, character(1), "username"),
    deployedAt = vapply(records, function(x) as.character(x$deployedAt), character(1)),
    stringsAsFactors = FALSE
  )
}
