# Reflectievragen en voorbereiding evaluatie

## Afsluitende reflectievragen

### 1. Verschil tussen een virtual environment en een container
- Een **venv** is een map met een eigen Python-interpreter (symlink) en eigen Python-pakketten.
  Enkel de **Python-dependencies** zijn geïsoleerd. De app draait als gewoon proces op de server,
  deelt het bestandssysteem, de netwerkstack, de gebruikers en de systeembibliotheken met de host.
  `activate`/`deactivate` veranderen alleen de huidige shell (PATH), niet de draaiende app.
- Een **container** verpakt de **volledige runtime**: een eigen root-bestandssysteem (image met
  Debian + Python 3.12 + Flask), eigen proces-namespace (PID 1 = de app), eigen netwerk-namespace
  (eigen IP op docker0, poorten moeten gepubliceerd worden met `-p`) en resourcelimieten via cgroups.
  De container deelt enkel de kernel met de host.

### 2. Voordelen van Docker voor een reproduceerbare deployment
- Het image is een vaste, versie-tagbare momentopname (`flask_app:<commit>`): overal identiek.
- De Dockerfile beschrijft *alle* stappen (basisimage, pakketten, code, startcommando) als code.
- Geen afhankelijkheid van de Python-versie of pakketten op de server; enkel Docker Engine nodig.
- Vervangen/terugrollen is eenvoudig (`docker rm -f` + `docker run` met ander tag).
- `--restart unless-stopped` laat de app automatisch herstarten na reboot; bij venv/nohup niet.
- Ingebouwde logging (`docker logs`), status (`docker ps`, `inspect`), poortbeheer (`-p`).

### 3. Software op de Linux-server
| venv-methode | Docker-methode |
|---|---|
| git, python3, python3-venv, python3-pip, curl (test), openssh-server | git, Docker Engine (docker-ce of docker.io + containerd), curl, openssh-server |
| Flask + pyopenssl worden per app in de venv geïnstalleerd | Python, Flask en pyopenssl zitten in de image |

### 4. Netwerkpad van externe client tot Flask in een container
```
LABVM (bv. 192.168.254.x via VPN)
  -> TCP naar <router-1 E0/0 IP>:50505
  -> router-1: Static PAT  ip nat inside source static tcp 10.123.0.254 5050 interface Ethernet0/0 50505
     doeladres wordt 10.123.0.254:5050, routering via E0/1 (10.123.0.1) -> SW2 -> ubuntu-te ens2
  -> ubuntu-te: Docker port mapping -p 5050:5050 (iptables DNAT naar 172.17.0.x:5050)
  -> container: Flask luistert op 0.0.0.0:5050
Terugweg: container -> docker0 (masquerade) -> ubuntu-te -> default gw 10.123.0.1 -> router vertaalt bron terug naar E0/0-IP:50505.
```
Login-app: idem met 55555 -> 5555 -> 5555 (HTTPS).

### 5. Meest geschikte methode voor meerdere apps op meerdere servers
**Docker** (en op grotere schaal een orchestrator: Docker Compose per host, Kubernetes over hosts,
of Ansible om de scripts op tien servers tegelijk uit te voeren). Redenen: één image draait
identiek op elke server, geen Python-versieconflicten tussen apps, elke app is geïsoleerd en
krijgt een eigen poortkoppeling, updates = nieuwe image + containers vervangen, terugrollen = vorige tag.
Met venv moet je op elke server dezelfde Python-versie, systeembibliotheken en pakketten garanderen.

---

## Spiekbrief voor de 30 evaluatievragen (commando's om live te tonen)

### Linux en serverbeheer
1. Beide apps tonen: `bash scripts/test_apps.sh external` (geldige + ongeldige login).
2. Proces + poort: `ss -lntp | grep -E '5050|5555'`, `ps -fp $(cat ~/flask_logs/flask_app.pid)`;
   fouten: `tail ~/flask_logs/flask_app.log` (venv) / `docker logs flask_app` (Docker).
3. Rechten: `ls -l scripts/`. Zonder x-recht: `bash script.sh` werkt (bash leest het bestand),
   `./script.sh` geeft *Permission denied*; oplossen met `chmod u+x script.sh`.
4. Poort vrijmaken: `cat ~/flask_logs/flask_app.pid; ps -fp <PID>; kill <PID>; ss -lntp | grep 5050`
   (leeg), login-app blijft antwoorden: `curl -k https://localhost:5555`. Herstel: `bash scripts/start_venv.sh`.
5. Aanvraag in log: `curl http://localhost:5050/` en `tail -1 ~/flask_logs/flask_app.log`
   (IP, tijd, `GET / HTTP/1.1" 200`). `> app.log 2>&1`: eerst stdout naar het bestand, daarna stderr
   naar waar stdout nu wijst. Omgekeerd (`2>&1 > app.log`) gaat stderr nog naar de terminal.

