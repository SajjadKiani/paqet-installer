#!/bin/bash

################################################################################
# paqet Auto-Installer Script
# Fully automated installation for both client and server
# Repository: https://github.com/hanselime/paqet
################################################################################

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Configuration
PAQET_VERSION="v1.0.0-alpha.14"
INSTALL_DIR="/opt/paqet"
CONFIG_FILE="${INSTALL_DIR}/config.yaml"
SERVICE_NAME="paqet"

################################################################################
# Helper Functions
################################################################################

print_banner() {
    echo -e "${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}           ${BOLD}paqet Auto-Installer${NC}                           ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}   Raw Socket Packet-Level Proxy with KCP Transport       ${CYAN}║${NC}"
    echo -e "${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root (use sudo)"
        exit 1
    fi
}

# When the script is piped through `curl ... | sudo bash`, stdin is the
# script body itself, so any `read -p` would consume script lines instead
# of waiting for the user. Re-attach stdin to the controlling terminal if
# one is available so interactive prompts work.
attach_tty_stdin() {
    if [[ ! -t 0 ]]; then
        if [[ -r /dev/tty ]]; then
            exec </dev/tty
        else
            log_error "No interactive terminal available."
            log_error "Run the installer directly instead of piping through curl, e.g.:"
            log_error "  curl -fsSL <url> -o paqet-installer.sh && sudo bash paqet-installer.sh"
            exit 1
        fi
    fi
}

detect_os() {
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        OS="linux"
        if [[ -f /etc/os-release ]]; then
            . /etc/os-release
            DISTRO=$ID
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        OS="darwin"
        DISTRO="macos"
    else
        log_error "Unsupported operating system: $OSTYPE"
        exit 1
    fi
}

detect_arch() {
    ARCH=$(uname -m)
    case $ARCH in
        x86_64)
            ARCH="amd64"
            ;;
        aarch64|arm64)
            ARCH="arm64"
            ;;
        armv7l)
            ARCH="armv7"
            ;;
        *)
            log_error "Unsupported architecture: $ARCH"
            exit 1
            ;;
    esac
}

install_dependencies() {
    log_info "Installing dependencies..."
    
    if [[ "$OS" == "linux" ]]; then
        if command -v apt-get &> /dev/null; then
            apt-get update -qq
            apt-get install -y -qq libpcap-dev curl
        elif command -v yum &> /dev/null; then
            yum install -y -q libpcap-devel curl
        elif command -v dnf &> /dev/null; then
            dnf install -y -q libpcap-devel curl
        else
            log_error "Unsupported package manager"
            exit 1
        fi
    elif [[ "$OS" == "darwin" ]]; then
        if ! command -v brew &> /dev/null; then
            log_warn "Homebrew not found. libpcap should be pre-installed on macOS."
        fi
    fi
    
    log_success "Dependencies installed"
}

download_paqet() {
    log_info "Downloading paqet ${PAQET_VERSION} for ${OS}-${ARCH}..."

    ARCHIVE_NAME="paqet-${OS}-${ARCH}-${PAQET_VERSION}.tar.gz"
    DOWNLOAD_URL="https://github.com/hanselime/paqet/releases/download/${PAQET_VERSION}/${ARCHIVE_NAME}"
    ARCHIVE_PATH="$(mktemp -t paqet.XXXXXX.tar.gz)"

    mkdir -p "$INSTALL_DIR"

    if ! curl -fSL -o "$ARCHIVE_PATH" "$DOWNLOAD_URL"; then
        log_error "Failed to download paqet. Please check version and architecture."
        log_error "URL: $DOWNLOAD_URL"
        rm -f "$ARCHIVE_PATH"
        exit 1
    fi

    # Extract the binary from the release tarball.
    # Inside the archive the binary is named with underscores: paqet_linux_amd64
    local extract_dir
    extract_dir="$(mktemp -d -t paqet.XXXXXX)"
    if ! tar -xzf "$ARCHIVE_PATH" -C "$extract_dir"; then
        log_error "Failed to extract $ARCHIVE_PATH"
        rm -rf "$ARCHIVE_PATH" "$extract_dir"
        exit 1
    fi

    local inner_binary="${extract_dir}/paqet_${OS}_${ARCH}"
    if [[ ! -f "$inner_binary" ]]; then
        log_error "Binary not found in archive: $inner_binary"
        rm -rf "$ARCHIVE_PATH" "$extract_dir"
        exit 1
    fi

    install -m 0755 "$inner_binary" "${INSTALL_DIR}/paqet"
    rm -rf "$ARCHIVE_PATH" "$extract_dir"

    log_success "paqet binary downloaded and installed to ${INSTALL_DIR}/paqet"
}

