#!/usr/bin/env bash
# Rotina de CI sintética; recusa executar fora do runner hospedado.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted &&
   ${GITHUB_REF_NAME:-} == qa/omni-preview-packaged && ${GITHUB_REPOSITORY:-} == infohelpomni/infohelp-omni ]]
ref=cc97a15fd6acd74b8ea50b4f492728194fb24780
git diff --quiet "$ref" HEAD -- docker-compose.prod.yml docker-compose.single-server.yml supabase/baseline.sql || {
  # Checkout raso não permite comparar a árvore. O workflow deve usar fetch-depth: 0.
  echo 'Não foi possível comprovar arquivos RC1 intactos.' >&2; exit 1;
}
base=docs/infohelp-omni/preview
echo '[1] Docker, disco e navegador'
docker info --format '{{.OSType}} {{.Architecture}}'
docker compose version
[[ $(df -Pk /var/lib/docker | awk 'END {print $4}') -ge 7000000 ]] || { echo 'Disco insuficiente no runner.'; exit 1; }
command -v google-chrome >/dev/null
echo '[2] Fixture e configuração'
git clone --quiet --depth 1 --filter=blob:none --sparse --branch self-hosted/v0.8.1 https://github.com/supabase/supabase.git .omni-preview-vendor
[[ $(git -C .omni-preview-vendor rev-parse HEAD) == 8c7a4d9dbbaf8b552893822e89d7bf06f33f9220 ]]
git -C .omni-preview-vendor sparse-checkout set docker
python3 "$base/ci-ambiente.py"
p="omni-preview-ci-${GITHUB_RUN_ID}"
c=(env -i PATH="$PATH" HOME="$HOME" docker compose --env-file .env -p "$p"
   -f docker-compose.prod.yml -f docker-compose.single-server.yml -f .omni-preview-vendor/docker/docker-compose.yml
   -f "$base/supabase.privado.yml" -f "$base/compose.privado.yml" -f "$base/compose.sem-provedores.yml")
cleanup() {
  "${c[@]}" down -v --remove-orphans >/dev/null 2>&1 || echo 'Limpeza Compose incompleta; runner descartável.'
  rm -f .env .omni-ci-user.json
}
trap cleanup EXIT
"${c[@]}" config --format json | python3 "$base/conferir-topologia.py" "$p" 18861 "$PWD" amd64 --sem-provedores
echo '[3] Pull anônimo'
svc=(db auth rest storage imgproxy studio meta api-gw redis srh waha scheduler app worker caddy)
"${c[@]}" pull --quiet "${svc[@]}"
echo '[4] Banco vazio e baseline'
"${c[@]}" up -d --wait --wait-timeout 160 --no-build --pull never db
sql() { "${c[@]}" exec -T db psql -U postgres -d postgres -v ON_ERROR_STOP=1 "$@"; }
[[ $(sql -Atc "select to_regclass('public.organizations') is null") == t ]]
sql -c "create extension if not exists vector with schema public; create extension if not exists citext with schema public; create extension if not exists pg_trgm with schema public;" >/dev/null
if ! sql < supabase/baseline.sql >"${RUNNER_TEMP}/omni-baseline.log" 2>&1; then
  echo 'Baseline RC1 rejeitado pelo PostgreSQL.'; exit 1
fi
[[ $(sql -Atc "select count(*) from public.organizations") == 0 ]]
echo '[5] Serviços da prévia e autenticação'
"${c[@]}" up -d --wait --wait-timeout 240 --no-build --pull never "${svc[@]}"
for n in internal supabase_private; do [[ $(docker network inspect --format '{{.Internal}}' "${p}_${n}") == true ]]; done
code="$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' http://127.0.0.1:18861/api/v1/webhooks/waha)"
[[ "$code" == 403 ]]
python3 "$base/ci-auth.py"
agent_id="$(python3 -c 'import json;print(json.load(open(".omni-ci-user.json"))["id"])')"
sql -v uid="$agent_id" >/dev/null <<'SQL'
begin;
insert into public.organizations (slug, display_name, legal_name, locale, created_by)
values ('omni-qa-fixture','Omni QA Fixture','Omni QA Fixture','pt-BR', :'uid');
insert into public.user_organizations (user_id, organization_id, role, accepted_at)
select :'uid', id, 'agent', now() from public.organizations where slug='omni-qa-fixture';
commit;
SQL
[[ $(sql -Atc "select count(*) from public.user_organizations where role='agent' and accepted_at is not null") == 1 ]]
echo '[6] Navegador contra a imagem publicada'
mkdir -p "${RUNNER_TEMP}/omni-browser"
npm install --prefix "${RUNNER_TEMP}/omni-browser" --ignore-scripts --no-audit --no-fund --silent playwright-core@1.55.0
OMNI_PW="${RUNNER_TEMP}/omni-browser/node_modules/playwright-core" node "$base/ci-navegador.cjs"
echo 'Prévia empacotada: landing, login de atendente e caminho protegido confirmados. Setores e anexos aguardam ensaio dedicado.'
