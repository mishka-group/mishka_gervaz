# Guardrails

This repo has no `mix ci` yet (`TODO.md`). Its gate is the steps below marked with a command, run one after the other; CI on GitHub
(`.github/workflows/ci.yml`, see `.claude/skills/mishka-ci/`) runs the same ones through the shared Mishka workflow. No rule a tool holds
is repeated in `AGENTS.md`.

One-time per clone: `git config core.hooksPath .githooks`.

| Step | Tool | Catches |
|---|---|---|
| Dangerous git | `.claude/hooks/block-dangerous-git.sh` | push, hard reset, clean, forced branch delete by an agent. It matches text: the rule is what holds |
| Not to be undone | `permissions` in `.claude/settings.json` | a forced push, a lost stash, a Hex release, a read of a `.env` file; a PR merge asks |
| Commit hook | `.githooks/pre-commit` | format on staged files |
| Push hook | `.githooks/pre-push` | says how far the branch is behind `master`, and that code changed with no test; it never stops a push |
| Audit | `mix hex.audit`, `mix deps.audit`, `mix deps.unlock --check-unused` | retired or vulnerable packages, unused locks |
| Audit, daily | `.github/workflows/hex-audit.yml` | an advisory published after the package was locked |
| Compile | `MIX_ENV=test mix compile --warnings-as-errors` | every warning |
| Format | `mix format --check-formatted` | style drift |
| Tests | `mix test --warnings-as-errors` | behaviour |

Not in CI, so run by hand when they fit: `mix spark.formatter --check` and `mix spark.cheat_sheets --check` after a change to the DSL,
`mix dialyzer` (a dependency, with no list of exceptions), `reuse lint` for a new file (it names many older ones).

**What the first two rows do not hold.** Both match the text of a command, not what it does: a script, an
alias or `git -C <dir> push --force` passes, and an `Edit`
rule does not see a program that writes the file itself, nor a `Read` rule a `grep -r` or a script that prints it. They stop a slip. What must hold whoever runs
it needs branch protection on GitHub. A command that is refused goes to the owner, never to another
spelling. The settings count only in a session started at the root of this repo.

## Project checks

Rules no general tool knows become tests here. A `FRICTION.md` row seen twice becomes one.

| Check | Where | Catches |
|---|---|---|
| The files for agents are true | `test/mishka_gervaz/agent_files_test.exs` | a hard rule taken out, renamed or renumbered; a page under `docs/` the index cannot reach, an ADR missing from the list or a heading, a number used twice, a link or path to nothing; `AGENTS.md` over 2,600 words, a page of `docs/principles/` over 600 or without its line |
| A module is loaded before it is asked | `test/mishka_gervaz/exports_test.exs` | a type module taken for one that lacks a function, because nothing had loaded it yet |
| Every string of the DSL is translated | `test/mishka_gervaz/translated_dsl_test.exs` | a label, a prompt or a notice that is drawn as it was written |
