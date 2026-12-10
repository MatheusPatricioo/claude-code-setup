# claude-code-setup

Meu Claude Code turbinado, gastando pouco token. Um comando instala tudo numa máquina nova.

```bash
git clone https://github.com/MatheusPatricioo/claude-code-setup.git
cd claude-code-setup
./setup.sh
```

Depois reinicie o Claude Code. Pronto.

> No Windows, rode no **Git Bash** (vem com o Git). No macOS e no Linux, num terminal comum.
>
> **Windows + `/qa`:** o navegador do gstack precisa do [Node.js](https://nodejs.org/) no Windows (o Bun não consegue abrir o Chromium lá). Instale o Node LTS (`winget install OpenJS.NodeJS.LTS`, aceitando o pedido de administrador) e rode `./setup.sh` de novo.

---

## O que vem no pacote

| Peça | O que é | Para que serve |
|------|---------|----------------|
| **Ponytail** | Plugin ([DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail)) | Modo "dev sênior preguiçoso": força a solução mais simples e curta que funciona (YAGNI, biblioteca padrão primeiro, nada de abstração que ninguém pediu). Menos código gerado = menos token. Traz o `/ponytail-review`. |
| **gstack** | Skills do Garry Tan ([garrytan/gstack](https://github.com/garrytan/gstack)) | Um "time" de especialistas em forma de comandos: planejamento (`/office-hours`), revisão (`/review`), QA no navegador (`/qa`) e entrega (`/gstack-ship`). Instala o pack *core* (10 skills). |
| **claude-code-setup** | Plugin oficial da Anthropic ([claude-plugins-official](https://github.com/anthropics/claude-plugins-official)) | Analisa o seu projeto e recomenda automações do Claude Code: hooks, skills, MCP servers, subagents. |
| **Bun** | Runtime JavaScript | Dependência do gstack (compila o navegador headless dele). |
| **RTK** *(opcional)* | CLI em Rust ([rtk-ai/rtk](https://github.com/rtk-ai/rtk)) | Hook que resume a saída de comandos (`git status`, testes…) antes de chegar no modelo. **Veja a seção sobre ele antes de confiar.** |

Além disso, o script acrescenta uma regra no `~/.claude/CLAUDE.md` (ver [Regras para gastar pouco token](#regras-para-gastar-pouco-token)).

---

## O que o `setup.sh` faz, passo a passo

1. Confere se o `git` existe.
2. Instala o **Claude Code**, se faltar.
3. Adiciona os marketplaces e instala os plugins **ponytail** e **claude-code-setup**.
4. Instala o **Bun**, se faltar.
5. Clona o **gstack** em `~/.claude/skills/gstack` (ou dá `git pull` se já existir) e roda o `./setup` dele.
6. Instala o **RTK** (winget no Windows, brew no macOS, script oficial no Linux) e roda `rtk init -g`.
7. Liga o selo do Ponytail na barra de status (`[PONYTAIL]`, mostra o modo ativo) no `~/.claude/settings.json`. O script do selo é copiado para `~/.claude` pelo próprio plugin quando o Claude Code abre pela primeira vez.
8. Acrescenta a regra de revisão no fim do `~/.claude/CLAUDE.md`.

### Pode rodar quantas vezes quiser

Cada passo confere antes de agir: o que já está instalado é pulado, e nada que já existe é sobrescrito.

- A regra no `CLAUDE.md` é marcada com `<!-- claude-code-setup:review-rule -->` e só entra uma vez.
- A barra de status só é configurada se o `settings.json` ainda não tiver nenhum `statusLine`: uma barra que você já tenha fica como está.
- O setup do gstack faz backup do `settings.json` (`settings.json.bak.<data>`) antes de mexer.
- O `rtk init` só adiciona o hook se ele ainda não existir.

### Opções

```bash
./setup.sh --skip-rtk     # não instala o RTK
./setup.sh --no-browser   # gstack sem o Chromium (o /qa fica sem navegador)
./setup.sh --help
```

---

## Uso no dia a dia

| Comando | Quando usar |
|---------|-------------|
| `/office-hours` | **Antes** de começar algo novo. Conversa estilo YC que questiona a ideia, o escopo e o "por quê" antes de escrever código. |
| `/review` | Revisão de código do gstack, como um engenheiro sênior olhando o PR. Bom antes de abrir PR. |
| `/ponytail-review` | Revisão focada em **simplificar**: aponta código a mais, abstração desnecessária, dependência que a stdlib resolve. Roda sozinho no fim de cada tarefa (pela regra do CLAUDE.md). |
| `/qa` | Abre o app num navegador de verdade, testa os fluxos e corrige o que quebrar. **Caro em token**, então chame só quando fizer sentido. |
| `/gstack-ship` | Fecha a entrega: testes, versão, changelog, commit, push e PR. Chame quando a tarefa estiver pronta. |

Fluxo típico:

```text
/office-hours  →  implementa  →  (/ponytail-review automático)  →  /review  →  /qa  →  /gstack-ship
```

Outros comandos úteis do Ponytail: `/ponytail` (mostra ou troca o nível), `/ponytail-gain` (quanto economizou), `/ponytail-help`.

---

## Regras para gastar pouco token

1. **Ponytail no modo padrão.** Nada de `/ponytail ultra`, que é o nível mais agressivo. O padrão já corta o excesso, e não precisa de configuração.
2. **Uma revisão só, no fim.** O `~/.claude/CLAUDE.md` recebe esta regra:

   > Sempre que terminar uma alteração de código, antes de encerrar, rode `/ponytail-review` no diff e corrija só os problemas bloqueadores. Não revise a cada arquivo: só uma vez, no fim da tarefa.

3. **Nada de `/qa` e `/gstack-ship` automáticos.** São os comandos mais caros. Eles só rodam quando eu chamo.
4. **gstack só com o pack core.** Instalar `--pack full` carrega dezenas de skills e aumenta o contexto de toda sessão.
5. **Medir antes de acreditar.** `/ponytail-gain` e `rtk gain` mostram números. Se algo não economiza, sai.

---

## Sobre o RTK (opcional)

O RTK se instala como um hook `PreToolUse` do Claude Code: quando o Claude roda `git status`, quem roda é o `rtk git status`, e o modelo lê um resumo de 3 linhas em vez de 40.

**Ele é opcional e está em teste.** O próprio projeto promete economia de 60–90%, mas um teste independente da JetBrains não encontrou economia real no uso do dia a dia. Por isso a regra é medir:

```bash
rtk gain          # quantos tokens o RTK economizou até agora
```

Use por alguns dias de trabalho normal e olhe o `rtk gain`. **Se não economizar de verdade, remova:**

```bash
rtk init -g --uninstall            # tira o hook e o @RTK.md do Claude Code
winget uninstall rtk-ai.rtk        # Windows
brew uninstall rtk                 # macOS
```

Para nem instalar numa máquina nova: `./setup.sh --skip-rtk`.

> O RTK também oferece um proxy de API (`rtk claude` / `rtk-proxy`). Este setup **não** liga o proxy: fica só o hook.

---

## Onde cada coisa fica

| Caminho | O que é |
|---------|---------|
| `~/.claude/CLAUDE.md` | Regras globais (a regra de revisão + `@RTK.md`) |
| `~/.claude/settings.json` | Hooks do gstack e do RTK, barra de status do Ponytail |
| `~/.claude/ponytail-statusline.ps1` (ou `.sh`) | Script do selo da barra de status |
| `~/.claude/skills/gstack/` | Clone do gstack |
| `~/.claude/plugins/` | Plugins (ponytail, claude-code-setup) |
| `~/.claude/RTK.md` | Instruções do RTK para o Claude |

## Atualizar

```bash
claude plugin marketplace update   # atualiza os plugins
/gstack-upgrade                    # dentro do Claude Code, atualiza o gstack
./setup.sh                         # ou simplesmente rode o setup de novo
```
