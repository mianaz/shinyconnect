#' Upload Bundle via SSH
#'
#' @param bundlePath Path to the bundle file
#' @param appName Name of the application
#' @param server Server address
#' @param port SSH port
#' @param username SSH username
#' @param keyfile Path to SSH key file
#' @param remotePath Base path on server
#' @keywords internal
uploadBundle <- function(bundlePath, appName, server, port, username, keyfile, remotePath) {
  # Ensure ssh package is available
  if (!requireNamespace("ssh", quietly = TRUE)) {
    stop("Package 'ssh' is required for deployment. Install it with: install.packages('ssh')")
  }
  
  # Expand keyfile path
  keyfile <- normalizePath(keyfile, mustWork = TRUE)
  
  # Create SSH session
  # Include port in host string if not default
  host <- if (port != 22) {
    paste0(username, "@", server, ":", port)
  } else {
    paste0(username, "@", server)
  }
  
  session <- tryCatch({
    ssh::ssh_connect(
      host = host,
      keyfile = keyfile,
      verbose = FALSE
    )
  }, error = function(e) {
    stop("Failed to connect via SSH: ", e$message, 
         "\nMake sure your SSH key is set up correctly and you can connect manually.")
  })
  
  on.exit(ssh::ssh_disconnect(session), add = TRUE)
  
  # Create app directory on server.
  # Try without sudo first; if not writable, attempt sudo; if still not writable, abort.
  appPath <- file.path(remotePath, appName)
  createCmd <- sprintf(
    "mkdir -p %s || true; if [ ! -w %s ]; then sudo -n mkdir -p %s && sudo -n chown -R $USER:$USER %s || true; fi",
    shQuote(appPath), shQuote(appPath), shQuote(appPath), shQuote(appPath)
  )
  ssh::ssh_exec_wait(session, command = createCmd)
  
  # Verify write access
  writableCheck <- sprintf("[ -w %s ] && echo writable || echo not_writable", shQuote(appPath))
  result <- ssh::ssh_exec_internal(session, command = writableCheck)
  status <- trimws(rawToChar(result$stdout))
  if (!identical(status, "writable")) {
    ssh::ssh_disconnect(session)
    stop(
      "Remote path is not writable: ", appPath,
      "\nEnsure the deploy user owns this directory or choose a writable 'remotePath'."
    )
  }
  
  # Upload bundle
  remoteBundlePath <- file.path("/tmp", paste0(appName, "-bundle.tar.gz"))
  ssh::scp_upload(session, bundlePath, remoteBundlePath)
  
  # Extract bundle on server
  extractCmd <- sprintf(
    "cd %s && tar -xzf %s && rm %s",
    shQuote(appPath), shQuote(remoteBundlePath), shQuote(remoteBundlePath)
  )
  ssh::ssh_exec_wait(session, command = extractCmd)
  
  cli::cli_alert_success("Bundle uploaded and extracted")
}

#' Configure Application on Server
#'
#' @param appName Name of the application
#' @param server Server address
#' @param port SSH port
#' @param username SSH username
#' @param keyfile Path to SSH key file
#' @param remotePath Base path on server
#' @keywords internal
configureApp <- function(appName, server, port, username, keyfile, remotePath, reloadCommand = NULL) {
  keyfile <- normalizePath(keyfile, mustWork = TRUE)
  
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
  
  on.exit(ssh::ssh_disconnect(session), add = TRUE)
  
  appPath <- file.path(remotePath, appName)
  
  # Set permissions (best effort; try without sudo first)
  permCmd <- sprintf("chmod -R 755 %s || sudo -n chmod -R 755 %s || true", shQuote(appPath), shQuote(appPath))
  ssh::ssh_exec_wait(session, command = permCmd)
  
  # Package installation is handled earlier via installPackagesRemote()
  
  # Reload Shiny Server (non-fatal, try provided command or sensible defaults)
  reloadCmds <- character(0)
  if (!is.null(reloadCommand) && nzchar(reloadCommand)) {
    reloadCmds <- c(reloadCmds, reloadCommand)
  } else {
    reloadCmds <- c(
      "systemctl reload shiny-server",
      "service shiny-server reload"
    )
  }
  # Try commands plain then with sudo -n
  for (cmd in reloadCmds) {
    tryPlain <- ssh::ssh_exec_wait(session, command = paste(cmd, "2>/dev/null || true"))
    if (isTRUE(tryPlain == 0)) break
    trySudo <- ssh::ssh_exec_wait(session, command = paste("sudo -n", cmd, "2>/dev/null || true"))
    if (isTRUE(trySudo == 0)) break
  }
  
  cli::cli_alert_success("Application configured on server")
}

#' Execute SSH Command
#'
#' Helper function to execute commands via SSH using processx
#'
#' @param command Command to execute
#' @param server Server address  
#' @param port SSH port
#' @param username SSH username
#' @param keyfile Path to SSH key file
#' @return Command output
#' @keywords internal
sshExec <- function(command, server, port, username, keyfile) {
  keyfile <- normalizePath(keyfile, mustWork = TRUE)
  
  sshCmd <- sprintf(
    "ssh -i %s -p %d -o StrictHostKeyChecking=no %s@%s '%s'",
    shQuote(keyfile),
    port,
    username,
    server,
    command
  )
  
  result <- processx::run(
    "sh", 
    c("-c", sshCmd),
    error_on_status = FALSE
  )
  
  if (result$status != 0) {
    stop("SSH command failed: ", result$stderr)
  }
  
  result$stdout
}
