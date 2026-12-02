"""Generate a game ID and secret locally. No credentials sent over the network."""
import argparse, hashlib, secrets, uuid
p=argparse.ArgumentParser();p.add_argument("name");a=p.parse_args()
if not 1<=len(a.name)<=100 or any(ord(c)<32 for c in a.name):p.error("Name must be 1–100 printable characters")
key=secrets.token_hex(32);gid=str(uuid.uuid4());digest=hashlib.sha256(key.encode()).hexdigest()
name=a.name.replace("'","''")
print("Game UUID:",gid)
print("Creator Hub secret SLOP_TELEMETRY_KEY (keep private):",key)
print("SQL (hash only):")
print(f"insert into public.games(id,name,key_hash) values ('{gid}','{name}','{digest}');")
print("Store the secret securely. Do not commit this terminal output.")
