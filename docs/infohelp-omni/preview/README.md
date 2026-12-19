# Prévia privada: conferir antes de subir

**Apenas na VM de homologação.** O ensaio incluído só lê e renderiza Compose. Não sobe app, banco, Auth ou WhatsApp. Foi aprovado com a base produtiva da RC1 e seu override single-server, usando dois marcadores sintéticos para Supabase. O Compose 2.39.4 aceitou o modelo final e o verificador recusou portas 80/443 mantidas por merge aditivo, rede Supabase externa e a tag WAHA antiga. A configuração foi renderizada para os dois digests WAHA; isso não é um teste de tráfego.

```bash
bash docs/infohelp-omni/preview/ensaiar-config.sh
```

## Conferir a pilha Supabase de referência sem iniciar contêineres

No checkout de homologação, obter Supabase `self-hosted/v0.8.1` em `.omni-preview-vendor` e confirmar o commit `8c7a4d9dbbaf8b552893822e89d7bf06f33f9220`. Usar os arquivos do fornecedor em `docker/`, sem alterações. O overlay local mantém as chaves de serviço do fornecedor, remove portas e nomes fixos e põe banco e arquivos em volumes do projeto; o checker exige dono único para cada alias e só aceita os binds de arquivos locais da configuração.

```bash
git clone --depth 1 --filter=blob:none --sparse --branch self-hosted/v0.8.1 https://github.com/supabase/supabase.git .omni-preview-vendor
```

```bash
git -C .omni-preview-vendor rev-parse HEAD
```

```bash
git -C .omni-preview-vendor sparse-checkout set docker
```

```bash
bash docs/infohelp-omni/preview/ensaiar-supabase.sh
```

Parar se o commit diferir ou se qualquer comando falhar. O ensaio validou o Compose com os serviços reais do fornecedor, além de bloquear alias duplicado e bind inexistente. As variáveis de exemplo são copiadas só para uma pasta descartável de renderização: **não usar a configuração do teste para subir serviços.** Nada foi executado em PG17, Auth ou Storage.

## Verificar o modelo real da VM

1. Em checkout descartável da revisão empacotada, com estes arquivos de prévia, preparar um `.env` **exclusivamente sintético** e usar a pilha Supabase e o overlay validados acima. Os serviços `db` e `api-gw` usam os aliases `supabase-db` e `supabase-envoy` na rede `supabase_private` criada no projeto. Usar volumes novos e os quatro digests do roteiro. Não copiar um `.env` nem volumes de outra instalação. Escolher o digest WAHA para o daemon Docker local da VM conforme a tabela abaixo e gravar na variável `WAHA_IMAGE` do `.env` sintético, com engine `NOWEB`. Gerar senhas e chaves novas para a VM; não usar os valores de exemplo. A origem privada do navegador é a mesma para `NEXT_PUBLIC_APP_URL`, `NEXT_PUBLIC_SUPABASE_URL` e `API_EXTERNAL_URL`; `SUPABASE_SERVER_URL` usa o gateway interno `http://supabase-envoy:8000`. O banco do Omni deve alcançar somente `supabase-db` nesta rede. Desligar provedores reais e usar um SMTP de teste interno ou mantê-lo sem saída.
2. Em Bash, da raiz do checkout, com Compose 2.24.4+ (o ensaio usou 2.39.4) e Python 3.9+, validar o modelo real. Use nome de projeto novo e confira se ele não tem contêineres, redes nem volumes anteriores. Se mudar a porta, anote o mesmo número em `OMNI_PREVIEW_PORT` no `.env` da prévia e na última linha. Não mostre o JSON expandido; o filtro lê e descarta os valores de ambiente.

```bash
set -o pipefail
projeto=omni-preview-ensaio01
arquitetura=amd64  # usar arm64 se o daemon local for ARM64
compose=(env -i PATH="$PATH" HOME="$HOME" docker compose --env-file .env -p "$projeto"
  -f docker-compose.prod.yml -f docker-compose.single-server.yml -f .omni-preview-vendor/docker/docker-compose.yml
  -f docs/infohelp-omni/preview/supabase.privado.yml
  -f docs/infohelp-omni/preview/compose.privado.yml)
"${compose[@]}" config --quiet &&
"${compose[@]}" config --images &&
"${compose[@]}" config --format json |
  python3 docs/infohelp-omni/preview/conferir-topologia.py "$projeto" 18861 "$PWD" "$arquitetura"
```

