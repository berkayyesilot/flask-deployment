#!/usr/bin/env bash
set -euo pipefail

NETPLAN_FILE="$(ls /etc/netplan/*.yaml 2>/dev/null | head -n 1 || true)"

if [[ -z "$NETPLAN_FILE" ]]; then
  echo "Fout: geen netplan-bestand gevonden in /etc/netplan/." >&2
  exit 1
fi

echo "Netplan-bestand gebruikt: $NETPLAN_FILE"
DNS_SERVERS=("208.67.222.222" "208.67.220.220")

sudo python3 - "$NETPLAN_FILE" "${DNS_SERVERS[@]}" <<'PY'
import sys, yaml

path = sys.argv[1]
dns = sys.argv[2:]

with open(path, "r") as f:
    data = yaml.safe_load(f) or {}

network = data.setdefault("network", {})
ethernets = network.setdefault("ethernets", {})

if not ethernets:
    print("Fout: geen ethernet-interfaces gevonden in netplan.", file=sys.stderr)
    sys.exit(1)

for iface_cfg in ethernets.values():
    iface_cfg.setdefault("nameservers", {})
    iface_cfg["nameservers"]["addresses"] = dns

with open(path, "w") as f:
    yaml.safe_dump(data, f, default_flow_style=False)

print(f"DNS ingesteld op {dns} voor interfaces: {', '.join(ethernets.keys())}")
PY

sudo netplan apply
