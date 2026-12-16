#!/usr/bin/env bash
# Só renderiza; os serviços Supabase são marcadores sem runtime.
set -euo pipefail
origem="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
raiz="$(cd "$origem/../../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
dest=docs/infohelp-omni/preview
mkdir -p "$tmp/$dest"
cp "$raiz"/docker-compose.{prod,single-server}.yml "$tmp"
cp "$origem"/{Caddyfile.preview,compose.privado.yml,conferir-topologia.py} "$tmp/$dest"
cd "$tmp"
cat > .env <<'ENV'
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
ENV
cat > synthetic-render.yml <<'YAML'
services:
  supabase-db:
    image: scratch
    networks: [supabase_private]
  supabase-envoy:
    image: scratch
    networks: [supabase_private]
YAML
frontend=(docker compose)
if [[ -n ${COMPOSE_BIN:-} ]]; then frontend=("$COMPOSE_BIN"); fi
compose=(env -i PATH="$PATH" HOME="$HOME" "${frontend[@]}" --env-file .env -p omni-preview-render
  -f docker-compose.prod.yml -f docker-compose.single-server.yml -f synthetic-render.yml)
check=(python3 "$dest/conferir-topologia.py" omni-preview-render 18861 "$tmp")
"${compose[@]}" -f "$dest/compose.privado.yml" config --quiet
"${compose[@]}" -f "$dest/compose.privado.yml" config --format json | "${check[@]}"
recusar() {
  local arquivo="$1" motivo="$2" saida
  if saida=$("${compose[@]}" -f "$arquivo" config --format json | "${check[@]}" 2>&1); then
    printf '%s\n' 'Erro: cenário negativo aceito.' >&2
    return 1
  fi
  if ! grep -F -- "$motivo" <<<"$saida"; then
    printf '%s\n' 'Erro: cenário negativo recusado pelo motivo errado.' >&2
    return 1
  fi
}
sed 's/ports: !override/ports:/' "$dest/compose.privado.yml" > aditivo.yml
recusar aditivo.yml 'Caddy deve publicar exatamente uma porta'
sed '/^networks:/,$d' "$dest/compose.privado.yml" > externa.yml
recusar externa.yml 'rede não pertence exclusivamente ao projeto'
