# graceful-power-loss

**When the power goes, the router tells every Proxmox node to shut down its VMs and then itself, before the battery runs out. Nothing in the chain waits forever.**

One UPS, plugged into the router. The router runs the NUT server and owns the UPS. Each of the four Proxmox nodes runs a NUT client, and when the UPS reaches a critical state, the router signals a forced shutdown. Each node stops its VMs cleanly, then powers off.

```
UPS ─▶ OPNsense                    ─▶ pve1 · pve2 · pve3 · pve4
       NUT server (upsmon primary)    NUT clients (upsmon secondary)
                                          │
                                          ▼
                                   every running VM: 60 s to shut down cleanly
                                          │
                                          ▼
                                       the host
```

## The ideas that matter

1. **The UPS hangs off the router.** The router is always on and is the last thing that should go down, so it owns the UPS and tells everything else when to stop.
2. **NUT listens on the management network only.** The nodes are all there, so the server listens on loopback and one management address, and nowhere else.
3. **One firewall rule, two aliases.** The rule lets only the node addresses reach only the NUT server on port 3493. The aliases are the list to update when a node is added or removed.
4. **The node side comes from Ansible, except the password.** A new node gets the client, its settings and the shutdown script from the playbook. The `MONITOR` line holds the password, so it is added by hand and never sits in the repo.
5. **Shutdown never waits forever.** Each VM gets 60 seconds to stop cleanly. After that the host shuts down anyway, and Proxmox stops whatever is still running as part of the host shutdown.
6. **The shutdown path can be tested without shutting anything down.** One node's shutdown command is swapped for a log line, a forced shutdown is triggered on that node alone, and the log shows whether it fired.

## What's here

| Path | What it is |
|---|---|
| [`docs/design.md`](docs/design.md) | The chain, the settings on both sides, the firewall rule and the shutdown script |
| [`docs/runbook.md`](docs/runbook.md) | Adding and removing a node, changing the password, and testing the shutdown path |
| [`docs/verification.md`](docs/verification.md) | The checks on the router and on each node, and what each failure means |
| [`files/nut-shutdown.sh`](files/nut-shutdown.sh) | The script that stops the VMs and then the host |
| [`files/nut-client-tasks.yml`](files/nut-client-tasks.yml) | The Ansible tasks that set up a node's client |

## Limits

- **The clients are the four Proxmox nodes.** Anything else on the UPS is outside what this repo describes.
- **The test proves the chain, not the battery.** It shows that a forced shutdown reaches a node and fires its shutdown command. It does not measure how long the battery lasts.
- **One setting is added by hand per node.** The `MONITOR` line carries the password, so the playbook warns when it is missing instead of writing it.

## Related

- [diff-is-the-audit](https://github.com/zacharyrichter/diff-is-the-audit): its Proxmox standard checks that every node's NUT client is in `netclient` mode.
- [backups-nobody-watches](https://github.com/zacharyrichter/backups-nobody-watches): the backup jobs that run on these nodes.

Everything here is sanitized: addresses are `10.0.x.x`, the UPS is called `ups`, and passwords are placeholders.

MIT licensed. See [`LICENSE`](LICENSE).
