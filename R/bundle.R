#' Create Application Bundle
#'
#' Creates a tar.gz bundle of the application directory
#'
#' @param appDir Directory containing the application
#' @param includeDependencies Whether to detect and include package dependencies
#' @return Path to the created bundle file
#' @keywords internal
createBundle <- function(appDir, includeDependencies = TRUE) {
  # Get list of files to bundle
  files <- listBundleFiles(appDir)

  if (length(files) == 0) {
    stop("No files found to bundle in ", appDir)
  }

  # Warn about potentially sensitive files that will be included
  warnSensitiveFiles(files)
  
  # Create temp directory for bundle
  bundleDir <- tempfile("bio-bundle-")
  dir.create(bundleDir)
  
  # Copy files to bundle directory
  for (file in files) {
    from <- file.path(appDir, file)
    to <- file.path(bundleDir, file)
    
    dir.create(dirname(to), showWarnings = FALSE, recursive = TRUE)
    file.copy(from, to, recursive = FALSE)
  }
  
  # Detect and include dependencies
  dependencies <- NULL
  if (includeDependencies) {
    dependencies <- detectDependencies(appDir)
    if (length(dependencies) > 0) {
      # Create package installation script (writes to bundleDir as side effect)
      writePackageScript(dependencies, bundleDir,
                         useRenv = file.exists(file.path(appDir, "renv.lock")))
    }
  }
  
  # Create manifest.json with metadata
  manifest <- list(
    version = 1,
    locale = Sys.getlocale(),
    platform = paste0(R.version$major, ".", R.version$minor),
    metadata = list(
      appmode = detectAppMode(appDir),
      entrypoint = detectEntrypoint(appDir),
      primary_rmd = NULL,
      primary_html = NULL,
      content_category = NULL,
      has_parameters = FALSE
    ),
    packages = createPackageManifest(dependencies),
    files = lapply(files, function(f) {
      list(
        checksum = digest::digest(file = file.path(appDir, f), algo = "md5"),
        name = f,
        size = file.size(file.path(appDir, f))
      )
    })
  )
  
  jsonlite::write_json(manifest, file.path(bundleDir, "manifest.json"), auto_unbox = TRUE)
  
  # Create tar.gz bundle
  bundlePath <- tempfile(fileext = ".tar.gz")
  withr::with_dir(bundleDir, {
    utils::tar(bundlePath, files = ".", compression = "gzip", tar = "internal")
  })
  
  unlink(bundleDir, recursive = TRUE)
  
  return(bundlePath)
}

#' List Files to Bundle
#'
#' @param appDir Directory containing the application
#' @return Character vector of relative file paths
#' @keywords internal
listBundleFiles <- function(appDir) {
  # Normalize the app directory path for security checks
 appDir <- normalizePath(appDir, mustWork = TRUE)

  # Get all files
  allFiles <- list.files(appDir, recursive = TRUE, all.files = TRUE, no.. = TRUE)

  # Security: Filter out symlinks that could point outside the app directory
  # This prevents path traversal attacks via malicious symlinks
  safePaths <- vapply(allFiles, function(f) {
    fullPath <- file.path(appDir, f)
    # Check if it's a symlink
    if (isTRUE(nzchar(Sys.readlink(fullPath)))) {
      # Resolve the symlink and check if it's within appDir
      resolved <- tryCatch(normalizePath(fullPath, mustWork = TRUE), error = function(e) NA)
      if (is.na(resolved) || !startsWith(resolved, appDir)) {
        return(FALSE)  # Symlink points outside app directory
      }
    }
    TRUE
  }, logical(1))
  allFiles <- allFiles[safePaths]
  
  # Exclude patterns - includes security-sensitive files

  excludePatterns <- c(
    # Version control and IDE
    "^\\.git/",
    "^\\.Rproj\\.user/",
    "^\\.Rhistory$",
    "^\\.RData$",
    "(^|/)\\.DS_Store$",
    "^\\.claude/",
    "^.*\\.Rproj$",
    # Deployment metadata
    "^rsconnect/",
    "^shinyconnect/",
    "^packrat/",
    "^renv/",
    # Security-sensitive files - prevent accidental credential exposure
    "^\\.env$",
    "^\\.env\\.",        # .env.local, .env.production, etc.
    "(^|/)secrets?/",    # secrets/ or secret/ directories
    "(^|/)credentials?/", # credentials/ directories
    "\\.pem$",           # SSL/SSH private keys
    "\\.key$",           # Private keys
    "(^|/)id_rsa",       # SSH private keys
    "(^|/)id_ed25519",   # SSH private keys
    "(^|/)\\.htpasswd$", # Apache password files
    "(^|/)\\.netrc$",    # Network credentials
    "credentials\\.json$", # GCP/API credentials
    "service[_-]?account.*\\.json$", # Service account keys
    "\\.pfx$",           # Certificate files
    "\\.p12$"            # Certificate files
  )
  
  # Check for .rscignore or .mianaignore
  ignoreFile <- file.path(appDir, ".bioignore")
  if (!file.exists(ignoreFile)) {
    ignoreFile <- file.path(appDir, ".rscignore")
  }
  
  if (file.exists(ignoreFile)) {
    customPatterns <- readLines(ignoreFile)
    customPatterns <- customPatterns[!grepl("^#", customPatterns) & nzchar(customPatterns)]
    excludePatterns <- c(excludePatterns, customPatterns)
  }
  
  # Filter files
  keep <- rep(TRUE, length(allFiles))
  for (pattern in excludePatterns) {
    keep <- keep & !grepl(pattern, allFiles)
  }
  
  allFiles[keep]
}