3. Na própria VM, conferir com `ss -H -ltn 'sport = :18861'` que a porta **está livre** antes de qualquer subida. Se houver listener, não parar o ocupante: escolher outra porta e repetir toda a conferência. A única publicação permitida é o proxy em `127.0.0.1`. Este passe verifica topologia, não isolamento de tráfego de saída nem credenciais.
4. Em uma subida de laboratório separada, verificar a publicação efetiva e o acesso pelo túnel privado até o Caddy. Sem autenticar, verificar que `/auth/v1/health` chega ao gateway Supabase, `/auth/callback` chega ao app (resposta sem código não prova login) e o webhook global retorna 403 no ingresso. O Caddyfile de ensaio roda HTTP; não comprova HTTPS/cookies Secure. Configurar a origem exata autorizada para os dois retornos de OAuth antes de usar a conta Google de teste ou parear a linha de WhatsApp de teste. Nunca conectar esses provedores no ensaio de restauração do backup real.

## Rodada inicial sem provedores

A porta 18861 em loopback não bloqueia saídas. Para a rodada sintética antes de Google/WhatsApp, acrescentar `-f docs/infohelp-omni/preview/compose.sem-provedores.yml` por último à mesma pilha e `--sem-provedores` ao verificador. O teste com Compose verifica que **todas** as redes resolvidas são internas, e recusa a pilha conectada nesse modo. Pré-baixar as imagens aprovadas e não fornecer chaves de serviços externos. O perfil também desliga Sentry explicitamente no app/worker. Não usar este perfil como prova de isolamento do backup real.

Após subir na VM isolada, verificar a rede efetiva de todos os serviços, a denegação de egressos com uma tentativa de conexão inócua a um destino de teste controlado e que Caddy, Auth e Storage ainda respondem internamente. Conferir o loopback privado do host. Se a VM não oferecer simultaneamente acesso privado e bloqueio de saída, parar o aceite, sem publicar portas ou remover o isolamento para fazê-lo passar. Ninguém precisa fornecer conta Google ou linha WhatsApp nesta rodada.

## Critério antes de envolver o operador

Em execução de laboratório separada, iniciar primeiro as dependências sintéticas. Registrar versão e extensões do banco; o fornecedor começa em PG17.6, o que não prova a versão da VPS. Confirmar o alvo vazio para o Omni e aplicar `vector`, `citext` e `pg_trgm` em `public` e o `supabase/baseline.sql` da RC1 com `ON_ERROR_STOP=1`, conforme o [instalador da RC1](https://github.com/infohelpomni/infohelp-omni/blob/cc97a15fd6acd74b8ea50b4f492728194fb24780/hostgator-setup-kit/install.sh#L2040-L2105). Não rodar o instalador inteiro. A seguir, criar pelo gateway **interno** as contas fictícias confirmadas no GoTrue. Tratar respostas de erro sem ocultá-las nem exibir a chave de serviço. Usar os IDs devolvidos para vincular à organização fictícia em `public.user_organizations` com `accepted_at`: um `admin` da organização para configurar, e um `agent` para provar o atendimento. Não criar `platform_admins` para esse aceite.

Recibo de navegador com dois perfis:

1. **Anônimo:** abrir `/` em contexto limpo, conferir marca e destino do botão de demonstração sem enviar e-mail; seguir o link independente para `/login`.
2. **Equipe:** entrar com senha como atendente fictício, verificar o workspace correto, as filas permitidas e a abertura de um anexo fictício. O admin configura os setores, mas não substitui o teste com o atendente. Sessão autenticada pode redirecionar `/` a `/app`; não serve como evidência da landing. Na restauração separada, comparar também o nome, a marca e o tema efetivos, pois podem vir do banco. A restauração do backup real é outro ambiente, sem provedores conectados.

## WAHA NOWEB na prévia

A RC1 usa 2026.10.1 por padrão. O [incidente de recebimento do WAHA](https://github.com/devlikeapro/waha/issues/2346) e a [troca de versão no DeskcommCRM](https://github.com/melgarafael/DeskcommCRM/pull/5796) motivam esta substituição **só na prévia**. Ela não muda as quatro imagens do Omni, o instalador nem a VPS.

| Plataforma do daemon | Tag de referência | Valor de `WAHA_IMAGE` |
| --- | --- | --- |
| linux/amd64 | `latest-2026.11.1` | `devlikeapro/waha@sha256:292034dc935fcc63882ebd960d328c35e8776a5610305979290e43c530591134` |
| linux/arm64 | `noweb-arm-2026.11.1` | `devlikeapro/waha@sha256:033bedbea8bdd72e20f1e56d7f36d7678a60f45a3a33749df262b2c51835bde4` |

Depois de subir a prévia isolada, conferir o ID local da imagem em execução antes de parear. Usar somente linha de teste e um interlocutor controlado, sem importar contatos reais. Registrar entrada de texto e anexo no Omni, atribuição ao setor esperado e resposta chegando ao interlocutor. Repetir a entrada cerca de uma hora depois, sem novo pareamento; não é preciso que o operador espere no PC. QR, painel verde ou envio isolado não provam recebimento. Uma passagem não garante que nunca mais ocorram falhas. A configuração efetiva do updater na VPS precisa de verificação e ensaio separados.
