# InfoHelp Omni 2.1: candidata, não instalar em produção

Origem: release Omni v2.0.1 e release estável DeskcommCRM v1.138.0.
A integração é um merge rastreável; não se deve trocar o remoto do cliente
para o upstream nem repetir o instalador numa instalação em serviço.

## O que preservar no upgrade

- Landing, página de login, tema, logotipos e localização do Omni.
- As quatro imagens pertencem ao namespace GHCR da InfoHelp. Nunca misturar
  os digests de App, Worker, Scheduler e Voice Agent de releases diferentes.
- Domínio, serviços e volumes do Compose, Supabase Auth, OAuth, SMTP, cron,
  anexos, usuários, permissões, contatos, histórico e sessão WhatsApp.
- Não copiar dados ou segredos para o GitHub. Teste com conta, número e
  dados fictícios; recupere o e-mail numa caixa de teste e não use o WhatsApp
  nem callbacks reais da produção em paralelo.
- Não autorizar telemetria externa por inferência: uma configuração vazia
  não vira opt-in no Omni. Opt-ins explícitos continuam com o operador.

## Portões antes de publicar

1. Em homologação, partir de uma 2.0.1 com dados e configurações sintéticas.
   Tirar backup e comprovar restauração em ambiente separado antes de atualizar.
2. Compilar e testar as quatro imagens da revisão exata. Confirmar identidade
   OCI e validar os fluxos existentes após atualizar, inclusive Google,
   recuperação por e-mail, envio/recebimento WhatsApp e anexos.
3. Testar setores, transferência na caixa de entrada, fila de entrada por
   número e permissões com pelo menos duas organizações. Validar que o
   roteamento anterior não muda sem habilitar o novo comportamento.
4. Medir tempo de atualização e ensaiar retorno de imagens/configuração e
   recuperação do banco. Não confundir o retorno de imagens com restauração
   do banco; restauração em produção exige reconciliação dos dados recebidos.
5. Documentar os resultados no GitHub. Só promover o canal estável e
   publicar a release estável após conferir o commit e digests das quatro
   imagens. Combinar janela para o primeiro atualizar; não prometer
   indisponibilidade zero sem que tenha sido demonstrada.

**Não rodar `omni.sh update` em produção com a candidata.**
