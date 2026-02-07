# paqet Auto-Installer

A fully automated bash script to install [paqet](https://github.com/hanselime/paqet) - a bidirectional packet-level proxy using raw sockets and KCP transport.

## Quick Start

### One-Line Installation

**On Server:**
```bash
curl -fsSL https://raw.githubusercontent.com/sajjadkiani/paqet-installer/main/paqet_installer.sh | sudo bash
```

**On Client:**
```bash
curl -fsSL https://raw.githubusercontent.com/sajjadkiani/paqet-installer/main/paqet_installer.sh | sudo bash
```

### Manual Download & Run

```bash
# Download the script
curl -fsSL -o paqet_installer.sh https://raw.githubusercontent.com/sajjadkiani/paqet-installer/main/paqet_installer.sh

# Make it executable
chmod +x paqet_installer.sh

# Run with sudo
sudo ./paqet_installer.sh
```

## What is paqet?

paqet is a packet-level proxy that operates below the OS's TCP/IP stack using raw sockets. It:

- **Bypasses standard firewalls** by using `pcap` for packet capture/injection
- **Uses KCP protocol** for encrypted, reliable transport with low latency
- **Operates at packet level** - completely avoids kernel connection tracking
- **Provides SOCKS5 proxy** for client applications

Perfect for network research, penetration testing, and scenarios where traditional VPNs are blocked or detected.

## Features of This Installer

✅ **Fully Automated** - No manual configuration needed  
✅ **Auto-Detection** - Detects OS, architecture, network settings  
✅ **Dependency Management** - Installs libpcap automatically  
✅ **Firewall Configuration** - Sets up iptables rules for server  
✅ **Systemd Service** - Auto-starts on boot  
✅ **Secure Key Generation** - Creates cryptographic keys  
✅ **Support for Multiple Platforms** - Linux (Debian/Ubuntu/RHEL/CentOS/Fedora) and macOS

## System Requirements

### Server Requirements
- Linux (Debian, Ubuntu, RHEL, CentOS, Fedora) or macOS
- Root/sudo access
- Open port (default: 9999) in cloud firewall/security groups
- libpcap (installed automatically)
- iptables (Linux) for firewall rules

### Client Requirements
- Linux or macOS
- Root/sudo access
- libpcap (installed automatically)
- Network connectivity to server

## Installation Guide

### Server Installation

1. **Run the installer:**
   ```bash
   sudo ./paqet_installer.sh
   ```

2. **Select mode:**
   ```
   Select installation mode:
     1) Server
     2) Client
   Enter choice [1-2]: 1
   ```

3. **Configure port:**
   ```
   Enter server listen port (e.g., 9999): 9999
   ```

4. **Note the output:**
   ```
   ╔═══════════════════════════════════════════════════════════════╗
   ║              SERVER INSTALLATION COMPLETE                     ║
   ╚═══════════════════════════════════════════════════════════════╝
   
   Configuration Details:
     ► Server IP: 10.0.0.100
     ► Listen Port: 9999
     ► Secret Key: xK9mP2nQ7vR4sT8wY3aZ5bC1dE6fG0hJ
   
   Share with clients:
     Server: 10.0.0.100:9999
     Key: xK9mP2nQ7vR4sT8wY3aZ5bC1dE6fG0hJ
   ```

5. **Share the server address and secret key with your clients**

### Client Installation

1. **Run the installer:**
   ```bash
   sudo ./paqet_installer.sh
   ```

2. **Select mode:**
   ```
   Select installation mode:
     1) Server
     2) Client
   Enter choice [1-2]: 2
   ```

3. **Enter server details:**
   ```
   Enter server IP address: 10.0.0.100
   Enter server port (e.g., 9999): 9999
   Enter secret key (must match server): xK9mP2nQ7vR4sT8wY3aZ5bC1dE6fG0hJ
   ```

4. **Test the connection:**
   ```bash
   curl https://httpbin.org/ip --proxy socks5h://127.0.0.1:1080
   ```

   You should see your server's public IP address if everything is working correctly.

## Usage

### Testing the SOCKS5 Proxy

```bash
# Test with curl
curl https://httpbin.org/ip --proxy socks5h://127.0.0.1:1080

# Test with wget
wget -e use_proxy=yes -e http_proxy=127.0.0.1:1080 https://httpbin.org/ip

# Configure Firefox/Chrome to use SOCKS5 proxy at 127.0.0.1:1080
```

### Service Management

```bash
# Check status
sudo systemctl status paqet

# View logs
sudo journalctl -u paqet -f

# Stop service
sudo systemctl stop paqet

# Start service
sudo systemctl start paqet

# Restart service
sudo systemctl restart paqet

# Disable auto-start
sudo systemctl disable paqet
```

### Manual Operation (Without systemd)

```bash
# Run directly
sudo /opt/paqet/paqet run -c /opt/paqet/config.yaml

# Run in background
sudo /opt/paqet/paqet run -c /opt/paqet/config.yaml &
```

## What the Installer Does

### Server Installation Steps

1. ✓ Detects OS and architecture
2. ✓ Installs libpcap-dev (Debian/Ubuntu) or libpcap-devel (RHEL/CentOS)
3. ✓ Downloads latest paqet binary for your system
4. ✓ Auto-detects network interface, local IP, and gateway MAC
5. ✓ Generates cryptographically secure secret key
6. ✓ Creates server configuration at `/opt/paqet/config.yaml`
7. ✓ Configures iptables rules to bypass kernel TCP/IP stack:
   - Adds NOTRACK rules for the listen port
   - Drops kernel RST packets
8. ✓ Creates systemd service at `/etc/systemd/system/paqet.service`
9. ✓ Enables and starts the service

### Client Installation Steps

1. ✓ Detects OS and architecture
2. ✓ Installs libpcap-dev (Debian/Ubuntu) or libpcap-devel (RHEL/CentOS)
3. ✓ Downloads latest paqet binary for your system
4. ✓ Auto-detects network interface, local IP, and gateway MAC
5. ✓ Creates client configuration with SOCKS5 proxy at `127.0.0.1:1080`
6. ✓ Creates systemd service at `/etc/systemd/system/paqet.service`
7. ✓ Enables and starts the service

## Installation Locations

```
/opt/paqet/
├── paqet              # Binary executable
└── config.yaml        # Configuration file

/etc/systemd/system/
└── paqet.service      # Systemd service file
```

## Configuration Files

### Server Configuration
Located at `/opt/paqet/config.yaml`:

```yaml
role: "server"

log:
  level: "info"

listen:
  addr: ":9999"

network:
  interface: "eth0"
  ipv4:
    addr: "10.0.0.100:9999"
    router_mac: "aa:bb:cc:dd:ee:ff"

transport:
  protocol: "kcp"
  kcp:
    mode: "fast"
    block: "aes"
    key: "xK9mP2nQ7vR4sT8wY3aZ5bC1dE6fG0hJ"
```

### Client Configuration
Located at `/opt/paqet/config.yaml`:

```yaml
role: "client"

log:
  level: "info"

socks5:
  - listen: "127.0.0.1:1080"

network:
  interface: "en0"
  ipv4:
    addr: "192.168.1.100:0"
    router_mac: "aa:bb:cc:dd:ee:ff"

server:
  addr: "10.0.0.100:9999"

transport:
  protocol: "kcp"
  kcp:
    mode: "fast"
    block: "aes"
    key: "xK9mP2nQ7vR4sT8wY3aZ5bC1dE6fG0hJ"
```

## Firewall Configuration

### Server Firewall (Automatic)

The installer automatically configures iptables on the server:

```bash
# Bypass connection tracking
sudo iptables -t raw -A PREROUTING -p tcp --dport 9999 -j NOTRACK
sudo iptables -t raw -A OUTPUT -p tcp --sport 9999 -j NOTRACK

# Drop kernel RST packets
sudo iptables -t mangle -A OUTPUT -p tcp --sport 9999 --tcp-flags RST RST -j DROP
```

**These rules are critical** because paqet operates below the kernel TCP/IP stack. Without them, the kernel will send RST packets that corrupt the connection.

### Cloud Provider Firewalls

If running on cloud providers (AWS, GCP, Azure, etc.), you must also open the server port in your security group/firewall:

**AWS Security Group:**
```
Type: Custom TCP
Port: 9999
Source: 0.0.0.0/0 (or restrict to client IPs)
```

**GCP Firewall Rule:**
```bash
gcloud compute firewall-rules create allow-paqet \
    --allow tcp:9999 \
    --source-ranges 0.0.0.0/0
```

**Azure Network Security Group:**
```
Priority: 100
Name: Allow-Paqet
Port: 9999
Protocol: TCP
Source: Any
Action: Allow
```

## Troubleshooting

### Connection Timeout

**Check server is running:**
```bash
sudo systemctl status paqet
sudo journalctl -u paqet -f
```

**Verify iptables rules:**
```bash
sudo iptables -t raw -L -n -v | grep 9999
sudo iptables -t mangle -L -n -v | grep 9999
```

**Check cloud firewall:**
- Ensure port 9999 is open in security groups/firewall rules

**Test server connectivity:**
```bash
# From client machine
telnet SERVER_IP 9999
nc -zv SERVER_IP 9999
```

### Permission Denied

Ensure you're running with sudo:
```bash
sudo ./paqet_installer.sh
sudo systemctl start paqet
```

### Wrong Secret Key

Client and server must have **identical** secret keys:

```bash
# On server
sudo cat /opt/paqet/config.yaml | grep key

# On client  
sudo cat /opt/paqet/config.yaml | grep key
```

### Network Interface Detection Failed

Manually specify your interface:
```bash
# List interfaces
ip link show        # Linux
ifconfig            # macOS

# Edit config
sudo nano /opt/paqet/config.yaml
# Change 'interface' value to correct one
sudo systemctl restart paqet
```

### Gateway MAC Not Detected

Find it manually:
```bash
# Linux
ip route | grep default                    # Get gateway IP
ip neigh show GATEWAY_IP                   # Get MAC

# macOS
route -n get default | grep gateway        # Get gateway IP
arp -n GATEWAY_IP                          # Get MAC

# Update config
sudo nano /opt/paqet/config.yaml
# Change 'router_mac' value
sudo systemctl restart paqet
```

### Service Won't Start

Check logs for detailed errors:
```bash
sudo journalctl -u paqet -n 50 --no-pager
```

Common issues:
- Port already in use: Change port in config
- Interface doesn't exist: Fix interface name in config
- libpcap not found: Reinstall dependencies

### Test with paqet Commands

```bash
# Generate new secret key
sudo /opt/paqet/paqet secret

# Ping server (from client)
sudo /opt/paqet/paqet ping -c /opt/paqet/config.yaml

# Dump packets (debugging)
sudo /opt/paqet/paqet dump -p 9999
```

## Uninstallation

```bash
# Stop and disable service
sudo systemctl stop paqet
sudo systemctl disable paqet

# Remove files
sudo rm -rf /opt/paqet
sudo rm /etc/systemd/system/paqet.service

# Remove iptables rules (server only)
sudo iptables -t raw -D PREROUTING -p tcp --dport 9999 -j NOTRACK
sudo iptables -t raw -D OUTPUT -p tcp --sport 9999 -j NOTRACK
sudo iptables -t mangle -D OUTPUT -p tcp --sport 9999 --tcp-flags RST RST -j DROP

# Reload systemd
sudo systemctl daemon-reload
```

## Security Considerations

⚠️ **Important Security Notes:**

1. **Secret Key Security:** The KCP secret key is stored in plaintext in the config file. Protect it:
   ```bash
   sudo chmod 600 /opt/paqet/config.yaml
   ```

2. **Firewall Bypass:** paqet operates below standard firewalls (ufw, firewalld). Only iptables can restrict it.

3. **Root Required:** paqet requires root privileges to use raw sockets.

4. **Network Visibility:** While encrypted, raw packet traffic patterns may be detectable by sophisticated network monitoring.

5. **Use Case:** This tool is designed for legitimate network research, testing, and educational purposes.

## Advanced Configuration

### Change SOCKS5 Port

Edit `/opt/paqet/config.yaml`:
```yaml
socks5:
  - listen: "127.0.0.1:8080"  # Change from 1080
```

Restart: `sudo systemctl restart paqet`

### Add Port Forwarding

Instead of SOCKS5, forward a specific port:

```yaml
# Client config
forward:
  - listen: "127.0.0.1:8080"
    target: "192.168.1.100:80"
    protocol: "tcp"
```

### Change Encryption

Edit both server and client configs:
```yaml
transport:
  kcp:
    block: "aes"     # Options: aes, tea, xor, none, null
    mode: "fast"     # Options: fast, normal, fast2, fast3
```

### Enable Debug Logging

```yaml
log:
  level: "debug"     # Options: none, debug, info, warn, error, fatal
```

## Performance Tuning

### KCP Modes

- `fast` - Balanced (default)
- `fast2` - Lower latency, higher bandwidth usage
- `fast3` - Lowest latency, highest bandwidth usage
- `normal` - Conservative, best for unreliable networks

Edit config:
```yaml
transport:
  kcp:
    mode: "fast3"
```

### TCP Flags

Customize packet patterns:
```yaml
network:
  tcp:
    local_flag: ["PA"]     # Push + Ack
    remote_flag: ["PA"]
```

## Architecture

```
┌─────────────┐         ┌──────────────┐         ┌──────────────┐
│   Client    │  SOCKS5 │    paqet     │  Raw    │    paqet     │
│ Application │────────▶│    Client    │─ Packet ─▶    Server    │
│ (curl, etc) │         │ (localhost)  │  (KCP)  │  (Remote IP) │
└─────────────┘         └──────────────┘         └──────────────┘
                              │                         │
                              │                         ▼
                              │                  ┌──────────────┐
                              │                  │   Target     │
                              │                  │   Service    │
                              │                  │ (httpbin.org)│
                              │                  └──────────────┘
                              ▼
                        ┌──────────────┐
                        │    pcap      │
                        │  (Bypass OS) │
                        └──────────────┘
```

## Supported Platforms

| OS | Architecture | Status |
|---|---|---|
| Linux | amd64 | ✅ Fully Supported |
| Linux | arm64 | ✅ Fully Supported |
| Linux | armv7 | ✅ Fully Supported |
| macOS | amd64 | ✅ Fully Supported |
| macOS | arm64 (M1/M2) | ✅ Fully Supported |
| Windows | amd64 | ⚠️ Manual Only (requires Npcap) |

## FAQ

**Q: Why does it need root/sudo?**  
A: Raw socket operations require elevated privileges.

**Q: Will this bypass my corporate firewall?**  
A: Possibly, but use responsibly and only on networks you have permission to use.

**Q: Is the traffic encrypted?**  
A: Yes, KCP provides AES encryption by default.

**Q: Can I use this for gaming?**  
A: KCP is designed for low-latency scenarios, but paqet's SOCKS5 interface may add overhead.

**Q: What ports does the client use?**  
A: Client uses random high ports (configured with `:0` in the config).

**Q: Does this work with UDP?**  
A: Currently only TCP is supported. UDP support may come in future versions.

**Q: Can I run multiple clients on one machine?**  
A: Yes, but you'll need to use different SOCKS5 ports for each.

## Contributing

Found a bug or have a feature request? Please open an issue on the [paqet repository](https://github.com/hanselime/paqet).

## License

This installer script is provided as-is for the paqet project. paqet itself is licensed under the MIT License.

## Acknowledgments

- [paqet](https://github.com/hanselime/paqet) - The packet-level proxy tool
- [KCP](https://github.com/skywind3000/kcp) - Fast and reliable ARQ protocol
- [gopacket](https://github.com/google/gopacket) - Packet processing library

## Disclaimer

⚠️ **Important:** This tool is intended for educational purposes, network research, and legitimate testing scenarios only. Users are responsible for ensuring they have proper authorization to use this tool on any network. Unauthorized access to computer networks is illegal. Always obtain explicit permission before testing or using this tool on networks you don't own.

---

**Support:** For issues related to paqet itself, visit the [official repository](https://github.com/hanselime/paqet)


# 🧩 1. Install V2Ray on client VPS (Optional)

SSH into your server first.

### ✅ Install using official script

```bash
bash <(curl -Ls https://raw.githubusercontent.com/v2fly/fhs-install-v2ray/master/install-release.sh)
```

After install finishes, V2Ray files are usually here:

```
/usr/local/etc/v2ray/config.json
```


## ⚙️ 2. Configure V2Ray to Use Port 1080

Open config:

```bash
sudo nano /usr/local/etc/v2ray/config.json
```

Replace content with this simple **SOCKS proxy config**:

```json
{
  "inbounds": [
    {
      "port": 1081,
      "protocol": "vmess",
      "settings": {
        "clients": [
          {
            "id": "PUT-UUID-HERE",
            "alterId": 0
          }
        ]
      },
      "streamSettings": {
        "network": "tcp"
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "socks",
      "settings": {
        "servers": [
          {
            "address": "127.0.0.1",
            "port": 1080
          }
        ]
      }
    }
  ]
}
```

Generate UUID:
```
cat /proc/sys/kernel/random/uuid
```


## 🚀 3. Start V2Ray

```bash
sudo systemctl restart v2ray
sudo systemctl enable v2ray
```

Check status:

```bash
sudo systemctl status v2ray
```


## 🔥 4. Open Port 1081 in Firewall

If using UFW:

```bash
sudo ufw allow 1081/tcp
```