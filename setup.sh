#!/usr/bin/env bash
# Installs my Claude Code setup on a fresh machine:
#   - Claude Code itself (if missing)
#   - plugins: ponytail, claude-code-setup (official), gstack (skills)
#   - Bun (needed by gstack)
#   - RTK (optional token-saving hook, measure it with `rtk gain`)
#   - a review rule appended to ~/.claude/CLAUDE.md
#   - the ponytail statusline badge in ~/.claude/settings.json
#
# Safe to run more than once: every step checks before it changes anything,
# and nothing that already exists is overwritten.
#
# Works on macOS, Linux and Windows (Git Bash).
#
# Options:
#   --skip-rtk      do not install RTK
#   --no-browser    install gstack without its Chromium (no /qa browser)

set -euo pipefail

CLAUDE_HOME="${HOME}/.claude"
GLOBAL_CLAUDE_MD="${CLAUDE_HOME}/CLAUDE.md"
GSTACK_DIR="${CLAUDE_HOME}/skills/gstack"
RULE_MARKER="<!-- claude-code-setup:review-rule -->"

install_rtk=true
gstack_setup_flags=(-y)

for argument in "$@"; do
  case "$argument" in
    --skip-rtk) install_rtk=false ;;
    --no-browser) gstack_setup_flags+=(--no-browser) ;;
    -h|--help) sed -n '2,18p' "$0"; exit 0 ;;
    *) echo "Unknown option: $argument" >&2; exit 1 ;;
  esac
done

log_step() { printf '\n\033[1;36m==> %s\033[0m\n' "$1"; }
log_info() { printf '    %s\n' "$1"; }
has_command() { command -v "$1" >/dev/null 2>&1; }

detect_os() {
  case "$(uname -s)" in
    Darwin) echo "macos" ;;
    Linux) echo "linux" ;;
    MINGW*|MSYS*|CYGWIN*) echo "windows" ;;
    *) echo "unknown" ;;
  esac
}

OS_NAME="$(detect_os)"

run_powershell() {
  powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$1"
}

add_to_path_if_exists() {
  local directory="$1"
  if [ -d "$directory" ]; then
    case ":$PATH:" in
      *":$directory:"*) ;;
      *) export PATH="$directory:$PATH" ;;
    esac
  fi
}

refresh_path() {
  add_to_path_if_exists "${HOME}/.local/bin"
  add_to_path_if_exists "${HOME}/.bun/bin"
  add_to_path_if_exists "${HOME}/.cargo/bin"
  if [ "$OS_NAME" = "windows" ] && [ -n "${LOCALAPPDATA:-}" ]; then
    # winget only updates PATH for new terminals, so look for its folders here.
    local winget_root
    winget_root="$(cygpath -u "$LOCALAPPDATA")/Microsoft/WinGet"
    add_to_path_if_exists "$winget_root/Links"
    local package_dir
    for package_dir in "$winget_root"/Packages/rtk-ai.rtk_*; do
      add_to_path_if_exists "$package_dir"
    done
  fi
}

require_git() {
  if ! has_command git; then
    echo "git is required. Install it first (https://git-scm.com) and run again." >&2
    exit 1
  fi
}

install_claude_code() {
  log_step "Claude Code"
  if has_command claude; then
    log_info "already installed: $(claude --version)"
    return
  fi
  if [ "$OS_NAME" = "windows" ]; then
    run_powershell "irm https://claude.ai/install.ps1 | iex"
  else
    curl -fsSL https://claude.ai/install.sh | bash
  fi
  refresh_path
  log_info "installed. Run 'claude' once to log in before using the plugins."
}

marketplace_exists() {
  claude plugin marketplace list 2>/dev/null | grep -q "$1"
}

plugin_installed() {
  claude plugin list 2>/dev/null | grep -q "$1"
}

install_plugin() {
  local plugin_id="$1"
  if plugin_installed "$plugin_id"; then
    log_info "$plugin_id already installed"
  else
    claude plugin install "$plugin_id"
  fi
}

install_claude_plugins() {
  log_step "Claude Code plugins"
  if ! marketplace_exists "ponytail"; then
    claude plugin marketplace add DietrichGebert/ponytail
  else
    log_info "ponytail marketplace already added"
  fi
  if ! marketplace_exists "claude-plugins-official"; then
    claude plugin marketplace add anthropics/claude-plugins-official
  else
    log_info "official marketplace already added"
  fi
  claude plugin marketplace update >/dev/null 2>&1 || true
  install_plugin "ponytail@ponytail"
  install_plugin "claude-code-setup@claude-plugins-official"
}

