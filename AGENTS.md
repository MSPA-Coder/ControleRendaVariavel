# ControleRendaVariavel — guia de trabalho

<!-- comum: início. Cópia de _manutencao/compartilhados/AGENTS-comum.md; mude lá e rode sincronizar.py --aplicar. -->
## Regras comuns aos repositórios

**Escopo.** Confirme o checkout e leia a seção de validação deste projeto.
Em tarefas que cruzam repositórios, confira o guia de cada lado do contrato.
Use a documentação do assunto e o código que implementa a regra para resolver
divergências. Relatórios datados registram o estado observado naquela data.

**Autorização.** Deploy, publicação, alterações no VPS e exclusão de dados,
volumes ou backups exigem autorização do mantenedor. Respeite o escopo já
autorizado. Consultas de leitura pertinentes à tarefa e decisões técnicas
reversíveis estão incluídas. Não exponha dados privados nas consultas.

**Entrega.** Valide conforme a seção “Validação”. Em projetos com remoto,
use branch temporária e PR para a main. Aguarde a CI aplicável passar antes
do merge e remova a branch integrada. Dependabot segue por PR com revisão
e merge manual. Preserve o histórico da main, sem push forçado ou rebase.
Respeite pedidos de trabalho local. Informe comandos, resultados e pendências.
A exceção de desenvolvimento contínuo vale apenas para o site Villa Rica,
conforme o guia local. Deploy continua sujeito a autorização.

**Dados e dependências.** Identifique a origem dos dados e o alvo da operação.
Só trate como descartável o ambiente de teste identificado pelo projeto.
Guarde segredos fora do Git. Preserve o sigilo em documentos, código, imagens,
logs, diffs e relatórios.
Ao ampliar a faixa de uma dependência, preserve o piso verificado até haver
evidência de incompatibilidade.
Diante de alerta, confira a versão efetivamente resolvida no lock ou nas
constraints. Atualize e valide no ambiente do projeto. Registre motivo e data
de qualquer exceção.

**Testes.** Consulte `docs/TESTES.md` onde existir. Se um teste falhar, confronte
o resultado com o contrato e corrija o código, o teste ou o ambiente conforme a
causa. Execute em sequência as verificações que recriam o mesmo banco ou serviço.

**Manutenção dos guias.** Edite a fonte canônica dos arquivos compartilhados e
use o procedimento de conferência e aplicação em
`_manutencao/compartilhados/README.md`. No guia local, registre limites,
armadilhas, comandos e decisões próprias. Uma decisão com alternativas cabe
em ADR com a linha `Estado:`. Acima de 900 palavras locais, revise a concisão.

**Deploy no VPS1.** Com autorização específica, `~/deploy.sh <app>` atualiza
o checkout por fast-forward e verifica `/health`. Sites estáticos usam o checkout
diretamente. Nos apps com contêineres, o script monta as imagens ou usa a imagem
validada do Wealthfolio quando disponível. Se a nova versão falhar na sonda,
o script tenta voltar à anterior. A reversão de código não desfaz migrações
nem dados. Edite o código no repositório de origem. Em apps com imagem,
valide as bases novas localmente antes de executar `--refresh` a pedido do
mantenedor. A opção reconstrói a versão que já está no ar.

**Dados de produção.** Antes de mudança destrutiva, migração que transforma
dados ou conversão, faça um dump novo com `~/backup-db.sh --forcar` no VPS e
confira-o no catálogo do BackupRestore. O agente de sincronização exige o
checksum produzido pelo procedimento oficial.
<!-- comum: fim -->

## O sistema

Aplicação Flask com dados financeiros privados por usuário: ações, opções,
cotações, risco e performance. PostgreSQL é a fonte de dados e configurações;
a planilha `Trades.xlsm` é só referência funcional de leitura. No ar em
`https://renda-mspa.duckdns.org` (deploy `~/deploy.sh renda`; no VPS,
`/home/ubuntu/apps/controle-renda-variavel`).

Faz parte da frota com o ControleBancario e o MegaSena: mesmo SharedAuth,
mesmo formato de Compose e de `quality`. Divergir é permitido quando for
escolha consciente. O ConfortoTermico segue trilha própria, e diferença em
relação a ele não é débito.

Leia só o documento do assunto da mudança:

- `docs/architecture.md`: camadas, contrato HTMX, coleta de cotações,
  transações, esquema `leitura` e "Proventos do CB";
- `docs/development.md`: ambiente e o que a suíte deliberadamente não cobre;
- `docs/planilha-acoes.md` e `docs/planilha-opcoes.md`: as regras de cálculo,
  com os exemplos normativos;
- `docs/conciliacao-mensal.md`: a rotina mensal com o myProfit;
- `docs/deployment-vps.md`: operação no VPS;
- `docs/CONCEITOS_FINANCEIROS.md`: vocabulário comum com o CB e o Wealthfolio;
- `docs/travas.md`: locks de banco e o que cada um protege.

