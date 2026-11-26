# Design

## Purpose

The UPS is connected to the router (OPNsense), which runs the NUT server. Each Proxmox node runs a NUT client. When the UPS reaches a critical state, the router signals a forced shutdown, and each node shuts down its VMs and then itself before the battery runs out.

## Decisions

**The UPS hangs off the router.** The router is always on and is the last thing that should go down. It owns the UPS and tells everything else when to stop.

**NUT listens on the management network only.** The Proxmox nodes are all on the management network, so `upsd` listens on `127.0.0.1`, `::1` and the router's management address `10.0.99.1`, and nowhere else.

**One firewall rule, two aliases.** The rule allows only the node addresses to reach only the NUT server address on port 3493. The aliases are the list to update when a node is added or removed.

**The node side comes from Ansible.** New nodes get the client, its settings and the shutdown script from the new-node playbook. Only the `MONITOR` line, which holds the password, is added by hand, so the password never sits in the repo.

**Shutdown never waits forever.** Each VM gets 60 seconds to shut down cleanly. After that the host shuts down anyway, and Proxmox stops whatever is still running as part of the host shutdown.

## The router: NUT server

Services → NUT → General Settings:

| Field | Value |
|---|---|
| Enable NUT | on |
| Service Mode | `standalone` |
| Name | `ups` |
| Listen Address | `127.0.0.1`, `::1`, `10.0.99.1` |
| Monitor Password | set; the same value goes in each node's `MONITOR` line |

The plugin writes its files from templates, in `/usr/local/etc/nut/`. They are not edited by hand:

| File | Content |
|---|---|
| `upsd.conf` | One `LISTEN` line per address above, port 3493 |
| `upsd.users` | `[admin]` (`actions=set`, `instcmds=all`) and `[monuser]` (`upsmon master`) |
| `upsmon.conf` | `MONITOR ups 1 monuser <password> master`; `SHUTDOWNCMD "/usr/local/etc/rc.halt"`; timing settings left at NUT's defaults |

`upsmon master` on `monuser` is what lets the router's own `upsmon` act as primary and send the forced-shutdown signal to the nodes. It comes from the plugin's stock template, and `pkg check -s os-nut` reports no modified files, so plugin updates keep it.

## The router: firewall

Firewall → Rules → MGMT:

| Protocol | Source | Destination | Port | Description |
|---|---|---|---|---|
| TCP (IPv4) | `NUT_Clients` | `NUT_Servers` | 3493 | Allow NUT client access to UPS server |

- `NUT_Clients` holds the Proxmox nodes' addresses, nothing else.
- `NUT_Servers` holds `10.0.99.1` only.

The nodes and `10.0.99.1` are on the same network, but traffic to the firewall's own address is still checked against the management interface's rules, so this rule is required. There is no NUT rule on any other interface, and none in floating rules.

## The nodes: NUT client

The connected clients are the four nodes (`10.0.99.2`, `.3`, `.4` and `.7`) and the router itself on `127.0.0.1`. On every node:

| Setting | Value | Where |
|---|---|---|
| Mode | `MODE=netclient` | `/etc/nut/nut.conf` |
| Server | `MONITOR ups@10.0.99.1 1 monuser <password> secondary` | `/etc/nut/upsmon.conf`, **added by hand** |
| Shutdown command | `SHUTDOWNCMD "/usr/local/bin/nut-shutdown.sh"` | `/etc/nut/upsmon.conf` |
| `FINALDELAY` | `20` | `/etc/nut/upsmon.conf` |
| Other `upsmon` timing | Debian defaults | `/etc/nut/upsmon.conf` |
| Service | `nut-monitor`, enabled | systemd |

New nodes are set up by the tasks in [`files/nut-client-tasks.yml`](../files/nut-client-tasks.yml). Nodes that predate the playbook were set up by hand to the same values.

### The shutdown script

[`/usr/local/bin/nut-shutdown.sh`](../files/nut-shutdown.sh):

1. Runs `qm shutdown <vmid> --timeout 60` on every running VM, in parallel.
2. Waits for all of them.
3. Runs `shutdown -h +0`. Containers, and any VM that didn't stop in time, are stopped by Proxmox during the host shutdown.

Running the VMs' shutdowns in parallel means the wait is the slowest VM, not the sum of all of them. The 60 seconds is the cap on that wait.

## Why a node's audit checks only the mode

The [Proxmox standard](https://github.com/zacharyrichter/diff-is-the-audit/blob/main/docs/proxmox-standards.md) checks that each node's `MODE` is `netclient`. The rest of the node side comes from the playbook, and the password-bearing `MONITOR` line is the one thing that is deliberately not in the repository.
