#!/usr/bin/env bash
# Ensaio local do CLI, com fragmentos fictícios e sem tocar no checkout.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/scripts" "$tmp/lib" "$tmp/.changes"
cp "$root/scripts/cortar-release.ts" "$tmp/scripts/"
cp -R "$root/lib/release" "$tmp/lib/"
ln -s "$root/node_modules" "$tmp/node_modules"
# Se alguém voltar a calcular a partir do histórico Deskcomm, a prova falha.
printf '## [1.138.0] — 2026-12-01\n' > "$tmp/CHANGELOG.md"
tsx="$root/node_modules/.bin/tsx"
[[ -x "$tsx" ]] || { echo 'Instale as dependências do checkout antes do ensaio.' >&2; exit 1; }
run() { (cd "$root" && node --import tsx "$tmp/scripts/cortar-release.ts" "$@"); }
reject() {
  local expected="$1" out
  shift
  if out="$(run "$@" 2>&1)"; then
    printf 'Esperava recusa, recebi sucesso: %s\n' "$out" >&2
    return 1
  fi
  if ! grep -F -- "$expected" <<< "$out"; then
    printf 'Esperava %s, recebi: %s\n' "$expected" "$out" >&2
    return 1
  fi
}
base=--base-omni=v2.0.1
reject 'nenhum fragmento' "$base"
reject 'nenhum fragmento' "$base" --major
cat > "$tmp/.changes/release-teste.md" <<'FRAGMENTO'
---
impacto: capacidade_nova
secao: adicionado
titulo: Atendimento em mais de um setor
---
A equipe pode atender em vários setores.
FRAGMENTO
cp "$tmp/.changes/release-teste.md" "$tmp/original.md"
cp "$tmp/CHANGELOG.md" "$tmp/original-changelog.md"
run "$base" --alvo-omni=v2.1.0 | grep -F 'Omni v2.0.1 + minor = v2.1.0'
run "$base" --major --alvo-omni=v3.0.0 | grep -F 'Omni v2.0.1 + major = v3.0.0'
for v in 1.139.0 2.0.0 2.0.1 3.0.0; do
  reject 'recusado' "$base" "--alvo-omni=v$v"
done
reject 'tag estável inválida' --base-omni=v2.0.1-rc1
reject 'uso (só leitura)' "$base" --escrever
cmp "$tmp/original.md" "$tmp/.changes/release-teste.md"
cmp "$tmp/original-changelog.md" "$tmp/CHANGELOG.md"
printf 'Conferência Omni OK: nenhuma escrita no changelog ou nos fragmentos.\n'
