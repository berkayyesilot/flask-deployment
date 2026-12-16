"""flask_app_login - signup/login met SQLite.

Beveiliging: wachtwoorden worden NOOIT in platte tekst bewaard. Elk wachtwoord wordt gehasht met
PBKDF2-HMAC-SHA256 en een willekeurige salt van 16 bytes per gebruiker (hashlib.pbkdf2_hmac).
De routes /signup/v1 en /login/v1 bestaan nog voor compatibiliteit met de opdracht, maar gebruiken
dezelfde veilige opslag als v2.

Netwerk: HTTPS (adhoc-certificaat) op TCP 5555, extern via Static PAT 55555 op router-1.
Persistente data: de database staat in DB_PATH (venv: ~/flask_data/user.db, Docker: volume op /data),
buiten de code, zodat een nieuwe deployment de accounts niet wist.
"""
import datetime
import hashlib
import hmac
import os
import secrets
import sqlite3

from flask import Flask, render_template, request

app = Flask(__name__)

DB_NAME = os.environ.get("DB_PATH", os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "user.db"))
APP_PORT = int(os.environ.get("APP_PORT", "5555"))
USE_SSL = os.environ.get("USE_SSL", "1") == "1"
APP_VERSION = os.environ.get("APP_VERSION", "v1.0")
PBKDF2_ITERATIONS = 200_000


# --------------------------------------------------
# DATABASE
# --------------------------------------------------
def get_db():
    os.makedirs(os.path.dirname(DB_NAME) or ".", exist_ok=True)
    return sqlite3.connect(DB_NAME)


def init_db():
    """Tabel aanmaken als ze nog niet bestaat (eerste start, nieuwe container, CI-test)."""
    db = get_db()
    db.execute("""
        CREATE TABLE IF NOT EXISTS USERS (
            USERNAME   TEXT PRIMARY KEY,
            SALT       TEXT NOT NULL,
            HASH       TEXT NOT NULL,
            ITERATIONS INTEGER NOT NULL,
            CREATED    TEXT NOT NULL
        )
    """)
    db.commit()
    db.close()


def hash_password(password, salt_hex, iterations=PBKDF2_ITERATIONS):
    """PBKDF2-HMAC-SHA256: traag en met salt, zodat gelijke wachtwoorden een andere hash krijgen."""
    return hashlib.pbkdf2_hmac("sha256", password.encode(), bytes.fromhex(salt_hex), iterations).hex()


def create_user(username, password):
    if not username or not password:
        return "Missing username or password\n", 400
    salt = secrets.token_hex(16)                     # willekeurige salt per gebruiker
    db = get_db()
    try:
        db.execute(
            "INSERT INTO USERS (USERNAME, SALT, HASH, ITERATIONS, CREATED) VALUES (?, ?, ?, ?, ?)",
            (username, salt, hash_password(password, salt), PBKDF2_ITERATIONS,
             datetime.datetime.now().isoformat(timespec="seconds")),
        )                                            # parameters (?) beschermen tegen SQL-injectie
        db.commit()
        return None
    except sqlite3.IntegrityError:
        return "Username already exists\n", 200
    finally:
        db.close()


def verify_user(username, password):
    db = get_db()
    row = db.execute("SELECT SALT, HASH, ITERATIONS FROM USERS WHERE USERNAME = ?", (username,)).fetchone()
    db.close()
    if row is None:
        return False
    salt, stored, iterations = row
    return hmac.compare_digest(stored, hash_password(password, salt, iterations))  # vergelijking in constante tijd


# --------------------------------------------------
# TESTRESET (enkel voor testdoeleinden)
# --------------------------------------------------
@app.route("/delete/all", methods=["GET", "POST", "DELETE"])
def delete_all():
    db = get_db()
    db.execute("DELETE FROM USERS")
    db.commit()
    db.close()
    return "All test records deleted\n"


# --------------------------------------------------
# SIGNUP / LOGIN (v1 en v2 gebruiken dezelfde veilige opslag)
# --------------------------------------------------
def signup(version):
    if request.method == "GET":
        return render_template(f"signup_{version}.html")
    error = create_user(request.form.get("username", ""), request.form.get("password", ""))
    if error:
        return error
    return f"{version.upper()} signup successful (pbkdf2 + salt)\n"


def login(version):
    if request.method == "GET":
        return render_template(f"login_{version}.html")
    if verify_user(request.form.get("username", ""), request.form.get("password", "")):
        return f"{version.upper()} login successful (secure)\n"
    return "Invalid username or password\n"


@app.route("/signup/v1", methods=["GET", "POST"])
def signup_v1():
    return signup("v1")


@app.route("/login/v1", methods=["GET", "POST"])
def login_v1():
    return login("v1")


@app.route("/signup/v2", methods=["GET", "POST"])
def signup_v2():
    return signup("v2")


@app.route("/login/v2", methods=["GET", "POST"])
def login_v2():
    return login("v2")


# --------------------------------------------------
# HOME EN HEALTH
# --------------------------------------------------
@app.route("/")
def home():
    return render_template("index.html", version=APP_VERSION)


@app.route("/health")
def health():
    return {"status": "ok", "app": "flask_app_login", "version": APP_VERSION}


# Tabel ook aanmaken als de module door een test geladen wordt
init_db()

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=APP_PORT, debug=False, ssl_context="adhoc" if USE_SSL else None)