detect_network_interface() {
    log_info "Detecting network interface..."
    
    if [[ "$OS" == "linux" ]]; then
        # Get the default route interface
        INTERFACE=$(ip route | grep default | awk '{print $5}' | head -n1)
    elif [[ "$OS" == "darwin" ]]; then
        INTERFACE=$(route -n get default | grep interface | awk '{print $2}' | head -n1)
    fi
    
    if [[ -z "$INTERFACE" ]]; then
        log_error "Could not detect network interface automatically"
        read -p "Please enter your network interface name (e.g., eth0, en0): " INTERFACE
    fi
    
    log_success "Network interface: $INTERFACE"
}

detect_local_ip() {
    log_info "Detecting local IP address..."
    
    if [[ "$OS" == "linux" ]]; then
        LOCAL_IP=$(ip -4 addr show "$INTERFACE" | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n1)
    elif [[ "$OS" == "darwin" ]]; then
        LOCAL_IP=$(ifconfig "$INTERFACE" | grep "inet " | grep -v 127.0.0.1 | awk '{print $2}' | head -n1)
    fi
    
    if [[ -z "$LOCAL_IP" ]]; then
        log_error "Could not detect local IP automatically"
        read -p "Please enter your local IP address: " LOCAL_IP
    fi
    
    log_success "Local IP: $LOCAL_IP"
}

detect_gateway_mac() {
    log_info "Detecting gateway MAC address..."
    
    if [[ "$OS" == "linux" ]]; then
        GATEWAY_IP=$(ip route | grep default | awk '{print $3}' | head -n1)
        GATEWAY_MAC=$(ip neigh show "$GATEWAY_IP" | awk '{print $5}' | head -n1)
        
        # If MAC not in cache, ping gateway to populate ARP table
        if [[ -z "$GATEWAY_MAC" || "$GATEWAY_MAC" == "" ]]; then
            ping -c 1 -W 1 "$GATEWAY_IP" &>/dev/null || true
            sleep 1
            GATEWAY_MAC=$(ip neigh show "$GATEWAY_IP" | awk '{print $5}' | head -n1)
        fi
    elif [[ "$OS" == "darwin" ]]; then
        GATEWAY_IP=$(route -n get default | grep gateway | awk '{print $2}' | head -n1)
        GATEWAY_MAC=$(arp -n "$GATEWAY_IP" | grep "$GATEWAY_IP" | awk '{print $4}' | head -n1)
        
        # If MAC not in cache, ping gateway
        if [[ -z "$GATEWAY_MAC" || "$GATEWAY_MAC" == "(incomplete)" ]]; then
            ping -c 1 -W 1 "$GATEWAY_IP" &>/dev/null || true
            sleep 1
            GATEWAY_MAC=$(arp -n "$GATEWAY_IP" | grep "$GATEWAY_IP" | awk '{print $4}' | head -n1)
        fi
    fi
    
    if [[ -z "$GATEWAY_MAC" || "$GATEWAY_MAC" == "(incomplete)" ]]; then
        log_error "Could not detect gateway MAC automatically"
        read -p "Please enter your gateway/router MAC address (e.g., aa:bb:cc:dd:ee:ff): " GATEWAY_MAC
    fi
    
    log_success "Gateway MAC: $GATEWAY_MAC"
}

generate_secret_key() {
    log_info "Generating secure secret key..."
    
    # Generate a 32-character random key
    SECRET_KEY=$(head -c 24 /dev/urandom | base64 | tr -d '/+=' | head -c 32)
    
    log_success "Secret key generated: $SECRET_KEY"
}

