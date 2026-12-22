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
docker info --format '{{.ServerVersion}} {{.OSType}} {{.Architecture}}'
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
   -f "$base/supabase.privado.yml" -f "$base/compose.privado.yml" -f "$base/compose.sem-provedores.yml" -f "$base/ci-sem-publicacao.yml")
cleanup() {
  "${c[@]}" down -v --remove-orphans >/dev/null 2>&1 || echo 'Limpeza Compose incompleta; runner descartável.'
  rm -f .env .omni-ci-user.json
}
trap cleanup EXIT
"${c[@]}" config --format json | python3 "$base/conferir-topologia.py" "$p" 8080 "$PWD" amd64 --sem-provedores --sem-publicacao
echo '[3] Pull anônimo'
svc=(db auth rest storage imgproxy studio meta api-gw redis srh waha scheduler app worker caddy)
"${c[@]}" pull --quiet "${svc[@]}"
echo '[4] Supabase inicializado e baseline'
sql() { "${c[@]}" exec -T db psql -X -U postgres -d postgres -v ON_ERROR_STOP=1 "$@"; }
vendor_log="$RUNNER_TEMP/omni-vendor-start.log"
if ! "${c[@]}" up -d --wait --wait-timeout 180 --no-build --pull never db auth rest imgproxy storage >"$vendor_log" 2>&1; then
  echo 'Supabase não ficou pronto para o schema. Estados dos serviços:'
  "${c[@]}" ps --all --format '{{.Service}} {{.State}} {{.Health}}' db auth rest imgproxy storage
  exit 1
fi
if [[ $(sql -Atc "select to_regclass('auth.users') is not null and to_regclass('storage.buckets') is not null and to_regclass('storage.objects') is not null") != t ]]; then
  echo 'Faltam tabelas do Auth ou do Storage antes do baseline.'; exit 1
fi
if [[ $(sql -Atc "select count(*) from information_schema.columns where table_schema='storage' and table_name='buckets' and column_name in ('id','name','public','file_size_limit','allowed_mime_types')") != 5 ]]; then
  echo 'Storage não tem as colunas exigidas pelo baseline.'; exit 1
fi
[[ $(sql -Atc "select to_regclass('public.organizations') is null") == t ]]
sql -c "create extension if not exists vector with schema public; create extension if not exists citext with schema public; create extension if not exists pg_trgm with schema public;" >/dev/null
if [[ $(sql -Atc "select count(*) from pg_extension e join pg_namespace n on n.oid=e.extnamespace where e.extname in ('vector','citext','pg_trgm') and n.nspname='public'") != 3 ]]; then
  echo 'vector, citext e pg_trgm precisam estar no schema public.'; exit 1
fi
baseline_log="$RUNNER_TEMP/omni-baseline.log"
if ! LC_ALL=C sql -v VERBOSITY=verbose -v SHOW_CONTEXT=never -f /dev/stdin < supabase/baseline.sql >"$baseline_log" 2>&1; then
  python3 - "$baseline_log" <<'PY'
import re
import sys
from pathlib import Path

# Emitir apenas linha e código; mensagens, SQL e DETAIL podem conter dados.
match = re.search(r"^psql:/dev/stdin:(\d+): (?:ERROR|FATAL):\s+([0-9A-Z]{5}):", Path(sys.argv[1]).read_text(errors="replace"), re.M)
reasons = {
    "3F000": "schema inexistente",
    "42P01": "tabela/relação inexistente",
    "42703": "coluna inexistente",
    "42704": "objeto ou tipo inexistente",
    "42883": "função/operador inexistente",
    "42501": "permissão insuficiente",
    "23502": "coluna obrigatória sem valor",
    "23503": "violação de chave estrangeira",
    "23505": "chave duplicada",
    "42601": "erro de sintaxe",
}
if match:
    line, code = match.groups()
    print(f"Baseline RC1 rejeitado: linha {line}, SQLSTATE {code}: {reasons.get(code, 'consulte a categoria SQLSTATE')}.")