install_bun() {
  log_step "Bun (needed by gstack)"
  refresh_path
  if has_command bun; then
    log_info "already installed: $(bun --version)"
    return
  fi
  if [ "$OS_NAME" = "windows" ]; then
    run_powershell "irm bun.sh/install.ps1 | iex"
  else
    curl -fsSL https://bun.sh/install | bash
  fi
  refresh_path
}

install_gstack() {
  log_step "gstack (Garry Tan's skills)"
  if [ -d "${GSTACK_DIR}/.git" ]; then
    log_info "already cloned, pulling the latest version"
    git -C "$GSTACK_DIR" pull --ff-only || log_info "pull skipped (local changes)"
  elif [ -e "$GSTACK_DIR" ]; then
    echo "${GSTACK_DIR} exists but is not a git clone; leaving it untouched." >&2
    return
  else
    mkdir -p "$(dirname "$GSTACK_DIR")"
    git clone --single-branch --depth 1 https://github.com/garrytan/gstack.git "$GSTACK_DIR"
  fi
  # gstack's own setup is idempotent and backs up settings.json before editing it.
  (cd "$GSTACK_DIR" && ./setup "${gstack_setup_flags[@]}")
}

install_rtk_binary() {
  case "$OS_NAME" in
    # winget exits non-zero when the package is already there, so check rtk afterwards instead.
    windows) winget install --id rtk-ai.rtk --exact --accept-package-agreements --accept-source-agreements --disable-interactivity || true ;;
    macos)
      if has_command brew; then brew install rtk
      else curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/refs/heads/master/install.sh | sh
      fi ;;
    *) curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/refs/heads/master/install.sh | sh ;;
  esac
  refresh_path
}

install_rtk() {
  log_step "RTK (optional, measure with 'rtk gain')"
  if [ "$install_rtk" = false ]; then
    log_info "skipped (--skip-rtk)"
    return
  fi
  refresh_path
  if has_command rtk; then
    log_info "already installed: $(rtk --version)"
  else
    install_rtk_binary
  fi
  if ! has_command rtk; then
    echo "RTK was not found after installing. Open a new terminal and run ./setup.sh again." >&2
    return 1
  fi
  # init is idempotent: it only adds the hook and @RTK.md when they are missing.
  rtk init -g --auto-patch
}

configure_ponytail_statusline() {
  log_step "Ponytail statusline badge"
  # The ponytail plugin copies its statusline script into ~/.claude on the next
  # Claude Code start; here we only point settings.json at that copy.
  # Bun edits the JSON because it is already installed for gstack.
  bun -e '
    const fs = require("fs"), os = require("os"), path = require("path");
    const claudeDir = path.join(os.homedir(), ".claude");
    const settingsPath = path.join(claudeDir, "settings.json");
    const settings = fs.existsSync(settingsPath) ? JSON.parse(fs.readFileSync(settingsPath, "utf8")) : {};
    if (settings.statusLine) { console.log("    statusLine already set, leaving it untouched"); process.exit(0); }
    const isWindows = process.platform === "win32";
    const scriptPath = path.join(claudeDir, isWindows ? "ponytail-statusline.ps1" : "ponytail-statusline.sh");
    const command = isWindows ? `powershell -ExecutionPolicy Bypass -File "${scriptPath}"` : `bash "${scriptPath}"`;
    settings.statusLine = { type: "command", command };
    fs.mkdirSync(claudeDir, { recursive: true });
    fs.writeFileSync(settingsPath, JSON.stringify(settings, null, 2) + "\n");
    console.log("    statusLine added");
  '
}

append_review_rule() {
  log_step "Review rule in ${GLOBAL_CLAUDE_MD}"
  mkdir -p "$CLAUDE_HOME"
  touch "$GLOBAL_CLAUDE_MD"
  if grep -qF "$RULE_MARKER" "$GLOBAL_CLAUDE_MD"; then
    log_info "rule already present"
    return
  fi
  cat >> "$GLOBAL_CLAUDE_MD" <<EOF

${RULE_MARKER}
## Revisão no fim da tarefa

- Sempre que terminar uma alteração de código, antes de encerrar, rode \`/ponytail-review\` no diff e corrija só os problemas bloqueadores.
- Não revise a cada arquivo: só uma vez, no fim da tarefa.
- Não rode \`/qa\` nem \`/gstack-ship\` por conta própria: o usuário chama quando quiser.
EOF
  log_info "rule appended"
}

main() {
  require_git
  refresh_path
  install_claude_code
  install_claude_plugins
  install_bun
  install_gstack
  install_rtk
  configure_ponytail_statusline
  append_review_rule
  log_step "Done. Restart Claude Code to load everything."
}

main
