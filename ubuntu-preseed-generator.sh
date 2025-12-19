#!/bin/bash
#
# NOCOS Ubuntu Server Preseed/Autoinstall Generator
# https://github.com/ray-berg/unattended-linux
#
# Interactive wizard for generating Ubuntu Server preconfiguration files
#

set -e

# Script directory (for loading assets)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors for terminal output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color
BOLD='\033[1m'
DIM='\033[2m'

# Fun loading messages
LOADING_MESSAGES=(
    "Consulting the cloud spirits..."
    "Reticulating splines..."
    "Warming up the servers..."
    "Feeding the hamsters..."
    "Polishing the bits..."
    "Untangling the cables..."
    "Bribing the kernel..."
    "Summoning the daemons..."
    "Charging the capacitors..."
    "Calibrating the flux compensator..."
    "Initializing awesomeness..."
    "Compiling the cloud..."
    "Negotiating with systemd..."
)

# Server name suggestions (themed!)
NAME_SUGGESTIONS=(
    "apollo" "artemis" "athena" "atlas" "chronos"
    "helios" "hermes" "iris" "nexus" "nova"
    "orion" "phoenix" "titan" "vega" "zeus"
    "nebula" "quasar" "pulsar" "cosmos" "stellar"
)

# Global variables for collected data
HOSTNAME=""
DOMAIN=""
USERNAME=""
PASSWORD=""
PASSWORD_HASH=""
TIMEZONE=""
LOCALE="en_US.UTF-8"
KEYBOARD="us"
NETWORK_TYPE=""
IP_ADDRESS=""
NETMASK="24"
GATEWAY=""
DNS_SERVERS=""
DISK_LAYOUT=""
DEPLOYMENT_TYPE=""
EXTRA_PACKAGES=""
SSH_KEY=""
SSH_PORT="22"
PASSWORDLESS_SUDO="no"
UBUNTU_VERSION=""
OUTPUT_DIR=""
ENABLE_FIREWALL="yes"
GITHUB_RAW_URL=""

# =============================================================================
# UTILITY FUNCTIONS
# =============================================================================