Quando uma regra de produto mudar, atualize o documento que a define na mesma
mudança.

## Validação

```powershell
.\scripts\quality.ps1
```

Ruff, mypy e pytest (em paralelo, com um banco de teste novo por worker e por
execução); toda execução aplica a cadeia inteira de Alembic a um banco vazio.
Rode antes de todo commit de código. Os passos estão em
`scripts/quality.passos`.

A suíte tem duas camadas (docstring de `tests/conftest.py`): a maior parte
recusa conexão de propósito, e os testes `@pytest.mark.banco` falam com o
`db-teste`, efêmero e separado do `db` com dados reais. Atomicidade e
concorrência novas vão nessa camada.

- Mudança visível: suba a pilha (`docker compose up --build -d`, app em
  `127.0.0.1:5301`, banco em `127.0.0.1:5302`) e percorra o fluxo.
- Cálculo: confira contra os exemplos normativos do documento da planilha.
- Schema ou migração: `upgrade` e `downgrade` da revisão alterada.
- Autenticação, autorização, CSRF ou sessão: confirme também a negação anônima.
- Só documentação: `git diff --check` e
  a conferência em Docker do guia de arquivos compartilhados.
- Docker ou dependência: build limpo, pilha completa e `/health`.
- RTD: provedor fake; com o ProfitPro disponível, um ticker conhecido.

## Invariantes

- Valores e quantidades persistidos em `Decimal`, nunca `float`. Quantidade e
  preço médio não são negativos; ticker é normalizado; divisão por zero dá
  `None` (não aplicável); arredondamento é explícito.
- Totais derivam das posições e ficam separados por moeda.
- A transação é delimitada no caso de uso que inicia a escrita: nada de commit
  parcial em camada inferior, nem transação aberta durante RTD ou outra chamada
  externa. Invariante concorrente se protege no banco.
- Proventos das corretoras que o CB cobre (Genial e XP em reais, Avenue em
  dólar), pagos a partir de 01/01/2026, vêm do CB (`origin = 'cb'`, só leitura,
  valor líquido do caixa). Planilha e formulário os recusam; a linha de planilha que o CB
  passou a cobrir é marcada como substituída, nunca apagada.
- Migração: revisão Alembic nova, revisada à mão; não se edita revisão que
  possa ter sido aplicada; banco vazio nasce por `alembic upgrade head`, nunca
  por `create_all()` ou `stamp`. Colunas lidas pelo esquema `leitura` não são
  removidas nem mudam de tipo sem recriar a view na mesma revisão.
- Autenticação é padrão: só login, health, estáticos, a API do agente coletor e
  as rotas de integração `/patrimonio/v4/*` e `/fechamento/status` (todas com
  Bearer token conferido na própria view) dispensam sessão. Sessão, CSRF, limite de
  login, senhas, cabeçalhos, CSP, formatação pt-BR e health vêm do SharedAuth;
  `_number` em `app/core/presentation.py` é só adaptador de apresentação.

## Coleta RTD no Windows

COM/RTD não roda no contêiner Linux: só o `.venv` do agente RTD roda no host
(`uv sync --locked --extra rtd --python 3.15`). Os dois coletores leem direto
do `IRtdServer` do ProfitPro (`app/collector/rtd_direct.py`) e compartilham
`app/collector/loop.py`, com locks e controles de parada separados:

- produção: `scripts/rtd-agent.ps1` instala uma tarefa do Windows que roda
  `python -m app.collector.remote_agent` e sempre entrega ao VPS, sem Flask nem
  segredos do banco local. No VPS, o botão pausa e retoma pelo campo
  `collector_paused`; o servidor nunca abre conexão para o Windows
  (`REMOTE_COLLECTOR_ENABLED` marca o receptor);
- local: `scripts/rtd-local.ps1 -Action Start` / `-Action Stop`, sempre para o
  PostgreSQL local, sob demanda, sem vigia nem reinício.

Sem agente, a aplicação continua utilizável e mostra cotação indisponível ou
desatualizada. Leitura se normaliza antes do domínio, a última cotação válida
se preserva, e timeout e retentativa são limitados.

## Armadilhas

- O limite de login da aplicação usa `memory://`: um contador por worker,
  zerado no reinício. Em produção quem limita de verdade o `POST /login` é o
  Nginx versionado em `../_manutencao/vps/nginx/`; outra topologia precisa de
  storage compartilhado ou proteção equivalente no edge.
- Backup, retenção e restauração são do BackupRestore; não replique os
  procedimentos aqui. `docker compose down --volumes` só em ambiente
  descartável: os dados vivem no volume `postgres_data`.
- Segredos (`SECRET_KEY`, senha do banco, token do agente) vêm de arquivos
  (`*_FILE` no contêiner, `.secrets/` no host).
- A varredura da imagem roda como contêiner, com `docker save` e `--input`; o
  serviço `web` mantém nome de imagem fixo para ser o alvo.