configure_server_firewall() {
    log_info "Configuring iptables rules for server..."
    
    # Check if iptables is available
    if ! command -v iptables &> /dev/null; then
        log_warn "iptables not found. Please install iptables manually."
        return
    fi
    
    # Add NOTRACK rules to bypass connection tracking
    iptables -t raw -C PREROUTING -p tcp --dport "$SERVER_PORT" -j NOTRACK 2>/dev/null || \
        iptables -t raw -A PREROUTING -p tcp --dport "$SERVER_PORT" -j NOTRACK
    
    iptables -t raw -C OUTPUT -p tcp --sport "$SERVER_PORT" -j NOTRACK 2>/dev/null || \
        iptables -t raw -A OUTPUT -p tcp --sport "$SERVER_PORT" -j NOTRACK
    
    # Drop RST packets from kernel
    iptables -t mangle -C OUTPUT -p tcp --sport "$SERVER_PORT" --tcp-flags RST RST -j DROP 2>/dev/null || \
        iptables -t mangle -A OUTPUT -p tcp --sport "$SERVER_PORT" --tcp-flags RST RST -j DROP
    
    log_success "iptables rules configured"
    
    # Save iptables rules
    if command -v iptables-save &> /dev/null; then
        log_info "Saving iptables rules..."
        if [[ -d /etc/iptables ]]; then
            iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
        fi
        if command -v netfilter-persistent &> /dev/null; then
            netfilter-persistent save 2>/dev/null || true
        fi
    fi
}

create_client_config() {
    log_info "Creating client configuration..."
    
    cat > "$CONFIG_FILE" << EOF
# paqet Client Configuration
# Auto-generated by installer script

role: "client"

log:
  level: "info"

socks5:
  - listen: "127.0.0.1:1080"

network:
  interface: "$INTERFACE"
  ipv4:
    addr: "${LOCAL_IP}:0"
    router_mac: "$GATEWAY_MAC"

server:
  addr: "${SERVER_IP}:${SERVER_PORT}"

transport:
  protocol: "kcp"
  kcp:
    mode: "fast"
    block: "aes"
    key: "$SECRET_KEY"
EOF

    log_success "Client configuration created at $CONFIG_FILE"
}

create_server_config() {
    log_info "Creating server configuration..."
    
    cat > "$CONFIG_FILE" << EOF
# paqet Server Configuration
# Auto-generated by installer script

role: "server"

log:
  level: "info"

listen:
  addr: ":${SERVER_PORT}"

network:
  interface: "$INTERFACE"
  ipv4:
    addr: "${LOCAL_IP}:${SERVER_PORT}"
    router_mac: "$GATEWAY_MAC"

transport:
  protocol: "kcp"
  kcp:
    mode: "fast"
    block: "aes"
    key: "$SECRET_KEY"
EOF

    log_success "Server configuration created at $CONFIG_FILE"
}

create_systemd_service() {
    log_info "Creating systemd service..."
    
    cat > "/etc/systemd/system/${SERVICE_NAME}.service" << EOF
[Unit]
Description=paqet Packet-Level Proxy
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=$INSTALL_DIR
ExecStart=$INSTALL_DIR/paqet run -c $CONFIG_FILE
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    log_success "Systemd service created"
}

enable_service() {
    log_info "Enabling paqet service..."
    systemctl enable "$SERVICE_NAME"
    log_success "Service enabled (will start on boot)"
}

start_service() {
    log_info "Starting paqet service..."
    systemctl start "$SERVICE_NAME"
    sleep 2
    
    if systemctl is-active --quiet "$SERVICE_NAME"; then
        log_success "paqet service is running"
    else
        log_error "Failed to start paqet service"
        log_info "Check logs with: journalctl -u $SERVICE_NAME -f"
    fi
}

print_client_info() {
    echo ""
    echo -e "${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}              ${BOLD}CLIENT INSTALLATION COMPLETE${NC}                 ${CYAN}║${NC}"
    echo -e "${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${BOLD}Configuration Details:${NC}"
    echo -e "  ${YELLOW}►${NC} SOCKS5 Proxy: ${BOLD}127.0.0.1:1080${NC}"
    echo -e "  ${YELLOW}►${NC} Server: ${BOLD}${SERVER_IP}:${SERVER_PORT}${NC}"
    echo -e "  ${YELLOW}►${NC} Secret Key: ${BOLD}${SECRET_KEY}${NC}"
    echo ""
    echo -e "${BOLD}Usage:${NC}"
    echo -e "  Test with curl:"
    echo -e "    ${GREEN}curl https://httpbin.org/ip --proxy socks5h://127.0.0.1:1080${NC}"
    echo ""
    echo -e "  Service commands:"
    echo -e "    ${GREEN}systemctl status paqet${NC}   - Check status"
    echo -e "    ${GREEN}systemctl stop paqet${NC}     - Stop service"
    echo -e "    ${GREEN}systemctl start paqet${NC}    - Start service"
    echo -e "    ${GREEN}journalctl -u paqet -f${NC}   - View logs"
    echo ""
}