show_banner() {
    clear
    echo -e "${CYAN}"

    # Load header from file if it exists, otherwise use embedded
    if [ -f "${SCRIPT_DIR}/header.txt" ]; then
        cat "${SCRIPT_DIR}/header.txt"
    else
        cat << 'EOF'
███╗    ██╗   ██████╗    ██████╗    ██████╗    ███████╗
████╗   ██║  ██╔═══██╗  ██╔════╝   ██╔═══██╗   ██╔════╝
██╔██╗  ██║  ██║   ██║  ██║        ██║   ██║   ███████╗
██║╚██╗ ██║  ██║   ██║  ██║        ██║   ██║   ╚════██║
██║ ╚████║   ╚██████╔╝  ╚██████╗   ╚██████╔╝   ███████║
╚═╝  ╚═══╝    ╚═════╝    ╚═════╝    ╚═════╝    ╚══════╝
EOF
    fi

    echo -e "${NC}"
    echo -e "${YELLOW}  ╔════════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${YELLOW}  ║${WHITE}     Ubuntu Server Preseed & Autoinstall Configuration Generator    ${YELLOW}║${NC}"
    echo -e "${YELLOW}  ║${DIM}${CYAN}                   Making server provisioning fun!                   ${NC}${YELLOW}║${NC}"
    echo -e "${YELLOW}  ╚════════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

show_spinner() {
    local pid=$1
    local delay=0.1
    local spinstr='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
    while [ "$(ps a | awk '{print $1}' | grep -w $pid)" ]; do
        local temp=${spinstr#?}
        printf " ${CYAN}%c${NC} " "$spinstr"
        local spinstr=$temp${spinstr%"$temp"}
        sleep $delay
        printf "\b\b\b\b"
    done
    printf "    \b\b\b\b"
}

fun_loading() {
    local message="${LOADING_MESSAGES[$RANDOM % ${#LOADING_MESSAGES[@]}]}"
    echo -ne "  ${MAGENTA}${message}${NC}"
    sleep 0.3
    echo -e " ${GREEN}✓${NC}"
}

print_section() {
    echo ""
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${WHITE}${BOLD}  $1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
}

print_info() {
    echo -e "  ${CYAN}ℹ${NC}  $1"
}

print_success() {
    echo -e "  ${GREEN}✓${NC}  $1"
}

print_warning() {
    echo -e "  ${YELLOW}⚠${NC}  $1"
}

print_error() {
    echo -e "  ${RED}✗${NC}  $1"
}

ask_question() {
    local prompt="$1"
    local default="$2"
    local var_name="$3"

    if [ -n "$default" ]; then
        echo -ne "  ${WHITE}→ ${prompt} ${CYAN}[${default}]${NC}: "
        read -r input
        if [ -z "$input" ]; then
            eval "$var_name='$default'"
        else
            eval "$var_name='$input'"
        fi
    else
        echo -ne "  ${WHITE}→ ${prompt}${NC}: "
        read -r input
        eval "$var_name='$input'"
    fi
}

ask_password() {
    local prompt="$1"
    local var_name="$2"

    while true; do
        echo -ne "  ${WHITE}→ ${prompt}${NC}: "
        read -rs password1
        echo ""
        echo -ne "  ${WHITE}→ Confirm password${NC}: "
        read -rs password2
        echo ""

        if [ "$password1" = "$password2" ]; then
            if [ ${#password1} -lt 8 ]; then
                print_warning "Password should be at least 8 characters. Try again."
            else
                eval "$var_name='$password1'"
                break
            fi
        else
            print_error "Passwords don't match. Try again."
        fi
    done
}

ask_yes_no() {
    local prompt="$1"
    local default="$2"

    if [ "$default" = "y" ]; then
        echo -ne "  ${WHITE}→ ${prompt} ${CYAN}[Y/n]${NC}: "
    else
        echo -ne "  ${WHITE}→ ${prompt} ${CYAN}[y/N]${NC}: "
    fi

    read -r answer
    answer=${answer:-$default}

    case "$answer" in
        [Yy]*) return 0 ;;
        *) return 1 ;;
    esac
}

generate_password_hash() {
    local password="$1"
    # Generate SHA-512 hash for the password
    if command -v openssl &> /dev/null; then
        echo "$password" | openssl passwd -6 -stdin 2>/dev/null
    elif command -v python3 &> /dev/null; then
        python3 -c "import crypt; print(crypt.crypt('$password', crypt.mksalt(crypt.METHOD_SHA512)))"
    else
        print_error "Cannot generate password hash. Install openssl or python3."
        exit 1
    fi
}

check_dependencies() {
    local missing=()

    if ! command -v openssl &> /dev/null && ! command -v python3 &> /dev/null; then
        missing+=("openssl or python3 (for password hashing)")
    fi

    if [ ${#missing[@]} -gt 0 ]; then
        print_error "Missing required dependencies:"
        for dep in "${missing[@]}"; do
            echo "    - $dep"
        done
        exit 1
    fi
}

# =============================================================================
# DEPLOYMENT TYPE SELECTION
# =============================================================================

show_deployment_menu() {
    print_section "🚀 Deployment Type Selection"

    print_info "Choose the type of server you're deploying. This pre-configures"
    print_info "packages and settings optimized for your use case."
    echo ""

    echo -e "  ${WHITE}┌──────────────────────────────────────────────────────────────────────┐${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}1)${NC} ${BOLD}Minimal Server${NC}       - Bare bones, essential tools only          ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}2)${NC} ${BOLD}Web Server${NC}           - Nginx, PHP-FPM, Certbot                   ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}3)${NC} ${BOLD}LAMP Stack${NC}           - Apache, MySQL, PHP                        ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}4)${NC} ${BOLD}Docker Host${NC}          - Docker CE, docker-compose                 ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}5)${NC} ${BOLD}PostgreSQL Server${NC}    - PostgreSQL with tools                     ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}6)${NC} ${BOLD}MongoDB Server${NC}       - MongoDB Community Edition                 ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}7)${NC} ${BOLD}DNS Server${NC}           - BIND9 DNS server                          ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}8)${NC} ${BOLD}Kubernetes Node${NC}      - Container runtime + K8s tools             ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}9)${NC} ${BOLD}Development Box${NC}      - Git, compilers, languages, tools          ${WHITE}│${NC}"
    echo -e "  ${WHITE}│${NC}  ${CYAN}0)${NC} ${BOLD}Custom${NC}               - Choose your own packages                  ${WHITE}│${NC}"
    echo -e "  ${WHITE}└──────────────────────────────────────────────────────────────────────┘${NC}"
    echo ""

    while true; do
        echo -ne "  ${WHITE}→ Select deployment type [0-9]${NC}: "
        read -r choice

        case $choice in
            1)
                DEPLOYMENT_TYPE="minimal"
                EXTRA_PACKAGES="vim curl wget htop tmux"
                print_success "Minimal Server - lean and mean!"
                break
                ;;
            2)
                DEPLOYMENT_TYPE="webserver"
                EXTRA_PACKAGES="nginx php-fpm php-mysql php-curl php-gd php-mbstring php-xml php-zip certbot python3-certbot-nginx"
                print_success "Web Server - ready to serve!"
                break
                ;;
            3)
                DEPLOYMENT_TYPE="lamp"
                EXTRA_PACKAGES="apache2 mysql-server php libapache2-mod-php php-mysql php-curl php-gd php-mbstring php-xml php-zip"
                print_success "LAMP Stack - a timeless classic!"
                break
                ;;
            4)
                DEPLOYMENT_TYPE="docker"
                EXTRA_PACKAGES="ca-certificates curl gnupg lsb-release"
                print_success "Docker Host - containers ahoy!"
                break
                ;;
            5)
                DEPLOYMENT_TYPE="postgresql"
                EXTRA_PACKAGES="postgresql postgresql-contrib postgresql-client"
                print_success "PostgreSQL Server - elephant power!"
                break
                ;;
            6)
                DEPLOYMENT_TYPE="mongodb"
                EXTRA_PACKAGES="gnupg curl"
                print_success "MongoDB Server - documents for days!"
                print_info "Note: MongoDB installed via post-install script"
                break
                ;;
            7)
                DEPLOYMENT_TYPE="dns"
                EXTRA_PACKAGES="bind9 bind9utils bind9-doc dnsutils"
                print_success "DNS Server - resolving all your problems!"
                break
                ;;
            8)
                DEPLOYMENT_TYPE="kubernetes"
                EXTRA_PACKAGES="ca-certificates curl gnupg lsb-release apt-transport-https"
                print_success "Kubernetes Node - orchestration station!"
                print_info "Note: K8s components installed via post-install script"
                break
                ;;
            9)
                DEPLOYMENT_TYPE="development"
                EXTRA_PACKAGES="git build-essential python3 python3-pip python3-venv nodejs npm default-jdk"
                print_success "Development Box - let's build something!"
                break
                ;;
            0)
                DEPLOYMENT_TYPE="custom"
                echo ""
                print_info "Enter packages separated by spaces (leave empty for none)"
                ask_question "Additional packages" "" EXTRA_PACKAGES
                print_success "Custom deployment configured!"
                break
                ;;
            *)
                print_error "Invalid choice. Please enter 0-9."
                ;;
        esac
    done
}

# =============================================================================
# CONFIGURATION GATHERING
# =============================================================================

