# shinyconnect Docker Demo Script
# Run this after starting the Docker container

library(shinyconnect)

# Get the demo directory path
demo_dir <- system.file("docker-demo", package = "shinyconnect")

cat("====================================\n")
cat("shinyconnect Docker Demo\n")
cat("====================================\n\n")

# Step 1: Configure the account
cat("Step 1: Configuring connection to Docker server...\n")
setAccount(
  name = "docker-demo",
  username = "deploy",
  server = "localhost",
  keyfile = file.path(demo_dir, "ssh-keys/demo_key"),
  remotePath = "/srv/shiny-server",
  port = 2222,
  publicBaseUrl = "http://localhost:3838"
)
cat("✓ Account configured\n\n")

# Step 2: Verify the account
cat("Step 2: Verifying account configuration...\n")
account <- getAccount("docker-demo")
print(account)
cat("\n")

# Step 3: Deploy the example app
cat("Step 3: Deploying example app...\n")
example_path <- system.file("examples/hello-shiny", package = "shinyconnect")

if (example_path == "") {
  stop("Example app not found. Make sure shinyconnect is properly installed.")
}

deployApp(
  appDir = example_path,
  appName = "hello-shiny",
  account = "docker-demo"
)

cat("\n====================================\n")
cat("Deployment Complete!\n")
cat("====================================\n\n")
cat("Open your browser to:\n")
cat("  http://localhost:3838/hello-shiny/\n\n")
cat("To deploy your own app:\n")
cat('  deployApp(\n')
cat('    appDir = "path/to/your/app",\n')
cat('    appName = "my-app",\n')
cat('    account = "docker-demo"\n')
cat('  )\n\n')
