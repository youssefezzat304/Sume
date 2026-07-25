# Network interface accounting

Sume measures total traffic for the active macOS network interface. It does
not use Network Extension, a system extension, per-application attribution,
packet inspection, or command-line utilities.

## Public counter source

The app reads the public routing-interface table with `sysctl` using
`NET_RT_IFLIST2`. Each `RTM_IFINFO2` message contains an `if_msghdr2` whose
`ifm_data` is `if_data64`. Sume reads only:

- `if_data64.ifi_ibytes`
- `if_data64.ifi_obytes`

These are actual cumulative 64-bit octet counters supplied by macOS.

Reference:

- <https://developer.apple.com/documentation/kernel/if_data64>

## Attribution

`NWPathMonitor` identifies the active interface and whether the path is Wi-Fi,
Ethernet, another interface, or offline. CoreWLAN supplies the current Wi-Fi
SSID when Location permission makes it available. Sume requests macOS Location
permission only for this name lookup; it does not request or store geographic
coordinates. If permission is denied, traffic is still recorded under the
generic `Wi-Fi` identity.

At each sample Sume calculates:

```text
download delta = max(0, current received bytes - previous received bytes)
upload delta   = max(0, current sent bytes - previous sent bytes)
```

The first sample establishes a baseline. A network change, interface change,
offline transition, or counter reset establishes a new baseline and never
creates usage.

## Measurement boundary

These counters include all bytes crossing the selected interface. They can
include local-network traffic, protocol overhead, system services, and every
application. They are not a measure of internet-only payload bytes.

Sume samples only while the application is running. It stores positive deltas
by network and local calendar day in its local SQLite database.

Closing the dashboard window does not quit Sume. The app-owned monitoring task
continues sampling while the menu-bar item is present. The menu-bar label and
popover always show today's downloaded and uploaded totals, independently of
the reporting period selected in the dashboard.

Launch at login uses `SMAppService.mainApp`. It registers the signed main
application directly and does not install a daemon or helper executable.