gather_basic_info() {
    print_section "📋 Basic System Information"

    # Hostname
    print_info "The hostname uniquely identifies your server on the network."
    print_info "Suggested names: ${CYAN}${NAME_SUGGESTIONS[*]:0:5}${NC} ..."
    echo ""

    while true; do
        ask_question "Hostname" "server01" HOSTNAME
        if [[ "$HOSTNAME" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]] && [ ${#HOSTNAME} -le 63 ]; then
            break
        else
            print_error "Hostname must start with a letter, contain only letters/numbers/hyphens, max 63 chars"
        fi
    done

    # Domain
    echo ""
    print_info "The domain name for FQDN (e.g., example.com makes server01.example.com)"
    ask_question "Domain" "localdomain" DOMAIN

    # Create output directory
    OUTPUT_DIR="${SCRIPT_DIR}/output/${HOSTNAME}"
    mkdir -p "$OUTPUT_DIR"
    print_success "Output directory: ${OUTPUT_DIR}/"
}

gather_user_info() {
    print_section "👤 User Account Configuration"

    print_info "This will be the primary administrator account."
    print_info "Root login will be disabled for security."
    echo ""

    # Username
    while true; do
        ask_question "Username" "admin" USERNAME
        if [[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]] && [ ${#USERNAME} -le 32 ]; then
            break
        else
            print_error "Username: lowercase letters, numbers, underscore, hyphen (max 32 chars)"
        fi
    done

    # Password
    echo ""
    print_info "Choose a strong password (minimum 8 characters)"
    ask_password "Password for ${USERNAME}" PASSWORD

    # Generate password hash
    fun_loading
    PASSWORD_HASH=$(generate_password_hash "$PASSWORD")
    print_success "Password hashed with SHA-512"

    # SSH Key
    echo ""
    print_info "SSH key authentication is more secure than passwords"
    if ask_yes_no "Add an SSH public key for passwordless login?" "y"; then
        echo ""
        print_info "Paste your public key (from ~/.ssh/id_ed25519.pub or similar)"
        echo -ne "  ${WHITE}→ SSH public key${NC}: "
        read -r SSH_KEY
        if [ -n "$SSH_KEY" ]; then
            print_success "SSH key configured"
        fi
    fi

    # SSH Port
    echo ""
    print_info "Changing SSH port can reduce automated attacks (default: 22)"
    ask_question "SSH port" "22" SSH_PORT

    # Passwordless sudo
    echo ""
    print_info "Passwordless sudo allows running sudo commands without entering a password."
    print_warning "Convenient for automation, but reduces security. Use with caution!"
    if ask_yes_no "Enable passwordless sudo for ${USERNAME}?" "n"; then
        PASSWORDLESS_SUDO="yes"
        print_success "Passwordless sudo will be enabled"
    else
        print_info "Standard sudo (password required) will be used"
    fi
}

gather_locale_info() {
    print_section "🌍 Locale and Timezone"

    # Timezone
    print_info "Set the server's timezone for accurate logging and scheduling"
    print_info "Examples: America/New_York, America/Chicago, Europe/London, Asia/Tokyo, UTC"
    echo ""
    ask_question "Timezone" "UTC" TIMEZONE

    # Keyboard
    echo ""
    print_info "Keyboard layout for console access (us, gb, de, fr, etc.)"
    ask_question "Keyboard layout" "us" KEYBOARD

    # Locale
    echo ""
    print_info "System locale for language and formatting (e.g., en_US.UTF-8)"
    ask_question "Locale" "en_US.UTF-8" LOCALE

    print_success "Locale settings configured"
}

gather_network_info() {
    print_section "🌐 Network Configuration"

    print_info "Configure how the server obtains its network address"
    echo ""

    echo -e "  ${CYAN}1)${NC} DHCP - Automatic IP assignment from network"
    echo -e "  ${CYAN}2)${NC} Static - Manual IP configuration"
    echo ""

    while true; do
        echo -ne "  ${WHITE}→ Network configuration [1/2]${NC}: "
        read -r net_choice

        case $net_choice in
            1)
                NETWORK_TYPE="dhcp"
                print_success "DHCP - IP will be assigned automatically"
                break
                ;;
            2)
                NETWORK_TYPE="static"
                echo ""
                print_info "Enter static IP configuration:"

                while true; do
                    ask_question "IP Address (e.g., 192.168.1.100)" "" IP_ADDRESS
                    if [[ "$IP_ADDRESS" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                        break
                    else
                        print_error "Please enter a valid IPv4 address"
                    fi
                done

                ask_question "CIDR prefix length (e.g., 24 for /24)" "24" NETMASK

                # Suggest gateway based on IP
                suggested_gw=$(echo "$IP_ADDRESS" | sed 's/\.[0-9]*$/.1/')
                ask_question "Gateway" "$suggested_gw" GATEWAY

                ask_question "DNS servers (space-separated)" "1.1.1.1 8.8.8.8" DNS_SERVERS

                print_success "Static IP configured: ${IP_ADDRESS}/${NETMASK}"
                break
                ;;
            *)
                print_error "Please enter 1 or 2"
                ;;
        esac
    done
}

gather_disk_info() {
    print_section "💾 Disk Partitioning"

    print_info "Choose how to partition the installation disk"
    echo ""

    echo -e "  ${CYAN}1)${NC} ${BOLD}Direct${NC}         - Simple layout, single partition (good for VMs)"
    echo -e "  ${CYAN}2)${NC} ${BOLD}LVM${NC}            - Logical Volume Manager (flexible, recommended)"
    echo -e "  ${CYAN}3)${NC} ${BOLD}LVM + Encrypt${NC}  - Full disk encryption (requires boot passphrase)"
    echo ""

    while true; do
        echo -ne "  ${WHITE}→ Partitioning scheme [1-3]${NC}: "
        read -r disk_choice

        case $disk_choice in
            1)
                DISK_LAYOUT="direct"
                print_success "Direct partitioning - simple and fast"
                break
                ;;
            2)
                DISK_LAYOUT="lvm"
                print_success "LVM - flexible volume management"
                break
                ;;
            3)
                DISK_LAYOUT="lvm"
                print_warning "Note: Full encryption requires manual setup during install"
                print_success "LVM with encryption preparation"
                break
                ;;
            *)
                print_error "Please enter 1, 2, or 3"
                ;;
        esac
    done
}

