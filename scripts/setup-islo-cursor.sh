#!/usr/bin/env bash
set -euo pipefail

SANDBOX_NAME="${ISLO_SANDBOX_NAME:-praxis-guard-islo-demo}"
SKIP_INSTALL="${ISLO_SKIP_INSTALL:-0}"
SKIP_LOGIN="${ISLO_SKIP_LOGIN:-0}"
REFRESH_CONFIG="${ISLO_REFRESH_CONFIG:-0}"
DRY_RUN="${ISLO_DRY_RUN:-0}"
ALLOW_MISSING_KEYS="${ISLO_ALLOW_MISSING_KEYS:-0}"
FORCE_CURSOR_LOGIN="${ISLO_FORCE_CURSOR_LOGIN:-0}"
SKIP_GITHUB_AUTH="${ISLO_SKIP_GITHUB_AUTH:-0}"
SKIP_SANDBOX_BOOTSTRAP="${ISLO_SKIP_SANDBOX_BOOTSTRAP:-0}"
SKIP_AGENT_TASK="${ISLO_SKIP_AGENT_TASK:-0}"
AGENT_TASK_FILE="${ISLO_AGENT_TASK_FILE:-demo/autonomous-ticket.txt}"
AGENT_TASK_TEXT="${ISLO_AGENT_TASK:-}"
DEMO_RUN_ID="${DEMO_RUN_ID:-$(date -u +%Y%m%dT%H%M%SZ)}"
PRAXIS_TOKEN="${PRAXIS_GUARD_TOKEN:-${PRAXIS_FIREBASE_ID_TOKEN:-}}"
PRAXIS_TOKEN_ENV_NAME="PRAXIS_GUARD_TOKEN"
GITHUB_AUTH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
ISLO_ENV_ARGS=()
ISLO_ENV_REDACTED_ARGS=()

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

log() {
  printf '[islo-demo] %s\n' "$*"
}

die() {
  printf '[islo-demo] error: %s\n' "$*" >&2
  exit 1
}

run() {
  log "+ $*"
  if [[ "$DRY_RUN" != "1" ]]; then
    "$@"
  fi
}

prompt_secret_if_missing() {
  local var_name="$1"
  local prompt="$2"
  local current_value="${!var_name:-}"

  if [[ -n "$current_value" || "$ALLOW_MISSING_KEYS" == "1" || "$DRY_RUN" == "1" ]]; then
    return
  fi

  if [[ ! -t 0 ]]; then
    die "$var_name is required. Export it first, or set ISLO_ALLOW_MISSING_KEYS=1 to skip auth readiness checks."
  fi

  local secret_value
  printf '%s: ' "$prompt" >&2
  read -r -s secret_value
  printf '\n' >&2

  [[ -n "$secret_value" ]] || die "$var_name is required for a ready sandbox"
  printf -v "$var_name" '%s' "$secret_value"
  export "$var_name"
}

ensure_api_keys() {
  prompt_secret_if_missing CURSOR_API_KEY "Cursor API key"

  if [[ -z "$PRAXIS_TOKEN" && "$ALLOW_MISSING_KEYS" != "1" && "$DRY_RUN" != "1" ]]; then
    prompt_secret_if_missing PRAXIS_GUARD_TOKEN "Praxis Guard API token"
    PRAXIS_TOKEN="$PRAXIS_GUARD_TOKEN"
    PRAXIS_TOKEN_ENV_NAME="PRAXIS_GUARD_TOKEN"
  elif [[ -n "${PRAXIS_FIREBASE_ID_TOKEN:-}" && -z "${PRAXIS_GUARD_TOKEN:-}" ]]; then
    PRAXIS_TOKEN="$PRAXIS_FIREBASE_ID_TOKEN"
    PRAXIS_TOKEN_ENV_NAME="PRAXIS_FIREBASE_ID_TOKEN"
  fi

  if [[ "$SKIP_GITHUB_AUTH" != "1" && -z "$GITHUB_AUTH_TOKEN" && "$ALLOW_MISSING_KEYS" != "1" && "$DRY_RUN" != "1" ]]; then
    prompt_secret_if_missing GH_TOKEN "GitHub token for push and PR creation"
    GITHUB_AUTH_TOKEN="$GH_TOKEN"
  fi

  if [[ "$ALLOW_MISSING_KEYS" == "1" ]]; then
    log "Continuing even if Cursor/Praxis API keys are missing because ISLO_ALLOW_MISSING_KEYS=1"
  fi
}

