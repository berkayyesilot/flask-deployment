"""Unit tests voor beide Flask-apps (python -m unittest discover -s tests -v)."""
import os
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "flask_app"))
sys.path.insert(0, os.path.join(ROOT, "flask_app_login"))
os.environ["DB_PATH"] = os.path.join(tempfile.mkdtemp(), "test.db")

import flask_app  # noqa: E402
import flask_app_login  # noqa: E402


class TestFlaskApp(unittest.TestCase):
    def setUp(self):
        self.client = flask_app.microweb_app.test_client()

    def test_index(self):
        r = self.client.get("/")
        self.assertEqual(r.status_code, 200)
        self.assertIn(b"Current date and time", r.data)

    def test_health(self):
        self.assertEqual(self.client.get("/health").get_json()["status"], "ok")


class TestFlaskAppLogin(unittest.TestCase):
    def setUp(self):
        self.client = flask_app_login.app.test_client()
        self.client.get("/delete/all")

    def test_pages(self):
        for url in ["/", "/signup/v1", "/login/v1", "/signup/v2", "/login/v2"]:
            self.assertEqual(self.client.get(url).status_code, 200, url)

    def test_v2_valid_and_invalid_login(self):
        cred = {"username": "student", "password": "Geheim123"}
        self.assertIn(b"successful", self.client.post("/signup/v2", data=cred).data)
        self.assertIn(b"already exists", self.client.post("/signup/v2", data=cred).data)
        self.assertIn(b"V2 login successful", self.client.post("/login/v2", data=cred).data)
        bad = {"username": "student", "password": "fout"}
        self.assertIn(b"Invalid", self.client.post("/login/v2", data=bad).data)

    def test_v1_login(self):
        cred = {"username": "u1", "password": "pw1"}
        self.client.post("/signup/v1", data=cred)
        self.assertIn(b"V1 login successful", self.client.post("/login/v1", data=cred).data)

    def test_password_hashed_with_unique_salt(self):
        """Wachtwoord staat niet in platte tekst; gelijke wachtwoorden geven een andere salt en hash."""
        for user in ("a", "b"):
            self.client.post("/signup/v2", data={"username": user, "password": "ZelfdeWachtwoord1"})
        db = flask_app_login.get_db()
        rows = db.execute("SELECT SALT, HASH, ITERATIONS FROM USERS ORDER BY USERNAME").fetchall()
        db.close()
        self.assertEqual(len(rows), 2)
        self.assertNotEqual(rows[0][0], rows[1][0])          # andere salt
        self.assertNotEqual(rows[0][1], rows[1][1])          # andere hash
        for salt, hsh, it in rows:
            self.assertNotIn("ZelfdeWachtwoord1", hsh)
            self.assertEqual(len(hsh), 64)                   # SHA-256 -> 32 bytes -> 64 hex-tekens
            self.assertGreaterEqual(it, 100000)

    def test_sql_injection_attempt_fails(self):
        self.client.post("/signup/v2", data={"username": "admin", "password": "x"})
        r = self.client.post("/login/v2", data={"username": "admin' --", "password": "y"})
        self.assertIn(b"Invalid", r.data)


if __name__ == "__main__":
    unittest.main()