### GitHub en venv
6. Nodig: `*.py`, `templates/`, `static/`, `requirements.txt`, `Dockerfile`, `.dockerignore`, README.
7. Eerste keer `git clone`, daarna `git fetch` + `git reset --hard origin/main` (fetch_code.sh).
   Versie: `git -C ~/flask-deployment log -1 --oneline` vergelijken met commit op GitHub.
8. `python3 -m venv ~/venvs/test; source ~/venvs/test/bin/activate; which python;
   python -c 'import sys; print(sys.executable)'` -> pad in de venv.
9. `python -m pip install -r requirements.txt`. Ontbrekende module: `ModuleNotFoundError: No module named 'flask'`.
10. Installatie-instructies: README.md + Dockerfiles. `.dockerignore` sluit venv, logs, db, .git uit
    van de build-context (kleiner image, geen lokale data in de image); `.gitignore` is iets anders (Git).

### Scripting en automatisering
11. Prep opnieuw: mappen bestaan al (`mkdir -p`), venv wordt hergebruikt, pip meldt "Requirement already satisfied".
12. `deploy_venv.sh` draait in LABVM; `remote`/`remote_script` voeren `fetch_code.sh`, `prep_venv.sh`,
    `start_venv.sh` via SSH uit op ubuntu-te (`hostname` wordt getoond).
13. `bash -c 'set -e; false; echo niet getoond'` -> geen uitvoer, exitcode 1. Zonder set -e wél.
    Bij mislukte pip-install zou de app zonder dependencies starten en crashen.
14. `nohup python app.py >> log 2>&1 &` + `echo $! > app.pid`. `deactivate` verandert enkel de shell;
    na `exit` uit SSH blijft de app draaien (nohup negeert SIGHUP) -> `curl` vanaf LABVM.
15. start_docker.sh: `docker build` -> `docker rm -f <naam>` -> `docker run -d --name ... -p ...`.
    Vaste naam + `rm -f` voorkomt "name already in use"; venv-apps worden eerst gestopt (poort vrij).

### Netwerk en NAT/PAT
16. Op ubuntu-te: `ip route` (default via 10.123.0.1), `curl -I https://github.com`.
    Router: `show ip interface brief`, `show ip route`, `show run | i ip nat`.
17. `curl -I https://github.com` op server, daarna `show ip nat translations` (inside local 10.123.0.254:xxxx
    -> inside global <E0/0>:xxxx -> outside 140.82.x.x:443) en `show ip nat statistics`.
18. Static PAT vertaalt een externe poort naar een andere interne poort (50505 -> 5050) omdat 5050
    in de CML-omgeving gereserveerd is; meerdere servers/apps kunnen zo één extern IP delen.
19. Router `<E0/0>:50505` -> `10.123.0.254:5050` -> `docker port flask_app` (5050/tcp -> 0.0.0.0:5050) -> container :5050.
20. Alleen de Static PAT-regel op router-1 wijzigen (bv. 50505 -> 50506):
    `no ip nat inside source static tcp 10.123.0.254 5050 interface Ethernet0/0 50505` en nieuwe regel;
    `EXT_PORT_APP` in deploy.conf aanpassen en `test_apps.sh external`. Server en `-p` blijven gelijk.

### Docker
21. FROM (basisimage), WORKDIR (/app), COPY (requirements en code), RUN (pip install, bij build),
    EXPOSE (documentatie), ENV, CMD (start bij `docker run`).
22. prep_docker.sh: `command -v docker`, `systemctl enable --now docker`, `systemctl is-active docker`,
    `docker info`, `docker run --rm hello-world`.
23. `docker images` / `docker ps -a`. Tweede container: `docker run -d --name flask_app2 -p 5051:5050 flask_app:latest`.
24. `docker port flask_app`. EXPOSE documenteert enkel; `-p 5050:5050` publiceert hostpoort -> containerpoort.
25. `docker stop flask_app; docker start flask_app; docker inspect flask_app; docker logs flask_app`;
    login-app blijft werken.

### Testen en inzicht
26. Stap per stap: op server `curl localhost:5050` en `ss -lntp` (luistert op 0.0.0.0?), vanaf client-1
    `curl 10.123.0.254:5050` (SW2/IP), vanaf LABVM via router (Static PAT, `show ip nat translations`, route/VPN).
27. `docker ps -a` (Exited?), `docker inspect -f '{{.State.ExitCode}}' flask_app`, `docker logs flask_app`;
    bestaat niet -> naam/`docker run` in script-uitvoer controleren.
28. Wijziging op GitHub (bv. APP_VERSION / tekst in index.html) -> `deploy_docker.sh` -> pagina toont nieuwe
    versie/commit-ID; login-app blijft bereikbaar.
29. `test_apps.sh internal` (op ubuntu-te/client-1) en `test_apps.sh external` (LABVM): geldige login
    -> "login successful", fout wachtwoord -> "Invalid username or password".
30. Venv isoleert enkel Python-pakketten; container isoleert de hele runtime. Voor tien servers: Docker
    (+ Compose/Ansible/Kubernetes) door reproduceerbare images, eenvoudige updates en rollback.