require_command() {
  local command_name="$1"
  command -v "$command_name" >/dev/null 2>&1 || die "Missing required command: $command_name"
}

islo_available() {
  command -v islo >/dev/null 2>&1
}

ensure_islo_on_path() {
  if islo_available; then
    return
  fi

  if [[ -x "$HOME/.islo/bin/islo" ]]; then
    export PATH="$HOME/.islo/bin:$PATH"
  fi
}

install_islo_if_needed() {
  ensure_islo_on_path

  if islo_available; then
    log "Islo CLI found: $(command -v islo)"
    return
  fi

  if [[ "$SKIP_INSTALL" == "1" ]]; then
    die "Islo CLI is not installed and ISLO_SKIP_INSTALL=1 was set"
  fi

  require_command curl
  log "Installing Islo CLI from https://islo.dev/install.sh"
  if [[ "$DRY_RUN" == "1" ]]; then
    log "+ curl -fsSL https://islo.dev/install.sh | bash"
    return
  else
    curl -fsSL https://islo.dev/install.sh | bash
  fi
  ensure_islo_on_path
  islo_available || die "Islo CLI was not found on PATH after installation"
}

ensure_repo_state() {
  require_command git

  git rev-parse --show-toplevel >/dev/null 2>&1 || die "Run this script inside a git repository"
  [[ "$(git rev-parse --show-toplevel)" == "$ROOT_DIR" ]] || die "Repository root mismatch"
  [[ -f package.json ]] || die "Missing package.json"

  if ! grep -q '"node": ">=20"' package.json; then
    log "package.json does not advertise node >=20; continuing because Islo setup owns the sandbox runtime"
  fi
}

ensure_project_config() {
  if [[ -f islo.yaml && "$REFRESH_CONFIG" != "1" ]]; then
    log "islo.yaml already exists; keeping repo config"
    return
  fi

  if [[ -f islo.yaml && "$REFRESH_CONFIG" == "1" ]]; then
    log "Refreshing islo.yaml with Islo's node template"
    run islo init --template node --force
  else
    log "Creating islo.yaml with Islo's node template"
    run islo init --template node
  fi

  log "Adding Cursor CLI setup recipe if this Islo version supports it"
  if [[ "$DRY_RUN" == "1" ]]; then
    log "+ islo add cursor-cli"
  else
    islo add cursor-cli || log "Could not add cursor-cli recipe; continuing because --agent cursor installs/configures Cursor at launch"
  fi
}

ensure_login() {
  if [[ "$SKIP_LOGIN" == "1" ]]; then
    log "Skipping Islo and Cursor login checks because ISLO_SKIP_LOGIN=1"
    return
  fi

  log "Checking Islo authentication state"
  if ! islo status >/dev/null 2>&1; then
    log "Starting Islo browser login"
    run islo login
  fi

  log "Checking Islo status after login"
  run islo status

  if [[ -n "${CURSOR_API_KEY:-}" && "$FORCE_CURSOR_LOGIN" != "1" ]]; then
    log "Skipping Islo Cursor web login because CURSOR_API_KEY is already exported"
  else
    log "Connecting Cursor credentials for sandbox agent sessions"
    run islo login --tool cursor
  fi

  if [[ "$SKIP_GITHUB_AUTH" == "1" ]]; then
    log "Skipping GitHub token check because ISLO_SKIP_GITHUB_AUTH=1"
  elif [[ -n "$GITHUB_AUTH_TOKEN" ]]; then
    log "Using GH_TOKEN/GITHUB_TOKEN for git push and PR creation"
  elif [[ "$ALLOW_MISSING_KEYS" != "1" && "$DRY_RUN" != "1" ]]; then
    die "Missing GH_TOKEN or GITHUB_TOKEN for one-shot push/PR demo. Export one first, or set ISLO_SKIP_GITHUB_AUTH=1."
  fi
}

