# Table → `realtime`

PubSub-driven live updates. An entity — inline (`realtime prefix: "posts"`) or block form.

```elixir
realtime do
  enabled true
  prefix "blog_post"                       # REQUIRED whenever enabled, unless only `also`
  pubsub MyApp.PubSub                      # normally set once on the domain
  visible fn record, user -> is_nil(user.site_id) or record.site_id == user.site_id end
end
```

| Option | Type | Default | Note |
|---|---|---|---|
| `enabled` | bool | `true` | |
| `prefix` | string | — | topic prefix — `"posts"` ⇒ `posts:created`, … |
| `pubsub` | `Phoenix.PubSub` module | — | usually inherited from the domain |
| `visible` | `fn record, user -> boolean` | — | arity **2** — filters incoming updates |
| `also` | entity, repeatable | — | another resource whose notifications read some rows again — below; `slide_in true` reads rows not shown too |

`enabled false` on a resource **beats** `true` on the domain: `false` is an answer, not an absence.

## The page attaches the forwarder once

The component subscribes itself, but broadcasts arrive at the **LiveView** process. Put the
forwarder on the page in `mount/3` and write no `handle_info/2` for table realtime:

```elixir
def mount(_params, _session, socket), do: {:ok, MishkaGervaz.Table.Realtime.attach(socket)}
```

It is an `attach_hook` on `:handle_info` (like `MishkaGervaz.Toast.attach/1`) that hands each
broadcast carrying an Ash notification to every table of the page following its topic — a
`%Phoenix.Socket.Broadcast{}` or `%{topic:, payload:}` by its prefix, a bare
`%Ash.Notifier.Notification{}` by its resource — and stops it there. A message no table follows
goes on to the page's own `handle_info/2`.

**No double placement.** A page that attaches and still forwards by hand never sees the forwarded
broadcasts (they are halted) — delete its forwarding clause. A page that needs them too, for a
count beside the table, attaches with `halt: false` and must **not** `send_update` them to the
tables again: a row handed twice in a burst is read once, but `on_realtime` would run twice. A page
that keeps forwarding by hand does not attach, and can call `MishkaGervaz.Table.Realtime.forward/1`
instead of naming each table:

```elixir
def handle_info(%Phoenix.Socket.Broadcast{} = broadcast, socket) do
  MishkaGervaz.Table.Realtime.forward(broadcast)   # -> ids of the tables it reached
  {:noreply, socket}
end
```

Full integration: [../mounting.md](../mounting.md).

## Rows that show another resource: `also` and `touch/2`

A row that shows something of another resource — a customer's order count, a coupon's uses —
changes when that resource does. Follow it with `also`; `rows` turns each of its notifications into
the ids of the rows to read again (an id, a list, or `nil`):

```elixir
realtime do
  prefix "customer"
  also MyApp.Order, rows: fn notification -> notification.data.customer_id end
  also MyApp.Refund, prefix: "refunds", rows: fn n -> n.data.customer_id end
end
```

The table subscribes to that resource's topics too (`prefix:created|updated|destroyed`, and the
`prefix:<site_id>:…` ones for a user with a site), `prefix` defaulting to the resource's own
`pub_sub` prefix. Its broadcasts reach the table through the same forwarder as its own.

Only rows the table **shows** are read again — an id of a row not shown is ignored, unless
`slide_in true` (below) — through the table's own read, filters, view, `on_load` and tenant:
a row still returned is drawn again in its place, one no longer returned leaves the list, and the
total is counted again. A notification of the table's own resource is handled as before.

### A row the change brings into view: `slide_in true`

A change of the other resource can make a row belong to the view for the first time — a refund on
an order a Refunds table does not list yet. Opt in with `slide_in true` and the ids of rows the
table does not show are read too, in the same one read as the rest of the burst:

```elixir
also MyApp.Refund, rows: fn n -> n.data.order_id end, slide_in: true
```