gather_ubuntu_version() {
    print_section "📦 Ubuntu Version"

    print_info "Select the Ubuntu Server version for installation"
    echo ""

    echo -e "  ${CYAN}1)${NC} Ubuntu 24.04 LTS (Noble Numbat)  ${GREEN}← Recommended${NC}"
    echo -e "  ${CYAN}2)${NC} Ubuntu 22.04 LTS (Jammy Jellyfish)"
    echo -e "  ${CYAN}3)${NC} Ubuntu 20.04 LTS (Focal Fossa)"
    echo ""

    while true; do
        echo -ne "  ${WHITE}→ Ubuntu version [1-3]${NC}: "
        read -r ver_choice

        case $ver_choice in
            1)
                UBUNTU_VERSION="24.04"
                print_success "Ubuntu 24.04 LTS (Noble Numbat)"
                break
                ;;
            2)
                UBUNTU_VERSION="22.04"
                print_success "Ubuntu 22.04 LTS (Jammy Jellyfish)"
                break
                ;;
            3)
                UBUNTU_VERSION="20.04"
                print_success "Ubuntu 20.04 LTS (Focal Fossa)"
                break
                ;;
            *)
                print_error "Please enter 1, 2, or 3"
                ;;
        esac
    done
}

gather_github_info() {
    print_section "🐙 GitHub Integration"

    print_info "If you're hosting these files on GitHub, enter the raw URL base"
    print_info "This allows the installer to fetch files directly from your repo"
    echo ""
    print_info "Example: https://raw.githubusercontent.com/USERNAME/REPO/main"
    echo ""

    if ask_yes_no "Configure GitHub raw URL for remote fetching?" "n"; then
        ask_question "GitHub raw URL base" "" GITHUB_RAW_URL
        if [ -n "$GITHUB_RAW_URL" ]; then
            # Remove trailing slash if present
            GITHUB_RAW_URL="${GITHUB_RAW_URL%/}"
            print_success "GitHub URL configured"
        fi
    fi
}

# =============================================================================
# FILE GENERATION
# =============================================================================

generate_autoinstall_yaml() {
    local file="${OUTPUT_DIR}/user-data"

    cat > "$file" << EOF
#cloud-config
autoinstall:
  version: 1

  # ===========================================================================
  # NOCOS Preseed Generator - Autoinstall Configuration
  # Hostname: ${HOSTNAME}.${DOMAIN}
  # Generated: $(date -Iseconds)
  # ===========================================================================

  # ---------------------------------------------------------------------------
  # Identity & Authentication
  # ---------------------------------------------------------------------------
  identity:
    hostname: ${HOSTNAME}
    password: "${PASSWORD_HASH}"
    username: ${USERNAME}

  # ---------------------------------------------------------------------------
  # Locale & Keyboard
  # ---------------------------------------------------------------------------
  locale: ${LOCALE}
  keyboard:
    layout: ${KEYBOARD}
  timezone: ${TIMEZONE}

  # ---------------------------------------------------------------------------
  # Network Configuration
  # ---------------------------------------------------------------------------
EOF

    if [ "$NETWORK_TYPE" = "dhcp" ]; then
        cat >> "$file" << EOF
  network:
    version: 2
    ethernets:
      ens3:
        dhcp4: true
      eth0:
        dhcp4: true
EOF
    else
        cat >> "$file" << EOF
  network:
    version: 2
    ethernets:
      ens3:
        dhcp4: false
        addresses:
          - ${IP_ADDRESS}/${NETMASK}
        routes:
          - to: default
            via: ${GATEWAY}
        nameservers:
          addresses: [${DNS_SERVERS// /, }]
      eth0:
        dhcp4: false
        addresses:
          - ${IP_ADDRESS}/${NETMASK}
        routes:
          - to: default
            via: ${GATEWAY}
        nameservers:
          addresses: [${DNS_SERVERS// /, }]
EOF
    fi

    # Storage configuration
    cat >> "$file" << EOF

  # ---------------------------------------------------------------------------
  # Storage Layout
  # ---------------------------------------------------------------------------
  storage:
    layout:
      name: ${DISK_LAYOUT}

  # ---------------------------------------------------------------------------
  # SSH Server
  # ---------------------------------------------------------------------------
  ssh:
    install-server: true
    allow-pw: true
EOF

    if [ -n "$SSH_KEY" ]; then
        cat >> "$file" << EOF
    authorized-keys:
      - "${SSH_KEY}"
EOF
    fi

    # Packages
    cat >> "$file" << EOF

  # ---------------------------------------------------------------------------
  # Package Installation
  # ---------------------------------------------------------------------------
  packages:
    - openssh-server
    - ca-certificates
    - curl
    - wget
    - vim
    - htop
    - tmux
    - git
    - ufw
    - unattended-upgrades
    - apt-transport-https
    - software-properties-common
EOF

    # Add deployment-specific packages
    for pkg in $EXTRA_PACKAGES; do
        echo "    - $pkg" >> "$file"
    done

    # Late commands
    cat >> "$file" << EOF

  # ---------------------------------------------------------------------------
  # Post-Installation Commands
  # ---------------------------------------------------------------------------
  late-commands:
    # Configure SSH
    - curtin in-target -- sed -i 's/#Port 22/Port ${SSH_PORT}/' /etc/ssh/sshd_config
    - curtin in-target -- sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin no/' /etc/ssh/sshd_config

    # Configure UFW firewall
    - curtin in-target -- ufw allow ${SSH_PORT}/tcp comment 'SSH'
    - curtin in-target -- ufw --force enable

    # Set timezone
    - curtin in-target -- timedatectl set-timezone ${TIMEZONE}

    # Ensure user is in sudo group
    - curtin in-target -- usermod -aG sudo ${USERNAME}

    # Enable automatic security updates
    - curtin in-target -- systemctl enable unattended-upgrades
EOF

    # Passwordless sudo if enabled
    if [ "$PASSWORDLESS_SUDO" = "yes" ]; then
        cat >> "$file" << EOF

    # Enable passwordless sudo for ${USERNAME}
    - curtin in-target -- sh -c 'echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME}'
    - curtin in-target -- chmod 440 /etc/sudoers.d/${USERNAME}
EOF
    fi

    # Deployment-specific late commands
    case "$DEPLOYMENT_TYPE" in
        "docker")
            cat >> "$file" << EOF

    # Docker installation
    - curtin in-target -- install -m 0755 -d /etc/apt/keyrings
    - curtin in-target -- sh -c 'curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg'
    - curtin in-target -- sh -c 'chmod a+r /etc/apt/keyrings/docker.gpg'
    - curtin in-target -- sh -c 'echo "deb [arch=\$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \$(. /etc/os-release && echo \$VERSION_CODENAME) stable" > /etc/apt/sources.list.d/docker.list'
    - curtin in-target -- apt-get update
    - curtin in-target -- apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    - curtin in-target -- usermod -aG docker ${USERNAME}
    - curtin in-target -- systemctl enable docker
EOF
            ;;
        "webserver")
            cat >> "$file" << EOF

    # Web server firewall rules
    - curtin in-target -- ufw allow 'Nginx Full'
    - curtin in-target -- systemctl enable nginx
EOF
            ;;
        "lamp")
            cat >> "$file" << EOF

    # LAMP firewall rules
    - curtin in-target -- ufw allow 'Apache Full'
    - curtin in-target -- systemctl enable apache2
    - curtin in-target -- systemctl enable mysql
EOF
            ;;
        "postgresql")
            cat >> "$file" << EOF

    # PostgreSQL firewall (localhost only by default)
    - curtin in-target -- systemctl enable postgresql
EOF
            ;;
        "dns")
            cat >> "$file" << EOF

    # DNS server firewall rules
    - curtin in-target -- ufw allow 53/tcp comment 'DNS TCP'
    - curtin in-target -- ufw allow 53/udp comment 'DNS UDP'
    - curtin in-target -- systemctl enable named
