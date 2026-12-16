#!/bin/bash
# Draait IN LABVM. Controleert alle onderdelen van het evaluatieformulier (9 december)
# shellcheck disable=SC2088  # ~ moet op de server (remote) uitgebreid worden, niet lokaal
# en toont per punt OK / FAIL. Gebruik: bash scripts/verify_all.sh
source "$(dirname "$0")/common.sh"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PASS=0; FAIL=0
ok()   { echo "OK   | $*"; PASS=$((PASS+1)); }
nok()  { echo "FAIL | $*"; FAIL=$((FAIL+1)); }
chk()  { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else nok "$d"; fi; }
rchk() { local d="$1"; shift; if remote "$@" >/dev/null 2>&1; then ok "$d"; else nok "$d"; fi; }

echo "===== A2/B2 GitHub-repository (lokale clone) ====="
for f in README.md .gitignore flask_app/flask_app.py flask_app/requirements.txt flask_app/Dockerfile \
         flask_app/.dockerignore flask_app/templates/index.html flask_app/static/style.css \
         flask_app_login/flask_app_login.py flask_app_login/requirements.txt flask_app_login/Dockerfile \
         flask_app_login/.dockerignore scripts/prep_venv.sh scripts/prep_docker.sh \
         scripts/deploy_venv.sh scripts/deploy_docker.sh scripts/backup_db.sh scripts/show_users.sh \
         scripts/test_persistence.sh scripts/ensure_dns.sh; do
    chk "bestand in repo: $f" git -C "$REPO_ROOT" ls-files --error-unmatch "$f"
done
chk "vaste versies in requirements.txt (==)" bash -c "! grep -hv '==' '$REPO_ROOT'/flask_app*/requirements.txt | grep -q ."
chk ".gitignore sluit *.db, venv/, .env en secret_key uit" bash -c "for p in '*.db' 'venv/' '.env' 'secret_key'; do grep -qxF \"\$p\" '$REPO_ROOT/.gitignore' || exit 1; done"
chk "geen databases of .env in Git" bash -c "! git -C '$REPO_ROOT' ls-files | grep -qE '\\.(db|sqlite3?)$|(^|/)\\.env$'"
chk "login-app gebruikt pbkdf2_hmac met salt" grep -q "pbkdf2_hmac" "$REPO_ROOT/flask_app_login/flask_app_login.py"
chk "debug=False in beide apps" bash -c "grep -q 'debug=False' '$REPO_ROOT/flask_app/flask_app.py' && grep -q 'debug=False' '$REPO_ROOT/flask_app_login/flask_app_login.py'"
chk "lokale clone = laatste versie op GitHub" bash -c "git -C '$REPO_ROOT' fetch -q && [ \"\$(git -C '$REPO_ROOT' rev-parse HEAD)\" = \"\$(git -C '$REPO_ROOT' rev-parse origin/main)\" ]"

echo; echo "===== A4/B4 Netwerk ====="
chk "SSH via Static PAT ($ROUTER_EXT_IP:$SSH_PORT -> 10.123.0.254:22)" remote true
rchk "server: default route via router-1 (10.123.0.1)" "ip route | grep -q 'default via 10.123.0.1'"
rchk "server: DNS-naamomzetting (github.com)" "getent hosts github.com"
rchk "server: OpenDNS 208.67.222.222 ingesteld" "resolvectl dns | grep -q 208.67.222.222"
rchk "server: internet via PAT (HTTPS naar GitHub)" "curl -sI -m 10 https://github.com | head -1 | grep -q 200"
rchk "server: code op server = versie GitHub" "test \"\$(git -C ~/flask-deployment rev-parse HEAD)\" = \"\$(git -C ~/flask-deployment ls-remote origin -h refs/heads/main | cut -f1)\""

echo; echo "===== A3 Prep venv (op server) ====="
for app in flask_app flask_app_login; do
    rchk "venv bestaat: ~/venvs/$app" "test -x ~/venvs/$app/bin/python"
    rchk "flask geïnstalleerd in venv $app" "~/venvs/$app/bin/python -c 'import flask'"
done
rchk "mappen ~/flask_logs en ~/flask_data" "test -d ~/flask_logs -a -d ~/flask_data"
rchk "persistente login-database venv (~/flask_data/user.db)" "test -s ~/flask_data/user.db"

echo; echo "===== B3 Prep Docker (op server) ====="
rchk "Docker geïnstalleerd" "command -v docker"
rchk "Docker-service actief" "systemctl is-active --quiet docker"
rchk "Docker werkt (docker info)" "docker info"

echo; echo "===== B1/B4/B5 Images, containers en port mapping ====="
for app in flask_app flask_app_login; do
    rchk "image $app:latest bestaat" "docker image inspect $app:latest"
    rchk "container $app draait" "test \"\$(docker inspect -f '{{.State.Running}}' $app)\" = true"
    rchk "container $app gebruikt image van huidige commit" "docker inspect -f '{{.Config.Image}}' $app | grep -q \"\$(git -C ~/flask-deployment rev-parse --short HEAD)\""
done
rchk "port mapping flask_app 5050 -> 5050" "docker port flask_app 5050 | grep -q ':5050'"
rchk "port mapping flask_app_login 5555 -> 5555" "docker port flask_app_login 5555 | grep -q ':5555'"
rchk "persistent volume login_data gekoppeld aan /data" "docker inspect -f '{{range .Mounts}}{{.Name}}:{{.Destination}} {{end}}' flask_app_login | grep -q 'login_data:/data'"
for app in flask_app flask_app_login; do
    rchk "container $app draait NIET als root" "test \"\$(docker exec $app id -u)\" != 0"
    rchk "container $app is healthy (HEALTHCHECK)" "test \"\$(docker inspect -f '{{.State.Health.Status}}' $app)\" = healthy"
done
rchk "backup van de database aanwezig (~/flask_backups)" "ls ~/flask_backups/user_*.db"
rchk "wachtwoorden gehasht in database (geen platte tekst)" "docker exec flask_app_login python -c \"import sqlite3,sys; r=sqlite3.connect('/data/user.db').execute('SELECT SALT,HASH FROM USERS').fetchall(); sys.exit(0 if r and all(len(s)==32 and len(h)==64 for s,h in r) else 1)\""
rchk "restart-policy unless-stopped" "docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' flask_app | grep -q unless-stopped"

echo; echo "===== A6/B6 End-to-end ====="
echo "--- intern (vanaf ubuntu-te zelf)"
if remote 'bash ~/flask-deployment/scripts/test_apps.sh local' | tail -1 | grep -q "8 geslaagd"; then ok "interne test 8/8"; else nok "interne test"; fi
echo "--- extern (vanuit LABVM via router-1)"
if bash "$SCRIPT_DIR/test_apps.sh" external | tail -1 | grep -q "8 geslaagd"; then ok "externe test 8/8 (incl. geldige + ongeldige login)"; else nok "externe test"; fi
chk "zichtbare v2-wijziging extern zichtbaar" bash -c "curl -s -m 8 http://$ROUTER_EXT_IP:$EXT_PORT_APP/ | grep -q 'Update v2'"

echo; echo "===== Resultaat: $PASS OK, $FAIL FAIL ====="
[ "$FAIL" -eq 0 ]
