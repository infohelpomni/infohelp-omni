# Janela do InfoHelp Omni 2.1

**Estado: candidata; não atualizar produção com esta RC.** É uma atualização de uma instalação existente, não uma reinstalação. A atualização da VPS não foi executada.

## Artefatos verificados

GitHub Actions [#58](https://github.com/infohelpomni/infohelp-omni/actions/runs/47740899611), revisão `cc97a15fd6acd74b8ea50b4f492728194fb24780`. A etiqueta `empacotamento-omni-2.1-rc1` está presente nas quatro imagens. As configurações OCI nas duas arquiteturas identificam a mesma revisão. Use os digests abaixo para homologação, não a etiqueta mutável. A [comparação do GitHub](https://github.com/infohelpomni/infohelp-omni/compare/4ecc8269570f0806677739d6bfc6fc828aba5896...cc97a15fd6acd74b8ea50b4f492728194fb24780) entre o código testado em laboratório e o empacotado mostra só documentação e gatilho de workflow; os testes de código continuam relevantes, mas não substituem o aceite de navegador e integrações nos digests publicados.

| Imagem GHCR em `ghcr.io/infohelpomni/` | Digest do índice AMD64/ARM64 |
| --- | --- |
| deskcommcrm | sha256:24aa676c98670da196a2491459e6a3c9a4bf74c43bf164bce5ea01b58599e158 |
| deskcomm-worker | sha256:641ae661804ec79066117bc4e51185c26b06a9f12b95cfeb90dcc506816778d5 |
| deskcomm-scheduler | sha256:9cc0228fdb1425333d7372448c993de8fcb4a59eebb0604fdbe9273614bff2e3 |
| deskcomm-voice-agent | sha256:dbd409290c4e57215fd633ac5c8af1b6e8e9d4f9f0abde4ced815c91da5799ea |

## Homologar as imagens sem alterar os canais

- O workflow do GitHub pode mover `stable` no GHCR depois de um push de tag `v*` que passe a checagem de ancestralidade da `main` e os testes. A marca “prerelease” na release do GitHub não desliga esse job. Um push na `main` também pode mover `latest`. A seleção da última release estável pelo updater/agent do GitHub é separada dos canais do GHCR. Não criar tag `v*`, não fazer merge na `main` e não usar `stable` ou `latest` para a prévia.
- Usar um projeto Compose exclusivo na VM de homologação, checkout `cc97a15`, com banco, armazenamento, Auth e estado WAHA novos. As quatro variáveis `APP_IMAGE`, `WORKER_IMAGE`, `SCHEDULER_IMAGE` e `VOICE_AGENT_IMAGE` devem apontar para os respectivos `ghcr.io/infohelpomni/<imagem>@sha256:…` da tabela. Verificar os valores resolvidos com `docker compose ... config --images` e, depois da subida, conferir os digests/revisão dos contêineres, sem imprimir a configuração expandida. Telefonia é opcional: não ativá-la só para testar setores; registrar se o agente de voz não foi exercitado.
- Usar endereço privado de homologação para navegador. Para Google, verificar o callback efetivo emitido pelo GoTrue de teste e cadastrar esse URI exato no cliente OAuth separado; um túnel por si só não valida o retorno OAuth. Para WhatsApp, usar somente a linha de teste, com callback interno do Compose; não expor o webhook publicamente para testar QR. Usar uma caixa controlada para a recuperação de senha. Não copiar credenciais, sessões ou volumes de produção.
- Uma sessão curta de aceite: marca na landing/login, Google, recuperação por e-mail e login com nova senha, painel administrativo, WhatsApp de teste nos dois sentidos com anexo, contatos e conversas, roteamento de atendentes de um e de vários setores, e fila legada inalterada. Esse aceite valida as imagens; não substitui o ensaio do updater original, o teste do proxy compartilhado nem a restauração isolada do backup real.

### Google: conferir configuração efetiva e conta que já tem acesso

- No ensaio legado e na janela, registrar antes e depois se `docker-compose.google.yml` consta no `COMPOSE_FILE` efetivo, se o provedor segue habilitado no Auth em execução e se o redirect usa a origem e o caminho esperados. A existência do arquivo não prova que o serviço o carregou. Registrar só estado e origem/caminho; nunca imprimir variáveis completas, tokens, códigos ou cookies.
- Na prévia sintética, usar um cliente Web OAuth separado. Pela mesma origem privada, Google retorna ao Supabase em `/auth/v1/callback` e o Supabase retorna ao Omni em `/auth/callback`. Autorizar no cliente Google exatamente o URI emitido pelo GoTrue de teste e conferir o retorno permitido ao app. Um túnel local fixo só serve se ambos os caminhos funcionarem nessa origem; HTTP não comprova comportamento de HTTPS ou de cookies Secure.
- Com a conta de teste já vinculada a um workspace fictício, fazer login, recarregar uma página protegida, sair e entrar de novo. Confirmar que abriu o mesmo workspace e não criou outra organização. Não conectar provedores à cópia isolada que contém o backup real.

### Casos de aceite da prévia

- **Setor de entrada × responsáveis do número.** Em rodízio, sem responsável padrão, configurar um número de teste para entrar em Financeiro. Ana pertence a Financeiro e Comercial; Bruno só a Suporte. Deixar somente Bruno na lista do número, com o setor aberto. A configuração pode ser salva, mas uma conversa nova não deve ir para Bruno nem para Ana: confirmar que permanece aberta, sem responsável e acessível ao operador autorizado. Depois permitir Ana no número, garantindo horário, disponibilidade e capacidade; uma nova conversa deve ir para ela. Conferir também Comercial, um número sem setor configurado e uma conversa retomada que já tinha setor. Roteamento e visibilidade são verificações distintas.
- **Landing e login.** Inspecionar o destino dos dois botões de demonstração e confirmar que o link independente de login abre a tela do cliente. O destino atual de demonstração por `mailto:` é provisório; confirmar a operação comercial da caixa antes de anunciar, sem disparar e-mails externos durante o ensaio.
- **E-mail.** Registrar resultados separados para a recuperação de senha pelo SMTP do Supabase Auth e para o SMTP do aplicativo em um fluxo próprio, ambos com caixa de teste controlada. A prova GoTrue/Mailpit não comprova o SMTP do aplicativo nem a entrega em produção.

## Numeração Omni: conferência antes de publicar

O primeiro cabeçalho numérico do `CHANGELOG.md` candidato é do Deskcomm (1.138.0), não do Omni. O workflow herdado proporia 1.139.0 para uma funcionalidade ou 2.0.0 para uma major; ambos ficam abaixo da [release estável Omni v2.0.1](https://github.com/infohelpomni/infohelp-omni/releases/tag/v2.0.1). Não dispare o cortador herdado para ensaiar. Uma tag `v*` pode promover `stable`; homologação continua por digest, sem tag de versão.

Para conferir a próxima release, confira [Latest no repositório Omni](https://github.com/infohelpomni/infohelp-omni/releases/latest) e também a versão instalada, separadamente. No checkout de preparação, passe a tag estável verificada a `--base-omni`. Esse modo lê os fragmentos reais, não escreve changelog ou tags e não consulta o GitHub sozinho. Com v2.0.1 e um fragmento válido de funcionalidade:

```bash
node --import tsx scripts/cortar-release.ts --base-omni=v2.0.1 --alvo-omni=v2.1.0
# Somente após decisão explícita do responsável de que a próxima versão será major:
node --import tsx scripts/cortar-release.ts --base-omni=v2.0.1 --major --alvo-omni=v3.0.0
bash tests/shell/infohelp-omni-release-check.test.sh
```

Se não houver fragmentos válidos ou se o alvo não corresponder ao incremento, pare. Este ensaio não corrige o caminho automático do workflow nem valida a configuração do GitHub App. Antes de uma publicação autorizada, confira o número e o SHA no PR da release ou no fluxo manual do responsável; não execute o atualizador até as quatro imagens **versionadas** desse SHA estarem verificadas, além dos aceites da prévia e restauração.

## Antes do corte

1. Na instalação existente, verificar saúde dos serviços, espaço, arquitetura, origem Git, configuração efetiva de Compose e identidade das imagens em execução. Registrar apenas nomes, versões e sinais de saúde. Não copiar `.env`, credenciais, sessão WhatsApp nem dados de cliente para o GitHub ou chats. Não fazer reset de Git: há configuração local que pode não estar versionada.
2. A partir da raiz da instalação confirmada, `sudo bash omni.sh status` e `sudo env BACKUP_DIR=/opt/backups bash omni.sh backup-check` são verificações, não testes de restauração. Conferir se o agendamento ainda aponta para `/opt/backups` e se a última execução em `/var/log/infohelp-omni-backup.log` concluiu sem alertas. O `backup-check` pode passar com apenas o SQL: para esta instalação, confirmar explicitamente um conjunto fresco com o mesmo carimbo `db-*.sql.gz`, `waha-*.tgz` e `storage-*.tgz` quando o storage é local. Se houver storage externo, verificar a cópia nesse backend, separada do dump do banco. Preparar backup fresco com banco, arquivos de storage, sessão WhatsApp e cópia privada da configuração efetiva (incluindo overrides de Supabase, Auth e SMTP, chaves, proxy e cron). Conferir que o snapshot WAHA não está vazio. Guardar uma cópia criptografada fora do volume de origem. Nunca colocar dados reais no laboratório de desenvolvimento.
3. Ensaiar a recuperação numa instância vazia e isolada, sob controle da operação, com a mesma versão de banco/extensões, sem egressos para provedores e sem reutilizar números, callbacks ou credenciais ativas. Conferir contagens de registros, amostras de anexos e capacidade de recuperar os volumes. Medir duração. O ensaio com dados fictícios documentado em [VALIDACAO-2.1.md](VALIDACAO-2.1.md) não substitui esse passo.
4. Na homologação, testar Google com cliente/conta e redirect próprios, recuperação com caixa de teste, e ida e volta do WhatsApp com linha de teste. Verificar anexos, landing/login InfoHelp, permissões e atribuição de atendente a um e a vários setores, entrada por número e que a fila antiga não mudou em organizações que ainda não ativaram os novos controles.
5. Depois da aprovação técnica: publicar a release e confirmar que todas as imagens da revisão de release estão disponíveis para a VPS, preservando seus digests. Pré-baixar sem iniciar serviços, verificar compatibilidade e ensaiar o updater existente apontando para o alvo explícito em uma cópia isolada, com as imagens pré-baixadas. Para o ensaio com alvo explícito, chamar `hostgator-setup-kit/update.sh --to <tag-verificada>` a partir da cópia 2.0.1. O wrapper `omni.sh update` descarta argumentos, inclusive `--to`, e o updater pode selecionar a última release estável. A RC1 tem apenas tags de branch no GHCR: não equivale a uma tag de release instalável pelo updater. Não executar na instalação real até validar tag Git e as quatro imagens versionadas. Não usar o updater para diagnóstico, nem com uma tag inválida: a 2.0.1 pode sincronizar SMTP/cadastro, reiniciar GoTrue e configurar o agente de atualização antes de validar a tag. Só escolher o horário do corte quando houver retorno testado, pessoa disponível para validar e tempo reservado para recuperar.

## Proxy compartilhado: verificação obrigatória

- Antes do ensaio e da janela, inventariar as rotas adicionais do Caddy da instalação. Preservar os arquivos do operador em `caddy-sites/`, a montagem somente-leitura, a rede `caddy-sites` e os volumes `caddy-data` e `caddy-config`. Guardar os arquivos com o backup privado da configuração; não publicar nomes privados, chaves ou certificados. Não remover a rede, volumes ou arquivos como etapa de limpeza ou retorno.
- No laboratório, usar a configuração single-server e um backend fictício na rede de extensões, com hostname exclusivo de teste. Exercitar a recriação do Caddy pelo updater da versão instalada e o retorno. Fazer requisições pelo proxy antes, depois e após o retorno: landing e login do Omni com a marca esperada, mais `/api/health` do backend fictício com HTTP 200 e JSON `{"status":"ok"}`. Não usar serviços, sessões, certificados ou dados de produção no ensaio.
- Na janela autorizada, repetir as verificações pelo HTTPS efetivo, usando também o endpoint de saúde do serviço já hospedado no mesmo proxy. Conferir antes, depois e após qualquer retorno. Para a rota irmã que já distribui atualizações móveis, conferir também o manifesto HTTPS `/api/releases/android`: JSON válido com código de versão, caminho de download e SHA-256 iguais à linha de base tirada na própria janela. Não fixar uma versão histórica, baixar/instalar APK ou mudar a rota; se houver publicação simultânea, coordenar a janela antes de interpretar diferenças. Se existir outro serviço privado no mesmo host, verificar sua saúde pelo loopback já configurado sem expor portas; registrar separadamente do teste de ingressos HTTPS. `caddy validate` verifica configuração, não alcance ao backend; um glob sem arquivos também pode ser aceito. Omni saudável com a rota adicional indisponível reprova o corte. Identificar se é falha só de proxy antes de considerar qualquer retorno de banco.

## Banco e capacidade: critérios de aprovação

- Conferir espaço livre e inodes separadamente na pasta da instalação, no diretório efetivo do Docker (`DockerRootDir`) e no diretório de backups (`BACKUP_DIR`). Medir antes de pré-baixar e antes do corte. A verificação do updater na pasta do projeto não cobre os outros sistemas de arquivos. Confirmar o estado do kernel e se há reinício do host ou do Docker pendente; se houver manutenção, agendá-la à parte e testar o proxy compartilhado antes e depois.
- No ensaio com o updater real e no corte autorizado, checar a saída e o log privado `.deskcomm-banco.log` referentes à execução. Um aviso de banco incompleto impede aprovação mesmo que o updater marque “concluído”, os contêineres estejam saudáveis ou o processo termine com sucesso. Em ambas as versões, a saúde dos serviços pode desarmar o retorno automático das imagens. Não tratar esse retorno como prova de reversibilidade do banco.
- Validar o esquema e as políticas de acesso e isolamento entre organizações. Comparar contagens e amostras de registros e anexos antes e depois; usar dados fictícios na homologação e não expor dados de clientes nos relatórios. Testar o roteamento com atendente de um setor, atendente de múltiplos setores e fila legada sem alteração. Se alguma verificação falhar, parar a promoção e aplicar o plano de diagnóstico ou retorno apropriado à camada afetada.

## Recibo privado do ensaio de restauração

Registrar data, versão original, duração e resultado de cada verificação. Guardar o recibo detalhado em local privado com o operador; no GitHub ou chat, compartilhar somente resultados resumidos, sem dados de clientes, credenciais ou links assinados.

| Verificação | Evidência mínima para aprovar |
| --- | --- |
| Conjunto de backup e configuração | Mesmo carimbo para banco, WAHA e Storage local; manifestar tamanho e SHA-256 de cada arquivo e conferir após a transferência criptografada. Registrar que o operador preservou a configuração efetiva, inclusive o override Google/GoTrue, sem registrar seus valores secretos. |
| Caminho do ensaio legado | No restore da 2.0.1, nenhum diretório pai pode conter `db-`: o script pode trocar esse trecho no caminho e procurar o arquivo WAHA errado. Conferir a presença dos arquivos ao lado do dump antes de executar. |
| Banco e login vinculado | Comparar as contagens de negócio e os vínculos identidade Google → usuário (`auth.identities` / `auth.users`) do banco restaurado com o mesmo backup. Conferir esses vínculos offline; não entrar em contas reais no ambiente restaurado. |
| Anexos recuperáveis | Conferir metadados de buckets/objetos contra o backup e realmente abrir amostras representativas pelo Storage isolado. Confirmar integridade do conteúdo quando houver checksum de referência; banco íntegro não implica que o arquivo existe. |
| Sessões WhatsApp | Confirmar que o arquivo era presente e não vazio e que seu conteúdo foi restaurado no volume esperado, sem conectar ao WhatsApp. A mensagem “banco restaurado” precede a restauração de volumes e a ausência de WAHA pode fazer o script pular essa etapa. |
| Isolamento | Usar banco e volumes vazios e dedicados, sem egressos para provedores reais. Testar Google e WhatsApp conectados apenas na prévia sintética, com as identidades de teste separadas. |

## Durante a janela

- Registrar o ponto de corte, versões e sinais vitais sem expor dados. Designar um único operador e usar uma única execução pelo terminal com alvo explícito. Antes de iniciar, confirmar que não há atualização, retorno ou backup em andamento ou pendente e escolher uma janela fora do horário efetivo do backup agendado. Durante a janela, ninguém deve acionar atualização ou retorno pelo painel nem iniciar outro backup manual. Pausar entradas apenas se o plano de recuperação exigir; não interromper o processo no meio da migração.
- Ensaiar esse controle partindo da versão 2.0.1. Nela, o agente do painel usa `.update.lock`, mas o updater executado diretamente pelo terminal não usa essa trava. A versão candidata acrescenta travas, mas elas não protegem o início da primeira execução pelo script legado. Não confiar em apagar a linha do cron: o updater legado pode recriá-la cedo. Preservar os demais agendamentos do host. Se houver falha, verificar se o agente já iniciou retorno antes de comandar outro.
- Validar app, worker, scheduler, login, e-mail e WhatsApp; usar contas/linha de teste sem mandar mensagens para clientes. Checar se contatos, conversas, permissões e anexos continuaram acessíveis.
- Se falhar, interromper a promoção. Retornar os contêineres só se o banco ainda estiver compatível. Após alterações incompatíveis, restaurar para alvo vazio, nunca por cima do banco em uso. Conciliar mensagens e outras gravações posteriores ao backup antes de redirecionar tráfego. Não declarar indisponibilidade zero sem uma medição.

## Prova complementar de autenticação (07/12/2026)

Em uma rede Docker interna de laboratório, PostgreSQL 15, GoTrue 2.196.0 e Mailpit executaram um fluxo real de recuperação com usuário fictício: mensagem SMTP capturada com assunto da marca, link aceito pelo GoTrue, troca de senha e login com a nova senha. O cliente exercitou a API, não a interface do navegador. Não foi usado o SMTP da VPS e não houve mensagens externas; isso não cobre a configuração efetiva de produção. A liberação por Google OAuth e WhatsApp real continua pendente.
