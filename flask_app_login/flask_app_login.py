"""flask_app_login - login/signup app (v1 plaintext = onveilig/educatief, v2 SHA-256 hash).
Luistert op TCP 5555 via HTTPS (adhoc certificaat); extern via Static PAT 55555.
Persistente data: de SQLite-database staat in DB_PATH (standaard ./data/user.db),
buiten de code, zodat een nieuwe deployment de accounts niet wist."""
from flask import Flask, request, render_template
import os
import sqlite3
import hashlib

app = Flask(__name__)
DB_NAME = os.environ.get("DB_PATH", os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "user.db"))
APP_PORT = int(os.environ.get("APP_PORT", "5555"))
USE_SSL = os.environ.get("USE_SSL", "1") == "1"
APP_VERSION = os.environ.get("APP_VERSION", "v1.0")

# --------------------------------------------------
# HTML PAGES IN TEMPLATES FOLDER
# --------------------------------------------------

# --------------------------------------------------
# login_v1.html login_v2.html signup_v1.html signup_v2.html
# (pages must call the correct function)
# --------------------------------------------------
def get_db():
    os.makedirs(os.path.dirname(DB_NAME) or ".", exist_ok=True)
    return sqlite3.connect(DB_NAME)

def init_db():
    """
    Initialize database and tables if they do not exist.
    This makes the application robust for first run,
    Docker containers, CI/CD pipelines, etc.
    """
    db = get_db()
    c = db.cursor()

    c.execute("""
        CREATE TABLE IF NOT EXISTS USER_PLAIN (
            USERNAME TEXT PRIMARY KEY,
            PASSWORD TEXT NOT NULL
        )
    """)

    c.execute("""
        CREATE TABLE IF NOT EXISTS USER_HASH (
            USERNAME TEXT PRIMARY KEY,
            HASH TEXT NOT NULL
        )
    """)

    db.commit()
    db.close()

# --------------------------------------------------
# RESET DATABASE (TEST ONLY)
# --------------------------------------------------
@app.route("/delete/all", methods=["GET" , "POST", "DELETE"])
# A browser that opens a URL manually always sends an HTTP GET request. 
# Using GET for destructive actions is not RESTful and is insecure, 
# but it is deliberately allowed here for testing purposes.

def delete_all():
    db = get_db()
    c = db.cursor()

    c.execute("DELETE FROM USER_PLAIN")
    c.execute("DELETE FROM USER_HASH")

    db.commit()
    db.close()
    return "All test records deleted\n"

# ==================================================
# V1 — PLAINTEXT PASSWORDS (INSECURE, EDUCATIONAL)
# ==================================================

@app.route("/signup/v1", methods=["GET", "POST"])
def signup_v1():
    if request.method == "GET":
        return render_template("signup_v1.html")

    db = get_db()
    c = db.cursor()

    try:
        c.execute(
            "INSERT INTO USER_PLAIN (USERNAME, PASSWORD) VALUES (?, ?)",
            (request.form["username"], request.form["password"])
        )
        db.commit()
        return "V1 signup successful (plaintext password)\n"

    except sqlite3.IntegrityError:
        return "Username already exists\n"

    finally:
        db.close()

def verify_plain(username, password):
    db = get_db()
    c = db.cursor()

    c.execute(
        "SELECT PASSWORD FROM USER_PLAIN WHERE USERNAME = ?",
        (username,)
    )
    record = c.fetchone()
    db.close()

    return record is not None and record[0] == password

@app.route("/login/v1", methods=["GET", "POST"])
def login_v1():
    if request.method == "GET":
        return render_template("login_v1.html")

    if verify_plain(request.form["username"], request.form["password"]):
        return "V1 login successful (insecure)\n"

    return "Invalid username or password\n"

# ==================================================
# V2 — HASHED PASSWORDS (SECURE)
# ==================================================

@app.route("/signup/v2", methods=["GET", "POST"])
def signup_v2():
    if request.method == "GET":
        return render_template("signup_v2.html")

    db = get_db()
    c = db.cursor()

    try:
        password_hash = hashlib.sha256(
            request.form["password"].encode()
        ).hexdigest()

        c.execute(
            "INSERT INTO USER_HASH (USERNAME, HASH) VALUES (?, ?)",
            (request.form["username"], password_hash)
        )
        db.commit()
        return "V2 signup successful (hashed password)\n"

    except sqlite3.IntegrityError:
        return "Username already exists\n"

    finally:
        db.close()

def verify_hash(username, password):
    db = get_db()
    c = db.cursor()

    c.execute(
        "SELECT HASH FROM USER_HASH WHERE USERNAME = ?",
        (username,)
    )
    record = c.fetchone()
    db.close()

    if not record:
        return False

    return record[0] == hashlib.sha256(password.encode()).hexdigest()

@app.route("/login/v2", methods=["GET", "POST"])
def login_v2():
    if request.method == "GET":
        return render_template("login_v2.html")

    if verify_hash(request.form["username"], request.form["password"]):
        return "V2 login successful (secure)\n"

    return "Invalid username or password\n"


# --------------------------------------------------
# HOME
# --------------------------------------------------
@app.route("/")
def home():
    return render_template("index.html", version=APP_VERSION)


@app.route("/health")
def health():
    return {"status": "ok", "app": "flask_app_login", "version": APP_VERSION}


# --------------------------------------------------
# MAIN
# --------------------------------------------------
# Tabellen ook aanmaken als de module door een test of WSGI-server geladen wordt
init_db()

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=APP_PORT, ssl_context="adhoc" if USE_SSL else None)
