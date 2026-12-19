set -euo pipefail
origem="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
raiz="$(cd "$origem/../../.." && pwd)"
vendor="$raiz/.omni-preview-vendor/docker"
printf '%s  %s\n' 'f6724c97f1ca555b700f5ecf630e8a2e5114682b64ca94158061326187139183' "$vendor/docker-compose.yml" | sha256sum -c --status
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/docs/infohelp-omni/preview" "$tmp/.omni-preview-vendor/docker"
cp "$raiz"/docker-compose.{prod,single-server}.yml "$tmp"
cp "$origem"/{Caddyfile.preview,compose.privado.yml,conferir-topologia.py,supabase.privado.yml,compose.sem-provedores.yml} "$tmp/docs/infohelp-omni/preview"
cp -R "$vendor"/{docker-compose.yml,.env.example,volumes} "$tmp/.omni-preview-vendor/docker/"
cd "$tmp"
cp .omni-preview-vendor/docker/.env.example .env
cat >> .env <<'END'
DOMAIN=omni-preview.test
ACME_EMAIL=preview@example.invalid
SRH_TOKEN=ficcao
INTERNAL_SECRET=ficcao
WAHA_API_KEY_SHA512=ficcao
WAHA_HMAC_SECRET=ficcao
APP_IMAGE=ghcr.io/infohelpomni/deskcommcrm@sha256:24aa676c98670da196a2491459e6a3c9a4bf74c43bf164bce5ea01b58599e158
WORKER_IMAGE=ghcr.io/infohelpomni/deskcomm-worker@sha256:641ae661804ec79066117bc4e51185c26b06a9f12b95cfeb90dcc506816778d5
SCHEDULER_IMAGE=ghcr.io/infohelpomni/deskcomm-scheduler@sha256:9cc0228fdb1425333d7372448c993de8fcb4a59eebb0604fdbe9273614bff2e3
VOICE_AGENT_IMAGE=ghcr.io/infohelpomni/deskcomm-voice-agent@sha256:dbd409290c4e57215fd633ac5c8af1b6e8e9d4f9f0abde4ced815c91da5799ea
WAHA_IMAGE=devlikeapro/waha@sha256:292034dc935fcc63882ebd960d328c35e8776a5610305979290e43c530591134
END
frontend=(docker compose)
if [[ -n ${COMPOSE_BIN:-} ]]; then frontend=("$COMPOSE_BIN"); fi
compose=(env -i PATH="$PATH" HOME="$HOME" "${frontend[@]}" --env-file .env -p omni-preview-vendor
  -f docker-compose.prod.yml -f docker-compose.single-server.yml -f .omni-preview-vendor/docker/docker-compose.yml)
check=(python3 docs/infohelp-omni/preview/conferir-topologia.py omni-preview-vendor 18861 "$PWD" amd64)
"${compose[@]}" -f docs/infohelp-omni/preview/supabase.privado.yml -f docs/infohelp-omni/preview/compose.privado.yml config --format json | "${check[@]}"
recusar() {
  local file="$1" expected="$2"
  local got
  if got=$("${compose[@]}" -f "$file" -f docs/infohelp-omni/preview/compose.privado.yml config --format json | "${check[@]}" 2>&1); then echo "negativo aceito"; return 1; fi
  grep -F -- "$expected" <<<"$got"
}
sed 's/kong, supabase-envoy/kong, supabase-db, supabase-envoy/' docs/infohelp-omni/preview/supabase.privado.yml > neg-alias.yml
recusar neg-alias.yml "alias Supabase ausente, duplicado ou na rede incorreta"
sed 's|api/envoy/envoy.yaml:|api/envoy/nao-existe.yaml:|' docs/infohelp-omni/preview/supabase.privado.yml > neg-path.yml
recusar neg-path.yml "modelo incompleto ou arquivo ausente"

base_privada=(-f docs/infohelp-omni/preview/supabase.privado.yml -f docs/infohelp-omni/preview/compose.privado.yml)
offline=docs/infohelp-omni/preview/compose.sem-provedores.yml
"${compose[@]}" "${base_privada[@]}" -f "$offline" config --format json | "${check[@]}" --sem-provedores
if saida=$("${compose[@]}" "${base_privada[@]}" config --format json | "${check[@]}" --sem-provedores 2>&1); then
  echo "Erro: modelo com saídas aceito no perfil sem provedores." >&2
  exit 1
fi
grep -F 'perfil sem provedores exige todas as redes internas' <<<"$saida"
