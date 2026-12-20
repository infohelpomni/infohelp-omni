import json, os, secrets, urllib.request
from pathlib import Path
from uuid import UUID

try:
    env = dict(line.split("=", 1) for line in Path(".env").read_text().splitlines()
               if "=" in line and not line.lstrip().startswith("#"))
    key=env["SERVICE_ROLE_KEY"]
    user=dict(email="atendente-omni@example.invalid",password=secrets.token_hex(24),email_confirm=True)
    req=urllib.request.Request("http://127.0.0.1:18861/auth/v1/admin/users",
        data=json.dumps(user).encode(), method="POST",
        headers={"Authorization":f"Bearer {key}","apikey":key,"Content-Type":"application/json"})
    with urllib.request.urlopen(req, timeout=15) as res:
        user["id"]=str(UUID(json.load(res)["id"]))
    os.umask(0o077)
    with Path(".omni-ci-user.json").open("x") as out:
        json.dump(user,out)
except Exception:
    raise SystemExit("Falha ao criar a identidade sintética pela rota Auth; resposta omitida.") from None
