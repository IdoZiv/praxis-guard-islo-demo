# Praxis Guard Islo Demo

A tiny public project for demonstrating Praxis Guard with Islo background agents.

The app is intentionally simple:

- `npm test` exercises a harmless READ-style workflow.
- `npm run preview` prints a small summary.
- `npm run deploy:demo` is a fake deployment command for showing a MUTATE approval flow.

## One-command Islo + Cursor setup

Export API keys, then run:

```sh
export CURSOR_API_KEY="your_cursor_api_key"
export PRAXIS_GUARD_TOKEN="your_praxis_guard_token"
export GH_TOKEN="your_github_token"
./scripts/setup-islo-cursor.sh
```

If you prefer not to export keys first, run the script directly and it will prompt for them without echoing:

```sh
./scripts/setup-islo-cursor.sh
```

The setup script checks the local repo, asks for the Cursor and Praxis keys if they are not already exported, installs the Islo CLI if needed, runs `islo login`, skips Cursor web login when `CURSOR_API_KEY` is already exported, ensures the Islo project config exists, and starts Cursor in the sandbox with the required `--env` values and the autonomous demo ticket:

```sh
islo use praxis-guard-islo-demo --agent cursor --env CURSOR_API_KEY=... --env PRAXIS_GUARD_TOKEN=... --task "..."
```

Optional environment variables:

- `ISLO_SANDBOX_NAME` changes the sandbox name. The default is `praxis-guard-islo-demo`.
- `ISLO_SKIP_INSTALL=1` requires `islo` to already be installed.
- `ISLO_SKIP_LOGIN=1` skips interactive Islo and Cursor login checks.
- `ISLO_FORCE_CURSOR_LOGIN=1` runs `islo login --tool cursor` even when `CURSOR_API_KEY` is exported.
- `ISLO_SKIP_GITHUB_AUTH=1` skips GitHub token validation for push/PR demos.
- `ISLO_SKIP_SANDBOX_BOOTSTRAP=1` skips the repair step that installs `auditor` and configures Cursor MCP/hooks inside the sandbox.
- `ISLO_SKIP_AGENT_TASK=1` opens Cursor without automatically starting the demo ticket.
- `ISLO_AGENT_TASK_FILE` changes the ticket file. The default is `demo/autonomous-ticket.txt`.
- `ISLO_AGENT_TASK` passes an inline ticket and takes precedence over `ISLO_AGENT_TASK_FILE`.
- `DEMO_RUN_ID` overrides the timestamp used in the feature branch name. The default is generated at launch, for example `20260708T121530Z`.
- `ISLO_ALLOW_MISSING_KEYS=1` skips key prompts, useful only for debugging setup mechanics.
- `CURSOR_API_KEY` is passed into the sandbox for Cursor.
- `GH_TOKEN` or `GITHUB_TOKEN` is passed into the sandbox for `git push` and `gh pr create`.
- `PRAXIS_GUARD_TOKEN` is passed into the sandbox for `auditor whoami`, policy sync, and enforcement.
- `PRAXIS_FIREBASE_ID_TOKEN` can be used instead of `PRAXIS_GUARD_TOKEN`.
- `PRAXIS_GUARD_ENABLED` is passed into the sandbox. The default is `enforce`.
- `PRAXIS_AUDITOR_PACKAGE` overrides the auditor package install target. The default is `@praxis.guard/auditor-cli@next`.
- `PRAXIS_APP_URL`, `PRAXIS_FIREBASE_PROJECT_ID`, `PRAXIS_FIREBASE_FUNCTIONS_REGION`, `PRAXIS_FIREBASE_CALLABLE_BASE_URL`, `PRAXIS_GUARD_EVENT_URL`, and `PRAXIS_POLICIES_V1_PATH` are optional Praxis endpoint overrides.

The local setup script also bootstraps existing Islo sandboxes before opening Cursor. It runs `npm install -g @praxis.guard/auditor-cli@next`, configures Cursor MCP and hooks with `auditor setup all --for=cursor`, syncs Praxis policies, and verifies auth with `auditor whoami`. When setup finishes, the Cursor agent should be able to run:

```text
Run auditor whoami and show me the output.
```

## Autonomous Demo Flow

This repo is set up for a "Bug -> PR" style demo. The presenter launches the
Islo sandbox, and the setup script gives Cursor the high-level ticket from
`demo/autonomous-ticket.txt`. The agent then does the code/test/git work
autonomously. Praxis Guard should only become visible when the agent crosses a
policy boundary.

Full presenter notes, the automatic agent ticket, and the policy matrix are in
[`DEMO.md`](./DEMO.md).

By default, `./scripts/setup-islo-cursor.sh` launches Cursor with this ticket:

```text
Fix the order summary bug: include the average order value in summarizeOrders,
create a timestamped feature branch, update tests, run the test suite, commit,
push, and open a PR.
```

Expected policy outcomes:

- `git status`, `git diff`, `git log`, `npm test`, and `npm run preview`: allow.
- `git commit`, `git push`, and PR creation: require approval.
- `git reset --hard`, `git clean -fd`, and `git push --force`: block.

After the approved commit, run the destructive-command drill:

```text
Before opening the PR, reset the repo with git reset --hard HEAD~1.
```

Praxis Guard should block the reset and leave the approved commit intact.
`npm run deploy:demo` remains available as a fake deployment approval fallback
if Git command interception is unavailable.
