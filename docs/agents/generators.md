# Generators, macros and DSLs

Hard rules 12, 15 and 16 in detail: which Igniter task makes what, and what a macro or a DSL needs. Read it before you
add a dependency, a mix task, a macro or a DSL.

- `mix.exs` and `mix.lock` are committed together.
- Before Igniter code, read how Mishka Chelekom does it
  (<https://github.com/mishka-group/mishka_chelekom>, its mix tasks).
- `mix.exs` takes every dependency from Hex. A project that wants a checkout of this repo beside it says so in its own `mix.exs`.

## The rules

Hard rules 12, 15 and 16 in full.

- **Generate with Igniter, never by hand or with plain mix**: every project, dependency, resource,
  domain, migration and install step comes from an Igniter task, never `mix new`, `mix phx.new` alone or a hand
  edit of `mix.exs`. **Every mix command we ship is an `Igniter.Mix.Task`** (owner, 2026-12-21), never a bare
  `Mix.Task`; only a check that writes no file, such as a Credo or CI task, may be one, and it says why. Edit
  what the task wrote; never write a migration or a snapshot yourself. The task for each, and what to read
  before writing Igniter code, are below. The task also does the wiring a hand edit forgets. This library
  ships no mix task and no installer today.
- **Spark DSLs are kept current before every commit.** A change to a DSL of ours is committed with its formatter
  entry, cheat sheet and doc links (the commands are below). CI does not check them yet (`TODO.md`), so it is yours to run them.
- **Every macro is a Spark DSL, an Ash extension when it can be** (owner, 2026-12-21: in every place that
  needs one): a DSL, a `use` that writes code
  or any `defmacro` that declares something is built with Spark (`Spark.Dsl`,
  `Spark.Dsl.Extension`: sections, entities, transformers, verifiers, an `Info` module), never
  hand-written macros. When it configures a resource or a domain, make it an Ash extension
  (`extensions: [...]`), as `GuardedStruct.AshResource` and `MishkaGervaz.Resource` are. Plain
  `defmacro` stays only where Spark has no place (an `ExUnit.CaseTemplate`, a one-line guard).
  Then rule 15 applies. Here
  the DSLs are Spark's; the plain macros are the `use` of a behaviour (`MishkaGervaz.Behaviours.UIAdapter`, a template, a type, a
  builder of the state, the loader or the events) and the ones of `MishkaGervaz.Messages`.

## Which task

- a project: `mix igniter.new <name>` (Phoenix: `mix igniter.new <name> --with phx.new`);
- a dependency: `mix igniter.install <package>` (it runs the package's own installer);
- a new mix task of our own: `mix igniter.gen.task`.

Run with `--dry-run` first when the change
is large.

## Before writing Igniter code

**Before writing any Igniter code** (our own task, an installer, a generator), read how
Mishka Chelekom does it: its mix tasks are the best source to learn Igniter from
(`mishka_chelekom/lib/mix/tasks/`: `mishka_chelekom.install.ex`, `mishka.ui.gen.component.ex`,
`mishka.ui.add.ex`, `mishka.assets.install.ex`, and the rest; repo
https://github.com/mishka-group/mishka_chelekom), with its docs (`README.md`, `usage-rules.md`,
https://hexdocs.pm/mishka_chelekom) and the Igniter docs (https://igniter.hexdocs.pm/readme.html).

## A macro

Every macro that declares something is a Spark DSL, an Ash extension when it can be (rule 16).

## The DSLs of this repo

Two Ash extensions: `MishkaGervaz.Resource` (`lib/mishka_gervaz/resource.ex`) and `MishkaGervaz.Domain`
(`lib/mishka_gervaz/domain.ex`). Their sections are in `table/dsl/`, `form/dsl/` and `dsl/`, their entities in `entities/`, what
fills in and checks the rest in `transformers/` and `verifiers/`, and what reads them in `MishkaGervaz.Resource.Info.Table`,
`MishkaGervaz.Resource.Info.Form` and their two of the domain.

After any change to a section, an entity or an option, run and commit what they write:

```bash
mix spark.formatter      # locals_without_parens in .formatter.exs
mix spark.cheat_sheets   # documentation/dsls/
mix format
```

The list of extensions stands once, in the aliases of `mix.exs`. `mix docs` writes the cheat sheets again and puts the doc links in.
With `--check` each command only says whether it would change something.

A new option is done when the DSL has it with its doc, a template or a handler reads it, a test shows it in a page, its place in
`usage-rules/` says it, and a wrong value of it fails at compile time with a sentence that says what to write.

## Usage rules of a library

Before using a library, read its rules, in `deps/<package>/usage-rules.md` and its `usage-rules/` folder when it ships them.
`dependency-rules.md` will link them all once the project has `usage_rules` (`TODO.md`); the list stays on that page, never in
`AGENTS.md`, which every session loads.