EOF
            ;;
        "kubernetes")
            cat >> "$file" << EOF

    # Kubernetes prerequisites
    - curtin in-target -- swapoff -a
    - curtin in-target -- sed -i '/swap/d' /etc/fstab
    - curtin in-target -- sh -c 'echo "overlay" >> /etc/modules-load.d/k8s.conf'
    - curtin in-target -- sh -c 'echo "br_netfilter" >> /etc/modules-load.d/k8s.conf'
    - curtin in-target -- sh -c 'echo "net.bridge.bridge-nf-call-iptables = 1" >> /etc/sysctl.d/k8s.conf'
    - curtin in-target -- sh -c 'echo "net.bridge.bridge-nf-call-ip6tables = 1" >> /etc/sysctl.d/k8s.conf'
    - curtin in-target -- sh -c 'echo "net.ipv4.ip_forward = 1" >> /etc/sysctl.d/k8s.conf'
EOF
            ;;
    esac

    # User data end
    cat >> "$file" << EOF

  # ---------------------------------------------------------------------------
  # Finish Installation
  # ---------------------------------------------------------------------------
  user-data:
    disable_root: true

  # Automatically reboot after installation
  shutdown: reboot
EOF

    echo "$file"
}

generate_meta_data() {
    local file="${OUTPUT_DIR}/meta-data"

    cat > "$file" << EOF
instance-id: ${HOSTNAME}-$(date +%Y%m%d%H%M%S)
local-hostname: ${HOSTNAME}
EOF

    echo "$file"
}

generate_vendor_data() {
    local file="${OUTPUT_DIR}/vendor-data"

    # Empty vendor-data file (required by some cloud-init implementations)
    echo "#cloud-config" > "$file"
    echo "{}" >> "$file"

    echo "$file"
}

generate_legacy_preseed() {
    local file="${OUTPUT_DIR}/preseed.cfg"

    cat > "$file" << EOF
# =============================================================================
# NOCOS Preseed Configuration (Legacy/Debian-installer format)
# Hostname: ${HOSTNAME}.${DOMAIN}
# Generated: $(date -Iseconds)
# =============================================================================

# -----------------------------------------------------------------------------
# Localization
# -----------------------------------------------------------------------------
d-i debian-installer/locale string ${LOCALE}
d-i keyboard-configuration/xkb-keymap select ${KEYBOARD}
d-i time/zone string ${TIMEZONE}
d-i clock-setup/utc boolean true
d-i clock-setup/ntp boolean true

# -----------------------------------------------------------------------------
# Network Configuration
# -----------------------------------------------------------------------------
d-i netcfg/choose_interface select auto
EOF

    if [ "$NETWORK_TYPE" = "dhcp" ]; then
        cat >> "$file" << EOF
d-i netcfg/get_hostname string ${HOSTNAME}
d-i netcfg/get_domain string ${DOMAIN}
EOF
    else
        cat >> "$file" << EOF
d-i netcfg/disable_autoconfig boolean true
d-i netcfg/get_ipaddress string ${IP_ADDRESS}
d-i netcfg/get_netmask string ${NETMASK}
d-i netcfg/get_gateway string ${GATEWAY}
d-i netcfg/get_nameservers string ${DNS_SERVERS}
d-i netcfg/confirm_static boolean true
d-i netcfg/get_hostname string ${HOSTNAME}
d-i netcfg/get_domain string ${DOMAIN}
EOF
    fi

    cat >> "$file" << EOF

# -----------------------------------------------------------------------------
# Mirror Settings
# -----------------------------------------------------------------------------
d-i mirror/country string manual
d-i mirror/http/hostname string archive.ubuntu.com
d-i mirror/http/directory string /ubuntu
d-i mirror/http/proxy string

# -----------------------------------------------------------------------------
# Account Setup
# -----------------------------------------------------------------------------
d-i passwd/user-fullname string ${USERNAME}
d-i passwd/username string ${USERNAME}
d-i passwd/user-password-crypted password ${PASSWORD_HASH}
d-i user-setup/allow-password-weak boolean false
d-i user-setup/encrypt-home boolean false
d-i passwd/root-login boolean false

# -----------------------------------------------------------------------------
# Partitioning
# -----------------------------------------------------------------------------
d-i partman-auto/disk string /dev/sda
d-i partman-auto/method string ${DISK_LAYOUT}
d-i partman-lvm/device_remove_lvm boolean true
d-i partman-md/device_remove_md boolean true
d-i partman-auto/choose_recipe select atomic
d-i partman-partitioning/confirm_write_new_label boolean true
d-i partman/choose_partition select finish
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true

# -----------------------------------------------------------------------------
# Package Selection
# -----------------------------------------------------------------------------
tasksel tasksel/first multiselect ubuntu-server
d-i pkgsel/include string openssh-server vim curl wget htop git ufw ${EXTRA_PACKAGES}
d-i pkgsel/upgrade select full-upgrade
d-i pkgsel/update-policy select unattended-upgrades

# -----------------------------------------------------------------------------
# Boot Loader
# -----------------------------------------------------------------------------
d-i grub-installer/only_debian boolean true
d-i grub-installer/with_other_os boolean true
d-i grub-installer/bootdev string default

# -----------------------------------------------------------------------------
# Post-Installation
# -----------------------------------------------------------------------------
EOF

    # Build late_command based on options
    local late_cmd="d-i preseed/late_command string \\\\\n"
    late_cmd+="    in-target sed -i 's/#Port 22/Port ${SSH_PORT}/' /etc/ssh/sshd_config; \\\\\n"
    late_cmd+="    in-target sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin no/' /etc/ssh/sshd_config; \\\\\n"
    late_cmd+="    in-target ufw allow ${SSH_PORT}/tcp; \\\\\n"
    late_cmd+="    in-target ufw --force enable; \\\\\n"
    late_cmd+="    in-target usermod -aG sudo ${USERNAME}"

    if [ "$PASSWORDLESS_SUDO" = "yes" ]; then
        late_cmd+="; \\\\\n"
        late_cmd+="    in-target sh -c 'echo \"${USERNAME} ALL=(ALL) NOPASSWD:ALL\" > /etc/sudoers.d/${USERNAME}'; \\\\\n"
        late_cmd+="    in-target chmod 440 /etc/sudoers.d/${USERNAME}"
    fi

    echo -e "$late_cmd" >> "$file"

    cat >> "$file" << EOF

# -----------------------------------------------------------------------------
# Finish
# -----------------------------------------------------------------------------
d-i finish-install/reboot_in_progress note
EOF

    echo "$file"
}

