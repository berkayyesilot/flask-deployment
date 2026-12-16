# Uitleg van elk script

Alle scripts staan in `scripts/`. Ze beginnen met `set -euo pipefail` (stoppen bij de eerste fout,
ook in een pipe, en bij een onbekende variabele) en mogen meerdere keren na elkaar draaien.

## Scripts die je in LABVM start

| Script | Wat het doet | Waarom |
|---|---|---|
| `common.sh` | Leest `deploy.conf` (repo-URL, router-IP, poorten) en maakt de functies `remote` en `remote_script`. Gebruikt één gedeelde SSH-verbinding (ControlMaster). | Alle deploy-scripts gebruiken dezelfde instellingen; het wachtwoord hoogstens één keer. |
| `setup_ssh_key.sh` | Maakt een SSH-sleutel en kopieert hem met `ssh-copy-id` naar ubuntu-te. | Daarna kan de deployment zonder wachtwoord (automatisch). |
| `deploy_venv.sh` | Deel 1: code ophalen → `prep_venv.sh` → `start_venv.sh` → externe test. Alles wordt gelogd. | Eén commando, geen manuele tussenstappen. |
| `deploy_docker.sh` | Deel 2: `prep_docker.sh` → code ophalen → `start_docker.sh` → externe test. | Idem voor Docker. |
| `test_apps.sh` | 8 tests: pagina en /health van flask_app, startpagina login-app, signup, **geldige login**, **ongeldige login**, signup/login v1. Modus `local`, `internal` of `external`. | Bewijs dat beide apps werken, intern en via router-1. |
| `test_persistence.sh` | Account maken → opnieuw deployen → inloggen met hetzelfde account. | Bewijs dat de database buiten de code/container staat. |
| `verify_all.sh` | Controleert alle evaluatiepunten en toont per punt OK/FAIL. | Snelle eindcontrole vóór de demo. |

## Scripts die op de server (ubuntu-te) draaien

| Script | Wat het doet | Waarom |
|---|---|---|
| `fetch_code.sh` | Eerste keer `git clone`, daarna `git fetch` + `git reset --hard origin/main`. Toont de commit-ID. | Altijd exact de versie van GitHub op de server. |
| `ensure_dns.sh` | Voegt OpenDNS (208.67.222.222) toe aan netplan als het er nog niet staat en test `github.com`. | In de sandbox zijn 1.1.1.1 en 8.8.8.8 geblokkeerd. |
| `prep_venv.sh` | Pakketten controleren (git, python3, python3-venv), mappen `~/venvs`, `~/flask_logs`, `~/flask_data`, een venv per app, `pip install -r requirements.txt`, importtest. | De server klaarzetten voor deel 1. Bestaande venvs worden hergebruikt. |
| `backup_db.sh` | Kopieert de venv-database en de Docker-database (`docker cp`) naar `~/flask_backups/` met datum en tijd; houdt de 10 nieuwste. | Geen accounts kwijt als een nieuwe versie fout loopt. |
| `start_venv.sh` | Backup → oude versie stoppen via PID-bestand → apps starten met `nohup … >> log 2>&1 &` → `$!` in PID-bestand → wachten tot ze antwoorden. | `nohup` laat de app draaien na het sluiten van SSH; de PID is nodig om later te stoppen. |
| `stop_venv.sh` | Stopt de venv-apps met `kill` op de PID uit het PID-bestand. | Poorten vrijmaken (bv. voor Docker). |
| `prep_docker.sh` | Docker installeren indien nodig, `systemctl enable --now docker`, `docker info`, `docker run --rm hello-world`. | De server klaarzetten voor deel 2. |
| `start_docker.sh` | Backup → venv-apps stoppen → image bouwen (tag = commit-ID) → oude container `docker rm -f` → volumerechten goedzetten → nieuwe container `docker run -d -p … --restart unless-stopped` → wachten tot `healthy` → controle dat de container niet als root draait → lokale test. | Containers vervangen zonder conflict in naam of poort. |
| `show_users.sh` | Toont de gebruikers in beide databases: naam, aanmaakdatum, iteraties, begin van de salt en de hash (ingekort). | Bewijs dat accounts bewaard zijn en dat er geen wachtwoorden in platte tekst staan. |

## Belangrijke bash-onderdelen

- `nohup python app.py >> app.log 2>&1 &` – app op de achtergrond; stdout naar het logbestand, stderr (`2`)
  naar dezelfde plaats als stdout (`&1`).
- `echo $! > app.pid` – `$!` is de PID van het laatste achtergrondproces.
- `set -e` – het script stopt bij een fout, zodat een app nooit start na een mislukte installatie.
- `docker run -p 5050:5050` – hostpoort 5050 doorsturen naar containerpoort 5050 (`EXPOSE` documenteert enkel).
- `-v login_data:/data` – named volume: de database leeft buiten de container en blijft bij een nieuwe container.