print_server_info() {
    echo ""
    echo -e "${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}              ${BOLD}SERVER INSTALLATION COMPLETE${NC}                 ${CYAN}║${NC}"
    echo -e "${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${BOLD}Configuration Details:${NC}"
    echo -e "  ${YELLOW}►${NC} Server IP: ${BOLD}${LOCAL_IP}${NC}"
    echo -e "  ${YELLOW}►${NC} Listen Port: ${BOLD}${SERVER_PORT}${NC}"
    echo -e "  ${YELLOW}►${NC} Secret Key: ${BOLD}${SECRET_KEY}${NC}"
    echo ""
    echo -e "${BOLD}Share with clients:${NC}"
    echo -e "  Server: ${BOLD}${LOCAL_IP}:${SERVER_PORT}${NC}"
    echo -e "  Key: ${BOLD}${SECRET_KEY}${NC}"
    echo ""
    echo -e "${BOLD}Service commands:${NC}"
    echo -e "  ${GREEN}systemctl status paqet${NC}   - Check status"
    echo -e "  ${GREEN}systemctl stop paqet${NC}     - Stop service"
    echo -e "  ${GREEN}systemctl start paqet${NC}    - Start service"
    echo -e "  ${GREEN}journalctl -u paqet -f${NC}   - View logs"
    echo ""
    echo -e "${YELLOW}Note: Make sure port ${SERVER_PORT} is open in your firewall/security groups${NC}"
    echo ""
}

################################################################################
# Main Installation Flow
################################################################################

main() {
    print_banner
    check_root
    attach_tty_stdin
    
    # Detect system
    detect_os
    detect_arch
    
    log_info "Detected: ${OS} (${DISTRO}) ${ARCH}"
    
    # Ask for installation mode
    echo -e "${BOLD}Select installation mode:${NC}"
    echo "  1) Server"
    echo "  2) Client"
    read -p "Enter choice [1-2]: " MODE
    
    case $MODE in
        1)
            INSTALL_MODE="server"
            ;;
        2)
            INSTALL_MODE="client"
            ;;
        *)
            log_error "Invalid choice"
            exit 1
            ;;
    esac
    
    # Install dependencies and download binary
    install_dependencies
    download_paqet
    
    # Detect network settings
    detect_network_interface
    detect_local_ip
    detect_gateway_mac
    
    if [[ "$INSTALL_MODE" == "server" ]]; then
        # Server configuration
        read -p "Enter server listen port (e.g., 9999): " SERVER_PORT
        SERVER_PORT=${SERVER_PORT:-9999}
        
        generate_secret_key
        create_server_config
        configure_server_firewall
        
        # Create and start service
        if command -v systemctl &> /dev/null; then
            create_systemd_service
            enable_service
            start_service
        else
            log_warn "systemd not found. You'll need to run paqet manually:"
            log_info "sudo ${INSTALL_DIR}/paqet run -c ${CONFIG_FILE}"
        fi
        
        print_server_info
        
    else
        # Client configuration
        read -p "Enter server IP address: " SERVER_IP
        read -p "Enter server port (e.g., 9999): " SERVER_PORT
        SERVER_PORT=${SERVER_PORT:-9999}
        read -p "Enter secret key (must match server): " SECRET_KEY
        
        create_client_config
        
        # Create and start service
        if command -v systemctl &> /dev/null; then
            create_systemd_service
            enable_service
            start_service
        else
            log_warn "systemd not found. You'll need to run paqet manually:"
            log_info "sudo ${INSTALL_DIR}/paqet run -c ${CONFIG_FILE}"
        fi
        
        print_client_info
    fi
}

# Run main function
main "$@"