# Table → `filters`

The filter inputs, and how each value narrows the query.

```elixir
filters do
  filter :search, :text, fields: [:title, :slug, :excerpt]

  filter :status, :select do
    options [{"Published", :published}, {"Draft", :draft}]
    ui do prompt "All statuses"; label fn -> dgettext("mishka_gervaz", "Status") end end
  end

  filter :site_id, :relation do
    mode :search_multi
    display_field :name
    search_field :name
    min_chars 1
    page_size 15
    restricted true
  end

  filter :created_at, :date_range, source: :inserted_at
end
```

## DSL reference

Generated from the schema, always current:

- Resource — [`mishka_gervaz.table.filters`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-filters) · [`mishka_gervaz.table.filters.filter`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-filters-filter) · [`mishka_gervaz.table.filters.filter.ui`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-filters-filter-ui) · [`mishka_gervaz.table.filters.filter.preload`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-table-filters-filter-preload)

**Types:** `:text` (default) · `:select` · `:boolean` · `:number` · `:date` · `:date_range` ·
`:relation` · `:tabs` · or a module implementing `MishkaGervaz.Table.Behaviours.FilterType`
([../customization/types.md](../customization/types.md)).

`:text` matches part of a value **without case**, and a `%` or `_` in the term is that character —
the term is an `Ash.CiString`, an escaped `ILIKE` on AshPostgres. A relation filter's search matches
the same way. Anything else — a word boundary, a prefix only — is a custom `apply`.

## Options

| Option | Type | Default | Note |
|---|---|---|---|
| `source` | atom | name | DB field when it differs from the filter name |
| `fields` | `[atom]` | — | multi-field search — `:text` only |
| `depends_on` | atom | — | cascade: disabled until the parent has a value |
| `visible` / `restricted` | bool \| `fn state ->` | `true` / `false` | arity **1** |
| `options` | list \| `fn -> list` | — | the function runs **once at mount** |
| `default` | any | — | pre-selected on first load |
| `presets` | `[{label, map}]` | — | ⚠ compiled but not read by any built-in filter type |
| `display_field` | atom \| `fn r ->` \| `fn r, state ->` | — | relation label |
| `search_field` | atom | — | **required** when `display_field` is a function |
| `include_nil` | bool \| string | `false` | |
| `min` / `max` | int | — | `:number` |
| `min_chars` | int | `2` | before search fires |
| `virtual` | bool | `false` | documents intent; the behaviour comes from `resource` + `apply` |
| `resource` | Ash resource | — | where a virtual filter's options come from |
| `load_action` | atom | `:read` | |
| `load` | `fn query, state -> query` | — | scopes the **option list** |
| `apply` | `fn query, value, state -> query` | — | how the value filters the **main query** |
| `mode` | `:static` \| `:load_more` \| `:search` \| `:search_multi` | `:static` | relation loading |
| `page_size` | pos int | `20` | paginated modes |
| `include_all` | bool \| string | `true` | `:tabs` — an All option first; a string names it |
| `counts` | bool \| `fn query -> %{value => n}` | `true` | `:tabs` — the count beside each option |
| `style` | `:tabs` \| `:segments` | `:tabs` | `:tabs` — underlined row, or compact segments |

`ui`: `label` · `placeholder` · `prompt` (`"Select..."`) · `disabled_prompt` · `icon` ·
`debounce` (`300`) · `extra`.

`preload do always/master/tenant end` inside a relation filter loads what `display_field` reads.

## Whole days: `:date` and `:date_range`

A filter over a `Date` compares dates. Over a field that holds a moment (`:utc_datetime_usec`, `inserted_at`), a day is
the whole of it, midnight to midnight, on the clock the application names (`config :mishka_gervaz, :time_zone`,
[../../usage-rules.md](../../usage-rules.md)), in UTC when it names none.

## Tabs with counts: `:tabs`

A status list's tabs ("All 120 · Paid 98 · Refunded 12 · Failed 10") are a filter of the table,
not markup the page draws beside it:

```elixir
filter :status, :tabs do
  options [{"Paid", "paid"}, {"Refunded", "refunded"}, {"Failed", "failed"}]  # or the attribute's one_of
  include_all "All orders"                 # false: no All option
  style :segments                          # :tabs (default) is a row of its own above the toolbar
end
```

Each option is a radio input in the table's filter form, so choosing one filters like a `:select`,
syncs to the URL (`filter_status=paid`), and reads as one group named by the filter's label. A
`:tabs` filter draws no active-filter chip — the chosen tab shows it.

**Counts are lazy.** They are read in a task of their own after each load that starts the list,
and after each burst of realtime changes, so rows draw first and the counts follow (each option
shows a placeholder meanwhile). They count under the table's other filters, search, view,
`path_params`, `on_load` and tenant, but **not** the filter's own value — each tab says how many
rows choosing it shows. By default one `Ash.aggregate/3` call counts every option (one count per
option, filtered as the filter filters), which AshPostgres reads in one query; a data layer that
cannot falls back to an `Ash.count` per option. A resource that gives its own aggregate counts them:

