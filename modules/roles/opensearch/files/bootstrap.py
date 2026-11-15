"""Create persistent backend credentials on the host, never in the Nix store."""

import json
import os
from pathlib import Path
import secrets

import bcrypt


state = Path(os.environ["BOOTSTRAP_DIR"])
users = {"_meta": {"type": "internalusers", "config_version": 2}}
for name, roles in [("admin", ["admin"]), ("kibanaserver", []), ("vector", [])]:
    path = state / f"{name}-password"
    if not path.exists():
        # Hex avoids quoting ambiguities in service configuration consumers.
        path.write_text(secrets.token_hex(32))
        path.chmod(0o600)
    hash_path = state / f"{name}-hash"
    if not hash_path.exists():
        hash_path.write_bytes(bcrypt.hashpw(path.read_bytes(), bcrypt.gensalt()))
        hash_path.chmod(0o600)
    users[name] = {"hash": hash_path.read_text(), "reserved": True, "backend_roles": roles}

(state / "internal_users.yml").write_text(json.dumps(users))
(state / "vector-secrets.json").write_text(
    json.dumps({"password": (state / "vector-password").read_text()})
)
cookie = state / "cookie-password"
if not cookie.exists():
    cookie.write_text(secrets.token_hex(32))
    cookie.chmod(0o600)
