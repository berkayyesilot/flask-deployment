"""Subnetting-script voor netwerken 192.168.0.x.

INPUT : aantal benodigde hosts (2 - 250)
OUTPUT: subnetmasker, prefix, totaal aantal adressen, bruikbare adressen,
        netwerkadres, eerste host, laatste host, broadcast en een tabel met alle subnetten.

Gebruik:  python3 subnetting.py 50      (of zonder argument: het script vraagt het aantal)
Tests:    python -m unittest -v test_subnetting
"""
import sys

BASE = "192.168.0."


def get_prefix(hosts):
    """Kleinste prefix (/24../30) met genoeg bruikbare adressen voor 'hosts'."""
    if not isinstance(hosts, int) or hosts < 2 or hosts > 250:
        raise ValueError("Aantal hosts moet tussen 2 en 250 liggen")
    host_bits = 2
    while 2 ** host_bits - 2 < hosts:
        host_bits += 1
    return 32 - host_bits


def get_subnet_mask(prefix):
    bits = (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF
    return ".".join(str((bits >> s) & 0xFF) for s in (24, 16, 8, 0))


def get_total_addresses(prefix):
    return 2 ** (32 - prefix)


def get_usable_addresses(prefix):
    return get_total_addresses(prefix) - 2


def get_subnets(prefix):
    """Lijst met dicts voor alle subnetten van 192.168.0.0/24 met deze prefix."""
    size = get_total_addresses(prefix)
    subnets = []
    for i, start in enumerate(range(0, 256, size)):
        end = start + size - 1
        subnets.append({
            "subnet": i,
            "network": f"{BASE}{start}",
            "first_host": f"{BASE}{start + 1}",
            "last_host": f"{BASE}{end - 1}",
            "broadcast": f"{BASE}{end}",
        })
    return subnets


def report(hosts):
    prefix = get_prefix(hosts)
    first = get_subnets(prefix)[0]
    lines = [
        f"Benodigde hosts      : {hosts}",
        f"1. Subnetmasker      : {get_subnet_mask(prefix)}",
        f"2. Prefix            : /{prefix}",
        f"3. Totaal adressen   : {get_total_addresses(prefix)}",
        f"4. Bruikbare adressen: {get_usable_addresses(prefix)}",
        f"5. Netwerkadres      : {first['network']}",
        f"6. Eerste host       : {first['first_host']}",
        f"7. Laatste host      : {first['last_host']}",
        f"8. Broadcastadres    : {first['broadcast']}",
        "9. Alle subnetten:",
        f"   {'Nr':>3}  {'Netwerk':<15} {'Eerste host':<15} {'Laatste host':<15} {'Broadcast':<15}",
    ]
    for s in get_subnets(prefix):
        lines.append(f"   {s['subnet']:>3}  {s['network']:<15} {s['first_host']:<15} "
                     f"{s['last_host']:<15} {s['broadcast']:<15}")
    return "\n".join(lines)


if __name__ == "__main__":
    try:
        n = int(sys.argv[1]) if len(sys.argv) > 1 else int(input("Aantal hosts (2-250): "))
        print(report(n))
    except ValueError as e:
        print(f"Fout: {e}")
        sys.exit(1)
