# Known gaps

A gap (something that cannot be done yet, or a proposed decision the code does not follow) has a line here. Delete the
line and every mention of the gap in the commit that fixes it.

- [ ] The shared checks of my-ai-project-setup (Credo with its own checks, Credence, Sobelow, ExDNA, the policy check, the
  usage-rules links, recon and erlfmt as dependencies) and a `mix ci` that runs them are not here yet; then
  `docs/guardrails.md` gets their rows.
- [ ] CI does not run `mix spark.formatter --check` and `mix spark.cheat_sheets --check`, so a stale cheat sheet passes.
- [ ] The files written before `REUSE.toml` came (`mix.exs`, `lib/`, `test/`, `config/`) have no SPDX header, so `reuse lint`
  names them.
- [ ] No telemetry is emitted (hard rule 20): a table's read, a form's save and a bulk action are what others would watch.
- [ ] The options that the DSL takes and nothing reads yet: the list in `usage-rules/troubleshooting.md`.
- [ ] With no clock named (`MishkaGervaz.Clock`), a `:date_range` over a moment leaves out its last day, all but midnight, and
  a `:date` filter finds only that midnight: both compare the moment with the date. A named clock, `"Etc/UTC"`
  included, counts whole days.
