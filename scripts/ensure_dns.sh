#!/bin/bash
# Draait OP DE SERVER. Zorgt dat ubuntu-te OpenDNS (208.67.222.222) als DNS-server gebruikt.
# In de DevNet-sandbox zijn 1.1.1.1 en 8.8.8.8 geblokkeerd. Idempotent: doet niets als het al goed staat.
set -euo pipefail
NETPLAN="/etc/netplan/99-lab-static.yaml"
OPENDNS="208.67.222.222"

if [ -f "$NETPLAN" ] && ! sudo -n grep -q "$OPENDNS" "$NETPLAN"; then
    echo "OpenDNS toevoegen aan $NETPLAN"
    # extra regel onder 'addresses:' van de nameservers (na de eerste DNS-server)
    sudo -n sed -i "/nameservers:/,/addresses:/ s/addresses:/addresses:\n          - $OPENDNS/" "$NETPLAN"
    sudo -n netplan apply
    sleep 3
fi
echo "DNS-servers: $(resolvectl dns 2>/dev/null | grep -o '[0-9.]\+' | sort -u | tr '\n' ' ')"
getent hosts github.com >/dev/null && echo "Naamomzetting OK (github.com)" || { echo "FOUT: naamomzetting werkt niet"; exit 1; }
