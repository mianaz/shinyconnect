#' Package Management for Deployed Apps
#'
#' Functions to handle R package dependencies for deployed applications
#'
#' @name packageManagement
NULL

#' Detect Package Dependencies
#'
#' Detects R packages used in an application directory
#'
#' @param appDir Directory containing the application
#' @param useRenv If TRUE and renv.lock exists, use it for dependencies
#' @return Character vector of package names
#' @export
detectDependencies <- function(appDir, useRenv = TRUE) {
  packages <- character()
  
  # Check for renv.lock first
  if (useRenv) {
    renvLock <- file.path(appDir, "renv.lock")
    if (file.exists(renvLock)) {
      cli::cli_alert_info("Using renv.lock for dependencies")
      lockfile <- jsonlite::read_json(renvLock)
      packages <- names(lockfile$Packages)
      return(packages)
    }
  }
  
  # Check for DESCRIPTION file (common in some Shiny apps)
  descFile <- file.path(appDir, "DESCRIPTION")
  if (file.exists(descFile)) {
    desc <- read.dcf(descFile)
    if ("Imports" %in% colnames(desc)) {
      imports <- strsplit(gsub("\\s", "", desc[, "Imports"]), ",")[[1]]
      packages <- c(packages, imports)
    }
  }
  
  # Parse R files for library/require calls
  rFiles <- list.files(appDir, pattern = "\\.[Rr]$", recursive = TRUE, full.names = TRUE)
  rmdFiles <- list.files(appDir, pattern = "\\.Rmd$", recursive = TRUE, full.names = TRUE)
  allFiles <- c(rFiles, rmdFiles)
  
  for (file in allFiles) {
    content <- readLines(file, warn = FALSE)
    
    # Match library(), require(), requireNamespace() calls
    libMatches <- grep("^\\s*(library|require|requireNamespace)\\s*\\(", content, value = TRUE)
    for (match in libMatches) {
      # Extract package name
      pkgName <- gsub(".*\\(([\"']?)([^\"',\\)]+).*", "\\2", match)
      pkgName <- trimws(pkgName)
      if (nchar(pkgName) > 0 && !pkgName %in% c("library", "require")) {
        packages <- c(packages, pkgName)
      }
    }
    
    # Match package::function calls
    pkgCalls <- gregexpr("[a-zA-Z][a-zA-Z0-9.]*::", content)
    for (i in seq_along(content)) {
      if (pkgCalls[[i]][1] != -1) {
        for (j in seq_along(pkgCalls[[i]])) {
          start <- pkgCalls[[i]][j]
          end <- start + attr(pkgCalls[[i]], "match.length")[j] - 3
          pkg <- substr(content[i], start, end)
          if (nchar(pkg) > 0) {
            packages <- c(packages, pkg)
          }
        }
      }
    }
  }
  
  # Remove duplicates and base packages
  packages <- unique(packages)
  basePackages <- c("base", "compiler", "datasets", "graphics", "grDevices", 
                    "grid", "methods", "parallel", "splines", "stats", 
                    "stats4", "tcltk", "tools", "utils")
  packages <- packages[!packages %in% basePackages]
  
  return(sort(packages))
}

#' Write Package Installation Script
#'
#' Creates a script to install required packages on the server
#'
#' @param packages Character vector of package names
#' @param appDir Directory containing the application
#' @param useRenv Whether to create an renv-based installation
#' @keywords internal
writePackageScript <- function(packages, appDir, useRenv = FALSE) {
  if (length(packages) == 0) {
    return(invisible())
  }
  
  if (useRenv && file.exists(file.path(appDir, "renv.lock"))) {
    # Copy renv.lock file - it will be uploaded with the bundle
    cli::cli_alert_info("renv.lock will be included in deployment")
    
    # Create install script for renv
    script <- c(
      "#!/usr/bin/env Rscript",
      "# Install packages using renv",
      "if (!requireNamespace('renv', quietly = TRUE)) {",
      "  install.packages('renv', repos = 'https://cran.r-project.org')",
      "}",
      "renv::restore()",
      ""
    )
  } else {
    # Create standard install script
    script <- c(
      "#!/usr/bin/env Rscript",
      "# Install required packages",
      "repos <- 'https://cran.r-project.org'",
      "",
      "packages <- c(",
      paste0("  '", packages, "'", c(rep(",", length(packages) - 1), "")),
      ")",
      "",
      "# Check and install missing packages",
      "installed <- installed.packages()[, 'Package']",
      "missing <- packages[!packages %in% installed]",
      "",
      "if (length(missing) > 0) {",
      "  cat('Installing missing packages:', paste(missing, collapse = ', '), '\\n')",
      "  install.packages(missing, repos = repos)",
      "} else {",
      "  cat('All required packages are already installed\\n')",
      "}",
      ""
    )
  }
  
  scriptPath <- file.path(appDir, ".shinyconnect-install.R")
  writeLines(script, scriptPath)
  cli::cli_alert_success("Package installation script created")
  
  return(scriptPath)
}