#' Detect Application Mode
#'
#' @param appDir Directory containing the application
#' @return String indicating app mode
#' @keywords internal
detectAppMode <- function(appDir) {
  files <- list.files(appDir)
  
  if (any(c("app.R", "server.R", "ui.R") %in% files)) {
    return("shiny")
  } else if (any(grepl("^plumber\\.R$|^entrypoint\\.R$", files))) {
    return("api")
  } else if (any(grepl("\\.Rmd$", files))) {
    return("rmd")
  } else if (any(grepl("\\.qmd$", files))) {
    return("quarto")
  } else {
    return("static")
  }
}

#' Detect Entry Point
#'
#' @param appDir Directory containing the application
#' @return String indicating the main file
#' @keywords internal
detectEntrypoint <- function(appDir) {
  files <- list.files(appDir)
  
  if ("app.R" %in% files) {
    return("app.R")
  } else if ("server.R" %in% files) {
    return("server.R")
  } else if ("plumber.R" %in% files) {
    return("plumber.R")
  } else if ("entrypoint.R" %in% files) {
    return("entrypoint.R")
  } else {
    rmdFiles <- files[grepl("\\.Rmd$", files)]
    if (length(rmdFiles) > 0) {
      return(rmdFiles[1])
    }
    qmdFiles <- files[grepl("\\.qmd$", files)]
    if (length(qmdFiles) > 0) {
      return(qmdFiles[1])
    }
  }
  
  return(NULL)
}

#' Create Package Manifest
#'
#' Creates detailed package information for manifest.json
#'
#' @param packages Character vector of package names
#' @return List of package information
#' @keywords internal
createPackageManifest <- function(packages) {
  if (is.null(packages) || length(packages) == 0) {
    return(list())
  }
  
  pkgList <- list()
  
  for (pkg in packages) {
    # Check if package is installed
    if (requireNamespace(pkg, quietly = TRUE)) {
      pkgDesc <- tryCatch({
        utils::packageDescription(pkg)
      }, error = function(e) {
        list(Package = pkg, Version = "Unknown")
      })
      
      # Get repository info
      repo <- "CRAN"  # Default to CRAN
      if (!is.null(pkgDesc$Repository)) {
        repo <- pkgDesc$Repository
      }
      
      pkgList[[pkg]] <- list(
        Source = repo,
        Repository = "https://cran.rstudio.com",
        description = list(
          Package = pkg,
          Version = if (!is.null(pkgDesc$Version)) pkgDesc$Version else "Unknown",
          Title = if (!is.null(pkgDesc$Title)) pkgDesc$Title else "",
          Description = if (!is.null(pkgDesc$Description)) pkgDesc$Description else ""
        )
      )
    } else {
      # Package not installed locally, still include it
      pkgList[[pkg]] <- list(
        Source = "CRAN",
        Repository = "https://cran.rstudio.com",
        description = list(
          Package = pkg,
          Version = "Latest",
          Title = "",
          Description = "Package to be installed from CRAN"
        )
      )
    }
  }
  
  return(pkgList)
}

#' Warn About Potentially Sensitive Files
#'
#' Checks the file list for patterns that might indicate sensitive content
#' and warns the user before deployment.
#'
#' @param files Character vector of file paths to check
#' @keywords internal
warnSensitiveFiles <- function(files) {
  # Patterns that might indicate sensitive content even if not auto-excluded
  sensitivePatterns <- c(
    "password",
    "secret",
    "token",
    "api[_-]?key",
    "private",
    "\\.key$",
    "\\.pem$",
    "config\\.json$",  # May contain credentials
    "settings\\.json$" # May contain credentials
  )

  suspicious <- character(0)
  for (pattern in sensitivePatterns) {
    matches <- files[grepl(pattern, files, ignore.case = TRUE)]
    suspicious <- c(suspicious, matches)
  }

  suspicious <- unique(suspicious)

  if (length(suspicious) > 0) {
    cli::cli_alert_warning("The following files may contain sensitive information:")
    for (f in suspicious) {
      cli::cli_alert_info("  - {f}")
    }
    cli::cli_alert_info("Review these files before deployment. Use .bioignore or .rscignore to exclude them.")
  }

  invisible(NULL)
}