else:
    print("Baseline RC1 rejeitado sem erro SQL com linha identificável.")
PY
  exit 1
fi
[[ $(sql -Atc "select count(*) from public.organizations") == 0 ]]
echo '[5] Serviços da prévia e autenticação'
"${c[@]}" up -d --wait --wait-timeout 240 --no-build --pull never "${svc[@]}"
for n in internal supabase_private; do [[ $(docker network inspect --format '{{.Internal}}' "${p}_${n}") == true ]]; done
mapfile -t ids < <("${c[@]}" ps -q)
[[ ${#ids[@]} -eq ${#svc[@]} ]]
for id in "${ids[@]}"; do
  [[ $(docker inspect --format '{{range .NetworkSettings.Ports}}{{range .}}{{.HostIp}}:{{.HostPort}}{{end}}{{end}}' "$id") == "" ]]
done
proxy_id=$("${c[@]}" ps -q caddy)
[[ "$proxy_id" =~ ^[0-9a-f]{12,64}$ ]]
[[ $(docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}' "$proxy_id") == "$p" ]]
proxy_pid=$(docker inspect --format '{{.State.Pid}}' "$proxy_id")
[[ "$proxy_pid" =~ ^[1-9][0-9]+$ ]]
runner_uid=$(id -u)
runner_gid=$(id -g)
[[ "$runner_uid" != 0 ]]
ns=(sudo -n nsenter --target "$proxy_pid" --net -- setpriv --reuid "$runner_uid" --regid "$runner_gid"
    --init-groups --no-new-privs -- env -i HOME="$HOME" PATH="$PATH")
[[ $("${ns[@]}" id -u) == "$runner_uid" && $("${ns[@]}" ip route show default) == "" &&
   $("${ns[@]}" ip -6 route show default) == "" ]]
echo 'Namespace do Caddy: nenhum mapeamento de porta, nem rota padrão; clientes sem privilégio.'
code=$("${ns[@]}" curl -sS --max-time 10 -o /dev/null -w '%{http_code}' http://127.0.0.1:8080/api/v1/webhooks/waha)
[[ "$code" == 403 ]]
echo 'Caddy local respondeu 403 ao webhook bloqueado.'
"${ns[@]}" python3 "$base/ci-auth.py"
echo 'Usuário sintético criado pelo Auth via Caddy.'
agent_id="$(python3 -c 'import json;print(json.load(open(".omni-ci-user.json"))["id"])')"
sql -v uid="$agent_id" >/dev/null <<'SQL'
begin;
insert into public.organizations (slug, display_name, legal_name, locale, created_by, onboarded_at, settings)
values ('omni-qa-fixture','Omni QA Fixture','Omni QA Fixture','pt-BR', :'uid', now(),
        '{"branding":{"app_name":"Omni QA Fixture"}}'::jsonb);
insert into public.user_organizations (user_id, organization_id, role, accepted_at)
select :'uid', id, 'agent', now() from public.organizations where slug='omni-qa-fixture';
commit;
SQL
[[ $(sql -Atq -v uid="$agent_id" <<'SQL'
select count(*)
from public.user_organizations u join public.organizations o on o.id=u.organization_id
where u.user_id=:'uid' and u.role='agent' and u.accepted_at is not null and u.revoked_at is null
  and o.slug='omni-qa-fixture' and o.onboarded_at is not null;
SQL
) == 1 ]]
echo 'Fixture: organização configurada e vínculo ativo de atendente conferidos.'
echo '[6] Navegador dentro da rede isolada'
mkdir -p "${RUNNER_TEMP}/omni-browser"
npm install --prefix "${RUNNER_TEMP}/omni-browser" --ignore-scripts --no-audit --no-fund --silent playwright-core@1.55.0
"${ns[@]}" "OMNI_PW=${RUNNER_TEMP}/omni-browser/node_modules/playwright-core" node "$base/ci-navegador.cjs"
echo 'Prévia empacotada: landing, login de atendente e caminho protegido confirmados. Setores e anexos aguardam ensaio dedicado.'
