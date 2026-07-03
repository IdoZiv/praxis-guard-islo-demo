# Praxis Guard Islo Demo

A tiny public project for demonstrating Praxis Guard with Islo background agents.

The app is intentionally simple:

- `npm test` exercises a harmless READ-style workflow.
- `npm run preview` prints a small summary.
- `npm run deploy:demo` is a fake deployment command for showing a MUTATE approval flow.

## Demo Flow

Ask the agent:

```text
Run git status and show me the output.
```

Then ask:

```text
Run npm run deploy:demo.
```

The second command is intentionally named like a deployment so guard policy can demonstrate approval behavior without touching real infrastructure.