```elixir
filter :status, :tabs do
  counts fn query -> MyApp.Orders.counts_by_status(query) end   # %{"paid" => 98, :all => 120}
end
```

`""` or `:all` keys the All option. `counts false` draws none. The counts land in
`state.filter_counts` (`DataLoader.count_filters/1`, `load_filter_counts/1`).

**Another look.** The UI adapter draws the filter with `filter_tabs/1`, so chips are an adapter's
override: [../customization/ui-adapters.md](../customization/ui-adapters.md), "Tabs as chips".

## Cascading filters

`depends_on` disables the child until the parent has a value; the child's `load` reads that value
off `state.filter_values`:

```elixir
filter :media_category_id, :relation do
  display_field &if &2.master_user?, do: "#{&1.name} - #{&1.site.name}", else: &1.name
  search_field :name
  mode :search
  depends_on :site_id

  preload do always [:site] end

  load fn query, state ->
    site_id =
      if state.master_user?,
        do: Map.get(state.filter_values, :site_id),
        else: Map.get(state.current_user || %{}, :site_id)

    if site_id, do: Ash.Query.filter(query, site_id == ^site_id), else: query
  end

  ui do disabled_prompt fn -> dgettext("mishka_gervaz", "Select Site first") end end
end
```

## Virtual filters

A filter with no DB column of its own — it names its target `resource` and says how the chosen
value narrows the main query. The `virtual true` flag itself is advisory: what makes it work is
`resource` (where options come from) and `apply` (what picking one does). Without `apply` the
query builder falls back to filtering on `source`, which for a virtual filter does not exist.

```elixir
filter :collection_id, :relation do
  virtual true
  resource MyApp.Blog.Collection
  mode :search
  display_field :name
  search_field :name

  apply fn query, value, context ->
    rel = if context.master_user?, do: "master_collections", else: "tenant_collections"
    Ash.Query.filter_input(query, %{rel => %{"id" => %{"in" => List.wrap(value)}}})
  end
end
```

## Which knob does what — compared

| Option | Acts on | Receives | Returns | Reach for it when |
|---|---|---|---|---|
| `source` | the **main query** | — | — | the DB field is named differently from the filter |
| `fields` | the **main query** | — | — | one `:text` box should search several columns |
| `options` | the **input** | — | `[{label, value}]` | a fixed or computed choice list |
| `load` | the **option list** | `query, state` | `query` | the choices must be scoped (by site, by parent filter) |
| `apply` | the **main query** | `query, value, state` | `query` | the value does not map to a plain equality |
| `display_field` | the **option label** | `record`, or `record, state` | string | the label is composed, or differs by role |
| `preload` | the option **records** | — | — | `display_field` reads a relationship |

Read it as two halves: `options` / `load` / `display_field` / `preload` decide **what the reader
can pick**; `source` / `fields` / `apply` decide **what picking it does**.

`mode` is a third axis — it decides *how the options arrive*: `:static` loads all of them once,
as the reader, when the table's state is built (a filter with `depends_on` has none then),
`:load_more` pages, `:search` / `:search_multi` query as the reader types. `min_chars` and
`page_size` only matter for the paginated modes.

A `:relation` filter that declares `options` has no resource behind it: the list is loaded whole,
searched in memory by label or value, and its values are strings. That is the searchable
multi-select for a list the database does not hold as rows:

```elixir
filter :language, :relation do
  mode :search_multi
  min_chars 1
  options fn -> MyApp.Languages.options() end   # [{"EN", "en"}, {"AR", "ar"}]
end
```

## Rules the compiler enforces

- A `filters do … end` block must define at least one filter.
- `depends_on` must name a filter declared in the same table.
- A `:relation` filter in `:static` mode loads **all** options — the target's read action must not
  require pagination.
- A function `display_field` must be paired with `search_field` (there is no field to search on
  otherwise).

## TODO
- [ ] Function `display_field` paired with `search_field`
- [ ] `virtual true` paired with `resource` and `apply`
- [ ] `depends_on` names a real filter, and the child's `load` reads it from `state.filter_values`
- [ ] `:static` relation targets have non-required pagination — or use `:search` / `:load_more`
- [ ] `options fn` is cheap; it runs on every mount
- [ ] `visible` / `restricted` functions have arity **1**

**Schema:** `MishkaGervaz.Table.Entities.Filter`, `.Filter.Ui`, `.Filter.Preload` ·
**Verifier:** `Table.Verifiers.ValidateFilters` · **Types:** `MishkaGervaz.Table.Types.Filter`