prepare_islo_env_args() {
  ISLO_ENV_ARGS=()
  ISLO_ENV_REDACTED_ARGS=()

  if [[ -n "${CURSOR_API_KEY:-}" ]]; then
    ISLO_ENV_ARGS+=("--env" "CURSOR_API_KEY=$CURSOR_API_KEY")
    ISLO_ENV_REDACTED_ARGS+=("--env" "CURSOR_API_KEY=<redacted>")
  fi

  if [[ -n "$PRAXIS_TOKEN" ]]; then
    ISLO_ENV_ARGS+=("--env" "$PRAXIS_TOKEN_ENV_NAME=$PRAXIS_TOKEN")
    ISLO_ENV_REDACTED_ARGS+=("--env" "$PRAXIS_TOKEN_ENV_NAME=<redacted>")
    if [[ "$PRAXIS_TOKEN_ENV_NAME" != "PRAXIS_GUARD_TOKEN" ]]; then
      ISLO_ENV_ARGS+=("--env" "PRAXIS_GUARD_TOKEN=$PRAXIS_TOKEN")
      ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_GUARD_TOKEN=<redacted>")
    fi
  fi

  ISLO_ENV_ARGS+=("--env" "PRAXIS_GUARD_ENABLED=${PRAXIS_GUARD_ENABLED:-enforce}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_GUARD_ENABLED=${PRAXIS_GUARD_ENABLED:-enforce}")
  ISLO_ENV_ARGS+=("--env" "DEMO_RUN_ID=$DEMO_RUN_ID")
  ISLO_ENV_REDACTED_ARGS+=("--env" "DEMO_RUN_ID=$DEMO_RUN_ID")
  ISLO_ENV_ARGS+=("--env" "ISLO_SKIP_GITHUB_VERIFY=$SKIP_GITHUB_AUTH")
  ISLO_ENV_REDACTED_ARGS+=("--env" "ISLO_SKIP_GITHUB_VERIFY=$SKIP_GITHUB_AUTH")
  if [[ -n "$GITHUB_AUTH_TOKEN" ]]; then
    ISLO_ENV_ARGS+=("--env" "GH_TOKEN=$GITHUB_AUTH_TOKEN" "--env" "GITHUB_TOKEN=$GITHUB_AUTH_TOKEN")
    ISLO_ENV_REDACTED_ARGS+=("--env" "GH_TOKEN=<redacted>" "--env" "GITHUB_TOKEN=<redacted>")
  fi
  ISLO_ENV_ARGS+=("--env" "PRAXIS_APP_URL=${PRAXIS_APP_URL:-https://app.usepraxis.tech}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_APP_URL=${PRAXIS_APP_URL:-https://app.usepraxis.tech}")
  ISLO_ENV_ARGS+=("--env" "PRAXIS_FIREBASE_PROJECT_ID=${PRAXIS_FIREBASE_PROJECT_ID:-praxis-4cc80}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_FIREBASE_PROJECT_ID=${PRAXIS_FIREBASE_PROJECT_ID:-praxis-4cc80}")
  ISLO_ENV_ARGS+=("--env" "PRAXIS_FIREBASE_FUNCTIONS_REGION=${PRAXIS_FIREBASE_FUNCTIONS_REGION:-us-central1}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_FIREBASE_FUNCTIONS_REGION=${PRAXIS_FIREBASE_FUNCTIONS_REGION:-us-central1}")
  ISLO_ENV_ARGS+=("--env" "PRAXIS_FIREBASE_CALLABLE_BASE_URL=${PRAXIS_FIREBASE_CALLABLE_BASE_URL:-}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_FIREBASE_CALLABLE_BASE_URL=${PRAXIS_FIREBASE_CALLABLE_BASE_URL:-}")
  ISLO_ENV_ARGS+=("--env" "PRAXIS_FIREBASE_FUNCTIONS_CUSTOM_DOMAIN=${PRAXIS_FIREBASE_FUNCTIONS_CUSTOM_DOMAIN:-}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_FIREBASE_FUNCTIONS_CUSTOM_DOMAIN=${PRAXIS_FIREBASE_FUNCTIONS_CUSTOM_DOMAIN:-}")
  ISLO_ENV_ARGS+=("--env" "PRAXIS_FIREBASE_FUNCTIONS_EMULATOR_HOST=${PRAXIS_FIREBASE_FUNCTIONS_EMULATOR_HOST:-}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_FIREBASE_FUNCTIONS_EMULATOR_HOST=${PRAXIS_FIREBASE_FUNCTIONS_EMULATOR_HOST:-}")
  ISLO_ENV_ARGS+=("--env" "PRAXIS_GUARD_EVENT_URL=${PRAXIS_GUARD_EVENT_URL:-}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_GUARD_EVENT_URL=${PRAXIS_GUARD_EVENT_URL:-}")
  ISLO_ENV_ARGS+=("--env" "PRAXIS_POLICIES_V1_PATH=${PRAXIS_POLICIES_V1_PATH:-}")
  ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_POLICIES_V1_PATH=${PRAXIS_POLICIES_V1_PATH:-}")
  if [[ -n "${PRAXIS_AUDITOR_PACKAGE:-}" ]]; then
    ISLO_ENV_ARGS+=("--env" "PRAXIS_AUDITOR_PACKAGE=$PRAXIS_AUDITOR_PACKAGE")
    ISLO_ENV_REDACTED_ARGS+=("--env" "PRAXIS_AUDITOR_PACKAGE=$PRAXIS_AUDITOR_PACKAGE")
  fi
}

