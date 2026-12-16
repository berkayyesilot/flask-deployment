# Automated Deployment of Flask Applications

Twee Flask-applicaties worden vanuit deze GitHub-repository automatisch gedeployed op een
Linux-server (`ubuntu-te`, 10.123.0.254) in een CML-netwerk, eerst met **Python venv** (deel 1)
en daarna met **Docker-containers** (deel 2). De deployment wordt gestart vanuit **LABVM** (DEVASC VM).

| App | Bestand | Interne poort | Externe poort (Static PAT) | Protocol |
|---|---|---|---|---|
| `flask_app` | `flask_app/flask_app.py` | 5050 | 50505 | HTTP |
| `flask_app_login` | `flask_app_login/flask_app_login.py` | 5555 | 55555 | HTTPS (adhoc-certificaat) |
| SSH naar ubuntu-te | – | 22 | 2222 | SSH |

## Inhoud van de repository

```
flask-deployment/
├── flask_app/                 # app 1: datum/tijd + gateway-IP
│   ├── flask_app.py
│   ├── templates/index.html
│   ├── static/style.css
│   ├── requirements.txt
│   ├── Dockerfile
│   └── .dockerignore
├── flask_app_login/           # app 2: signup/login, wachtwoorden met pbkdf2_hmac + salt, SQLite
│   ├── flask_app_login.py
│   ├── templates/*.html
│   ├── static/style.css
│   ├── requirements.txt       # flask==3.0.3 + pyOpenSSL==24.2.1 (vaste versies)
│   ├── Dockerfile
│   └── .dockerignore
├── scripts/
│   ├── deploy.conf.example    # instellingen (repo-URL, router-IP, poorten)
│   ├── common.sh              # gedeelde SSH-functies (LABVM)
│   ├── setup_ssh_key.sh       # eenmalig: SSH-sleutel naar ubuntu-te (LABVM)
│   ├── deploy_venv.sh         # DEEL 1 - volledige venv-deployment (LABVM)
│   ├── deploy_docker.sh       # DEEL 2 - volledige Docker-deployment (LABVM)
│   ├── fetch_code.sh          # server: git clone of git fetch/reset
│   ├── prep_venv.sh           # server: pakketten, mappen, venvs, requirements
│   ├── start_venv.sh          # server: apps (her)starten met nohup, PID-bestanden
│   ├── stop_venv.sh           # server: venv-apps stoppen
│   ├── backup_db.sh           # server: backup van de login-database vóór elke deployment
│   ├── ensure_dns.sh          # server: OpenDNS 208.67.222.222 instellen (sandbox blokkeert 1.1.1.1/8.8.8.8)
│   ├── show_users.sh          # server: gebruikers in de database tonen (hash ingekort)
│   ├── test_persistence.sh    # account maken -> opnieuw deployen -> inloggen lukt nog
│   ├── prep_docker.sh         # server: Docker installeren/activeren/testen
│   ├── start_docker.sh        # server: images bouwen, containers vervangen
│   └── test_apps.sh           # end-to-end test (local / internal / external)
├── router/
│   ├── router-1_nat.txt       # NAT/PAT-configuratie router-1
│   └── ThousandEyes-Splunk_Flask_App_Deployment.yaml   # CML-lab
├── tests/test_apps.py         # unit tests (unittest)
└── docs/                      # werkwijze, testresultaten, reflectie
```

`.gitignore` houdt venvs, logs, PID-bestanden, databases en `deploy.conf` buiten Git.
`.dockerignore` houdt diezelfde lokale bestanden buiten de Docker-build (dat staat los van Git).

## Beveiliging en kwaliteit

- Wachtwoorden worden gehasht met **`hashlib.pbkdf2_hmac`** (SHA-256, 200 000 iteraties) en een
  **willekeurige salt van 16 bytes per gebruiker**; vergelijking met `hmac.compare_digest`.
  SQL-queries gebruiken parameters (`?`) tegen SQL-injectie.
- Beide apps draaien met `debug=False` op `host="0.0.0.0"`.
- **Vaste versies** in `requirements.txt` (werkt op Python 3.8 in LABVM én 3.11 in Docker).
- De containers draaien **niet als root** (`USER appuser`, uid 10001) en hebben een **HEALTHCHECK**
  op `/health` (`docker ps` toont `healthy`).
- **Nooit geheimen of databases in GitHub**: `.gitignore` sluit `*.db`, `venv/`, `.env`, `secret_key` uit;
  `.dockerignore` houdt ze ook uit de images.
- Vóór elke deployment maakt `backup_db.sh` een **backup van de database** in `~/flask_backups/`
  (de 10 nieuwste blijven bewaard).

## Lokaal testen (LABVM)

```bash
git clone https://github.com/berkayyesilot/flask-deployment.git
cd flask-deployment
python3 -m venv .venv && source .venv/bin/activate
python -m pip install -r flask_app/requirements.txt -r flask_app_login/requirements.txt
python -m unittest discover -s tests -v
(cd flask_app && python flask_app.py) &            # http://localhost:5050
(cd flask_app_login && python flask_app_login.py) & # https://localhost:5555
bash scripts/test_apps.sh local
```

## Netwerk (CML)

```
LABVM --VPN--> 10.10.20.0/24 --> router-1 E0/0 10.10.20.123 (NAT outside, Static PAT)
                                  router-1 E0/2 DHCP --> CML NAT-connector --> internet (PAT)
                                  router-1 E0/1 10.123.0.1 (NAT inside) --> SW2 --> ubuntu-te 10.123.0.254
```

