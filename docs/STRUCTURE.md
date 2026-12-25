# The map: our repos, and where a file goes

Two questions: **which repo** holds the thing, and **which folder** of this one. Read it before you add a file, a folder or a
dependency, and before you write something another repo may have already.

## The repos

All on `https://github.com/mishka-group/<name>`. To read one: a sibling checkout (`../<name>`) first, then `deps/<name>`, then GitHub.

| Repo | What it is for | Go there when |
|---|---|---|
| **The CMS** | | |
| `mishka_cms` | the Phoenix app that people run: config, installed extensions, demo image, the shared CI workflows | wiring an extension in, CI |
| `mishka_cms_core` | the engine: sites (tenants), accounts, permissions, settings, runtime pages and components, translations, mail, notifications, jobs | anything every extension needs; the reference for patterns |
| `mishka_cms_builder` | the visual editor of pages, layouts and components | the canvas, its panels, drag and drop |
| **Extensions of the CMS** | | |
| `mishka_blog` | posts, bloggers, comments, ratings, feeds | the reference for an extension |
| `mishka_document` | versioned docs in many languages, with reviews | the reference for an extension |
| `mishka_automation` | workflows, AI models and agents, MCP, channels, knowledge | anything with AI: other extensions ask it |
| `mishka_commerce` | the shop: products, stock, carts, orders | selling; still being built |
| `mishka_cms_migration` | brings a WordPress site into the CMS | imports from another system |
| `mishka_cms_auth_google`, `_github`, `_slack`, `_discord` | one sign-in provider each, as a plugin | the smallest real examples of a plugin |
| **Libraries, usable without the CMS** | | |
| `mishka_installer` | plugins, events and hooks | an extension point |
| `mishka_gervaz` | admin tables and forms as a DSL on Ash resources | a table, a form, a field type, an error a person sees |
| `guarded_struct` | structs with validation, sanitizing and nesting | the shape of an input, an option or an answer |
| `mishka_pay` | payments: Stripe, PayPal, more as plugins | any payment; the model for a package's `mix ci`, `AGENTS.md` and test kit |
| `mishka_slug` | slugs that keep the script of the language | an address made from a title |
| `mishka_chelekom` | UI components for Phoenix and LiveView | a component; also how we write Igniter tasks |

Private repos are not listed here, since this page may stand in a public one.

### Who depends on whom

```
guarded_struct
  ├─ mishka_installer ── mishka_pay
  ├─ mishka_slug
  └─ mishka_chelekom
mishka_gervaz

mishka_cms_core          uses installer, guarded_struct, gervaz, slug; so do most extensions
  ├─ mishka_cms_builder
  ├─ mishka_cms_auth_*
  └─ the extensions      blog, document, automation, migration; commerce also uses pay
        └─ mishka_cms    the host; ships with the builder, blog, document and the sign-ins
```

A dependency points up in this tree, never down: the core knows no extension, and a library knows no CMS. What two extensions
share goes into the core or a library. One extension reaches another as an optional dependency only: through its events, or with
modules that are compiled only when the other one is there. Such optional ones today: automation knows the builder, migration the blog.

## This project

```
mishka_gervaz/
├── AGENTS.md                    the rules, read first; CLAUDE.md, GEMINI.md, .cursorrules only point to it
├── README.md                    what a person gets, how to install
├── GLOSSARY.md                  one word for one idea
├── FRICTION.md  TODO.md         what an agent had to guess; the known gaps
├── CHANGELOG.md  SECURITY.md
├── usage-rules.md, usage-rules/ for who builds on this package (table/, form/, customization/); ships with it
├── dependency-rules.md          for links to the rules of the dependencies; none yet
├── mix.exs  .formatter.exs      plain Hex requirements, the aliases of the Spark tasks; the DSL words written without parentheses
├── documentation/dsls/          the two DSL cheat sheets, written by `mix spark.cheat_sheets`
│
├── lib/mishka_gervaz/
│   ├── resource.ex  domain.ex   the two Ash extensions, `mishka_gervaz do … end`
│   ├── dsl.ex  dsl/             the shared DSL parts and the domain's navigation; entities/menu_group.ex
│   ├── _resource/info/  _domain/info/   what reads a DSL: table.ex and form.ex of each
│   ├── table/                   a table: dsl/, entities/, transformers/, verifiers/, behaviours/,
│   │                            types/ (column, filter, action), templates/, web/ (the LiveComponent)
│   ├── form/                    a form: the same folders, types/field/, and web/
│   │   └── web/                 live.ex, renderer.ex; state.ex, data_loader.ex, events.ex, each with a folder of its parts
│   ├── behaviours/ui_adapter.ex the contract of the look; ui_adapters/: Tailwind (the default), Dynamic, the media gallery's
│   ├── errors.ex  errors/       Splode errors, and the sentence a person gets
│   ├── messages.ex  gettext.ex  the words, and which Gettext backend says them
│   ├── question.ex  toast.ex    the confirm window; the short notes of a page
│   └── _helpers.ex              helpers both halves use; each folder has its own `_helpers.ex`
├── priv/gettext/                the English catalog and its templates, domains mishka_gervaz and errors
├── config/                      only to run the tests of this repo
├── test/
│   ├── mishka_gervaz/           the same paths as lib/; agent_files_test.exs keeps the files for agents true
│   └── support/                 test resources, pages, an endpoint and helpers (agents/testing.md)
│
├── docs/
│   ├── INDEX.md                 every page, start here
│   ├── STRUCTURE.md             this page
│   ├── principles/              how we write Elixir in any project
│   ├── agents/                  how it is done here, one topic a page
│   ├── adr/                     decisions, with their reasons
│   ├── artifacts/  handoffs/    illustrated guides; work passed on
│   └── REVIEW.md  contracts.md  guardrails.md
├── .claude/
│   ├── skills/                  the steps of a job
│   ├── hooks/                   stops commands that lose work
│   └── settings.json            what an agent may do
├── .github/                     CI and release, thin callers of the shared workflows, and small ones of its own
├── .githooks/                   the check before a commit, the notes before a push
└── LICENSES/  REUSE.toml        the licence of each file
```

## Where does it go?

| You have | It goes to |
|---|---|
| a DSL option of a table or a form | its section in `table/dsl/` or `form/dsl/`, or its entity in `entities/`; then the Spark tasks, a reader and `usage-rules/` |
| a value worked out from the DSL as it compiles | a transformer; a mistake to refuse as it compiles: a verifier |
| a kind of column, filter or row action; a kind of field | `table/types/`; `form/types/field/`; and its name in the type registry beside it |
| a control's look | the callback of `behaviours/ui_adapter.ex` and `ui_adapters/tailwind.ex`, never a template |
| the order of a page's parts | `templates/` |
| a click, a key or a submit | `web/events/`, one handler a topic; a read: `web/data_loader/` |
| a sentence a person reads | `MishkaGervaz.Messages` where it is said, then `mix gettext.extract --merge` |
| code one part uses | that folder's `_helpers.ex` |
| code two parts use | the closest folder that holds both; the table of helpers has the details |
| a rule for agents | the page of its topic; one line in `AGENTS.md` only when every task needs it |
| a reason somebody will ask for | a decision in `adr/` |

How a folder with `__` names its module, the rules for helpers, and the trees of the core, the builder and the host: the
`mishka-code-design` skill, `references/structure.md`.
