# Verification

## On the router

```bash
sudo grep LISTEN /usr/local/etc/nut/upsd.conf        # 127.0.0.1, ::1, 10.0.99.1 only
upsc -c ups                                           # every node's address, plus 127.0.0.1
sudo grep upsmon /usr/local/etc/nut/upsd.users        # upsmon master
sudo pkg check -s os-nut                              # no output besides the progress line
```

Run the last two after any `os-nut` plugin update.

## On each node

```bash
upsc ups@10.0.99.1 ups.status                         # OL
systemctl is-active nut-monitor                       # active
```

## All nodes at once

From the management host, in the playbook folder:

```bash
ansible proxmox -b -K -m shell \
  -a "grep '^FINALDELAY' /etc/nut/upsmon.conf; grep 'qm shutdown' /usr/local/bin/nut-shutdown.sh; systemctl is-active nut-monitor"
```

Each node should show:

- `FINALDELAY 20`
- `qm shutdown $vmid --timeout 60 &`
- `active`

## When a check fails

| Symptom | Cause |
|---|---|
| `upsc` from a node is refused or times out | `10.0.99.1` is no longer a Listen Address, the node's address is missing from `NUT_Clients`, or the management rule is disabled |
| `nut-monitor` exits straight away | The `MONITOR` line is missing or malformed. It belongs in `upsmon.conf`, not `nut.conf` |
| "Login failed" in `journalctl -u nut-monitor` | The password in the node's `MONITOR` line doesn't match the Monitor Password on the router |
| `upsd.users` shows `upsmon secondary` after an update | The plugin's template changed. The router can no longer signal the nodes to shut down, so treat this as urgent: check `pkg check -s os-nut` and the plugin's changelog before changing anything |
