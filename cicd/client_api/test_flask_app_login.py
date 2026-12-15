"""Python-versie van test_script_flask_app_login.sh (curl -> requests).

curl -X        -> requests.post() / requests.delete()
curl -k        -> verify=False
curl -F        -> data={...}

Gebruik:  python3 test_flask_app_login.py [BASE_URL]
          standaard https://127.0.0.1:5555
          extern:  python3 test_flask_app_login.py https://10.10.20.123:55555
"""
import sys

import requests
import urllib3

urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)  # adhoc-certificaat

BASE_URL = sys.argv[1].rstrip("/") if len(sys.argv) > 1 else "https://127.0.0.1:5555"
INSECURE_USER, INSECURE_PW = "ABCDEFG", "123456789"
SECURE_USER, SECURE_PW = "RMNOPQR", "123456789"


def call(method, path, **kwargs):
    r = requests.request(method, BASE_URL + path, verify=False, timeout=10, **kwargs)
    print(f"{method:6} {path:12} -> {r.status_code} {r.text.strip()}")
    return r


def main():
    print("Deleting all test records")
    call("DELETE", "/delete/all")

    print("Creating new user v1 insecure")
    call("POST", "/signup/v1", data={"username": INSECURE_USER, "password": INSECURE_PW})
    print("Testing login v1")
    call("POST", "/login/v1", data={"username": INSECURE_USER, "password": INSECURE_PW})

    print("Creating new user v2 secure")
    call("POST", "/signup/v2", data={"username": SECURE_USER, "password": SECURE_PW})
    print("Testing login v2 (correct password)")
    ok = call("POST", "/login/v2", data={"username": SECURE_USER, "password": SECURE_PW})
    print("Testing login v2 (wrong password)")
    bad = call("POST", "/login/v2", data={"username": SECURE_USER, "password": "wrong"})

    passed = "successful" in ok.text and "Invalid" in bad.text
    print("RESULT:", "PASS" if passed else "FAIL")
    sys.exit(0 if passed else 1)


if __name__ == "__main__":
    main()
