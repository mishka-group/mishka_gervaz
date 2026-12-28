# Table → `bulk_actions`

What can be done to a selection, and who executes it.

> **Bulk actions are what create the checkboxes.** The built-in templates draw them when
> `presentation.features` includes `:select` (the `:all` default does) **and** at least one bulk
> action is visible in the current archive scope. Declare `row do selectable true end` as well —
> it is what makes `source.actions.get` required — but the actions are the trigger.

```elixir
bulk_actions do
  enabled true

  action :archive, type: :destroy, confirm: "Archive selected posts?"
  action :unarchive, type: :unarchive, confirm: "Restore selected?", visible: :archived

  action :permanent_destroy,
    type: :permanent_destroy,
    confirm: "Permanently delete %{count} records? This cannot be undone.",
    visible: :archived

  action :toggle_featured do
    handler {:master_toggle_featured, :toggle_featured}
    visible :active
    ui do label fn -> dgettext("mishka_gervaz", "Toggle Featured") end; icon "hero-star" end
  end
end
```

| Option | Type | Default | Note |
|---|---|---|---|
| `type` | `:event` \| `:destroy` \| `:update` \| `:unarchive` \| `:permanent_destroy` | — | resolves the handler automatically |
| `action` | atom \| `{master, tenant}` | — | the Ash action for `:update` |
| `handler` | `:parent` \| `fn ids, state -> {:ok, state}` \| atom \| `{master, tenant}` | `:parent` | explicit handler wins over `type` |
| `confirm` | bool \| string \| keyword list | — | `%{count}` becomes the number of rows the action runs on; with select all on a `:load_more` or `:infinite` table with `show_total false`, it stays as written while rows are left to load. A keyword list asks in the question window, below |
| `event` | atom | action name | for `:event` type |
| `payload` | `fn selected_ids -> map` | — | |
| `restricted` | bool | `false` | master-only: not drawn for a site user, and its event does nothing for one |
| `visible` | `:active` \| `:archived` \| **`fn state ->`** | `:active` | arity **1** |

`ui`: `label` · `icon` · `class` · `extra`.

A `visible` function is **no guard**: it only decides what is drawn, and a policy on the resource's
action is the guard. The fixed views, `:active` and `:archived`, are also checked when the event
arrives, so a template that draws a bulk button in both views declares it with a function.

## Handler resolution

- `type` set and `handler` untouched → the handler becomes `{:type, type}` and routes through the
  master/tenant resolver.
- `handler` given one of the built-in type atoms (`:destroy`, `:unarchive`, …) → treated as a
  **type token**, not as an Ash action name, so `type: :destroy` and `handler: :destroy` behave
  identically.
- `handler :parent` (the default with no `type`) → sends `{:bulk_action, name, selected_ids}` to
  the parent LiveView; you execute it there.
- A function handler returns `{:ok, state}` or `{:error, term}`.

`ids` arrives as a list, `:all`, or `{:all_except, list}` — select-all does not enumerate the
whole table.

A built-in bulk action (`type`, or an Ash action as `handler`) runs on the table's own read,
`DataLoader.read_query/1`: its `path_params`, filters, search and `on_load` hook. `:all` is every
row that read finds, never a row the table would not show, such as another site's on a master's
table scoped to one site, and a picked id it does not find is left alone. A function handler that
reads rows itself can start from the same `read_query(state)`.

The bulk bar counts the picked rows that read still finds. A picked row a search or filter hides,
or one realtime moves out of the view, stays picked in `state.selected_ids` and is held in
`state.hidden_ids`: the bar reads "1 selected, 1 hidden by the filters", and `%{count}` in a
`confirm` is the 1. A load that starts the list afresh while rows are picked finds them in one more
read, of their ids only; with no row picked it reads nothing more.

A list with no row has nothing to select: "Select all" goes off, no bar is drawn, and a
`"bulk_action"` with no picked row runs nothing. A template of your own that draws the box over an
empty list shuts it with `disabled={MishkaGervaz.Table.Web.State.nothing_to_select?(@state)}`.

`"toggle_select_page"` ticks the rows the page shows (`state.shown_ids`), or unticks them when all of
them are: for a template whose header box means this page and not, as `"toggle_select_all"` does,
every row the filters find. It is one message, one read of the rows whose tick changed and one run
of `on_select`; the picks of other pages stay. Each row goes through the selection handler's
`toggle_select/2`, so a row your own handler refuses stays as it is.

```heex
<button phx-click="toggle_select_page" phx-target={@myself}>Tick the page</button>
```

After a built-in bulk action, or a function handler that returns `:reload`, the table loads its
first page again. A table with `keep_loaded_records true` takes the rows a destroy, an archive or a
restore removed out of the rows it keeps and reads none, while a kept row stays or no more rows are
left to load; after any other action it loads every page it had loaded, so the rows the reader
loaded stay.

## Messaging the result

Bulk hooks (`on_bulk_action_success` / `on_bulk_action_error`, arity 3) decide whether the core
handler's default flash fires. See [hooks.md](hooks.md).

## Rules the compiler enforces

- A `bulk_actions do … end` block must define at least one action.
- Any bulk action makes `source.actions.get` required; a `:destroy` one makes `destroy` required.

## Asking in the question window

A `confirm` given as a keyword list is asked in the UI adapter's question window, drawn by the
table, instead of the browser's dialog: the same keys as a row action's
([row-actions.md](row-actions.md)), `%{count}` in each string, and a function is given the count
(`nil` when the table cannot tell). The action runs on the rows picked when its window answers.

On one row the window names it: its title is the one the row's own action asks, the row action of
the same `type` (`:destroy`, `:unarchive`, `:permanent_destroy`) or else of the same name, when its
`confirm` is a function of the row. So give the row action `confirm fn row -> … end` and write the
bulk action's `title` for more than one row; every other key stays the bulk action's.

```elixir
action :purge, type: :permanent_destroy,
  confirm: [
    title: "Delete %{count} products for good?",
    body: "Their files and sales history go with them.",
    answer: "DELETE",
    confirm_label: "Delete %{count}"
  ]
```

## TODO
- [ ] `row do selectable true end` declared
- [ ] `visible fn` has arity **1** (unlike row actions)
- [ ] Custom handlers return `{:ok, state}` / `{:error, term}` and cope with `:all` / `{:all_except, ids}`
- [ ] Destructive actions carry `confirm`, using `%{count}`
- [ ] An empty `bulk_actions` block is removed rather than left in

## DSL reference

Generated from the schema, always current:

- Resource — [`mishka_gervaz.table.bulk_actions`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-bulk_actions) · [`mishka_gervaz.table.bulk_actions.action`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-bulk_actions-action) · [`mishka_gervaz.table.bulk_actions.action.ui`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-bulk_actions-action-ui)

**Schema:** `MishkaGervaz.Table.Entities.BulkAction`, `.BulkAction.Ui` ·
**Verifier:** `Table.Verifiers.ValidateBulkActions`
