install.packages(c("devtools","ssh","rappdirs","processx"))
devtools::install("/Users/miana/Documents/GitHub/bioconnect")
library(shinyconnect)
packageVersion("shinyconnect")

setAccount(username = "ubuntu", server = "129.146.166.169",
           keyfile = "/Users/miana/Documents/keys/oracle-ssh-key-2025-07-24.key", 
           remotePath = "/srv/shiny-apps",
           publicBaseUrl = "https://apps.bioinfospace.com")

deployApp(appDir = "/Users/miana/Documents/GitHub/qpcr_tool", appName =
              "qpcr-analysis", launch = TRUE)
