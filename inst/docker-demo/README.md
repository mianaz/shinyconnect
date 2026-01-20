# shinyconnect Docker Demo

This directory contains a complete, working demo of `shinyconnect` using Docker. You'll deploy a real Shiny app to a local Shiny Server running in Docker via SSH.

## What This Demo Does

1. Runs Shiny Server in a Docker container
2. Configures SSH access (like a real remote server)
3. Deploys the example app using `shinyconnect`
4. Shows the deployed app running in your browser

## Prerequisites

- Docker and Docker Compose installed
- R with `shinyconnect` package installed
- macOS, Linux, or Windows with WSL2

## Quick Start

### 1. Setup the Demo Environment

```bash
cd inst/docker-demo

# Generate SSH keys and setup
chmod +x setup.sh
./setup.sh

# Start the demo server
docker-compose up -d

# Wait for services to start (about 10 seconds)
sleep 10
```

### 2. Deploy from R

```r
library(shinyconnect)

# Get the path to the demo directory
demo_dir <- system.file("docker-demo", package = "shinyconnect")

# Configure connection to local Docker server
setAccount(
  name = "docker-demo",
  username = "deploy",
  server = "localhost",
  keyfile = file.path(demo_dir, "ssh-keys/demo_key"),
  remotePath = "/srv/shiny-server",
  port = 2222,
  publicBaseUrl = "http://localhost:3838"
)

# Deploy the example app
example_path <- system.file("examples/hello-shiny", package = "shinyconnect")
deployApp(
  appDir = example_path,
  appName = "hello-shiny",
  account = "docker-demo"
)
```

### 3. View Your Deployed App

Open your browser to: **http://localhost:3838/hello-shiny/**

You should see the deployed Shiny application!

## Complete Walkthrough

### Step 1: Start the Server

```bash
cd inst/docker-demo
./setup.sh
docker-compose up -d
```

This creates:
- A Docker container with Shiny Server
- SSH server configured for key-based authentication
- A `deploy` user with appropriate permissions

### Step 2: Verify the Server is Running

```bash
# Check container status
docker-compose ps

# Check Shiny Server is accessible
curl http://localhost:3838

# Test SSH connection
ssh -i ssh-keys/demo_key -p 2222 deploy@localhost 'echo "SSH works!"'
```

### Step 3: Deploy Using shinyconnect

Run the R script:

```r
source(system.file("docker-demo/demo.R", package = "shinyconnect"))
```

Or follow the manual steps in **Quick Start** section above.

### Step 4: Deploy Your Own App

Once the demo works, try deploying your own app:

```r
deployApp(
  appDir = "path/to/your/app",
  appName = "my-awesome-app",
  account = "docker-demo"
)

# Then visit: http://localhost:3838/my-awesome-app/
```

## What's Happening Behind the Scenes

When you run `deployApp()`:

1. **Bundle Creation**: Your app files are packaged
2. **Dependency Detection**: R packages used in your app are identified
3. **SSH Upload**: Bundle is transferred to the container via SSH
4. **Package Installation**: Missing packages are installed in the container
5. **App Deployment**: Files are extracted to `/srv/shiny-server/your-app-name/`
6. **Server Reload**: Shiny Server picks up the new app

You can watch this happen:

```bash
# Follow Shiny Server logs
docker-compose logs -f

# Or exec into the container
docker-compose exec shiny-server bash
ls -la /srv/shiny-server/
```

## Troubleshooting

### SSH Connection Failed

```bash
# Verify SSH service is running
docker-compose exec shiny-server service ssh status

# Check SSH key permissions
ls -la ssh-keys/
chmod 600 ssh-keys/demo_key
```

### App Not Showing Up

```bash
# Check if files were deployed
docker-compose exec shiny-server ls -la /srv/shiny-server/hello-shiny/

# Check Shiny Server logs
docker-compose logs shiny-server

# Restart Shiny Server
docker-compose restart
```

### Port Already in Use

If ports 3838 or 2222 are already in use, edit `docker-compose.yml`:

```yaml
ports:
  - "3839:3838"  # Change host port
  - "2223:22"    # Change host port
```

Then update your R configuration:

```r
setAccount(
  # ... other settings ...
  port = 2223,
  publicBaseUrl = "http://localhost:3839"
)
```

### Package Installation Issues

Some packages require system libraries. Add them to the Dockerfile:

```dockerfile
RUN apt-get update && apt-get install -y \
    libgdal-dev \
    libgeos-dev \
    # ... other libraries
```

Then rebuild:

```bash
docker-compose down
docker-compose build --no-cache
docker-compose up -d
```

## Cleanup

```bash
# Stop and remove containers
docker-compose down

# Remove volumes (deletes deployed apps)
docker-compose down -v

# Remove SSH keys
rm -rf ssh-keys/
```

## Understanding the Setup

### Directory Structure

```
docker-demo/
├── Dockerfile              # Container definition
├── docker-compose.yml      # Service orchestration
├── shiny-server.conf       # Shiny Server configuration
├── entrypoint.sh          # Container startup script
├── setup.sh               # Local setup script
├── demo.R                 # R demo script
├── README.md              # This file
└── ssh-keys/              # Generated SSH keys (not in git)
    ├── demo_key           # Private key
    └── demo_key.pub       # Public key
```

### Docker Container Details

- **Base Image**: `rocker/shiny:4.3.1`
- **User**: `deploy` (non-root)
- **SSH Port**: 22 (mapped to 2222 on host)
- **Shiny Port**: 3838
- **App Directory**: `/srv/shiny-server/`
- **Pre-installed Packages**: shiny, ggplot2, dplyr, tidyr, plotly, DT, jsonlite

### SSH Configuration

- Authentication: Public key only (password disabled)
- User: `deploy`
- Home: `/home/deploy`
- Authorized keys: `/home/deploy/.ssh/authorized_keys`

## Next Steps

After completing this demo:

1. Deploy to a real server using the same workflow
2. Read `vignette("getting-started")` for more details
3. Read `vignette("non-sudo-deploy")` for production setups
4. Check out `PACKAGE_MANAGEMENT.md` for dependency strategies

## Tips

- The Docker setup mimics a real server environment
- Everything you do here works the same on a real server
- Use this to test deployments before pushing to production
- Great for CI/CD pipeline testing
- Perfect for workshop demonstrations

## Learn More

- [Docker Documentation](https://docs.docker.com/)
- [Shiny Server Guide](https://docs.posit.co/shiny-server/)
- [SSH Key Authentication](https://www.ssh.com/academy/ssh/public-key-authentication)
