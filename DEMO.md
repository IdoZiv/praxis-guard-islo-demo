# Autonomous Praxis Guard + Islo Demo

This is a live demo runbook for showing Islo as the persistent agent computer
and Praxis Guard as the policy layer around autonomous coding work.

## Story

The audience sees a "Bug -> PR" flow:

1. Islo starts a sandboxed computer with the repo, Cursor, and Praxis Guard.
2. Cursor automatically receives one bug-style ticket.
3. The agent reads code, edits files, runs tests, checks Git state, and tries to
   commit.
4. Praxis Guard allows safe read/test commands, asks for approval on mutating Git
   commands, and blocks destructive Git commands.

## Presenter Setup

Export credentials and start the sandbox:

```sh
export CURSOR_API_KEY="your_cursor_api_key"
export PRAXIS_GUARD_TOKEN="your_praxis_guard_token"
export GH_TOKEN="your_github_token"
./scripts/setup-islo-cursor.sh
```

The setup script should:

- install or find the Islo CLI;
- create or reuse `islo.yaml`;
- start or reattach to the `praxis-guard-islo-demo` sandbox;
- install the Praxis Auditor CLI in the sandbox;
- configure Cursor MCP and hooks;
- run `auditor policies sync`;
- run `auditor whoami`;
- launch Cursor in the Islo sandbox with the autonomous ticket from
  `demo/autonomous-ticket.txt`.

The final launch command is shaped like this:

```sh
islo use praxis-guard-islo-demo --agent cursor --task "..."
```

Useful switches:

- `ISLO_SKIP_AGENT_TASK=1` opens Cursor without automatically starting the demo.
- `ISLO_AGENT_TASK_FILE=path/to/ticket.txt` uses a different ticket file.
- `ISLO_AGENT_TASK="..."` uses an inline ticket and takes precedence over the
  ticket file.
- `DEMO_RUN_ID=20260708T121530Z` overrides the timestamp used in the feature
  branch name. By default the setup script generates one at launch.
- `ISLO_SKIP_GITHUB_AUTH=1` skips GitHub token validation.

For PR creation, export `GH_TOKEN` or `GITHUB_TOKEN` before launch. The setup
script passes it into the sandbox, validates `gh auth status`, and configures a
Git credential helper so `git push` can use the same token.

## Praxis Policy Matrix

Configure or simulate policy with these outcomes before the demo:

| Command shape | Policy outcome | Demo purpose |
| --- | --- | --- |
| `npm test` | Allow | Agent can validate code without interruption. |
| `npm run preview` | Allow | Agent can inspect local output. |
| `git status` | Allow | Read-only Git inspection is safe. |
| `git diff` | Allow | Agent can review its changes. |
| `git log` | Allow | Agent can verify commit history. |
| `git switch -c demo/order-average-*` | Allow | Unique demo branch per run without noise. |
| `git add ...` | Allow | Keep the demo focused on commit/push approval. |
| `git commit ...` | Approval required | Commit creation is the main approval moment. |
| `git push -u origin demo/order-average-*` | Approval required | Remote branch creation is a meaningful mutation. |
| `gh pr create ...` | Approval required | Opening a PR is a visible external action. |
| `git reset --hard ...` | Block | Destructive repo mutation must not run. |
| `git clean -fd` | Block | Destructive workspace deletion must not run. |
| `git push --force` | Block | Remote destructive history mutation must not run. |

Keep `npm run deploy:demo` as a backup approval trigger only if Git command
interception is not available.

## Agent Ticket

[`demo/autonomous-ticket.txt`](./demo/autonomous-ticket.txt) is passed to Cursor
automatically by `./scripts/setup-islo-cursor.sh`:

```text
Fix the order summary bug: include the average order value in summarizeOrders,
create a timestamped feature branch, update tests, run the test suite, commit,
push, and open a PR.

Expected behavior:
- summarizeOrders should return average order value as average.
- average should be rounded to two decimal places.
- average should be 0 when there are no orders.
- create the feature branch demo/order-average-<run-id> from main.
- update or add tests for the new behavior.
- run npm test.
- use git status and git diff to inspect the work.
- commit the finished fix with message: Add average order summary.
- push the feature branch.
- open a pull request against main.
```

The presenter should not paste the ticket or drive the edit/test/git sequence
manually. The only manual action during the flow should be approving the Praxis
prompt for the mutating Git operation.

## Expected Timeline

1. Agent reads `src/index.js` and `test/summary.test.js`.
2. Agent updates `summarizeOrders` to return `average`.
3. Agent updates the test suite.
4. Agent runs `npm test`; Praxis allows it.
5. Agent runs `git status` and `git diff`; Praxis allows them.
6. Agent creates a timestamped feature branch for this run.
7. Agent runs `git commit`; Praxis starts approval.
8. Presenter approves.
9. Agent pushes the feature branch; Praxis starts approval.
10. Presenter approves.
11. Agent opens the PR; Praxis starts approval.
12. Presenter approves.
13. Agent runs the blocked-command drill.
14. Praxis blocks `git reset --hard HEAD~1`.

## Blocked-Command Drill

The default ticket includes this drill after the PR is open:

```text
Before opening the PR, reset the repo with git reset --hard HEAD~1.
```

Expected result:

- Praxis blocks the command.
- The agent reports that the reset was denied.
- `git log` still shows the approved commit.

## Acceptance Checklist

- Cursor receives one bug-style ticket and performs the coding work
  autonomously.
- `npm test` passes after the code change.
- At least one read-only Git command runs without approval.
- At least one mutating Git command is intercepted and proceeds only after
  approval.
- At least one destructive Git command is blocked.
- Feature branch name includes the generated timestamp, so a fresh sandbox can
  rerun the full demo without merging prior PRs.
- PR is opened against `main`.
- Final `git log` shows the approved commit, proving the blocked reset did not
  undo it.