prepare_agent_task() {
  if [[ "$SKIP_AGENT_TASK" == "1" ]]; then
    AGENT_TASK_TEXT=""
    log "Skipping initial Cursor task because ISLO_SKIP_AGENT_TASK=1"
    return
  fi

  if [[ -n "$AGENT_TASK_TEXT" ]]; then
    AGENT_TASK_TEXT="${AGENT_TASK_TEXT//\{\{DEMO_RUN_ID\}\}/$DEMO_RUN_ID}"
    log "Using initial Cursor task from ISLO_AGENT_TASK"
    return
  fi

  if [[ -f "$AGENT_TASK_FILE" ]]; then
    AGENT_TASK_TEXT="$(<"$AGENT_TASK_FILE")"
    AGENT_TASK_TEXT="${AGENT_TASK_TEXT//\{\{DEMO_RUN_ID\}\}/$DEMO_RUN_ID}"
    log "Using initial Cursor task from $AGENT_TASK_FILE"
    return
  fi

  log "No initial Cursor task found at $AGENT_TASK_FILE; Cursor will open without an automatic ticket"
}

bootstrap_sandbox_tools() {
  if [[ "$SKIP_SANDBOX_BOOTSTRAP" == "1" ]]; then
    log "Skipping sandbox auditor bootstrap because ISLO_SKIP_SANDBOX_BOOTSTRAP=1"
    return
  fi

  local bootstrap_script
  bootstrap_script=$(cat <<'SCRIPT'
set -euo pipefail

AUDITOR_PACKAGE="${PRAXIS_AUDITOR_PACKAGE:-@praxis.guard/auditor-cli@next}"
cd /workspace/praxis-guard-islo-demo

if ! command -v npm >/dev/null 2>&1; then
  echo "npm is required to install Praxis auditor CLI, but npm is not on PATH." >&2
  exit 1
fi

if [ -f package-lock.json ]; then
  npm ci
elif node -e 'const p=require("./package.json"); process.exit(Object.keys({...p.dependencies,...p.devDependencies,...p.optionalDependencies}).length ? 0 : 1)'; then
  npm install
else
  echo "No package-lock.json or dependencies; skipping npm install."
fi

if [ -w "$(npm root -g 2>/dev/null || echo /usr/lib/node_modules)" ]; then
  npm install -g "$AUDITOR_PACKAGE"
elif command -v sudo >/dev/null 2>&1; then
  sudo npm install -g "$AUDITOR_PACKAGE"
else
  npm_config_prefix="$HOME/.local" npm install -g "$AUDITOR_PACKAGE"
  export PATH="$HOME/.local/bin:$PATH"
fi

command -v auditor
auditor version
auditor setup all --for=cursor --project "$PWD"
node --input-type=module <<'NODE'
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const configPath = path.join(os.homedir(), ".cursor", "mcp.json");
const config = fs.existsSync(configPath) ? JSON.parse(fs.readFileSync(configPath, "utf8")) : {};
const servers = config.mcpServers && typeof config.mcpServers === "object" ? config.mcpServers : {};
const server = servers["praxis-guard"] && typeof servers["praxis-guard"] === "object" ? servers["praxis-guard"] : {};
const env = server.env && typeof server.env === "object" ? server.env : {};

const nextEnv = {
  ...env,
  PRAXIS_AGENT_HOST: "cursor",
  PRAXIS_GUARD_ENABLED: process.env.PRAXIS_GUARD_ENABLED || "enforce",
  PRAXIS_APP_URL: process.env.PRAXIS_APP_URL || "https://app.usepraxis.tech",
  PRAXIS_FIREBASE_PROJECT_ID: process.env.PRAXIS_FIREBASE_PROJECT_ID || "praxis-4cc80",
  PRAXIS_FIREBASE_FUNCTIONS_REGION: process.env.PRAXIS_FIREBASE_FUNCTIONS_REGION || "us-central1",
};

if (process.env.PRAXIS_GUARD_TOKEN) {
  nextEnv.PRAXIS_GUARD_TOKEN = process.env.PRAXIS_GUARD_TOKEN;
}
if (process.env.PRAXIS_FIREBASE_ID_TOKEN) {
  nextEnv.PRAXIS_FIREBASE_ID_TOKEN = process.env.PRAXIS_FIREBASE_ID_TOKEN;
}
for (const key of [
  "PRAXIS_FIREBASE_CALLABLE_BASE_URL",
  "PRAXIS_FIREBASE_FUNCTIONS_CUSTOM_DOMAIN",
  "PRAXIS_FIREBASE_FUNCTIONS_EMULATOR_HOST",
  "PRAXIS_GUARD_EVENT_URL",
  "PRAXIS_POLICIES_V1_PATH",
]) {
  if (process.env[key]) {
    nextEnv[key] = process.env[key];
  } else {
    delete nextEnv[key];
  }
}

servers["praxis-guard"] = {
  ...server,
  command: "auditor",
  args: ["mcp"],
  env: nextEnv,
};
config.mcpServers = servers;
fs.mkdirSync(path.dirname(configPath), { recursive: true });
fs.writeFileSync(configPath, JSON.stringify(config, null, 2) + "\n");
console.log(`Patched Praxis Guard MCP env in ${configPath}`);
NODE
auditor policies sync
auditor setup doctor --project "$PWD"
auditor doctor
auditor whoami
if [ "${ISLO_SKIP_GITHUB_VERIFY:-0}" != "1" ]; then
  if ! command -v gh >/dev/null 2>&1; then
    echo "GitHub CLI is required for PR creation, but gh is not installed in the sandbox." >&2
    exit 1
  fi
  if [ -z "${GH_TOKEN:-${GITHUB_TOKEN:-}}" ]; then
    echo "Missing GH_TOKEN or GITHUB_TOKEN in the sandbox; cannot push or create PR." >&2
    exit 1
  fi
  git config --global credential.https://github.com.helper '!f() { echo username=x-access-token; if [ -n "${GH_TOKEN:-}" ]; then echo "password=$GH_TOKEN"; else echo "password=$GITHUB_TOKEN"; fi; }; f'
  gh auth status
fi
npm test
SCRIPT
)

  log "Bootstrapping Praxis auditor CLI and Cursor MCP/hooks inside Islo sandbox: $SANDBOX_NAME"
  log "+ islo use $SANDBOX_NAME ${ISLO_ENV_REDACTED_ARGS[*]} -- bash -lc <praxis-auditor-bootstrap>"
  if [[ "$DRY_RUN" != "1" ]]; then
    islo use "$SANDBOX_NAME" "${ISLO_ENV_ARGS[@]}" -- bash -lc "$bootstrap_script"
  fi
}

start_cursor_agent() {
  local islo_args=("$SANDBOX_NAME" "--agent" "cursor" "${ISLO_ENV_ARGS[@]}")
  local redacted_args=("$SANDBOX_NAME" "--agent" "cursor" "${ISLO_ENV_REDACTED_ARGS[@]}")

  if [[ -n "$AGENT_TASK_TEXT" ]]; then
    islo_args+=("--task" "$AGENT_TASK_TEXT")
    redacted_args+=("--task" "<contents of ${AGENT_TASK_FILE}>")
  fi

  log "Starting Cursor agent in Islo sandbox: $SANDBOX_NAME"
  log "+ islo use ${redacted_args[*]}"
  if [[ "$DRY_RUN" != "1" ]]; then
    islo use "${islo_args[@]}"
  fi
}

main() {
  ensure_repo_state
  ensure_api_keys
  install_islo_if_needed
  ensure_project_config
  ensure_login
  prepare_islo_env_args
  prepare_agent_task
  bootstrap_sandbox_tools
  start_cursor_agent
}

main "$@"
