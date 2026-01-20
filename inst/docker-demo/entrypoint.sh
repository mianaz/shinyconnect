#!/bin/bash
set -e

# Setup authorized_keys if SSH public key is provided
if [ -f /home/deploy/.ssh/authorized_keys ]; then
    chown deploy:deploy /home/deploy/.ssh/authorized_keys
    chmod 600 /home/deploy/.ssh/authorized_keys
fi

# Start SSH daemon
echo "Starting SSH server..."
/usr/sbin/sshd

# Start Shiny Server
echo "Starting Shiny Server..."
exec shiny-server
