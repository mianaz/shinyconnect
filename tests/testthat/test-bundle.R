test_that("detectAppMode correctly identifies app types", {
  # Create temp directories with different file types
  
  # Shiny app
  shiny_dir <- tempfile()
  dir.create(shiny_dir)
  writeLines("# Shiny app", file.path(shiny_dir, "app.R"))
  expect_equal(detectAppMode(shiny_dir), "shiny")
  unlink(shiny_dir, recursive = TRUE)
  
  # Plumber API
  api_dir <- tempfile()
  dir.create(api_dir)
  writeLines("# Plumber API", file.path(api_dir, "plumber.R"))
  expect_equal(detectAppMode(api_dir), "api")
  unlink(api_dir, recursive = TRUE)
  
  # R Markdown
  rmd_dir <- tempfile()
  dir.create(rmd_dir)
  writeLines("---\ntitle: Test\n---", file.path(rmd_dir, "test.Rmd"))
  expect_equal(detectAppMode(rmd_dir), "rmd")
  unlink(rmd_dir, recursive = TRUE)
})

test_that("listBundleFiles excludes appropriate patterns", {
  test_dir <- tempfile()
  dir.create(test_dir)
  dir.create(file.path(test_dir, ".git"))
  dir.create(file.path(test_dir, "shinyconnect"))
  dir.create(file.path(test_dir, "www", "nested"), recursive = TRUE)
  
  writeLines("app", file.path(test_dir, "app.R"))
  writeLines("git", file.path(test_dir, ".git", "config"))
  writeLines("deploy", file.path(test_dir, "shinyconnect", "deploy.json"))
  writeLines("data", file.path(test_dir, ".RData"))
  # create nested .DS_Store and .claude dir
  writeLines("ds", file.path(test_dir, "www", "nested", ".DS_Store"))
  dir.create(file.path(test_dir, ".claude"))
  writeLines("local", file.path(test_dir, ".claude", "settings.local.json"))
  
  files <- listBundleFiles(test_dir)
  
  expect_true("app.R" %in% files)
  expect_false(any(grepl("^\\.git/", files)))
  expect_false(any(grepl("^shinyconnect/", files)))
  expect_false(".RData" %in% files)
  expect_false(any(grepl("\\.DS_Store$", files)))
  expect_false(any(grepl("^\\.claude/", files)))
  
  unlink(test_dir, recursive = TRUE)
})
