#!/bin/bash
# Steam Deck Network Tricorder - Installation Script
# Installs all required packages for network diagnostics

set -e

echo "════════════════════════════════════════════════════════"
echo "  Network Tricorder - Steam Deck Installation"
echo "════════════════════════════════════════════════════════"
echo

# Check if running on Steam Deck
if [ ! -f /etc/os-release ] || ! grep -q "steamdeck" /etc/os-release; then
    echo "⚠️  Warning: This doesn't appear to be a Steam Deck"
    read -p "Continue anyway? (y/N) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Check if running as root
if [ "$EUID" -eq 0 ]; then
    echo "❌ Don't run this as root. It will use sudo when needed."
    exit 1
fi

echo "📦 Step 1: Disable read-only filesystem"
echo "This allows package installation on SteamOS"
sudo steamos-readonly disable || {
    echo "⚠️  steamos-readonly command not found (might not be SteamOS 3.x)"
    echo "Continuing anyway..."
}

echo
echo "📦 Step 2: Update package database"
sudo pacman -Sy

echo
echo "📦 Step 3: Install network diagnostic tools"
echo "This may take a few minutes..."

# Core networking tools
PACKAGES=(
    # Network scanning and discovery
    "nmap"              # Network scanner
    "lldpd"             # LLDP daemon and client
    "tcpdump"           # Packet capture
    "wireshark-cli"     # Command-line Wireshark (tshark)

    # Network monitoring
    "iftop"             # Bandwidth monitor
    "nethogs"           # Per-process bandwidth monitor
    "iotop"             # I/O monitor
    "bmon"              # Bandwidth monitor

    # Network utilities
    "ethtool"           # Ethernet device settings
    "iproute2"          # ip command (usually pre-installed)
    "net-tools"         # ifconfig, netstat (legacy)
    "bind-tools"        # dig, nslookup
    "traceroute"        # Traceroute utility
    "mtr"               # Combined ping/traceroute

    # Connection tools
    "openssh"           # SSH client (usually pre-installed)
    "tmux"              # Terminal multiplexer
    "screen"            # Alternative terminal multiplexer

    # Development tools
    "python"            # Python 3
    "python-pip"        # Python package manager
    "git"               # Version control
    "vim"               # Text editor
    "base-devel"        # Build tools (gcc, make, etc.)
)

for package in "${PACKAGES[@]}"; do
    echo "  → Installing $package..."
    sudo pacman -S --noconfirm "$package" 2>&1 | grep -v "warning: " || true
done

echo
echo "📦 Step 4: Install Python packages"
pip install --user --upgrade pip
pip install --user \
    scapy \
    netifaces \
    pyshark \
    anthropic \
    requests \
    pyyaml \
    jinja2

echo
echo "📦 Step 5: Enable LLDP daemon"
sudo systemctl enable lldpd
sudo systemctl start lldpd

echo
echo "📦 Step 6: Configure network tools"

# Allow regular user to run tcpdump
sudo setcap cap_net_raw,cap_net_admin=eip /usr/bin/tcpdump || {
    echo "⚠️  Could not set capabilities for tcpdump. You'll need sudo."
}

# Add user to wireshark group (if exists)
if getent group wireshark > /dev/null; then
    sudo usermod -a -G wireshark "$USER"
    echo "✓ Added $USER to wireshark group (re-login to take effect)"
fi

echo
echo "📦 Step 7: Create project structure"
cd ~
mkdir -p ~/steamdeck-network-tricorder/{scripts,configs,templates,logs,captures}
cd ~/steamdeck-network-tricorder

# Create basic .gitignore
cat > .gitignore <<'EOF'
logs/
captures/
*.pcap
*.pcapng
.env
credentials.yml
EOF

echo
echo "📦 Step 8: Verify installation"
echo
echo "Checking installed tools:"
echo "  → nmap:      $(which nmap 2>/dev/null && echo '✓' || echo '✗ MISSING')"
echo "  → lldpcli:   $(which lldpcli 2>/dev/null && echo '✓' || echo '✗ MISSING')"
echo "  → tcpdump:   $(which tcpdump 2>/dev/null && echo '✓' || echo '✗ MISSING')"
echo "  → tshark:    $(which tshark 2>/dev/null && echo '✓' || echo '✗ MISSING')"
echo "  → ethtool:   $(which ethtool 2>/dev/null && echo '✓' || echo '✗ MISSING')"
echo "  → tmux:      $(which tmux 2>/dev/null && echo '✓' || echo '✗ MISSING')"
echo "  → python3:   $(which python3 2>/dev/null && echo '✓' || echo '✗ MISSING')"

echo
echo "Checking Python packages:"
python3 -c "import scapy" 2>/dev/null && echo "  → scapy:     ✓" || echo "  → scapy:     ✗ MISSING"
python3 -c "import netifaces" 2>/dev/null && echo "  → netifaces: ✓" || echo "  → netifaces: ✗ MISSING"
python3 -c "import anthropic" 2>/dev/null && echo "  → anthropic: ✓" || echo "  → anthropic: ✗ MISSING"

echo
echo "════════════════════════════════════════════════════════"
echo "  ✓ Installation Complete!"
echo "════════════════════════════════════════════════════════"
echo
echo "Next steps:"
echo "  1. Re-enable read-only filesystem (recommended):"
echo "     sudo steamos-readonly enable"
echo
echo "  2. Test USB-C ethernet adapter:"
echo "     ip addr show"
echo "     (Should see eth0 or similar)"
echo
echo "  3. Test LLDP discovery:"
echo "     sudo lldpcli show neighbors"
echo
echo "  4. Run initial network scan:"
echo "     cd ~/steamdeck-network-tricorder"
echo "     ./scripts/port-analysis.sh eth0"
echo
echo "  5. Set up Claude API key for LLM agent:"
echo "     echo 'ANTHROPIC_API_KEY=sk-...' > ~/.config/claude-api-key"
echo
echo "📖 Full documentation: ~/steamdeck-network-tricorder/README.md"
echo
