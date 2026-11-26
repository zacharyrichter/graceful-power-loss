# Runbook

Every procedure here changes one of three things: the node list on the router, a node's client settings, or the shared password.

## Add a Proxmox node

1. Run the new-node playbook for the node. The NUT tasks are in [`files/nut-client-tasks.yml`](../files/nut-client-tasks.yml) (tag `nut`). They install the client and set everything in the [node settings table](design.md#the-nodes-nut-client) except `MONITOR`, then warn that the `MONITOR` line is missing.
2. On the node, add the `MONITOR` line to `/etc/nut/upsmon.conf`:
   ```
   MONITOR ups@10.0.99.1 1 monuser <password> secondary
   ```
   Then start the client:
   ```bash
   sudo systemctl enable --now nut-monitor
   ```
3. On the router, add the node's address to the `NUT_Clients` alias.
4. Run the [checks](verification.md).

## Remove a Proxmox node

Remove its address from `NUT_Clients`.

## Change the monitor password

1. Change it under Services → NUT, and apply.
2. Update the `MONITOR` line on every node.
3. Restart the client on each node:
   ```bash
   sudo systemctl restart nut-monitor
   ```

## Test the shutdown path on one node

Run this on **one Proxmox node only**. Never run `upsmon -c fsd` on the router: it is the primary, so it would set the forced-shutdown flag on the UPS and shut down every node for real.

1. In `/etc/nut/upsmon.conf`, replace the `SHUTDOWNCMD` line with:
   ```
   SHUTDOWNCMD "logger -t nut-test 'SHUTDOWN WOULD FIRE HERE'"
   ```
2. Restart the monitor and trigger a forced shutdown on this node:
   ```bash
   sudo systemctl restart nut-monitor
   sudo /lib/nut/upsmon -c fsd
   ```
3. Check that it fired. The message should appear after the `FINALDELAY` (20 s):
   ```bash
   sudo journalctl -t nut-test
   ```
4. Put the real line back and restart:
   ```
   SHUTDOWNCMD "/usr/local/bin/nut-shutdown.sh"
   ```
   ```bash
   sudo systemctl restart nut-monitor
   ```
5. Run the node [checks](verification.md). The other nodes and the router are not affected by this test.

To see which VMs the real script would shut down, without shutting anything down:

```bash
/usr/sbin/qm list | awk 'NR>1 && $3=="running" {print $1}'
```
