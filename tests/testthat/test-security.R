# Tests for security-related input validation

test_that("validate_ssh_inputs rejects malicious server names", {
  # Should reject shell metacharacters

  expect_error(validate_ssh_inputs(server = "example.com; rm -rf /"),
               "Invalid server address")
  expect_error(validate_ssh_inputs(server = "example.com | cat /etc/passwd"),
               "Invalid server address")
  expect_error(validate_ssh_inputs(server = "`whoami`.attacker.com"),
               "Invalid server address")
  expect_error(validate_ssh_inputs(server = "$(cat /etc/passwd)"),
               "Invalid server address")

  # Should accept valid hostnames
  expect_silent(validate_ssh_inputs(server = "example.com"))
  expect_silent(validate_ssh_inputs(server = "my-server.example.org"))
  expect_silent(validate_ssh_inputs(server = "192.168.1.1"))
  expect_silent(validate_ssh_inputs(server = "server_name"))
})

test_that("validate_ssh_inputs rejects malicious usernames", {
  # Should reject shell metacharacters
  expect_error(validate_ssh_inputs(username = "user; rm -rf /"),
               "Invalid username")
  expect_error(validate_ssh_inputs(username = "user`whoami`"),
               "Invalid username")
  expect_error(validate_ssh_inputs(username = "user$(id)"),
               "Invalid username")

  # Should accept valid usernames
  expect_silent(validate_ssh_inputs(username = "deploy"))
  expect_silent(validate_ssh_inputs(username = "shiny-user"))
  expect_silent(validate_ssh_inputs(username = "user_name"))
  expect_silent(validate_ssh_inputs(username = "ubuntu123"))
})

test_that("validate_ssh_inputs rejects invalid ports", {
  expect_error(validate_ssh_inputs(port = -1), "Invalid port")
  expect_error(validate_ssh_inputs(port = 0), "Invalid port")
  expect_error(validate_ssh_inputs(port = 65536), "Invalid port")
  expect_error(validate_ssh_inputs(port = "22"), "Invalid port")

  # Should accept valid ports
  expect_silent(validate_ssh_inputs(port = 22))
  expect_silent(validate_ssh_inputs(port = 2222))
  expect_silent(validate_ssh_inputs(port = 65535))
})

test_that("validate_ssh_inputs rejects malicious appNames", {
  expect_error(validate_ssh_inputs(appName = "app; rm -rf /"),
               "Invalid appName")
  expect_error(validate_ssh_inputs(appName = "../../../etc"),
               "Invalid appName")
  expect_error(validate_ssh_inputs(appName = "app`whoami`"),
               "Invalid appName")

  # Should accept valid app names
  expect_silent(validate_ssh_inputs(appName = "my-app"))
  expect_silent(validate_ssh_inputs(appName = "sales_dashboard"))
  expect_silent(validate_ssh_inputs(appName = "app123"))
})

test_that("validate_ssh_inputs rejects malicious remotePaths", {
  expect_error(validate_ssh_inputs(remotePath = "/srv/shiny; rm -rf /"),
               "Invalid remotePath")
  expect_error(validate_ssh_inputs(remotePath = "/srv | cat /etc/passwd"),
               "Invalid remotePath")
  expect_error(validate_ssh_inputs(remotePath = "/srv`whoami`"),
               "Invalid remotePath")
  expect_error(validate_ssh_inputs(remotePath = "/srv$(id)"),
               "Invalid remotePath")

  # Should accept valid paths
  expect_silent(validate_ssh_inputs(remotePath = "/srv/shiny-server"))
  expect_silent(validate_ssh_inputs(remotePath = "/home/user/apps"))
  expect_silent(validate_ssh_inputs(remotePath = "~/shiny-apps"))
})

test_that("validate_package_names rejects invalid package names", {
  expect_error(validate_package_names(c("ggplot2", "rm -rf /")),
               "Invalid package name")
  expect_error(validate_package_names(c("dplyr; system('whoami')")),
               "Invalid package name")
  expect_error(validate_package_names(c("123package")),
               "Invalid package name")

  # Should accept valid R package names
  expect_silent(validate_package_names(c("ggplot2", "dplyr", "shiny")))
  expect_silent(validate_package_names(c("data.table", "Rcpp")))
})

test_that("listBundleFiles excludes symlinks pointing outside app directory", {
  skip_on_os("windows")  # Symlinks work differently on Windows

  test_dir <- tempfile()
  dir.create(test_dir)

  # Create a regular file
  writeLines("app", file.path(test_dir, "app.R"))

  # Create a symlink pointing outside the app directory (to /tmp or similar)
  external_file <- tempfile()
  writeLines("external secret", external_file)
  file.symlink(external_file, file.path(test_dir, "external_link.R"))

  files <- listBundleFiles(test_dir)

  # Should include the regular file
  expect_true("app.R" %in% files)

 # Should exclude the external symlink
  expect_false("external_link.R" %in% files)

  unlink(test_dir, recursive = TRUE)
  unlink(external_file)
})

test_that("listBundleFiles excludes sensitive files by default", {
  test_dir <- tempfile()
  dir.create(test_dir)

  # Create various files including sensitive ones
  writeLines("app", file.path(test_dir, "app.R"))
  writeLines("SECRET=abc123", file.path(test_dir, ".env"))
  writeLines("SECRET=abc123", file.path(test_dir, ".env.local"))
  dir.create(file.path(test_dir, "secrets"))
  writeLines("key", file.path(test_dir, "secrets", "api_key.txt"))
  writeLines("-----BEGIN RSA PRIVATE KEY-----", file.path(test_dir, "server.pem"))
  writeLines("-----BEGIN RSA PRIVATE KEY-----", file.path(test_dir, "server.key"))
  writeLines("{}", file.path(test_dir, "credentials.json"))

  files <- listBundleFiles(test_dir)

  # Should include app.R
  expect_true("app.R" %in% files)

  # Should exclude sensitive files
  expect_false(".env" %in% files)
  expect_false(".env.local" %in% files)
  expect_false(any(grepl("secrets/", files)))
  expect_false(any(grepl("\\.pem$", files)))
  expect_false(any(grepl("\\.key$", files)))
  expect_false(any(grepl("credentials\\.json$", files)))

  unlink(test_dir, recursive = TRUE)
})

test_that("setAccount rejects invalid inputs", {
  # Invalid username
  expect_error(
    setAccount(username = "user; rm -rf /", server = "example.com"),
    "Invalid username"
  )

  # Invalid server
  expect_error(
    setAccount(username = "deploy", server = "example.com; whoami"),
    "Invalid server address"
  )

  # Invalid port
  expect_error(
    setAccount(username = "deploy", server = "example.com", port = -1),
    "Invalid port"
  )

  # Invalid remotePath
  expect_error(
    setAccount(username = "deploy", server = "example.com",
               remotePath = "/srv; rm -rf /"),
    "Invalid remotePath"
  )

  # Invalid publicBaseUrl
  expect_error(
    setAccount(username = "deploy", server = "example.com",
               publicBaseUrl = "javascript:alert(1)"),
    "Invalid publicBaseUrl"
  )

  # Invalid reloadCommand
  expect_error(
    setAccount(username = "deploy", server = "example.com",
               reloadCommand = "rm -rf /"),
    "Invalid reloadCommand"
  )
})
