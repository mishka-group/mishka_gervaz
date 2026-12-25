# Reviewing a change to Mishka Gervaz

For a person or an agent who reviews. The rules a change follows are in [AGENTS.md](../AGENTS.md).

## Important

Report these first, and hold the change for them:

- **A caller breaks with no warning**: a public function, an option, a DSL word, an error or a generated file that changed
  shape and has no line in `CHANGELOG.md`.
- **An input from outside is trusted**: an atom made from it, a path, a template or HTML built from it, a size with no limit.
- **A failure is taken for a yes**: a check that answers `:ok` when it could not run.
- **A secret or personal data is written down**: in a log, an error, telemetry, or the state of a process, which a crash logs whole.
- **It works only in the CMS**: a name of the CMS, a site or an extension in the code; an optional dependency used where it may be missing.
- **An action runs with no one asked**: a read of rows or a write that is not run as the person with `authorize?: true`. Only the
  options of a relation are read with `authorize?: false` today; nothing else joins them. A hidden button is no check.
- **One tenant sees another's rows**: a read, a relation's options, a count or a realtime message that lost its tenant.
- **A value of a row reaches the page unescaped**, or an event's params name a field, an action or an atom the DSL does not.
- **A word is written for one language**: a label, an error or a notice that does not go through `MishkaGervaz.Messages`.
- **A row costs a query**: a column, a badge or a row action that loads for each row.

## How

- Each finding names the file and line, the input that breaks it, and what the caller then sees; a rule of
  `AGENTS.md` or of the `mishka-code-design` skill is named by its number or heading.
- A claim you could not confirm is a question.
- Skip: generated files, copied skills in `.claude/skills/`, what CI checks, `mix.lock` and `dependency-rules.md`.
- At most five remarks on style, after everything else.
- Nothing important found is a good review: say what you checked.
