# Werkwijze en testresultaten

Datum: 15/12/2026 – Team/student: Berkay Yesilot
Omgeving: LABVM (DEVASC VM in VMware) + Cisco DevNet CML Sandbox
GitHub: https://github.com/berkayyesilot/flask-deployment

## Werkwijze
1. Apps lokaal getest (unit tests `tests/test_apps.py`: 6/6 OK; `test_apps.sh local`: 8/8 OK).
2. Repository opgebouwd: beide apps in eigen map met templates, static, requirements.txt,
   Dockerfile en .dockerignore; scripts in `scripts/`; routerconfig en CML-lab in `router/`.
3. Prep-scripts: `prep_venv.sh` (deel 1) en `prep_docker.sh` (deel 2), idempotent getest
   (tweede uitvoering hergebruikt mappen en venvs).
4. Router-1: PAT voor 10.123.0.0/24 en Static PAT 2222/50505/55555 naar ubuntu-te.
5. Deployment vanuit LABVM met `deploy_venv.sh` en `deploy_docker.sh`.
6. End-to-end test met `test_apps.sh` intern en extern; wijziging via GitHub opnieuw uitgerold.

## Netwerk in de DevNet CML-sandbox
- Geen DHCP op 10.10.20.0/24 -> router-1 E0/0 statisch 10.10.20.123/24.
- De sandbox blokkeert DNS (UDP 53) en ICMP naar internet op 10.10.20.0/24. Daarom een tweede
  externe connector in NAT-modus op E0/2: uitgaand verkeer (apt, pip, GitHub, Docker Hub) via PAT op E0/2,
  router-1 als DNS-proxy (`ip dns server`). Inkomend verkeer van LABVM komt via de VPN binnen op E0/0
  en gaat met Static PAT naar ubuntu-te.
- LABVM (VMware NAT achter de Windows-VPN) kreeg geen DNS: oplossing `github.com` in `/etc/hosts`.
- VPN-adres van de client zoals gezien door de app/router: 192.168.254.11.

## Testresultaten (15/12/2026)

| Test | Vanaf | URL / commando | Verwacht | Resultaat |
|---|---|---|---|---|
| Unit tests | LABVM (venv) | `python -m unittest discover -s tests -v` | 6 tests OK | OK (6/6) |
| A1 venv in LABVM | LABVM | `test_apps.sh local` (apps manueel gestart in venv) | 8 checks OK | OK (8/8) |
| B1 Docker in LABVM | LABVM | `docker build` + `docker run -p`, `test_apps.sh local` | 8 checks OK | OK (8/8) |
| Volledige controle (v1) | LABVM | `scripts/verify_all.sh` | alle punten OK | OK (44/44) |
| Deel 1 na groepseisen | LABVM | `deploy_venv.sh` (pbkdf2, OpenDNS, backup) | 8 checks OK | OK (8/8) |
| Deel 2 na groepseisen | LABVM | `deploy_docker.sh` (non-root, HEALTHCHECK) | healthy, appuser, 8/8 | OK |
| Persistentie | LABVM | `test_persistence.sh docker external` | login na redeploy lukt | OK |
| Gebruikers en backups | LABVM | `show_users.sh`, `ls ~/flask_backups` | unieke salt per gebruiker, backups aanwezig | OK |
| Volledige controle (eindversie) | LABVM | `scripts/verify_all.sh` | alle punten OK | **OK (60/60)** |
| Internet server (PAT) | ubuntu-te | cloud-init apt + Docker-installatie | pakketten gedownload | OK |
| SSH via Static PAT | LABVM | `nc -zv 10.10.20.123 2222` | succeeded | OK |
| Deel 1 venv – lokaal | ubuntu-te | http://localhost:5050, https://localhost:5555 | HTTP 200 | OK (200/200) |
| Deel 1 venv – extern | LABVM | `test_apps.sh external` | 8 checks OK | OK (8/8) |
| Deel 1 venv – browser | pc (VPN) | http://10.10.20.123:50505 | pagina, host ubuntu-te | OK, gateway 192.168.254.11, versie 7ab0448 |
| Deel 2 Docker – extern | LABVM | `test_apps.sh external` | 8 checks OK | OK (8/8) |
| Geldige login v2 | LABVM | POST /login/v2 | "V2 login successful" | OK |
| Ongeldige login v2 | LABVM | POST /login/v2 fout wachtwoord | "Invalid username or password" | OK |
| Nieuwe versie via GitHub | pc (VPN) | http://10.10.20.123:50505 na `deploy_docker.sh` | "Update v2", nieuwe commit-ID | OK, versie 88a2ab7, host = container-ID |
| Login-app na update | LABVM | `test_apps.sh external` | blijft werken | OK (8/8) |

## Problemen en oplossingen
| Probleem | Oorzaak | Oplossing |
|---|---|---|
| `pip install` faalt in LABVM: geen versie `flask==3.1.*` | LABVM heeft Python 3.8, Flask 3.1 vraagt ≥ 3.9 | requirements: `flask>=2.3,<4` (LABVM krijgt 3.0.3, Docker/server 3.1) |
| `docker run`/`build` in LABVM: *error adding seccomp filter rule for syscall clone3* | verouderde `runc` in de DEVASC-VM | `sudo apt-get install --only-upgrade docker.io containerd runc` + `systemctl restart docker` |
| `git clone` in LABVM: *Could not resolve host* | DNS geblokkeerd zolang de sandbox-VPN actief is | `github.com` tijdelijk in `/etc/hosts`, of VPN uit voor lokaal werk |
| Geen internet/DNS op ubuntu-te | sandbox blokkeert DNS/ICMP op 10.10.20.0/24 | tweede externe connector (NAT) op router-1 E0/2 + `ip dns server` |

Logbestanden: `scripts/deploy_venv_*.log` en `scripts/deploy_docker_*.log` in LABVM.
