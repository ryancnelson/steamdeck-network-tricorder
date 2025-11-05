#!/bin/bash
# Port Analysis Script - "What's on this port?"
# Performs comprehensive passive and active analysis of a network port

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
INTERFACE="${1:-}"

# If no interface specified, show usage and exit
if [ -z "$INTERFACE" ]; then
    echo "Usage: $0 <interface>"
    echo
    echo "Available interfaces:"
    ip -br link show
    exit 1
fi
TIMEOUT=30
CAPTURE_DIR="$HOME/steamdeck-network-tricorder/captures"
LOG_DIR="$HOME/steamdeck-network-tricorder/logs"

# Create directories
mkdir -p "$CAPTURE_DIR" "$LOG_DIR"

# Log file
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
LOGFILE="$LOG_DIR/port-analysis-${INTERFACE}-${TIMESTAMP}.log"

# Helper functions
log() {
    echo -e "$1" | tee -a "$LOGFILE"
}

header() {
    log "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    log "${BLUE}  $1${NC}"
    log "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

section() {
    log "\n${YELLOW}▶ $1${NC}"
}

success() {
    log "${GREEN}✓${NC} $1"
}

error() {
    log "${RED}✗${NC} $1"
}

warning() {
    log "${YELLOW}⚠${NC} $1"
}

# Check if interface exists
if ! ip link show "$INTERFACE" &>/dev/null; then
    error "Interface $INTERFACE not found"
    echo
    echo "Available interfaces:"
    ip -br link show
    exit 1
fi

# Start analysis
clear
header "Network Port Analysis: $INTERFACE"
log "Timestamp: $(date)"
log "Logfile: $LOGFILE"

# ═══════════════════════════════════════════════════════════
# 1. Interface Information
# ═══════════════════════════════════════════════════════════
section "Interface Information"

log "$(ip addr show "$INTERFACE")"
log ""

if command -v ethtool &>/dev/null; then
    if sudo -n ethtool "$INTERFACE" &>/dev/null; then
        log "Link Status:"
        sudo ethtool "$INTERFACE" | grep -E "Speed|Duplex|Link detected|Auto-negotiation" | while read -r line; do
            log "  $line"
        done
    else
        warning "ethtool requires sudo - skipping detailed link info"
    fi
fi

# ═══════════════════════════════════════════════════════════
# 2. CDP/LLDP Discovery
# ═══════════════════════════════════════════════════════════
section "CDP/LLDP Discovery (${TIMEOUT}s timeout)"

if command -v lldpcli &>/dev/null; then
    log "Listening for LLDP packets..."

    # Start lldpd if not running
    if ! systemctl is-active --quiet lldpd 2>/dev/null; then
        if sudo -n systemctl start lldpd 2>/dev/null; then
            success "Started lldpd daemon"
            sleep 2
        else
            warning "Could not start lldpd - may need sudo"
        fi
    fi

    # Give it time to collect packets
    sleep 5

    LLDP_OUTPUT=$(sudo lldpcli show neighbors 2>/dev/null || echo "No LLDP data")
    if echo "$LLDP_OUTPUT" | grep -q "No LLDP"; then
        warning "No LLDP neighbors detected (port may not send LLDP)"
    else
        success "LLDP data found:"
        log "$LLDP_OUTPUT"
    fi
else
    error "lldpcli not installed - install with: sudo pacman -S lldpd"
fi

# Try to capture raw CDP packets (Cisco)
section "Checking for CDP packets"
if command -v tcpdump &>/dev/null; then
    log "Listening for CDP broadcasts..."
    PCAP_FILE="$CAPTURE_DIR/cdp-${INTERFACE}-${TIMESTAMP}.pcap"

    timeout 10 sudo tcpdump -i "$INTERFACE" -c 5 -w "$PCAP_FILE" \
        'ether dst 01:00:0c:cc:cc:cc' 2>/dev/null || true

    if [ -f "$PCAP_FILE" ] && [ -s "$PCAP_FILE" ]; then
        success "CDP packets captured to: $PCAP_FILE"
        if command -v tshark &>/dev/null; then
            log "$(tshark -r "$PCAP_FILE" -V 2>/dev/null | grep -A20 'Cisco Discovery Protocol' || echo 'No CDP data in capture')"
        fi
    else
        warning "No CDP packets detected (port may not send CDP)"
        rm -f "$PCAP_FILE"
    fi
else
    error "tcpdump not installed"
fi

# ═══════════════════════════════════════════════════════════
# 3. VLAN Detection
# ═══════════════════════════════════════════════════════════
section "VLAN Detection (${TIMEOUT}s)"

if command -v tcpdump &>/dev/null; then
    log "Listening for 802.1Q VLAN tagged packets..."
    PCAP_FILE="$CAPTURE_DIR/vlan-${INTERFACE}-${TIMESTAMP}.pcap"

    timeout "$TIMEOUT" sudo tcpdump -i "$INTERFACE" -c 100 -w "$PCAP_FILE" \
        'vlan' 2>/dev/null || true

    if [ -f "$PCAP_FILE" ] && [ -s "$PCAP_FILE" ]; then
        success "VLAN traffic captured"

        # Extract unique VLAN IDs
        if command -v tshark &>/dev/null; then
            log "Detected VLANs:"
            tshark -r "$PCAP_FILE" -T fields -e vlan.id 2>/dev/null | \
                sort -u | while read -r vlan; do
                [ -n "$vlan" ] && log "  VLAN $vlan"
            done
        fi
    else
        warning "No VLAN tagged traffic detected (may be access port)"
        rm -f "$PCAP_FILE"
    fi
fi

# ═══════════════════════════════════════════════════════════
# 4. DHCP Analysis
# ═══════════════════════════════════════════════════════════
section "DHCP Discovery"

log "Requesting DHCP configuration..."
if command -v dhclient &>/dev/null; then
    # Release any existing lease first
    sudo dhclient -r "$INTERFACE" 2>/dev/null || true
    sleep 1

    # Request new lease
    DHCP_LOG=$(mktemp)
    if timeout 30 sudo dhclient -v "$INTERFACE" 2>&1 | tee "$DHCP_LOG" | grep -E "DHCPOFFER|bound to"; then
        success "DHCP offer received"

        # Extract details
        log "\nDHCP Configuration:"
        ip addr show "$INTERFACE" | grep "inet " | while read -r line; do
            log "  $line"
        done

        log "\nDefault Gateway:"
        ip route | grep "default.*$INTERFACE" | while read -r line; do
            log "  $line"
        done

        log "\nDNS Servers:"
        if [ -f /etc/resolv.conf ]; then
            grep "nameserver" /etc/resolv.conf | while read -r line; do
                log "  $line"
            done
        fi
    else
        warning "No DHCP response received"
    fi
    rm -f "$DHCP_LOG"
else
    error "dhclient not installed"
fi

# ═══════════════════════════════════════════════════════════
# 5. Spanning Tree Detection
# ═══════════════════════════════════════════════════════════
section "Spanning Tree (STP/RSTP) Detection"

if command -v tcpdump &>/dev/null; then
    log "Listening for BPDU packets..."

    timeout 10 sudo tcpdump -i "$INTERFACE" -c 5 -v \
        'ether[20:2] == 0x2004 or ether[20:2] == 0x0000' 2>&1 | \
        grep -A10 "STP\|RSTP" || warning "No STP/RSTP BPDUs detected"
fi

# ═══════════════════════════════════════════════════════════
# 6. Local Network Scan
# ═══════════════════════════════════════════════════════════
section "Local Network Discovery"

# Get our IP and subnet
MY_IP=$(ip -4 addr show "$INTERFACE" | grep -oP '(?<=inet\s)\d+(\.\d+){3}')
MY_SUBNET=$(ip -4 addr show "$INTERFACE" | grep -oP '(?<=inet\s)\d+(\.\d+){3}/\d+')

if [ -n "$MY_SUBNET" ]; then
    log "Scanning subnet: $MY_SUBNET"

    if command -v nmap &>/dev/null; then
        log "Running nmap ping scan..."
        sudo nmap -sn -T4 "$MY_SUBNET" 2>/dev/null | grep -E "Nmap scan report|MAC Address" || true
    else
        warning "nmap not installed - skipping network scan"
    fi
else
    warning "No IP address assigned - skipping network scan"
fi

# ═══════════════════════════════════════════════════════════
# 7. Traffic Sample
# ═══════════════════════════════════════════════════════════
section "Traffic Sample (10 seconds)"

if command -v tcpdump &>/dev/null; then
    PCAP_FILE="$CAPTURE_DIR/traffic-${INTERFACE}-${TIMESTAMP}.pcap"
    log "Capturing traffic to: $PCAP_FILE"

    timeout 10 sudo tcpdump -i "$INTERFACE" -c 100 -w "$PCAP_FILE" 2>&1 | \
        grep -E "packets captured|packets received" || true

    if [ -f "$PCAP_FILE" ] && [ -s "$PCAP_FILE" ]; then
        success "Traffic captured"

        if command -v tshark &>/dev/null; then
            log "\nTop protocols:"
            tshark -r "$PCAP_FILE" -q -z io,phs 2>/dev/null | head -20 || true
        fi
    fi
fi

# ═══════════════════════════════════════════════════════════
# Summary
# ═══════════════════════════════════════════════════════════
header "Analysis Complete"

log "Results saved to: $LOGFILE"
log "Packet captures in: $CAPTURE_DIR"
log ""
log "Next steps:"
log "  • Review captures: wireshark $CAPTURE_DIR/*.pcap"
log "  • Full port scan: sudo nmap -p- $MY_IP"
log "  • Connect to switch: ssh admin@<switch-ip>"
log ""

success "Port analysis finished successfully!"
