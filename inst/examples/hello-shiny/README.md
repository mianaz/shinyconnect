# Hello Shiny - Deployment Demo

A simple Shiny application demonstrating `shinyconnect` deployment workflow.

## Features

- Interactive histogram with adjustable bin size
- Color customization
- Summary statistics display
- Uses `ggplot2` for visualization (demonstrates automatic dependency detection)

## Dependencies

- shiny
- ggplot2

These will be automatically detected and installed on the remote server when deploying with `shinyconnect`.

## Deploy This App

```r
library(shinyconnect)

# Configure your server (one-time setup)
setAccount(
  name = "myserver",
  username = "deploy",
  server = "example.com",
  keyfile = "~/.ssh/id_rsa",
  remotePath = "/srv/shiny-server"
)

# Deploy the example app
example_path <- system.file("examples/hello-shiny", package = "shinyconnect")
deployApp(appDir = example_path, appName = "hello-shiny")
```

## Run Locally

```r
library(shiny)
runApp("inst/examples/hello-shiny")
```
