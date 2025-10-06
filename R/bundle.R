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
      # Create package installation script
      scriptPath <- writePackageScript(dependencies, bundleDir, 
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
  # Get all files
  allFiles <- list.files(appDir, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  
  # Exclude patterns
  excludePatterns <- c(
    "^\\.git/",
    "^\\.Rproj\\.user/",
    "^\\.Rhistory$",
    "^\\.RData$",
    "(^|/)\\.DS_Store$",
    "^\\.claude/",
    "^rsconnect/",
    "^shinyconnect/",
    "^packrat/",
    "^renv/",
    "^.*\\.Rproj$"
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
