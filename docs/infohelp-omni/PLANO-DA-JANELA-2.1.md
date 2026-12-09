# Janela do InfoHelp Omni 2.1

**Estado: candidata; não atualizar produção com esta RC.** É uma atualização de uma instalação existente, não uma reinstalação. A atualização da VPS não foi executada.

## Artefatos verificados

GitHub Actions [#58](https://github.com/infohelpomni/infohelp-omni/actions/runs/47740899611), revisão `cc97a15fd6acd74b8ea50b4f492728194fb24780`. A etiqueta `empacotamento-omni-2.1-rc1` está presente nas quatro imagens. As configurações OCI nas duas arquiteturas identificam a mesma revisão. Use os digests abaixo para homologação, não a etiqueta mutável.

| Imagem GHCR em `ghcr.io/infohelpomni/` | Digest do índice AMD64/ARM64 |
| --- | --- |
| deskcommcrm | sha256:24aa676c98670da196a2491459e6a3c9a4bf74c43bf164bce5ea01b58599e158 |
| deskcomm-worker | sha256:641ae661804ec79066117bc4e51185c26b06a9f12b95cfeb90dcc506816778d5 |
| deskcomm-scheduler | sha256:9cc0228fdb1425333d7372448c993de8fcb4a59eebb0604fdbe9273614bff2e3 |
| deskcomm-voice-agent | sha256:dbd409290c4e57215fd633ac5c8af1b6e8e9d4f9f0abde4ced815c91da5799ea |

## Antes do corte

1. Na instalação existente, verificar saúde dos serviços, espaço, arquitetura, origem Git, configuração efetiva de Compose e identidade das imagens em execução. Registrar apenas nomes, versões e sinais de saúde. Não copiar `.env`, credenciais, sessão WhatsApp nem dados de cliente para o GitHub ou chats. Não fazer reset de Git: há configuração local que pode não estar versionada.
2. A partir da raiz da instalação confirmada, `sudo bash omni.sh status` e `sudo env BACKUP_DIR=/opt/backups bash omni.sh backup-check` são verificações, não testes de restauração. Conferir se o agendamento ainda aponta para `/opt/backups` e se a última execução em `/var/log/infohelp-omni-backup.log` concluiu sem alertas. O `backup-check` pode passar com apenas o SQL: para esta instalação, confirmar explicitamente um conjunto fresco com o mesmo carimbo `db-*.sql.gz`, `waha-*.tgz` e `storage-*.tgz` quando o storage é local. Se houver storage externo, verificar a cópia nesse backend, separada do dump do banco. Preparar backup fresco com banco, arquivos de storage, sessão WhatsApp e cópia privada da configuração efetiva (incluindo overrides de Supabase, Auth e SMTP, chaves, proxy e cron). Conferir que o snapshot WAHA não está vazio. Guardar uma cópia criptografada fora do volume de origem. Nunca colocar dados reais no laboratório de desenvolvimento.
3. Ensaiar a recuperação numa instância vazia e isolada, sob controle da operação, com a mesma versão de banco/extensões, sem egressos para provedores e sem reutilizar números, callbacks ou credenciais ativas. Conferir contagens de registros, amostras de anexos e capacidade de recuperar os volumes. Medir duração. O ensaio com dados fictícios documentado em [VALIDACAO-2.1.md](VALIDACAO-2.1.md) não substitui esse passo.
4. Na homologação, testar Google com cliente/conta e redirect próprios, recuperação com caixa de teste, e ida e volta do WhatsApp com linha de teste. Verificar anexos, landing/login InfoHelp, permissões e atribuição de atendente a um e a vários setores, entrada por número e que a fila antiga não mudou em organizações que ainda não ativaram os novos controles.
5. Depois da aprovação técnica: publicar a release e confirmar que todas as imagens da revisão de release estão disponíveis para a VPS, preservando seus digests. Pré-baixar sem iniciar serviços, verificar compatibilidade e ensaiar o updater existente apontando para o alvo explícito em uma cópia isolada, com as imagens pré-baixadas. Para o ensaio com alvo explícito, chamar `hostgator-setup-kit/update.sh --to <tag-verificada>` a partir da cópia 2.0.1. O wrapper `omni.sh update` descarta argumentos, inclusive `--to`, e o updater pode selecionar a última release estável. A RC1 tem apenas tags de branch no GHCR: não equivale a uma tag de release instalável pelo updater. Não executar na instalação real até validar tag Git e as quatro imagens versionadas. Não usar o updater para diagnóstico, nem com uma tag inválida: a 2.0.1 pode sincronizar SMTP/cadastro, reiniciar GoTrue e configurar o agente de atualização antes de validar a tag. Só escolher o horário do corte quando houver retorno testado, pessoa disponível para validar e tempo reservado para recuperar.

## Proxy compartilhado: verificação obrigatória

- Antes do ensaio e da janela, inventariar as rotas adicionais do Caddy da instalação. Preservar os arquivos do operador em `caddy-sites/`, a montagem somente-leitura, a rede `caddy-sites` e os volumes `caddy-data` e `caddy-config`. Guardar os arquivos com o backup privado da configuração; não publicar nomes privados, chaves ou certificados. Não remover a rede, volumes ou arquivos como etapa de limpeza ou retorno.
- No laboratório, usar a configuração single-server e um backend fictício na rede de extensões, com hostname exclusivo de teste. Exercitar a recriação do Caddy pelo updater da versão instalada e o retorno. Fazer requisições pelo proxy antes, depois e após o retorno: landing e login do Omni com a marca esperada, mais `/api/health` do backend fictício com HTTP 200 e JSON `{"status":"ok"}`. Não usar serviços, sessões, certificados ou dados de produção no ensaio.
- Na janela autorizada, repetir as verificações pelo HTTPS efetivo, usando também o endpoint de saúde do serviço já hospedado no mesmo proxy. Conferir antes, depois e após qualquer retorno. `caddy validate` verifica configuração, não alcance ao backend; um glob sem arquivos também pode ser aceito. Omni saudável com a rota adicional indisponível reprova o corte. Identificar se é falha só de proxy antes de considerar qualquer retorno de banco.

## Banco e capacidade: critérios de aprovação

- Conferir espaço livre e inodes separadamente na pasta da instalação, no diretório efetivo do Docker (`DockerRootDir`) e no diretório de backups (`BACKUP_DIR`). Medir antes de pré-baixar e antes do corte. A verificação do updater na pasta do projeto não cobre os outros sistemas de arquivos. Confirmar o estado do kernel e se há reinício do host ou do Docker pendente; se houver manutenção, agendá-la à parte e testar o proxy compartilhado antes e depois.
- No ensaio com o updater real e no corte autorizado, checar a saída e o log privado `.deskcomm-banco.log` referentes à execução. Um aviso de banco incompleto impede aprovação mesmo que o updater marque “concluído”, os contêineres estejam saudáveis ou o processo termine com sucesso. Em ambas as versões, a saúde dos serviços pode desarmar o retorno automático das imagens. Não tratar esse retorno como prova de reversibilidade do banco.
- Validar o esquema e as políticas de acesso e isolamento entre organizações. Comparar contagens e amostras de registros e anexos antes e depois; usar dados fictícios na homologação e não expor dados de clientes nos relatórios. Testar o roteamento com atendente de um setor, atendente de múltiplos setores e fila legada sem alteração. Se alguma verificação falhar, parar a promoção e aplicar o plano de diagnóstico ou retorno apropriado à camada afetada.

## Durante a janela

- Registrar ponto de corte, versões e sinais vitais sem expor dados. Controlar duas atualizações simultâneas (painel/CLI), pausar entradas se o plano de recuperação exigir e não matar o processo no meio da migração.
- Validar app, worker, scheduler, login, e-mail e WhatsApp; usar contas/linha de teste sem mandar mensagens para clientes. Checar se contatos, conversas, permissões e anexos continuaram acessíveis.
- Se falhar, interromper a promoção. Retornar os contêineres só se o banco ainda estiver compatível. Após alterações incompatíveis, restaurar para alvo vazio, nunca por cima do banco em uso. Conciliar mensagens e outras gravações posteriores ao backup antes de redirecionar tráfego. Não declarar indisponibilidade zero sem uma medição.

## Prova complementar de autenticação (07/12/2026)

Em uma rede Docker interna de laboratório, PostgreSQL 15, GoTrue 2.196.0 e Mailpit executaram um fluxo real de recuperação com usuário fictício: mensagem SMTP capturada com assunto da marca, link aceito pelo GoTrue, troca de senha e login com a nova senha. O cliente exercitou a API, não a interface do navegador. Não foi usado o SMTP da VPS e não houve mensagens externas; isso não cobre a configuração efetiva de produção. A liberação por Google OAuth e WhatsApp real continua pendente.
