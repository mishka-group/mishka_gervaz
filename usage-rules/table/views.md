# Table → `view`

A named table over the same resource: its own columns, a base filter and, when it sets one, its
own empty state, beside the table's own.
A mount picks it by name; a mount that names none draws the table itself.

```elixir
table do
  identity do
    name :orders
    route "/admin/orders"
  end

  columns do
    column :number
    column :customer
    column :total
  end

  view :refunds do
    filter expr(not is_nil(refunded_at))

    columns do
      default_sort refunded_at: :desc

      column :number
      column :refund_reason
      column :amount_refunded do
        label "Refunded"
      end
    end
  end
end
```

```heex
<.live_component
  module={MishkaGervaz.Table.Web.Live}
  id="refunds-table"
  resource={MyApp.Shop.Order}
  view={:refunds}
  current_user={@current_user}
/>
```

| Option | Type | Note |
|---|---|---|
| `filter` | Ash expression \| keyword list | applied to every read of the view, under the reader's own filters; the reader cannot clear it |
| `columns` | block | `column` entities, `column_order` and `default_sort`, as in the table's [`columns`](columns.md); no `auto_columns` |
| `empty_state` | entity | the options of the table's [`empty_state`](states.md); shown in place of the table's whole, action included, when the view is mounted |
| `show_total` | boolean | unset keeps the table's [`pagination ui show_total`](pagination.md); `false` reads no count for a `:load_more` or `:infinite` table (a `:numbered` one always counts) |

## Its own empty state

A view that needs other words when it has no rows sets its own `empty_state`. It takes the place of
the table's whole: a view that sets only a `message` shows no icon or action of the table's. A view
that sets none shows the table's.

```elixir
empty_state message: "No order matches",
            action_label: "New order",
            action_path: "/admin/orders/new",
            action_icon: "hero-plus"

view :latest do
  empty_state message: "No order yet."

  columns do
    column :number
    column :customer
  end
end
```

## No total where none is shown

A view drawn where its total is never seen, such as a card of the newest rows with its footer
hidden, sets `show_total false` and saves the table's count query. The table keeps its own total.

```elixir
view :latest do
  show_total false

  columns do
    column :number
  end
end
```

## What a view keeps from the table

Everything but its columns, base filter, own empty state and `show_total`: `identity`, `source` (the read
action too), `filters`, `row_actions`, `bulk_actions`, `pagination`, `realtime`, `url_sync`,
`presentation`, and `empty_state` when it sets none. Rows still arrive through the stream, read async, page by page. A view preloads
what its own columns need, not what only the table's columns need.

## Rules

- A view declares at least one column, and its columns follow the table's column rules
  (`static` + `requires`, `sortable` + `sort_field`); `Table.Verifiers.ValidateColumns` checks both.
- `view={:name}` is read **at init only**. A name the resource does not declare raises
  `ArgumentError`.
- Two mounts of one resource on a page need different `id`s; each gets its own stream.

## DSL reference

Generated from the schema, always current:

- Resource — [`mishka_gervaz.table.view`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-view) · [`mishka_gervaz.table.view.columns`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-view-columns) · [`mishka_gervaz.table.view.empty_state`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-view-empty_state)

**Schema:** `MishkaGervaz.Table.Dsl.Views`, `MishkaGervaz.Table.Entities.View` ·
**Runtime:** `MishkaGervaz.Table.Web.State.apply_view/2`, `MishkaGervaz.Resource.Info.Table.view/2`
