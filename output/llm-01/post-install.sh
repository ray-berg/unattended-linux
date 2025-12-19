#!/bin/bash
#
# NOCOS Post-Installation Script
# Run this after first boot to complete server configuration
#
set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

print_step() {
    echo -e "${CYAN}[*]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

echo ""
echo -e "${CYAN}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║${NC}        NOCOS Post-Installation Configuration              ${CYAN}║${NC}"
echo -e "${CYAN}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    print_error "Please run as root (sudo ./post-install.sh)"
    exit 1
fi

# Configuration from preseed generator
DEPLOYMENT_TYPE="minimal"
USERNAME="brehberg"
SSH_PORT="22"

# Step 1: Update system
print_step "Updating system packages..."
apt-get update && apt-get upgrade -y
print_success "System updated"

# Step 2: Verify firewall
print_step "Verifying firewall configuration..."
if ! ufw status | grep -q "active"; then
    ufw allow ${SSH_PORT}/tcp comment 'SSH'
    ufw --force enable
fi
print_success "Firewall active"
ufw status numbered


echo ""
echo -e "${GREEN}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║${NC}        Post-Installation Complete!                        ${GREEN}║${NC}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""
print_success "Server is ready for use"
print_warning "Reboot recommended if kernel was updated"
echo ""
