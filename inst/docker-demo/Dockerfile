FROM rocker/shiny:4.3.1

# Install SSH server and other dependencies
RUN apt-get update && apt-get install -y \
    openssh-server \
    sudo \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    && rm -rf /var/lib/apt/lists/*

# Install additional R packages commonly used in Shiny apps
RUN R -e "install.packages(c('ggplot2', 'dplyr', 'tidyr', 'plotly', 'DT', 'jsonlite'), repos='https://cloud.r-project.org/')"

# Create deploy user
RUN useradd -m -s /bin/bash deploy && \
    echo "deploy:deploy" | chpasswd && \
    mkdir -p /home/deploy/.ssh && \
    chown -R deploy:deploy /home/deploy/.ssh && \
    chmod 700 /home/deploy/.ssh

# Create app directory and set permissions
RUN mkdir -p /srv/shiny-server && \
    chown -R deploy:deploy /srv/shiny-server && \
    chmod 755 /srv/shiny-server

# Configure SSH
RUN mkdir -p /var/run/sshd && \
    sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin no/' /etc/ssh/sshd_config && \
    sed -i 's/#PubkeyAuthentication yes/PubkeyAuthentication yes/' /etc/ssh/sshd_config && \
    sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config

# Copy Shiny Server configuration
COPY shiny-server.conf /etc/shiny-server/shiny-server.conf

# Copy entrypoint script
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Expose ports
EXPOSE 3838 22

# Use custom entrypoint
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
