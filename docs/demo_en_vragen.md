# Demo voor de docent

**Vooraf:** VPN naar de sandbox aan, lab "Flask App Deployment" draait, in LABVM:
`cd ~/Desktop/flask-deployment && git pull`.

## Commando's tijdens de demo (in deze volgorde)

| # | In LABVM typen | Wat je toont |
|---|---|---|
| 1 | `bash scripts/deploy_venv.sh` | Deel 1: ophalen, prep, starten, externe test 8/8 |
| 2 | `ssh -p 2222 cisco@10.10.20.123 'ss -lntp \| grep -E "5050\|5555"; cat ~/flask_logs/*.pid'` | Welke processen luisteren, met hun PID |
| 3 | `bash scripts/deploy_docker.sh` | Deel 2: backup, build, oude container weg, nieuwe start, `healthy`, 8/8 |
| 4 | `ssh -p 2222 cisco@10.10.20.123 'docker ps; docker port flask_app'` | Containers, status `healthy`, port mapping |
| 5 | `bash scripts/test_persistence.sh docker external` | Account → redeploy → login lukt nog |
| 6 | `ssh -p 2222 cisco@10.10.20.123 'bash ~/flask-deployment/scripts/show_users.sh'` | Gebruikers met ingekorte hash en salt |
| 7 | `ssh -p 2222 cisco@10.10.20.123 'ls ~/flask_backups'` | Backups van de database |
| 8 | In de browser: `http://10.10.20.123:50505` en `https://10.10.20.123:55555` | Beide apps extern; geldige en foute login |
| 9 | Op router-1 (CML-console): `show ip nat translations` | Static PAT met het adres van je pc |
| 10 | `bash scripts/verify_all.sh` | Alle punten OK |

## De 10 vragen die de docent waarschijnlijk stelt

**1. Wat is het verschil tussen een venv en een container?**
Een venv isoleert alleen de Python-pakketten; de app draait gewoon op de server. Een container
verpakt alles: besturingssysteem-bestanden, Python, pakketten en de app, met eigen processen en
eigen netwerk. Daarom toont de app bij venv "ubuntu-te" als host en bij Docker een container-ID.

**2. Hoe start je de app op de achtergrond en waarom `nohup`?**
Met `nohup python app.py >> app.log 2>&1 &`. De `&` zet ze op de achtergrond, `nohup` zorgt dat ze
blijft draaien als ik SSH sluit. `$!` geeft de PID, die bewaar ik om de app later te stoppen.

**3. Wat doet `set -e`?**
Het script stopt bij de eerste fout. Zo start de app nooit als bv. `pip install` mislukt is.

**4. Hoe zorg je dat de accounts niet verdwijnen bij een nieuwe deployment?**
De database staat niet in de code of de container. Bij venv in `~/flask_data` (pad via `DB_PATH`),
bij Docker in het named volume `login_data` op `/data`. Dat bewijs ik met `test_persistence.sh`.
Vóór elke deployment maakt `backup_db.sh` ook nog een backup.

**5. Hoe zijn de wachtwoorden beveiligd?**
Met `pbkdf2_hmac` (SHA-256, 200 000 keer) en een willekeurige salt per gebruiker. Twee gebruikers met
hetzelfde wachtwoord hebben daardoor een andere hash. In de database staat nooit het wachtwoord zelf.

**6. Wat is het verschil tussen `EXPOSE 5050` en `-p 5050:5050`?**
`EXPOSE` is alleen documentatie in de Dockerfile. `-p` koppelt echt een poort van de server aan de
containerpoort. Controleren met `docker port flask_app`.

**7. Volg één aanvraag van je pc tot in de container.**
Pc (VPN, 192.168.254.11) → `10.10.20.123:50505` → router-1 vertaalt met Static PAT naar
`10.123.0.254:5050` → Docker `-p 5050:5050` → container op poort 5050 → Flask. Op de router zie je
dat met `show ip nat translations`.

**8. Waarom extern 50505 en intern 5050?**
Static PAT mag een andere poort gebruiken. Poort 5050 is in de CML-omgeving gereserveerd, en zo
kunnen meerdere servers of apps achter één extern IP-adres zitten.

**9. Waarom draait de container niet als root en wat doet de HEALTHCHECK?**
Als iemand de app hackt, heeft hij in de container geen root-rechten (`USER appuser`). De HEALTHCHECK
roept elke 30 seconden `/health` aan; `docker ps` toont dan `healthy` of `unhealthy`.

**10. Welke methode kies je voor tien servers en waarom?**
Docker: één image draait overal hetzelfde, ongeacht de Python-versie op de server (in LABVM had ik
Python 3.8, in de container 3.11). Updates en terugrollen gaan via een nieuwe image-tag. Voor nog
meer servers zou je een orchestrator gebruiken, maar dat valt buiten deze opdracht.

## Problemen die ik zelf opgelost heb (goed om te vertellen)

- Sandbox zonder DHCP en met geblokkeerde DNS → statisch IP op router-1, internet via de CML
  NAT-connector, OpenDNS op de server.
- Flask 3.1 werkt niet op Python 3.8 in LABVM → vaste versie `flask==3.0.3`.
- Docker in LABVM gaf een seccomp/clone3-fout → `runc` geüpdatet.
