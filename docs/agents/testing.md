# Testing

`mix test` starts a PubSub server and `MishkaGervaz.Test.Web.Endpoint` (`test/test_helper.exs`); no test needs a database, a service, a
browser or a device. `MIX_DEBUG=1 mix test` shows the debug log.

| In `test/support/` | For |
|---|---|
| `resources/` | Ash resources on ETS, one for each thing a DSL block can say |
| `web/` | an endpoint, a router and LiveViews that mount a real table or form, for `Phoenix.LiveViewTest` |
| `ets.ex` | `MishkaGervaz.Test.Ets.stop/1` empties a resource's table and returns once it is gone; `Ash.DataLayer.Ets.stop/1` alone does not wait |
| `queries.ex` | `MishkaGervaz.Test.Queries.count/1`: how many queries a render or an event runs |
| `require_authorization.ex` | an action that fails when it is run with no authorization |
| `gettext.ex`, `gettext_other.ex` | a backend that marks what went through it, so a missing translation is seen |

- What a person sees is tested through a mounted page: click, type, submit, then assert on what the page shows.
- LiveViewTest runs no JavaScript. A hook is proved by its markup here, and by hand in a browser (the `verify` skill); say which.


- How a test waits, stays async and is proved: the `mishka-code-design` skill, `references/testing.md`, and `docs/principles/testing.md`.
- `async: true` by default. A test is `async: false` only when it changes something every test sees, and the reason is written at
  the top of the module.
- No network: outside calls go through a stub or a stand-in; live tests are tagged and excluded without their key.
- When a test waits on a message that never comes, watch the running node before guessing: [insider.md](insider.md), or
  [recon.md](recon.md) for one question.

## A feature comes with the tests that help build on it

A test here is not a check of one output after the fact. What a project writes against this library (a UI adapter, a template, a
type) should get a case it can run: one `use` line that runs the whole contract, as `use MishkaPay.ProviderCase` does in Mishka Pay.
There is none here yet; the first one lives in `lib/`, so a project tests with what this suite runs on.

- A public function is tested by what it answers for a good input, a wrong one and none, not by its inner calls.
- A macro or a DSL is tested in a module the test defines: what it makes, and the error a person sees when they write it wrong.
- An error is asserted by its kind and fields, never by its whole text.

## Speed

Run `mix test --slowest 10` on what the change touched. A test over about one second is investigated before the commit: a sleep,
a real call, `async: false` without need, a compile in the test. What made it slow, if it can come back, becomes a `FRICTION.md` row
and then a check.
