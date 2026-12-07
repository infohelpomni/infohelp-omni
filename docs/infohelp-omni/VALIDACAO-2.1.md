# Evidência da candidata Omni 2.1

Revisão de código ensaiada: `4ecc8269570f0806677739d6bfc6fc828aba5896` (merge da base Omni 2.0.1 com a upstream v1.138.0). Sem publicação de release estável e sem acesso ao servidor de produção.

## Verificado

- 236 testes direcionados (17 arquivos), incluindo identidade, roteamento, setores, GoTrue/SMTP e adaptador WhatsApp. Esses testes não conectam contas reais.
- 70 testes de invariantes em Postgres 15 descartável, incluindo setores, permissões, conversas do setor, roteamento e fila de entrada por número.
- Upgrade sintético: aplicado o baseline real da 2.0.1; dados fictícios criados; backup `pg_dump` restaurado em outro banco; novo baseline aplicado duas vezes com `ON_ERROR_STOP`. Mantidos o nome e o roteamento do tenant de teste, permissões, canal, contato e conversa.
- Teste oficial de atualização com dados (`scripts/test-update-com-dados.sh`) concluído.
- Worker, Scheduler e Voice Agent compilados como imagens locais, sem publicação.
- A imagem do app compilou e passou TypeScript com `NODE_HEAP_MB=6144`, como no workflow de publicação. O primeiro ensaio de 4 GiB estourou o heap. Nenhum check foi desativado, e a etapa de compilação ficou sem rede.
- No contêiner isolado, `/`, `/login`, `/login/forgot` e os dois SVGs da marca responderam HTTP 200 com o conteúdo esperado. O contêiner foi removido ao fim; isso não prova login Google ou entrega de e-mail/WhatsApp.

## Ainda não validado para promoção

- OAuth Google, chegada do e-mail de recuperação e ida/volta WhatsApp com contas separadas.
- Backup recuperável de produção e plano de retorno e manutenção. Não atualize clientes a partir desta branch.