- **Dynamic NAT (PAT)**: 10.123.0.0/24 gaat naar internet via E0/2 (route-map `NAT_INTERNET`, overload).
  De DevNet-sandbox blokkeert DNS en ICMP naar internet op 10.10.20.0/24, daarom een tweede
  externe connector in NAT-modus voor uitgaand verkeer (apt, pip, GitHub, Docker Hub).
- **Static PAT** op E0/0: `10.10.20.123:2222 -> 10.123.0.254:22`, `:50505 -> :5050`, `:55555 -> :5555`.
- Terugverkeer naar de VPN-clients loopt via de sandbox-gateway 10.10.20.254.
- router-1 is DNS-proxy (`ip dns server`); ubuntu-te gebruikt 10.123.0.1 als DNS-server.
- Volledige config: [`router/router-1_nat.txt`](router/router-1_nat.txt).
  Poort 5050 is in de CML-omgeving gereserveerd; daarom gebruiken we extern 50505.

## Deel 1 – Deployment met Python venv

1. Eenmalig in LABVM:
   ```bash
   cp scripts/deploy.conf.example scripts/deploy.conf   # ROUTER_EXT_IP = 10.10.20.123
   bash scripts/setup_ssh_key.sh                        # wachtwoord ubuntu-te 1x intypen
   ```
2. Deployment (kan herhaald worden):
   ```bash
   bash scripts/deploy_venv.sh
   ```
   Het script doet via SSH op ubuntu-te:
   1. laatste versie ophalen (`git clone`, of `git fetch` + `git reset --hard` als de repo er al staat),
   2. `prep_venv.sh`: git/python3/python3-venv controleren, mappen `~/venvs`, `~/flask_logs`,
      `~/flask_data` aanmaken, per app een venv maken en `pip install -r requirements.txt`,
   3. `start_venv.sh`: beide apps met `nohup ... > log 2>&1 &` starten, PID bewaren,
      wachten tot ze antwoorden,
   4. lokaal in LABVM de externe test (`test_apps.sh external`).
   Alle uitvoer komt ook in `scripts/deploy_venv_<datum>.log`.

De login-database staat in `~/flask_data/user.db` (buiten de code, pad via de omgevingsvariabele
`DB_PATH`): accounts blijven bewaard bij een nieuwe deployment.

Stoppen: `ssh -p 2222 cisco@<router-ip> 'bash ~/flask-deployment/scripts/stop_venv.sh'`

## Deel 2 – Deployment met Docker

```bash
bash scripts/deploy_docker.sh
```

Op ubuntu-te:
1. `prep_docker.sh`: Docker installeren indien nodig, `systemctl enable --now docker`,
   `docker info` en `docker run --rm hello-world`,
2. laatste versie ophalen uit GitHub,
3. `start_docker.sh`: venv-apps stoppen (poorten vrijmaken), per app
   `docker build -t <app>:<commit> -t <app>:latest`, oude container `docker rm -f`,
   nieuwe container `docker run -d --restart unless-stopped -p <host>:<container>`,
   controle met `docker ps`/`inspect`, lokale test.

Port mapping: `-p 5050:5050` (flask_app) en `-p 5555:5555` (flask_app_login).
De login-database staat in het Docker-volume `login_data` (gekoppeld aan `/data`), zodat accounts
een nieuwe container overleven.

Netwerkpad: externe client → `router:50505` → Static PAT → `10.123.0.254:5050` → Docker `-p 5050:5050` → container `:5050` → Flask.

### Persistente data bewijzen
```bash
bash scripts/test_persistence.sh docker external   # of: venv external
ssh -p 2222 cisco@10.10.20.123 'bash ~/flask-deployment/scripts/show_users.sh'
```
Het script maakt een account, deployt opnieuw (oude container weg, nieuwe start) en logt daarna in met
hetzelfde account. `show_users.sh` toont de gebruikers met een ingekorte hash.

### Nieuwe versie uitrollen
1. Wijzig bv. `APP_VERSION` of `index.html` en push naar GitHub.
2. `bash scripts/deploy_docker.sh` (of `deploy_venv.sh`).
3. De pagina toont de nieuwe commit-ID als versie; `test_apps.sh external` bevestigt.

## Handige commando's

| Doel | venv | Docker |
|---|---|---|
| Status | `ss -lntp \| grep -E '5050\|5555'` | `docker ps` |
| Logs | `tail -f ~/flask_logs/flask_app.log` | `docker logs -f flask_app` |
| Stoppen | `kill $(cat ~/flask_logs/flask_app.pid)` | `docker stop flask_app` |
| Versie | `git -C ~/flask-deployment log -1 --oneline` | `docker inspect -f '{{.Config.Image}}' flask_app` |

> De ingebouwde Flask-server is bedoeld voor ontwikkeling en labo's, niet voor productie.

## Afwijking wachtwoordopslag v1
In de originele applicatie van de docent bewaart v1 het wachtwoord bewust in plaintext om het verschil met v2 te demonstreren. In onze implementatie hebben wij ervoor gekozen om ook in v1 direct gebruik te maken van veilige PBKDF2-HMAC-SHA256 hashing met een unieke salt per gebruiker (200.000 iteraties) en een constante-tijd vergelijking (`hmac.compare_digest`). Dit is een bewuste beveiligingsverbetering: plaintext-wachtwoorden vormen een onacceptabel risico. Het functionele onderscheid tussen v1 en v2 blijft behouden, maar beide voldoen aan dezelfde veilige opslagstandaard.
