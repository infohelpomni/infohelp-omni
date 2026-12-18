# Prévia privada: conferir antes de subir

**Apenas na VM de homologação.** O ensaio incluído só lê e renderiza Compose. Não sobe app, banco, Auth ou WhatsApp. Foi aprovado com a base produtiva da RC1 e seu override single-server, usando dois marcadores sintéticos para Supabase. O Compose 2.39.4 aceitou o modelo final e o verificador recusou portas 80/443 mantidas por merge aditivo, rede Supabase externa e a tag WAHA antiga. A configuração foi renderizada para os dois digests WAHA; isso não é um teste de tráfego.

```bash
bash docs/infohelp-omni/preview/ensaiar-config.sh
```

## Verificar o modelo real da VM

1. Em checkout descartável da revisão empacotada, com estes arquivos de prévia, preparar um `.env` **exclusivamente sintético** e `supabase.preview.yml` de laboratório. Os serviços `supabase-db` e `supabase-envoy`, e os demais serviços da instalação sintética, devem usar a rede `supabase_private` criada no mesmo projeto. Usar volumes novos e os quatro digests do roteiro. Não copiar um `.env` nem volumes de outra instalação. Escolher o digest WAHA para o daemon Docker local da VM conforme a tabela abaixo e gravar na variável `WAHA_IMAGE` do `.env` sintético, com engine `NOWEB`. O ensaio com marcadores não substitui esse arquivo.
2. Em Bash, da raiz do checkout, com Compose 2.24.4+ (o ensaio usou 2.39.4) e Python 3.9+, validar o modelo real. Use nome de projeto novo e confira se ele não tem contêineres, redes nem volumes anteriores. Se mudar a porta, anote o mesmo número em `OMNI_PREVIEW_PORT` no `.env` da prévia e na última linha. Não mostre o JSON expandido; o filtro lê e descarta os valores de ambiente.

```bash
set -o pipefail
projeto=omni-preview-ensaio01
arquitetura=amd64  # usar arm64 se o daemon local for ARM64
compose=(env -i PATH="$PATH" HOME="$HOME" docker compose --env-file .env -p "$projeto"
  -f docker-compose.prod.yml -f docker-compose.single-server.yml -f supabase.preview.yml
  -f docs/infohelp-omni/preview/compose.privado.yml)
"${compose[@]}" config --quiet &&
"${compose[@]}" config --images &&
"${compose[@]}" config --format json |
  python3 docs/infohelp-omni/preview/conferir-topologia.py "$projeto" 18861 "$PWD" "$arquitetura"
```

3. Na própria VM, conferir com `ss -H -ltn 'sport = :18861'` que a porta **está livre** antes de qualquer subida. Se houver listener, não parar o ocupante: escolher outra porta e repetir toda a conferência. A única publicação permitida é o proxy em `127.0.0.1`. Este passe verifica topologia, não isolamento de tráfego de saída nem credenciais.
4. Em uma subida de laboratório separada, verificar a publicação efetiva e o acesso pelo túnel privado até o Caddy. Sem autenticar, verificar que `/auth/v1/health` chega ao gateway Supabase, `/auth/callback` chega ao app (resposta sem código não prova login) e o webhook global retorna 403 no ingresso. O Caddyfile de ensaio roda HTTP; não comprova HTTPS/cookies Secure. Configurar a origem exata autorizada para os dois retornos de OAuth antes de usar a conta Google de teste ou parear a linha de WhatsApp de teste. Nunca conectar esses provedores no ensaio de restauração do backup real.

## WAHA NOWEB na prévia

A RC1 usa 2026.10.1 por padrão. O [incidente de recebimento do WAHA](https://github.com/devlikeapro/waha/issues/2346) e a [troca de versão no DeskcommCRM](https://github.com/melgarafael/DeskcommCRM/pull/5796) motivam esta substituição **só na prévia**. Ela não muda as quatro imagens do Omni, o instalador nem a VPS.

| Plataforma do daemon | Tag de referência | Valor de `WAHA_IMAGE` |
| --- | --- | --- |
| linux/amd64 | `latest-2026.11.1` | `devlikeapro/waha@sha256:292034dc935fcc63882ebd960d328c35e8776a5610305979290e43c530591134` |
| linux/arm64 | `noweb-arm-2026.11.1` | `devlikeapro/waha@sha256:033bedbea8bdd72e20f1e56d7f36d7678a60f45a3a33749df262b2c51835bde4` |

Depois de subir a prévia isolada, conferir o ID local da imagem em execução antes de parear. Usar somente linha de teste e um interlocutor controlado, sem importar contatos reais. Registrar entrada de texto e anexo no Omni, atribuição ao setor esperado e resposta chegando ao interlocutor. Repetir a entrada cerca de uma hora depois, sem novo pareamento; não é preciso que o operador espere no PC. QR, painel verde ou envio isolado não provam recebimento. Uma passagem não garante que nunca mais ocorram falhas. A configuração efetiva do updater na VPS precisa de verificação e ensaio separados.
