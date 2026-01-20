#!/bin/bash
set -e

echo "======================================"
echo "shinyconnect Docker Demo Setup"
echo "======================================"
echo ""

# Create ssh-keys directory if it doesn't exist
mkdir -p ssh-keys

# Check if SSH key already exists
if [ -f ssh-keys/demo_key ]; then
    echo "SSH keys already exist in ssh-keys/"
    read -p "Do you want to regenerate them? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "Using existing SSH keys."
        exit 0
    fi
fi

# Generate SSH key pair
echo "Generating SSH key pair for demo..."
ssh-keygen -t rsa -b 4096 -f ssh-keys/demo_key -N "" -C "shinyconnect-demo"

echo ""
echo "SSH keys generated:"
echo "  Private key: ssh-keys/demo_key"
echo "  Public key:  ssh-keys/demo_key.pub"
echo ""

# Set proper permissions
chmod 600 ssh-keys/demo_key
chmod 644 ssh-keys/demo_key.pub

echo "======================================"
echo "Setup complete!"
echo "======================================"
echo ""
echo "Next steps:"
echo "  1. Start the demo server: docker-compose up -d"
echo "  2. Wait for services to start (about 10 seconds)"
echo "  3. Run the demo from R (see README.md)"
echo ""