#' Install Packages on Server
#'
#' Installs required packages on the remote server
#'
#' @param appName Name of the application
#' @param packages Character vector of package names
#' @param server Server address
#' @param port SSH port
#' @param username SSH username
#' @param keyfile Path to SSH key file
#' @param remotePath Base path on server
#' @keywords internal
installPackagesRemote <- function(appName, packages, server, port, username, keyfile, remotePath) {
  if (length(packages) == 0) {
    cli::cli_alert_info("No additional packages to install")
    return(invisible())
  }

  # Validate inputs to prevent injection attacks
  if (!is.character(server) || length(server) != 1 || !grepl("^[a-zA-Z0-9._-]+$", server)) {
    stop("Invalid server address: must contain only alphanumeric characters, dots, hyphens, and underscores")
  }
  if (!is.character(username) || length(username) != 1 || !grepl("^[a-zA-Z0-9_-]+$", username)) {
    stop("Invalid username: must contain only alphanumeric characters, hyphens, and underscores")
  }
  if (!is.numeric(port) || port < 1 || port > 65535) {
    stop("Invalid port: must be a number between 1 and 65535")
  }
  if (!is.character(appName) || length(appName) != 1 || !grepl("^[a-zA-Z0-9_-]+$", appName)) {
    stop("Invalid appName: must contain only alphanumeric characters, hyphens, and underscores")
  }
  if (!is.character(remotePath) || length(remotePath) != 1 || grepl("[;|&`$]", remotePath)) {
    stop("Invalid remotePath: contains forbidden shell characters")
  }
  # Validate package names - only allow valid R package name characters
  for (pkg in packages) {
    if (!grepl("^[a-zA-Z][a-zA-Z0-9.]*$", pkg)) {
      stop("Invalid package name '", pkg, "': R package names must start with a letter and contain only letters, numbers, and dots")
    }
  }

  cli::cli_progress_step("Installing {length(packages)} package{?s} on server")

  keyfile <- normalizePath(keyfile, mustWork = TRUE)
  
  session <- ssh::ssh_connect(
    host = paste0(username, "@", server),
    port = port,
    keyfile = keyfile,
    verbose = FALSE
  )
  
  on.exit(ssh::ssh_disconnect(session), add = TRUE)
  
  appPath <- file.path(remotePath, appName)
  
  # Check if install script exists
  scriptPath <- file.path(appPath, ".shinyconnect-install.R")
  checkScript <- paste("test -f", scriptPath, "&& echo 'exists' || echo 'missing'")
  result <- ssh::ssh_exec_internal(session, command = checkScript)
  
  if (trimws(rawToChar(result$stdout)) == "exists") {
    # Run the installation script
    installCmd <- paste("cd", appPath, "&& Rscript .shinyconnect-install.R")
    
    # Run with timeout (installations can take a while)
    result <- ssh::ssh_exec_wait(session, command = installCmd, std_out = function(x) {
      cat(rawToChar(x))
    })
    
    if (result == 0) {
      cli::cli_alert_success("Packages installed successfully")
    } else {
      stop("Package installation script failed on server. Please check server logs and connectivity.")
    }
  } else {
    # Fallback: Install packages directly
    pkgList <- paste0("'", packages, "'", collapse = ", ")
    installCmd <- sprintf(
      "Rscript -e \"install.packages(c(%s), repos='https://cran.r-project.org')\"",
      pkgList
    )
    
    res <- ssh::ssh_exec_wait(session, command = installCmd)
    if (res == 0) {
      cli::cli_alert_success("Packages installed successfully")
    } else {
      stop("Package installation failed on server. Please check server logs and connectivity.")
    }
  }
  
  cli::cli_progress_done()
}

#' Strategy for Package Management
#'
#' @description
#' The shinyconnect package supports multiple strategies for managing R packages:
#' 
#' 1. **Server-wide installation** (Recommended for production):
#'    - Install commonly used packages globally on the server
#'    - Reduces deployment time and disk usage
#'    - Apps share the same package versions
#'    
#' 2. **App-specific with renv** (Best for reproducibility):
#'    - Each app has its own renv.lock file
#'    - Packages are installed in app-specific libraries
#'    - Ensures exact reproducibility
#'    
#' 3. **Auto-detection** (Default, convenient):
#'    - Automatically detects packages used in the app
#'    - Installs missing packages on deployment
#'    - Good balance of convenience and reliability
#'
#' @examples
#' \dontrun{
#' # Method 1: Server-wide packages (run once on server)
#' # SSH to server and run:
#' # sudo R -e "install.packages(c('shiny', 'ggplot2', 'dplyr', ...))"
#' 
#' # Method 2: Using renv (in your app directory)
#' renv::init()
#' # Install your packages
#' renv::snapshot()
#' # Deploy - renv.lock will be used automatically
#' deployApp()
#' 
#' # Method 3: Auto-detection (default)
#' deployApp()  # Packages detected and installed automatically
#' }
#' @name package-strategy
NULL
