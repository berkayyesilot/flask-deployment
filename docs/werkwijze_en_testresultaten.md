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

## Testresultaten
(Resultaten van de echte sandbox-run invullen / logbestanden `scripts/deploy_*.log` bijvoegen.)

| Test | Vanaf | URL | Verwacht | Resultaat |
|---|---|---|---|---|
| flask_app | ubuntu-te | http://localhost:5050 | datum/tijd-pagina | |
| flask_app_login | ubuntu-te | https://localhost:5555 | login-startpagina | |
| flask_app | client-1 | http://10.123.0.254:5050 | idem | |
| flask_app_login | client-1 | https://10.123.0.254:5555 | idem | |
| flask_app | LABVM | http://<router-IP>:50505 | idem | |
| flask_app_login | LABVM | https://<router-IP>:55555 | idem | |
| geldige login v2 | LABVM | /login/v2 | "V2 login successful" | |
| ongeldige login v2 | LABVM | /login/v2 | "Invalid username or password" | |
| nieuwe versie | LABVM | :50505 | nieuwe versie-ID zichtbaar | |