generate_post_install_script() {
    local file="${OUTPUT_DIR}/post-install.sh"

    cat > "$file" << 'SCRIPT_HEADER'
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

SCRIPT_HEADER

    cat >> "$file" << EOF
# Configuration from preseed generator
DEPLOYMENT_TYPE="${DEPLOYMENT_TYPE}"
USERNAME="${USERNAME}"
SSH_PORT="${SSH_PORT}"

EOF

    cat >> "$file" << 'SCRIPT_BODY'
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

SCRIPT_BODY

    # Add deployment-specific post-install
    case "$DEPLOYMENT_TYPE" in
        "docker")
            cat >> "$file" << 'EOF'
# Docker setup
print_step "Configuring Docker..."
if ! command -v docker &> /dev/null; then
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo $VERSION_CODENAME) stable" > /etc/apt/sources.list.d/docker.list
    apt-get update
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
usermod -aG docker ${USERNAME}
systemctl enable docker
systemctl start docker
print_success "Docker installed and configured"
docker --version
EOF
            ;;
        "mongodb")
            cat >> "$file" << 'EOF'
# MongoDB setup
print_step "Installing MongoDB..."
curl -fsSL https://www.mongodb.org/static/pgp/server-7.0.asc | gpg --dearmor -o /usr/share/keyrings/mongodb-server-7.0.gpg
echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-7.0.gpg ] https://repo.mongodb.org/apt/ubuntu $(lsb_release -cs)/mongodb-org/7.0 multiverse" > /etc/apt/sources.list.d/mongodb-org-7.0.list
apt-get update
apt-get install -y mongodb-org
systemctl start mongod
systemctl enable mongod
print_success "MongoDB installed"
mongod --version
EOF
            ;;
        "kubernetes")
            cat >> "$file" << 'EOF'
# Kubernetes setup
print_step "Configuring Kubernetes prerequisites..."

# Disable swap
swapoff -a
sed -i '/swap/d' /etc/fstab

# Load kernel modules
cat > /etc/modules-load.d/k8s.conf << MODULES
overlay
br_netfilter
MODULES
modprobe overlay
modprobe br_netfilter

# Sysctl settings
cat > /etc/sysctl.d/k8s.conf << SYSCTL
net.bridge.bridge-nf-call-iptables = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward = 1
SYSCTL
sysctl --system

# Install containerd
print_step "Installing containerd..."
apt-get install -y containerd
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

# Install kubeadm, kubelet, kubectl
print_step "Installing Kubernetes components..."
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.29/deb/Release.key | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.29/deb/ /' > /etc/apt/sources.list.d/kubernetes.list
apt-get update
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl
systemctl enable kubelet

print_success "Kubernetes prerequisites configured"
print_warning "Run 'kubeadm init' to initialize control plane, or 'kubeadm join' for worker nodes"
EOF
            ;;
        "webserver")
            cat >> "$file" << 'EOF'
# Nginx setup
print_step "Configuring Nginx..."
systemctl enable nginx
systemctl start nginx
ufw allow 'Nginx Full'
print_success "Nginx configured"
nginx -v
EOF
            ;;
        "lamp")
            cat >> "$file" << 'EOF'
# LAMP setup
print_step "Configuring LAMP stack..."
systemctl enable apache2
systemctl enable mysql
systemctl start apache2
systemctl start mysql
ufw allow 'Apache Full'
print_success "Apache and MySQL enabled"

print_warning "Run 'mysql_secure_installation' to secure MySQL"
EOF
            ;;
        "postgresql")
            cat >> "$file" << 'EOF'
# PostgreSQL setup
print_step "Configuring PostgreSQL..."
systemctl enable postgresql
systemctl start postgresql
print_success "PostgreSQL configured"
sudo -u postgres psql -c "SELECT version();"
EOF
            ;;
        "dns")
            cat >> "$file" << 'EOF'
