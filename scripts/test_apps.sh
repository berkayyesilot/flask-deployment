#!/bin/bash
# End-to-end test van beide apps incl. geldige en ongeldige login.
# Gebruik:  test_apps.sh external   (vanuit LABVM, via Static PAT op router-1)
#           test_apps.sh internal   (vanuit het interne net, bv. op ubuntu-te of client-1)
#           test_apps.sh local      (op ubuntu-te zelf)
MODE="${1:-external}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
case "$MODE" in
  external) source "$SCRIPT_DIR/deploy.conf"
            URL_APP="http://$ROUTER_EXT_IP:$EXT_PORT_APP"
            URL_LOGIN="https://$ROUTER_EXT_IP:$EXT_PORT_LOGIN" ;;
  internal) URL_APP="http://10.123.0.254:5050"; URL_LOGIN="https://10.123.0.254:5555" ;;
  local)    URL_APP="http://localhost:5050";    URL_LOGIN="https://localhost:5555" ;;
  *) echo "Gebruik: $0 external|internal|local"; exit 2 ;;
esac
PASS=0; FAIL=0
check() {  # $1=omschrijving $2=verwacht $3=werkelijk
    if echo "$3" | grep -q "$2"; then echo "OK   | $1 | verwacht '$2'"; PASS=$((PASS+1))
    else echo "FAIL | $1 | verwacht '$2', kreeg: $(echo "$3" | head -c 120)"; FAIL=$((FAIL+1)); fi
}
U="test_$(date +%s)"; P="Geheim123"
echo "== Test $MODE op $(date '+%F %T')"
echo "   flask_app       : $URL_APP"
echo "   flask_app_login : $URL_LOGIN"
check "flask_app GET /"          "Current date and time" "$(curl -s -m 8 "$URL_APP/")"
check "flask_app /health"        '"status":"ok"'         "$(curl -s -m 8 "$URL_APP/health" | tr -d ' \n')"
check "login GET /"              "Flask Login App"       "$(curl -sk -m 8 "$URL_LOGIN/")"
check "signup v2 nieuwe user"    "signup successful"     "$(curl -sk -m 8 -X POST -F username=$U -F password=$P "$URL_LOGIN/signup/v2")"
check "login v2 juist wachtwoord" "V2 login successful"  "$(curl -sk -m 8 -X POST -F username=$U -F password=$P "$URL_LOGIN/login/v2")"
check "login v2 fout wachtwoord" "Invalid username"      "$(curl -sk -m 8 -X POST -F username=$U -F password=fout "$URL_LOGIN/login/v2")"
check "signup v1"                "signup successful"     "$(curl -sk -m 8 -X POST -F username=${U}_v1 -F password=$P "$URL_LOGIN/signup/v1")"
check "login v1 juist wachtwoord" "V1 login successful"  "$(curl -sk -m 8 -X POST -F username=${U}_v1 -F password=$P "$URL_LOGIN/login/v1")"
echo "== Resultaat: $PASS geslaagd, $FAIL mislukt"
[ "$FAIL" -eq 0 ]