A row the read returns slides in first, with the highlight of a created row (below), and the total
is counted again; one it does not return (filters, search, view, `on_load`, another site's tenant)
stays out. Rows the table shows are read as without it. Leave it off (the default) for a table
whose rows a followed change only alters, never adds.

A page that knows of a change the table hears nothing of calls the same itself:

```elixir
MishkaGervaz.Table.Web.Live.touch("customers-table", [customer.id])   # ids or records
MishkaGervaz.Table.Web.Live.touch("refunds-table", [order.id], slide_in: true)
```

Touches and notifications of a burst are read together, in one read. Prefer `also`/`touch/2` over
a fake own-resource notification, and over `gervaz_refresh: true`, which reads page 1 afresh and
drops the rows Load more read.

## `visible` keeps other tenants out

Without it a master's broadcast can insert a row a tenant must not see. The predicate runs per
incoming record against the current user.

To take control of an update entirely, use the `on_realtime` hook and return `{:halt, socket}`
([hooks.md](hooks.md)).

## The total follows

After each notification it handles, the table counts its total again with its own read —
filters, search, `path_params`, `on_load`, the archive view's action and the tenant — so
"Showing N", the page count and the empty state follow rows added and removed, and a notification
delivered twice counts once. The count runs as a task, one per burst of notifications; an empty
table counts at once, so its first row arrives with its total. A numbered table left past its last
page loads the last page.

A row that arrives or changes over realtime is read with the same read, filtered to that row, before
it is shown (`DataLoader.rows_in_view/2`): one read, with its preloads, both says whether the row is
in the view and draws it. One that does not match the filters, search or `path_params` is not
inserted, and one edited out of them leaves the list, closing its expanded row if it had one. A
manual read, which cannot be asked about one row, or a read that returns an error, shows every row
as it arrives.

A burst of notifications is read together. The table answers the first with a message to itself,
so the rest of the burst, such as one notification per row of a bulk action, arrives first, and one
read, `max_page_size` rows at a time, places every row of it. While the table loads its rows afresh
— the reload after its own bulk action, a filter, a sort — a burst reads nothing: that load draws
the rows, and the total is counted once it lands.

A row the list already shows is drawn again in its place; a new one goes first. A table with
`keep_loaded_records true` does the same to `state.loaded_records`, so a template drawn from them
shows the change too, and a row that leaves the list leaves them.

Load more reads after the keyset of the last row the list read (`state.after_keyset`) when the read
action allows keyset pagination (see [pagination.md](pagination.md)), so a row that arrives or
leaves anywhere in the list, shown or not, moves no row past it and takes no row from the page. A
row that arrived over realtime and sorts after the rows shown is read again by a later Load more and
drawn once, in its place.

On a read action without keyset, Load more reads after the rows the list shows, so a row that leaves
the list moves no row past it either. A table that keeps no rows holds where it reads from in
`state.next_offset`, one less for each row that leaves. A row that arrives is not counted, since it
may sort after the rows shown, and a row that leaves may not have been shown, so Load more may read
again a row the list shows; it is drawn once, in its place.

A row the view deletes, destroys, restores or destroys for good itself, or one an
`override_row_action` answers `{:ok, :stream_delete, row}` for, leaves `next_offset` or
`state.loaded_records` at once, with realtime on or off. `state.removed_ids` holds its id until its
own realtime removal arrives, which then counts it no second time.

A `:numbered` page that rows leave takes in the rows that come after it, as its new total says they
are there: only the missing ones are read, once after a burst, and drawn under the rows it shows
(`MishkaGervaz.Table.Web.DataLoader.fill_page/1`). `state.freed` counts the places.

Only a table that keeps a count follows: `:numbered`, or any type with `show_total true` (the
default). A `:load_more` / `:infinite` table with `show_total false` changes neither its total nor
its empty state over realtime — use `show_total true` where rows arrive live.

A hook that halts and changes rows itself asks for the same:

```elixir
on_realtime fn notification, socket ->
  {:halt,
   socket
   |> redraw_rows(notification)
   |> MishkaGervaz.Table.Web.DataLoader.refresh_total()}
end
```

## A row that arrives is highlighted

A row the default table template draws after it loaded, by a stream insert, wears a highlight
that fades in a few seconds: a realtime notification's row, and a row action's
`{:ok, :stream_insert, record}`. It is CSS alone, an overlay whose opacity starts at 1 through
Tailwind's `starting:` variant (CSS `@starting-style`, Tailwind v4) and fades as it is first drawn;
no JavaScript. The rows a load reads wear none. Turn it off with
`template_options highlight_arrivals: false`. A custom template asks
`MishkaGervaz.Table.Templates.Shared.arrived?/1`, and marks a row it inserts itself with
`Shared.arrived/1`.

## TODO
- [ ] `prefix` set (compile fails otherwise, unless the table only follows `also` resources)
- [ ] Rows showing another resource follow it with `also`, or the page calls `touch/2`
- [ ] A followed change that can bring a row into the view sets `slide_in true` (or `touch/3` with `slide_in: true`)
- [ ] `pubsub` reachable — set on the domain
- [ ] Resource's Ash `pub_sub` notifier actually broadcasts on that prefix
- [ ] Page attaches `MishkaGervaz.Table.Realtime.attach/2` in `mount/3` (or forwards by hand — not both)
- [ ] `visible` declared for any multitenant resource
- [ ] `enabled false` on tables backed by a data layer with nothing to subscribe to
- [ ] An `on_realtime` that halts and adds or removes rows calls `DataLoader.refresh_total/1`

## DSL reference

Generated from the schema, always current:

- Resource — [`mishka_gervaz.table.realtime`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-realtime)

- Domain — [`mishka_gervaz.table.realtime`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-domain.html#mishka_gervaz-table-realtime)

**Schema:** `MishkaGervaz.Table.Dsl.Realtime`, `MishkaGervaz.Table.Entities.Realtime` ·
**Verifier:** `Table.Verifiers.ValidateSource`