# BIND9 setup
print_step "Configuring BIND9..."
systemctl enable named
systemctl start named
ufw allow 53/tcp comment 'DNS TCP'
ufw allow 53/udp comment 'DNS UDP'
print_success "BIND9 configured"
named -v
EOF
            ;;
    esac

    cat >> "$file" << 'SCRIPT_FOOTER'

echo ""
echo -e "${GREEN}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║${NC}        Post-Installation Complete!                        ${GREEN}║${NC}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""
print_success "Server is ready for use"
print_warning "Reboot recommended if kernel was updated"
echo ""
SCRIPT_FOOTER

    chmod +x "$file"
    echo "$file"
}

generate_grub_entry() {
    local file="${OUTPUT_DIR}/grub-entry.cfg"

    if [ -n "$GITHUB_RAW_URL" ]; then
        cat > "$file" << EOF
# GRUB menu entry for automated installation
# Add this to your PXE/GRUB boot configuration

menuentry "Install Ubuntu ${UBUNTU_VERSION} - ${HOSTNAME} (Autoinstall)" {
    set gfxpayload=keep
    linux /casper/vmlinuz autoinstall ds=nocloud-net\\;s=${GITHUB_RAW_URL}/output/${HOSTNAME}/ ---
    initrd /casper/initrd
}
EOF
    else
        cat > "$file" << EOF
# GRUB menu entry for automated installation
# Add this to your PXE/GRUB boot configuration
# Replace YOUR_SERVER with your HTTP server address

menuentry "Install Ubuntu ${UBUNTU_VERSION} - ${HOSTNAME} (Autoinstall)" {
    set gfxpayload=keep
    linux /casper/vmlinuz autoinstall ds=nocloud-net\\;s=http://YOUR_SERVER/preseed/${HOSTNAME}/ ---
    initrd /casper/initrd
}
EOF
    fi

    echo "$file"
}

