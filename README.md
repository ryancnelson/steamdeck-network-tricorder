# Network Engineer's Tricorder

A Steam Deck-based portable network diagnostics and configuration tool.

> **⚠️ Work in Progress**: This project is actively under development. Phase 1 (passive network analysis) is complete and tested. Active scanning tools are partially implemented. LLM agent integration (Phase 5) is planned but not yet started.

## Origin Story

This project was born and (then vibe-coded) after the confluence of two events:
1. Me having a deep appreciation for the Steam Deck OLED's excellent controls and screen
2. Me misplacing my awesome [Netool.io Pro2](https://netool.io/) device right before a trip

If you can't find your network diagnostics tool, why not turn your gaming handheld into one?

## Concept

Transform the Steam Deck into a powerful network engineer's field device combining:
- Passive network analysis (CDP/LLDP, VLAN detection, traffic monitoring)
- Active network scanning (nmap, port discovery)
- Interactive router/switch configuration (SSH + tmux + LLM agent)
- Portable, battery-powered form factor

## Hardware

- **Platform:** Steam Deck (Arch Linux in Desktop Mode)
- **Network:** USB-C Ethernet adapter
- **Power:** Built-in battery (2-8 hours runtime)
- **Display:** 7" touchscreen (1280x800)
- **Input:** Keyboard + trackpads + touchscreen

## Architecture

```
┌─────────────────────────────────────────┐
│          Steam Deck Desktop             │
│  ┌───────────────────────────────────┐  │
│  │      tmux Session Layout          │  │
│  │  ┌────────────┬──────────────┐    │  │
│  │  │ Passive    │ Active Scan  │    │  │
│  │  │ Monitor    │ (nmap)       │    │  │
│  │  │ (tcpdump)  │              │    │  │
│  │  ├────────────┼──────────────┤    │  │
│  │  │ SSH/Router │ LLM Agent    │    │  │
│  │  │ Console    │ Assistant    │    │  │
│  │  └────────────┴──────────────┘    │  │
│  └───────────────────────────────────┘  │
│                                         │
│  USB-C Ethernet ──→ Target Network     │
└─────────────────────────────────────────┘
```

## Core Capabilities

### Passive Analysis
- **CDP/LLDP Discovery** - Identify switch/port info
- **VLAN Detection** - Spot 802.1Q tagged traffic
- **DHCP Analysis** - See what IP config is offered
- **STP/BPDU** - Understand spanning tree topology
- **Traffic Capture** - Full packet capture (tcpdump/pcap)

### Active Scanning
- **Network Discovery** - Find all devices on segment
- **Port Scanning** - Identify open services
- **OS Fingerprinting** - Detect device types
- **Vulnerability Scanning** - Basic security checks

### Configuration Management
- **SSH Sessions** - Connect to routers/switches
- **tmux Integration** - Multiple simultaneous connections
- **LLM Agent** - Natural language router configuration
  - "Show me the VLAN configuration"
  - "Add VLAN 100 with name 'guest-wifi'"
  - "Enable port security on gi1/0/24"

### Automation
- **Script Library** - Common diagnostic workflows
- **Config Templates** - Standard configurations
- **Change Documentation** - Auto-log all changes

## Tools Required

### System Packages (pacman)
```bash
sudo pacman -S nmap lldpd tcpdump wireshark-cli \
  dhclient ethtool iftop nethogs \
  openssh tmux vim git python
```

### Python Packages
```bash
pip install scapy netifaces pyshark anthropic
```

### Custom Scripts
- `net-scan.sh` - One-command full network analysis
- `tmux-net.sh` - Launch pre-configured tmux layout
- `router-agent.py` - LLM-powered configuration assistant

## Usage Scenarios

### Scenario 1: "What's on this port?"
```bash
./scripts/port-analysis.sh eth0
# Output: Switch name, port ID, native VLAN, tagged VLANs,
#         DHCP offer, local subnet scan
```

### Scenario 2: "Configure this switch"
```bash
./scripts/tmux-net.sh
# Opens 4-pane layout:
# - Top-left: Traffic monitor
# - Top-right: Network scan results
# - Bottom-left: SSH to switch
# - Bottom-right: LLM agent waiting for commands
```

### Scenario 3: "Document this network"
```bash
./scripts/net-inventory.sh 192.168.1.0/24
# Scans network, identifies all devices, saves to report.md
```

## LLM Agent Integration

The killer feature: An LLM agent that understands network device CLI.

**Example interaction:**
```
You: "Connect to 192.168.1.1 and show me the running config"
Agent: [SSHs to device, runs 'show run', returns formatted output]

You: "I see VLAN 10 is for servers. Add VLAN 20 for printers with the same security settings"
Agent: [Analyzes VLAN 10 config, generates VLAN 20 commands, asks for confirmation]

You: "Yes, apply it"
Agent: [Executes commands, verifies, documents the change]
```

**Safety features:**
- Dry-run mode (show commands before executing)
- Change logging (all commands saved to log)
- Rollback capability (undo last N changes)
- Human approval required for destructive commands

## Development Roadmap

### Phase 1: Passive Analysis
- [x] Install all required packages on Steam Deck
- [x] Test USB-C ethernet adapter recognition
- [x] Create basic passive scanning script
- [x] Validate CDP/LLDP detection
- [x] Test VLAN tagging detection

### Phase 2: Active Scanning
- [x] Build network discovery script
- [ ] Create comprehensive nmap scanning profiles
- [ ] Add report generation
- [ ] Build simple web UI (optional)

### Phase 3: tmux Layout
- [ ] Design optimal 4-pane layout
- [ ] Create tmux configuration
- [ ] Add keyboard shortcuts
- [ ] Test on Steam Deck controls

### Phase 4: SSH Integration
- [ ] Build SSH connection manager
- [ ] Create device type detection
- [ ] Add session recording
- [ ] Implement expect-style automation

### Phase 5: LLM Agent
- [ ] Design agent prompt/instructions
- [ ] Build CLI parser for common devices (Cisco, Juniper, etc.)
- [ ] Implement safety checks
- [ ] Add change documentation
- [ ] Create rollback mechanism

## Steam Deck Specific Considerations

### Desktop Mode
- Switch to desktop mode: Steam button → Power → Switch to Desktop
- Access terminal: Application Launcher → System → Konsole

### Package Management
- SteamOS uses immutable filesystem
- Use `steamos-readonly disable` to install packages
- Create custom script to survive updates

### Controls
- **Trackpads:** Mouse control for terminal navigation
- **Physical keyboard:** Via Bluetooth or USB-C hub
- **On-screen keyboard:** Built-in for quick commands
- **Steam+X:** Screenshot (useful for documentation)

### Power Management
- We already disabled auto-suspend
- Brightness control: Steam button → Quick Access → Brightness
- Estimated runtime: 3-5 hours continuous use

### Networking
- USB-C ethernet: Plug and play, usually `eth0`
- Wi-Fi: Available for internet access while testing wired network
- Dual interface: Can be on test network (eth0) and management network (wlan0) simultaneously

## Project Structure

```
steamdeck-network-tricorder/
├── README.md                 # This file
├── scripts/
│   ├── install.sh           # Package installation
│   ├── port-analysis.sh     # Single port diagnostic
│   ├── net-scan.sh          # Full network scan
│   ├── tmux-net.sh          # Launch tmux layout
│   └── router-agent.py      # LLM-powered assistant
├── configs/
│   ├── tmux.conf            # tmux layout configuration
│   ├── lldp.conf            # LLDP daemon config
│   └── agent-prompts.md     # LLM agent instructions
├── templates/
│   ├── cisco-ios.txt        # Cisco command templates
│   ├── juniper-junos.txt    # Juniper command templates
│   └── arista-eos.txt       # Arista command templates
├── docs/
│   ├── USAGE.md             # Usage guide
│   ├── DEVICES.md           # Supported device types
│   └── EXAMPLES.md          # Example workflows
└── logs/
    └── .gitkeep             # Changes logged here
```

## Security Considerations

- **Credentials:** Store in password manager, never in scripts
- **Change logs:** All commands executed are logged with timestamps
- **Read-only mode:** Default mode is read-only; write mode requires explicit flag
- **Approval prompts:** Destructive commands require confirmation
- **Rollback:** Keep before/after configs for quick rollback

## Integration with Existing Workflow

This complements your existing infrastructure tools:
- **Jira:** Create tickets for documented changes
- **Confluence:** Upload network diagrams and reports
- **Slack:** Post notifications of configuration changes
- **PagerDuty:** Alert on discovered issues

## Future Enhancements

- **Cable testing:** Via compatible USB adapters
- **PoE testing:** Via PoE-capable USB adapters
- **Wireless analysis:** Using Steam Deck's built-in Wi-Fi
- **Cloud sync:** Upload scan results to Confluence automatically
- **Voice commands:** Use Steam Deck microphone for hands-free operation
- **AR overlay:** Use Steam Deck camera to label ports visually

## References

- [Steam Deck as Linux Workstation](https://wiki.archlinux.org/title/Steam_Deck)
- [LLDP on Linux](https://github.com/lldpd/lldpd)
- [Network Automation with Python](https://github.com/ktbyers/netmiko)
- [tmux Guide](https://github.com/tmux/tmux/wiki)

## License

MIT (or your preferred license)

## Author

Ryan Nelson

---

**Status:** Initial planning phase
**Last Updated:** 2025-11-05
