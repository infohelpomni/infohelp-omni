# Prévia privada: conferir antes de subir

**Apenas na VM de homologação.** O ensaio incluído só lê e renderiza Compose. Não sobe app, banco, Auth ou WhatsApp. Foi aprovado com a base produtiva da RC1 e seu override single-server, usando dois marcadores sintéticos para Supabase. O Compose 2.39.4 aceitou o modelo final e o verificador recusou duas variantes: portas 80/443 mantidas por merge aditivo e uma rede Supabase que continuava externa.

```bash
bash docs/infohelp-omni/preview/ensaiar-config.sh
```

## Verificar o modelo real da VM

1. Em checkout descartável da revisão empacotada, com estes arquivos de prévia, preparar um `.env` **exclusivamente sintético** e `supabase.preview.yml` de laboratório. Os serviços `supabase-db` e `supabase-envoy`, e os demais serviços da instalação sintética, devem usar a rede `supabase_private` criada no mesmo projeto. Usar volumes novos e os quatro digests do roteiro. Não copiar um `.env` nem volumes de outra instalação. O ensaio com marcadores não substitui esse arquivo.
2. Em Bash, da raiz do checkout, com Compose 2.24.4+ (o ensaio usou 2.39.4) e Python 3.9+, validar o modelo real. Use nome de projeto novo e confira se ele não tem contêineres, redes nem volumes anteriores. Se mudar a porta, anote o mesmo número em `OMNI_PREVIEW_PORT` no `.env` da prévia e na última linha. Não mostre o JSON expandido; o filtro lê e descarta os valores de ambiente.

```bash
set -o pipefail
projeto=omni-preview-ensaio01
compose=(env -i PATH="$PATH" HOME="$HOME" docker compose --env-file .env -p "$projeto"
  -f docker-compose.prod.yml -f docker-compose.single-server.yml -f supabase.preview.yml
  -f docs/infohelp-omni/preview/compose.privado.yml)
"${compose[@]}" config --quiet &&
"${compose[@]}" config --images &&
"${compose[@]}" config --format json |
  python3 docs/infohelp-omni/preview/conferir-topologia.py "$projeto" 18861 "$PWD"
```

3. Na própria VM, conferir com `ss -H -ltn 'sport = :18861'` que a porta **está livre** antes de qualquer subida. Se houver listener, não parar o ocupante: escolher outra porta e repetir toda a conferência. A única publicação permitida é o proxy em `127.0.0.1`. Este passe verifica topologia, não isolamento de tráfego de saída nem credenciais.
4. Em uma subida de laboratório separada, verificar a publicação efetiva e o acesso pelo túnel privado até o Caddy. Sem autenticar, verificar que `/auth/v1/health` chega ao gateway Supabase, `/auth/callback` chega ao app (resposta sem código não prova login) e o webhook global retorna 403 no ingresso. O Caddyfile de ensaio roda HTTP; não comprova HTTPS/cookies Secure. Configurar a origem exata autorizada para os dois retornos de OAuth antes de usar a conta Google de teste ou parear a linha de WhatsApp de teste. Nunca conectar esses provedores no ensaio de restauração do backup real.
