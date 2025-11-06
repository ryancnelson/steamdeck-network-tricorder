# Distribution Options for Steam Deck Network Tricorder

This document explores various approaches for distributing this network diagnostics toolkit to Steam Deck users.

## Can This Be Packaged as a Steam "Game" for Gaming Mode?

**Answer: No, this is fundamentally impossible.**

### The Problem
Steam's Gaming Mode runs all applications (including "non-Steam games") inside a secure, low-privilege sandbox using Pressure Vessel/Flatpak technology.

### The Conflict
This sandbox is intentionally designed to prevent applications from getting the exact permissions your toolkit needs. The network diagnostic tools (nmap, tcpdump, lldpcli, dhclient, etc.) require root-level access to network hardware, specifically:

- **CAP_NET_RAW** - Create and read raw network packets
- **CAP_NET_ADMIN** - Reconfigure network interfaces
- **Direct hardware access** - For promiscuous mode and packet capture

### Conclusion
There is a direct conflict between the security model of Gaming Mode (which isolates apps) and the goal of this tool (which needs system-level network access).

---

## Viable Distribution Options

There are three potential paths, each with trade-offs between convenience and capability:

### Path A: Discover Store (Flatpak)

**Verdict: ❌ Not viable**

The Discover store uses Flatpak, which employs the same sandboxing technology as Gaming Mode. A Flatpak version would be denied CAP_NET_RAW and CAP_NET_ADMIN capabilities, rendering the tools non-functional.

### Path B: Power User Setup Script (Distrobox)

**Verdict: ✅ Great option for technical users**

**How it works:**
Distribute a setup script via GitHub that runs in Desktop Mode and automatically:
1. Creates a new distrobox container
2. Installs all required tools (nmap, lldpcli, netmiko, etc.) inside the container
3. Copies tmux configurations and scripts into place

**Pros:**
- Convenient middle ground between full install and USB boot
- Leverages existing OS infrastructure
- Bypasses Flatpak/sandbox limitations (Distrobox shares host network stack)
- Survives SteamOS updates
- No reboot required

**Cons:**
- Not a one-click install
- Requires Desktop Mode
- Users must be comfortable with command-line scripts

### Path C: Bootable USB Live Image

**Verdict: ✅ Most powerful and reliable**

**How it works:**
Similar to Kali Linux, boot a completely separate, self-contained operating system from a USB drive.

**Pros:**
- 100% native, root-level access to all hardware
- Zero sandboxes or permission restrictions
- Non-destructive to SteamOS installation
- Universally compatible (works on any Steam Deck or PC)
- Complete isolation from host system

**Cons:**
- Least convenient option
- User must flash USB drive
- Must manually boot from USB each time (Volume Down + Power)
- Requires USB drive dedicated to this purpose

---

## Current Recommendation

The current approach (install script for Desktop Mode + manual package installation) is appropriate for the initial development phase and power users.

For broader distribution, **Path B (Distrobox setup script)** offers the best balance of usability and capability for technical users who want a persistent installation.

**Path C (USB live image)** would be ideal for network engineers who want a completely portable, non-invasive solution they can use on any Steam Deck without modifying the host system.
