import base64, hashlib, hmac, json, os, secrets, time
from pathlib import Path

def random():
    return secrets.token_hex(32)

def b64(raw):
    return base64.urlsafe_b64encode(raw).rstrip(b"=")

secret = random()
def jwt(role):
    header = b64(b'{"alg":"HS256","typ":"JWT"}')
    body = b64(json.dumps({"role":role,"iss":"supabase","iat":int(time.time()),"exp":int(time.time())+7200}).encode())
    return (header+b"."+body+b"."+b64(hmac.new(secret.encode(),header+b"."+body,hashlib.sha256).digest())).decode()

anon, svc = jwt("anon"), jwt("service_role")
origin="http://127.0.0.1:18861"
db=random()
wa=random()
redis=random()
values=dict(POSTGRES_PASSWORD=db, JWT_SECRET=secret, ANON_KEY=anon, SERVICE_ROLE_KEY=svc,
    DASHBOARD_PASSWORD=random(), SECRET_KEY_BASE=random()+random(), VAULT_ENC_KEY=random()[:32],
    PG_META_CRYPTO_KEY=random(), SUPABASE_PUBLIC_URL=origin, API_EXTERNAL_URL=origin+"/auth/v1",
    SITE_URL=origin, ADDITIONAL_REDIRECT_URLS=origin+"/auth/callback", DISABLE_SIGNUP="true",
    ENABLE_PHONE_SIGNUP="false", NEXT_PUBLIC_APP_URL=origin, NEXT_PUBLIC_SUPABASE_URL=origin,
    NEXT_PUBLIC_SUPABASE_ANON_KEY=anon, SUPABASE_SERVICE_ROLE_KEY=svc,
    SUPABASE_SERVER_URL="http://supabase-envoy:8000",
    SUPABASE_DB_URL=f"postgresql://postgres:{db}@supabase-db:5432/postgres",
    NODE_ENV="production", DOMAIN="omni-preview.invalid", ACME_EMAIL="qa@example.invalid",
    WAHA_API_KEY=wa, WAHA_API_KEY_SHA512="sha512:"+hashlib.sha512(wa.encode()).hexdigest(),
    WAHA_API_BASE_URL="http://waha:3000", WAHA_WEBHOOK_BASE_URL="http://app:3000",
    SRH_TOKEN=redis, UPSTASH_REDIS_REST_TOKEN=redis, UPSTASH_REDIS_REST_URL="http://srh:80",
    APP_IMAGE="ghcr.io/infohelpomni/deskcommcrm@sha256:24aa676c98670da196a2491459e6a3c9a4bf74c43bf164bce5ea01b58599e158",
    WORKER_IMAGE="ghcr.io/infohelpomni/deskcomm-worker@sha256:641ae661804ec79066117bc4e51185c26b06a9f12b95cfeb90dcc506816778d5",
    SCHEDULER_IMAGE="ghcr.io/infohelpomni/deskcomm-scheduler@sha256:9cc0228fdb1425333d7372448c993de8fcb4a59eebb0604fdbe9273614bff2e3",
    VOICE_AGENT_IMAGE="ghcr.io/infohelpomni/deskcomm-voice-agent@sha256:dbd409290c4e57215fd633ac5c8af1b6e8e9d4f9f0abde4ced815c91da5799ea",
    WAHA_IMAGE="devlikeapro/waha@sha256:292034dc935fcc63882ebd960d328c35e8776a5610305979290e43c530591134",
    SENTRY_DSN="off", NEXT_PUBLIC_SENTRY_DSN="off")
for k in ("INTERNAL_SECRET","CPF_ENCRYPTION_KEY","WAHA_BYO_ENCRYPTION_KEY","AI_CRED_AES_KEY","WAHA_HMAC_SECRET","IMPERSONATE_COOKIE_SECRET"):
    values[k]=random()
os.umask(0o077)
path=Path(".env")
with path.open("x") as out:
    base=Path(".omni-preview-vendor/docker/.env.example").read_text().splitlines()
    for line in base:
        if line.partition("=")[0] not in values:
            out.write(line+"\n")
    for k,v in values.items():
        out.write(f"{k}={v}\n")
