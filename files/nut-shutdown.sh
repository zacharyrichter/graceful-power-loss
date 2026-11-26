#!/bin/bash
for vmid in $(/usr/sbin/qm list | awk 'NR>1 && $3=="running" {print $1}'); do
    /usr/sbin/qm shutdown $vmid --timeout 60 &
done
wait
/sbin/shutdown -h +0