generate_readme_for_host() {
    local file="${OUTPUT_DIR}/README.md"

    cat > "$file" << EOF
# Server Configuration: ${HOSTNAME}

> Generated by NOCOS Preseed Generator on $(date)

## Server Details

| Setting | Value |
|---------|-------|
| **Hostname** | \`${HOSTNAME}.${DOMAIN}\` |
| **Username** | \`${USERNAME}\` |
| **Deployment** | ${DEPLOYMENT_TYPE} |
| **Ubuntu** | ${UBUNTU_VERSION} LTS |
| **Network** | ${NETWORK_TYPE}$([ "$NETWORK_TYPE" = "static" ] && echo " (${IP_ADDRESS}/${NETMASK})") |
| **Disk** | ${DISK_LAYOUT} |
| **SSH Port** | ${SSH_PORT} |
| **Passwordless Sudo** | $([ "$PASSWORDLESS_SUDO" = "yes" ] && echo "Yes" || echo "No") |

## Generated Files

| File | Purpose |
|------|---------|
| \`user-data\` | Cloud-init autoinstall (Ubuntu 20.04+) |
| \`meta-data\` | Cloud-init instance metadata |
| \`vendor-data\` | Cloud-init vendor data |
| \`preseed.cfg\` | Legacy preseed (Debian installer) |
| \`post-install.sh\` | Post-installation setup script |
| \`grub-entry.cfg\` | Sample GRUB boot menu entry |

## Installation Methods

### Method 1: USB/ISO with cloud-init

1. Create bootable USB with Ubuntu Server ISO
2. Create a FAT32 partition labeled \`cidata\`
3. Copy \`user-data\`, \`meta-data\`, and \`vendor-data\` to the partition
4. Boot from USB

### Method 2: Network Boot (PXE)

Add the entry from \`grub-entry.cfg\` to your PXE server's GRUB configuration.
EOF

    if [ -n "$GITHUB_RAW_URL" ]; then
        cat >> "$file" << EOF

### Method 3: Direct from GitHub

Boot with kernel parameter:
\`\`\`
autoinstall ds=nocloud-net;s=${GITHUB_RAW_URL}/output/${HOSTNAME}/
\`\`\`
EOF
    fi

    cat >> "$file" << EOF

### Method 4: HTTP Server

1. Host these files on a web server
2. Boot installer with:
   \`\`\`
   autoinstall ds=nocloud-net;s=http://YOUR_SERVER/path/to/${HOSTNAME}/
   \`\`\`

## Post-Installation

After the server reboots, run the post-install script:

\`\`\`bash
# Download and run (if hosted on GitHub)
curl -fsSL ${GITHUB_RAW_URL:-http://YOUR_SERVER}/output/${HOSTNAME}/post-install.sh | sudo bash

# Or copy and run locally
sudo ./post-install.sh
\`\`\`

## Credentials

- **Username:** \`${USERNAME}\`
- **Password:** *(as configured during generation)*
$([ -n "$SSH_KEY" ] && echo "- **SSH Key:** Configured for passwordless login")
- **SSH Port:** \`${SSH_PORT}\`

## Security Notes

1. Change the default password after first login
2. SSH root login is disabled
3. UFW firewall is enabled with SSH allowed
4. Automatic security updates are enabled
$([ "$PASSWORDLESS_SUDO" = "yes" ] && echo "5. **Passwordless sudo is enabled** - \`${USERNAME}\` can run sudo without a password")

---
*Generated by [NOCOS Preseed Generator](https://github.com/ray-berg/unattended-linux)*
EOF

    echo "$file"
}

# =============================================================================
# SUMMARY AND COMPLETION
# =============================================================================

show_summary() {
    print_section "📊 Configuration Summary"

    echo -e "  ${WHITE}┌──────────────────────────────────────────────────────────────────────┐${NC}"
    echo -e "  ${WHITE}│${NC}  ${BOLD}System${NC}                                                            ${WHITE}│${NC}"
    echo -e "  ${WHITE}├──────────────────────────────────────────────────────────────────────┤${NC}"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "Hostname:" "${HOSTNAME}.${DOMAIN}"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "Username:" "${USERNAME}"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "Deployment Type:" "${DEPLOYMENT_TYPE}"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "Ubuntu Version:" "${UBUNTU_VERSION} LTS"
    echo -e "  ${WHITE}├──────────────────────────────────────────────────────────────────────┤${NC}"
    echo -e "  ${WHITE}│${NC}  ${BOLD}Network${NC}                                                           ${WHITE}│${NC}"
    echo -e "  ${WHITE}├──────────────────────────────────────────────────────────────────────┤${NC}"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "Configuration:" "${NETWORK_TYPE}"
    if [ "$NETWORK_TYPE" = "static" ]; then
        printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "IP Address:" "${IP_ADDRESS}/${NETMASK}"
        printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "Gateway:" "${GATEWAY}"
        printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "DNS:" "${DNS_SERVERS}"
    fi
    echo -e "  ${WHITE}├──────────────────────────────────────────────────────────────────────┤${NC}"
    echo -e "  ${WHITE}│${NC}  ${BOLD}Security${NC}                                                          ${WHITE}│${NC}"
    echo -e "  ${WHITE}├──────────────────────────────────────────────────────────────────────┤${NC}"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "SSH Port:" "${SSH_PORT}"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "SSH Key:" "$([ -n "$SSH_KEY" ] && echo "Configured" || echo "Not configured")"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "Passwordless Sudo:" "$([ "$PASSWORDLESS_SUDO" = "yes" ] && echo "Yes (NOPASSWD)" || echo "No (password required)")"
    printf "  ${WHITE}│${NC}  %-22s ${CYAN}%-45s${NC} ${WHITE}│${NC}\n" "Disk Layout:" "${DISK_LAYOUT}"
    echo -e "  ${WHITE}└──────────────────────────────────────────────────────────────────────┘${NC}"
}

show_completion() {
    echo ""
    echo -e "${GREEN}"
    cat << 'EOF'
  ╔════════════════════════════════════════════════════════════════════════╗
  ║                                                                        ║
  ║   ██████╗  ██████╗ ███╗   ██╗███████╗██╗                              ║
  ║   ██╔══██╗██╔═══██╗████╗  ██║██╔════╝██║                              ║
  ║   ██║  ██║██║   ██║██╔██╗ ██║█████╗  ██║                              ║
  ║   ██║  ██║██║   ██║██║╚██╗██║██╔══╝  ╚═╝                              ║
  ║   ██████╔╝╚██████╔╝██║ ╚████║███████╗██╗                              ║
  ║   ╚═════╝  ╚═════╝ ╚═╝  ╚═══╝╚══════╝╚═╝                              ║
  ║                                                                        ║
  ╚════════════════════════════════════════════════════════════════════════╝
EOF
    echo -e "${NC}"

    echo -e "  ${WHITE}Files generated in: ${CYAN}${OUTPUT_DIR}/${NC}"
    echo ""

    for f in "$OUTPUT_DIR"/*; do
        if [ -f "$f" ]; then
            local size=$(ls -lh "$f" 2>/dev/null | awk '{print $5}')
            local name=$(basename "$f")
            printf "    ${GREEN}✓${NC} %-20s %s\n" "$name" "(${size})"
        fi
    done

    echo ""
    echo -e "  ${YELLOW}Quick Start:${NC}"
    echo ""
    if [ -n "$GITHUB_RAW_URL" ]; then
        echo -e "    ${WHITE}1.${NC} Commit and push to GitHub"
        echo -e "    ${WHITE}2.${NC} Boot Ubuntu installer with:"
        echo -e "       ${CYAN}autoinstall ds=nocloud-net;s=${GITHUB_RAW_URL}/output/${HOSTNAME}/${NC}"
    else
        echo -e "    ${WHITE}1.${NC} Host files on HTTP server or copy to USB"
        echo -e "    ${WHITE}2.${NC} Boot Ubuntu installer with autoinstall parameter"
    fi
    echo -e "    ${WHITE}3.${NC} Run ${CYAN}post-install.sh${NC} after first boot"
    echo ""
    echo -e "  ${MAGENTA}Happy deploying! May your servers be stable and your uptime legendary! 🚀${NC}"
    echo ""
}

# =============================================================================
# MAIN
# =============================================================================

main() {
    # Check dependencies
    check_dependencies

    # Show welcome
    show_banner

    echo -e "  ${WHITE}Welcome to the NOCOS Ubuntu Server Preseed Generator!${NC}"
    echo ""
    echo -e "  ${CYAN}This wizard creates configuration files for automated${NC}"
    echo -e "  ${CYAN}Ubuntu Server installations via cloud-init autoinstall.${NC}"
    echo ""
    echo -e "  ${DIM}Press Enter to begin...${NC}"
    read -r

    # Gather all configuration
    show_deployment_menu
    gather_basic_info
    gather_user_info
    gather_locale_info
    gather_network_info
    gather_disk_info
    gather_ubuntu_version
    gather_github_info

    # Show summary and confirm
    show_summary

    echo ""
    if ask_yes_no "Generate configuration files?" "y"; then
        print_section "🔧 Generating Files"

        fun_loading
        generate_autoinstall_yaml > /dev/null
        print_success "user-data (autoinstall)"

        fun_loading
        generate_meta_data > /dev/null
        print_success "meta-data"

        fun_loading
        generate_vendor_data > /dev/null
        print_success "vendor-data"

        fun_loading
        generate_legacy_preseed > /dev/null
        print_success "preseed.cfg (legacy)"

        fun_loading
        generate_post_install_script > /dev/null
        print_success "post-install.sh"

        fun_loading
        generate_grub_entry > /dev/null
        print_success "grub-entry.cfg"

        fun_loading
        generate_readme_for_host > /dev/null
        print_success "README.md"

        show_completion
    else
        echo ""
        print_warning "Cancelled - no files generated"
        rmdir "$OUTPUT_DIR" 2>/dev/null || true
        echo ""
    fi
}

# Run
main "$@"
