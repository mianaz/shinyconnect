# shinyconnect

[![R Package](https://img.shields.io/badge/R%20Package-v0.1.0-blue)](https://www.r-project.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

Deploy Shiny applications, R Markdown documents, and Plumber APIs to remote servers running Shiny Server via SSH.

## Features

- **SSH-based deployment** - Direct deployment to any server with Shiny Server
- **Automatic dependency detection** - Scans R/Rmd files for package requirements
- **Multiple package strategies** - Support for renv, auto-detection, or server-wide packages
- **No sudo required** - Works with user-writable directories
- **Deployment tracking** - Maintains deployment history and metadata
- **Account management** - Store multiple server configurations

## Installation

```r
# Install required packages
install.packages(c("ssh", "cli", "jsonlite", "processx", "rappdirs"))

# Install from GitHub
remotes::install_github("mianaz/shinyconnect")

# For development
devtools::install_local("/path/to/shinyconnect")
```

## Try the Demo

### Docker Demo (Complete End-to-End Workflow)

Experience the full deployment workflow with a local Shiny Server running in Docker:

```bash
# Navigate to the demo directory
cd inst/docker-demo

# Setup and start the demo server
./setup.sh
docker-compose up -d
```

```r
# Deploy the example app
library(shinyconnect)
source(system.file("docker-demo/demo.R", package = "shinyconnect"))

# View deployed app at: http://localhost:3838/hello-shiny/
```

See [inst/docker-demo/README.md](inst/docker-demo/README.md) for detailed instructions.

### Standalone Example

Run the example app locally without deployment:

```r
library(shinyconnect)
example_path <- system.file("examples/hello-shiny", package = "shinyconnect")
shiny::runApp(example_path)
```

### Tutorial

View the comprehensive getting-started vignette:

```r
vignette("getting-started", package = "shinyconnect")
```

## Quick Start

### 1. Configure Server Account

```r
library(shinyconnect)

# Basic configuration
setAccount(
  name = "myserver",
  username = "deploy",
  server = "example.com",
  keyfile = "~/.ssh/id_rsa",
  remotePath = "/srv/shiny-server"
)

# With custom options
setAccount(
  name = "production",
  username = "ubuntu",
  server = "prod.example.com",
  keyfile = "~/.ssh/prod_key",
  remotePath = "/srv/shiny-server",
  port = 22,
  publicBaseUrl = "https://apps.example.com",
  reloadCommand = "sudo systemctl reload shiny-server"
)
```

### 2. Deploy Your App

```r
# Deploy from current directory
deployApp()

# Deploy with specific name
deployApp(appName = "my-dashboard")

# Deploy from another directory
deployApp(
  appDir = "path/to/app",
  appName = "sales-dashboard",
  account = "production"
)
```

## Server Requirements

Your remote server needs:
- **Shiny Server** (open-source or professional)
- **R** installed (matching your local major version recommended)
- **SSH access** with key authentication
- **Write permissions** to the deployment directory

See [SERVER_SETUP.md](SERVER_SETUP.md) for detailed server configuration.

## Package Management Strategies

### 1. Auto-detection (Default)
Automatically detects and installs required packages:
```r
deployApp(appDir = "myapp")
```

### 2. Using renv for Reproducibility
```r
# In your app directory
renv::init()
renv::snapshot()

# Deploy - will use renv.lock automatically
deployApp()
```

### 3. Server-wide Packages
Pre-install common packages on the server:
```bash
# On your server
sudo R -e "install.packages(c('shiny', 'ggplot2', 'dplyr', 'tidyr', 'plotly'))"
```

See [PACKAGE_MANAGEMENT.md](PACKAGE_MANAGEMENT.md) for detailed strategies.

## Advanced Usage

### Multiple Server Management

```r
# List configured accounts
getAccount()

# Deploy to specific account
deployApp(account = "staging")
deployApp(account = "production")
```

### View Deployment History

```r
# List all deployments
listDeployments()

# Get specific deployment details
deployment <- loadDeploymentRecord("myapp")
print(deployment$timestamp)
print(deployment$account)
```

### Custom App Detection

```r
# Manually specify dependencies
deps <- detectDependencies(appDir = "myapp", useRenv = FALSE)
print(deps)
```

## Working Without Sudo

shinyconnect is designed to work without sudo privileges:

1. **User-owned directories**: Deploy to directories you own (e.g., `~/shiny-apps`)
2. **Write permission check**: Automatically verifies write access before deployment
3. **Fallback handling**: Attempts `sudo -n` if needed, with clear error messages
4. **Flexible reload**: Optional server reload command

## Troubleshooting

### SSH Connection Issues
```r
# Test SSH connection
system("ssh -i ~/.ssh/id_rsa user@server 'echo Connected'")

# Verify key permissions
system("chmod 600 ~/.ssh/id_rsa")

# Check SSH config
cat ~/.ssh/config
```

### Package Installation Failures
```r
# List installed packages on server
system("ssh user@server 'R -e \"installed.packages()[,\\\"Package\\\"]\"'")

# Install missing system libraries (on server)
# For Ubuntu/Debian:
sudo apt-get install libcurl4-openssl-dev libssl-dev libxml2-dev

# For RHEL/CentOS:
sudo yum install libcurl-devel openssl-devel libxml2-devel
```

### Permission Errors
```bash
# On server: check directory ownership
ls -la /srv/shiny-server/

# Fix ownership (if you have sudo)
sudo chown -R $USER:$USER /srv/shiny-server/myapp

# Alternative: use user directory
mkdir ~/shiny-apps
# Configure Shiny Server to serve from ~/shiny-apps
```

### App Not Loading
```bash
# Check Shiny Server logs
sudo journalctl -u shiny-server -n 50
# or
cat /var/log/shiny-server/*.log

# Check app-specific logs
ls -la /srv/shiny-server/myapp/
cat /srv/shiny-server/myapp/app.log
```

## Comparison with rsconnect

| Feature | shinyconnect | rsconnect |
|---------|--------------|-----------|
| **Deployment method** | SSH | API-based |
| **Target servers** | Any Shiny Server | RStudio Connect, shinyapps.io |
| **Authentication** | SSH keys | API tokens |
| **Package handling** | Server-side install | Bundled metadata |
| **Bundle size** | Smaller (code only) | Larger (with package info) |
| **Server control** | Direct (via SSH) | Managed service |
| **Cost** | Free (self-hosted) | Varies by service |

## Future Roadmap

Planned enhancements (see `future-enhancements/` directory):
- Interactive password authentication
- Standalone bundle export for manual deployment
- Web-based management portal
- Enhanced package source support (GitHub, GitLab, Bioconductor)
- Deployment rollback functionality

## Security Considerations

`shinyconnect` implements several security measures to protect your deployments:

### Input Validation
All user inputs (server addresses, usernames, app names, paths) are validated to prevent command injection attacks. Invalid characters are rejected with clear error messages.

### Secure Credential Storage
- Configuration files are stored with restricted permissions (0600 - user read/write only)
- Config directory is created with 0700 permissions
- SSH key paths are validated before use

### SSH Security
- Uses the `ssh` R package for secure connections (not shell commands)
- Supports key-based authentication only (no password storage)
- Host key verification is enabled by default

### Reload Command Restrictions
Custom `reloadCommand` values are validated to only allow standard systemd/sysvinit commands for reloading shiny-server, preventing arbitrary command execution.

### Best Practices
1. **Use dedicated SSH keys** for deployment (not your personal key)
2. **Restrict SSH user permissions** on the server to only necessary directories
3. **Use a non-root user** for deployments
4. **Keep SSH keys secure** with proper file permissions (0600)
5. **Review deployed app code** before deployment to production

### Reporting Security Issues
If you discover a security vulnerability, please report it privately via GitHub Security Advisories rather than public issues.

## Contributing

We welcome contributions! Please:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

MIT License - see [LICENSE](LICENSE) file for details.

## Support

- **Documentation**:
  - `vignette("getting-started")` - Complete deployment workflow tutorial
  - `vignette("non-sudo-deploy")` - Deploying without sudo privileges
  - Package help files (`?deployApp`, `?setAccount`, etc.)
- **Demo App**: `system.file("examples/hello-shiny", package = "shinyconnect")`
- **Issues**: Report bugs on GitHub Issues
- **Questions**: Open a discussion on GitHub Discussions

## Acknowledgments

- Inspired by [rsconnect](https://github.com/rstudio/rsconnect) by RStudio
- Built on the [ssh](https://github.com/jeroen/ssh) package by Jeroen Ooms
