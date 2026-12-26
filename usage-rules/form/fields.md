# Form → `fields`

Every input: its type, validation, access, relation loading and nested shape.

```elixir
fields do
  field_order [:title, :slug, :status]          # unlisted fields go last

  field :title do                                # type omitted ⇒ inferred from the Ash attribute
    required true
    ui do
      label fn -> dgettext("mishka_gervaz", "Title") end
      placeholder "Post title"
      span 2
    end
  end

  field :status do
    options [{dgettext("mishka_gervaz", "Draft"), :draft}, {"Published", :published}]
  end
end
```

## Types

`:text` · `:password` · `:textarea` · `:number` · `:checkbox` · `:toggle` · `:date` · `:datetime` ·
`:range` · `:select` · `:multi_select` · `:combobox` · `:relation` · `:json` · `:nested` ·
`:key_map` · `:key_list` · `:array_of_maps` · `:string_list` · `:file` · `:upload` · `:hidden` ·
`:choice_cards` · `:segmented` · or a module implementing `MishkaGervaz.Form.Behaviours.FieldType`
([../customization/types.md](../customization/types.md)).

Omit `type` and it is inferred from the Ash attribute:

| Ash type | Field type |
|---|---|
| `Ash.Type.String` | `:text` |
| `Ash.Type.Integer` / `Float` / `Decimal` | `:number` |
| `Ash.Type.Boolean` | `:checkbox` |
| `Ash.Type.Date` | `:date` |
| `Ash.Type.DateTime` / `UtcDatetime` / `UtcDatetimeUsec` | `:datetime` |
| `Ash.Type.Map` | `:json` |
| anything else | `:text` |

An attribute with `constraints one_of:` still needs its `options` written out.

`:multi_select` draws one checkbox per option, all named `form[<field>][]`, so a save sends the
ticked values as a list, for an `{:array, :string}` or `{:array, :atom}` attribute or argument.
With nothing ticked it sends an empty list. An option may carry a second line, drawn under its
label, as a choice field's does:

```elixir
field :channels, :multi_select do
  options [
    [label: "Store", value: :store, description: "The public store page"],
    [label: "Email", value: :email, description: "The newsletter"]
  ]
end
```

To pick records of another resource, use a `:relation` field with `mode :search_multi` instead.

## Choice cards and segmented control

`:choice_cards` and `:segmented` hold one of a few values, as a `:select` does, drawn as a radio per
option: a card each, or a segment each of one bar. An option may carry a second line and an icon,
written as a keyword list or a map; `{label, value}` still works:

```elixir
field :kind, :choice_cards do
  options [
    [label: "One-time", value: :one_time, description: "Pay once, keep it", icon: "hero-bolt"],
    [label: "Subscription", value: :subscription, description: "Billed every period"]
  ]
end

field :billing, :segmented do
  options [{"Monthly", :monthly}, {"Yearly", :yearly}]
end
```

An option with `disabled: true` is drawn where it is seen, but its radio cannot be picked, such as
the plan a subscription is already on.

`options` may also be `fn -> list end` or `fn state -> list end`, read on every draw. Labels and
second lines are translated. The UI adapter draws them with `choice_cards/1` and
`segmented_control/1`; see `MishkaGervaz.Helpers.choice_options/1` for the shapes.

## Options

| Option | Type | Default | Note |
|---|---|---|---|
| `source` | atom | field name | attribute when it differs from the field name |
| `required` | bool | `false` | |
| `visible` / `restricted` / `readonly` | bool \| `fn state ->` | `true` / `false` / `false` | arity **1**; `restricted true` is masters only, `restricted fn` decides alone — `true` hides the field and leaves it out of the save for every user |
| `live_errors` | bool | `false` | a new record's form shows this field's own errors as it is typed, once it holds a value, instead of after the first save: a check that helps while typing, such as an IBAN's shape |
| `show_on` | `:create` \| `:update` | — | show only in that mode |
| `default` | any | — | the value a create form starts with; the mount's `defaults` win |
| `depends_on` | atom | — | cascading select; must be a field in this form, of any type that holds one value or a list of choices |
| `marks_dirty` | bool | `true` | `false`: another value here is no change of the form, so Cancel, Discard, a drawer with `confirm_close` and `notify_dirty` ask and say nothing for it. For a choice that only opens other fields, such as the kind of a new record; the value is saved as any other. A page that lets a person change only such fields and leave loses that pick without a word |
| `virtual` | bool | `false` | not a resource attribute |
| `resource` | Ash resource | — | **required** for virtual `:relation` / `:select` |
| `derive_value` | `fn record -> value` | — | how edit mode reads a virtual field off the record |
| `options` | list \| `fn -> list` \| `fn state -> list` | — | function runs at load; `fn state` only on a resource-less `:relation`, a `:key_map` or a `:key_list` |
| `display_field` | atom \| `fn r ->` \| `fn r, state ->` | — | relation label; a `nil` attribute reads as the record's id |
| `search_field` | atom | — | autocomplete field |
| `value_field` | atom | — | store this attribute instead of `:id` |
| `mode` | `:static` \| `:load_more` \| `:search` \| `:search_multi` | `:static` | |
| `page_size` | pos int | `20` | |
| `load_action` | atom \| `{master, tenant}` | — | its pagination must be `required?: false` |
| `load` | `fn query, state -> query` | — | scopes the option list |
| `position` | int \| `:first` \| `:last` \| `{:before, f}` \| `{:after, f}` | — | |
| `include_nil` | bool \| string \| `fn -> string` | `false` | adds a nil option; the string is its label |
| `min` / `max` | int \| float \| `Decimal` \| `Date` \| `DateTime` \| `NaiveDateTime` \| `fn -> value` \| `fn state -> value` | — | `:number` / `:range`, compared as `Decimal`s, so `min Decimal.new("0.50")` bounds a price exactly and a save of `0.49` reads "Price must be 0.50 or more" (a `:number` input is a text input, so a typed `3-1` reaches the form and reads "must be a number", and an input whose value is refused keeps what was typed, "1e5" rather than "100000", while its error stands; a `:range` input carries `min`/`max`); on `:date` / `:datetime` the picker greys out days outside them and the save refuses them (`min fn -> DateTime.utc_now() end` is always now). `fn state ->` gets the form state as `visible` does, so `fn %{mode: :create} -> DateTime.utc_now(); _state -> nil end` bounds only a new record; `nil` is no bound |
| `today` | `Date` \| `fn -> day` \| `fn state -> day` | the day on the application's clock | on `:date` / `:datetime`, the day the calendar marks as today and opens on while it is empty; give it when the form is about a place in another time zone. It bounds nothing: `min` does |
| `min_chars` | int | — | before search fires |
| `auto_fields` | bool | `false` | on `:nested`, auto-detect the sub-fields you did not declare |
| `nested_fields` | list | `[]` | filled by the `nested_field` entities |
| `add_label` / `remove_label` | string \| `fn -> string` | — | repeater buttons |
| `movable` | boolean | `false` | each row of a `:nested` list gets "Move up" and "Move down" buttons (mouse, touch and keyboard); the rows are saved in the order they stand |
| `row_label` | atom \| `fn row ->` \| `fn row, index ->` | — | what each `:key_list` row's head reads in place of its number: a key whose value names the row, or a function of the row (string keys, index from 0); `nil` or blank reads "New" |

## The clock of a `:datetime` field

A `:datetime` field holds, posts and saves **UTC**. It shows and takes UTC too, unless the application names the
time zone its people read, `config :mishka_gervaz, :time_zone, {MyApp.Clock, :zone}` ([../../usage-rules.md](../../usage-rules.md)):
then a time a person types is the time they see, the zone stands in small words under the field, and a
`Date` as `min` or `max` is a day on that clock. Hooks (`on_validate`, `before_save`) still get UTC, so convert nothing
in them. A time that summer time leaves out is taken as the first one after it, and shown so before the save; one
it tells twice is the first of the two. The `:datetime` sub-field of a `:nested` field does the same with the browser's own
input. A custom `ui_adapter` that draws a form's `:datetime` with an input of its own gets the UTC value and `picker`: show
`MishkaGervaz.Form.Types.Field.DateTime.shown_parts/2` of it, and send the `picker_*` events.

## `ui do … end`

`label` · `placeholder` · `description` · `note` · `icon` · `class` · `wrapper_class` · `debounce` ·
`span` · `rows` · `step` · `first_day_of_week` · `autocomplete` · `prefix` · `suffix` ·
`add_label` · `remove_label` · `disabled_prompt` · `empty_text` · `no_match_text` · `extra`. On a
`:datetime` field `step` is the minutes between the times its picker offers; `first_day_of_week`
(`:monday` when not set) is the day a calendar's weeks start on. `empty_text` is the line the open
list of a `:relation` field in `:search`, `:search_multi` or `:load_more` mode reads when it holds
no option, string or `fn -> dgettext(…) end`, "No records found" when not set. `no_match_text` is
the line the same list reads while a typed search matches nothing, `empty_text` when not set, so
`empty_text` can say there is nothing to pick at all ("No categories yet") and
`no_match_text` that the search found nothing ("No category matches").

`prefix` and `suffix` put a unit at the start or end of a `:text`, `:password` or `:number` input,
joined to it as one box and named to a screen reader by `aria-describedby`. The unit is only shown:
what is typed is saved without it. String or `fn -> dgettext(…) end`:

```elixir
field :discount, :number do
  ui do suffix "%" end
end

field :price, :number do
  ui do prefix "USD" end
end
```

The adapter's `text_input/1`, `password_input/1` and `number_input/1` take them as `:prefix` and
`:suffix`.

`description` is help text under any field. `note` is text beside a `:toggle` or `:checkbox`
control, inside its label, so a click on it flips the control; say there what switching it on does:

```elixir
field :listed, :toggle do
  ui do
    label "Listed"
    note "Buyers find it in the store"
    description "Turn it off to keep a draft"
  end
end
```

The adapter's `toggle_input/1` takes it as `:note`, `checkbox/1` as `:label`.

## Relation fields — the pattern that recurs

```elixir
field :tag_ids, :relation do
  virtual true
  resource MyApp.Blog.Tag
  display_field :name
  search_field :name
  mode :search_multi
  depends_on :site_id

  load fn query, state ->
    site_id =
      if state.master_user?,
        do: Map.get(state.field_values, :site_id),
        else: Map.get(state.current_user, :site_id)

    Ash.Query.filter_input(query, %{site_id: site_id})
  end

  derive_value fn record ->
    (Map.get(record, :master_tags) || Map.get(record, :tags) || [])
    |> Enum.map(&to_string(&1.id))
  end
end
```

`load` scopes the **options**; `derive_value` is how edit mode reads the current value off the
loaded record — a virtual field has no attribute to read. A virtual many-relationship needs both.

`value_field` stores a non-primary-key attribute from the chosen record.
`include_nil fn -> dgettext(…) end` adds a labelled "none" option — useful for "auto-generate".

A `:select` and a static `:relation` draw an empty choice ahead of the options: labelled with
`ui placeholder` when it is set, none when the field is `required` or has a `default`, "Select..."
otherwise. It is never "All"; that is the filter wording.

A choice that follows another field but is **not rows of a resource** — the languages of the picked
site — is a `:relation` with no `resource` whose `options` is `fn state -> list end`. It is read again
on every load, a `depends_on` change included, and it loads at init even while the parent is empty or
restricted, so the function decides what that means (a site admin's own site, say):

```elixir
field :language, :relation do
  depends_on :site_id
  mode :search

  options fn state ->
    site_id =
      if state.master_user?,
        do: Map.get(state.field_values, :site_id),
        else: Map.get(state.current_user, :site_id)

    MyApp.Languages.options_for(site_id)   # [{"EN", "en"}, {"AR", "ar"}]
  end
end
```

A picked `include_nil` parent arrives as `"__nil__"`, not `nil`.
The value of a parent that is no relation, such as cards or a select, arrives as the browser posts it, a text
(`"yearly"`, a list of them from a `:multi_select`), or as the record or the `default` holds it (`:yearly`) until it is changed.

When a parent changes — a new pick, a toggle in a multi-select, the same pick again to empty it, a
clear, a combobox choice, or `field_change` — every field that depends on it, directly or down the
chain, is emptied: it leaves `state.field_values` and is set to `nil` in the form's params. A value
picked under the old parent is never saved; a required dependent left empty is refused on save.
Dependents whose parent still has a value, or whose `options` read the state, load their options
again.

A value the mount passed in `defaults` is saved only while its field still holds it in
`state.field_values`. A picker that opened on its default and was then cleared, or emptied because a
field it depends on changed, is saved empty — refused when required — never with the default.

## Key map fields

A `:key_map` field draws one control per declared key over a `:map` column; a `:key_list` repeats
those keys row by row over `{:array, :map}`. A key is `[name:, type:, label:, placeholder:,
options:, required:]`, where `type` is `:text` `:textarea` `:toggle` `:checkbox` `:number`
`:select` `:json` or `:password`, and `required: true` marks its label. A `:password` key is drawn
through the adapter's `password_input` with `autocomplete="off"` and never shows what it holds; left
empty it is dropped, so an edit asks for it again. A `:select` key draws an empty choice that reads
its `placeholder`, or "Choose" when it sets none or one that names one of its own options, so a row
that holds nothing never looks as if a value were chosen.

One form can draw different keys for different openings with `options fn state -> keys end`, read
each time the field is drawn and its params are read. The page opens it with what decides the keys:

```elixir
field :settings, :key_map do
  options fn state -> MyApp.Sources.keys(state.defaults[:source]) end
end

send_update(MishkaGervaz.Form.Web.Live,
  id: "connection-form",
  defaults: %{source: "wordpress"},
  reset: true
)
```

What is typed under a key the function does not name is not saved. See
`MishkaGervaz.Form.Types.Field.KeyMap`.

Each `:key_list` row's head reads its number. `row_label` names a row by what it holds instead, so
a list of amounts reads "USD" and "EUR" rather than "1" and "2":

```elixir
field :amounts, :key_list do
  options [
    [name: :currency, type: :select, options: ~w(USD EUR GBP)],
    [name: :amount, type: :number]
  ]

  row_label :currency
end
```

A key's name reads that key's value; `fn row -> label end` or `fn row, index -> label end` builds
the label, given the row with string keys whether it was posted or read off a saved record, and the
index from 0. A row whose label is `nil` or blank, a row just added say, reads "New" until its key
is chosen. The
label also names the row's group for a screen reader. It is an option of a field of its own; a
`:key_list` sub-field of a `:nested` row numbers its rows.

## Read-only fields

A field is drawn read-only and left out of what the form saves when it declares `readonly`, or when
the action the form saves with — `create` or `update`, master or tenant — neither accepts it nor
takes it as an argument. A `virtual` field is exempt. When `state.form` is not an AshPhoenix form,
only `readonly` decides. Hide such a field with `show_on` or `visible` when it should not be shown
at all.

A pick, toggle, clear, combobox choice or `field_change` sent for a read-only field, or for a
`restricted` field the user is not a master for, changes nothing: the field keeps its value, and so
does every field that depends on it, so what the mount passed in `defaults` for them is still saved.

## Which knob changes a value, and where — compared

Four options touch "the value". They act at different points, and picking the wrong one is the
most common source of a field that looks right and saves wrong.

| Option | Acts | Receives | Returns |
|---|---|---|---|
| `default` | when the **create** form is built | — | any — drawn in the input and saved if left; the mount's `defaults` win |
| `derive_value` | when **edit** loads | `record` | any — the only way a `virtual` field reads its current value |
| `options` | when the input renders | — | `[{label, value}]` |
| `load` | when relation options load | `query, state` | `query` — scopes the choice list |

Read them as a timeline: `default` / `derive_value` fill the field → `options` / `load`
populate the choices → the field type and the UI adapter draw it → the Ash action writes it.

To change a value on the way **in**, use `hooks do before_save end`. To change
how an input **draws**, use a custom field type or the UI adapter.

Two related pairs worth keeping straight:

- **`visible` vs `show_on` vs `restricted`** — `visible` is any predicate, `show_on` is
  "this mode only", `restricted` is "masters only". Use the narrowest that says what you mean.
- **`options` vs `load`** — `options` is a list; `load` scopes an Ash query. A `:relation` field
  uses `load`; a `:select` uses `options`.

## Nested fields

For an embedded resource or a constrained `{:array, :map}` attribute:

```elixir
field :seo_tags, :nested do
  ui do
    label fn -> dgettext("mishka_gervaz", "SEO Tags") end
    add_label fn -> dgettext("mishka_gervaz", "+ Add SEO Tag") end
    remove_label fn -> dgettext("mishka_gervaz", "Remove") end
  end

  nested_field :tag do ui do placeholder "meta, link, script" end end
  nested_field :attrs, :json do … end
  nested_field :content, :textarea do ui do rows 3 end end
end
```

`nested_field` accepts a **narrower** type set: `:text` `:textarea` `:number` `:checkbox` `:date`
`:datetime` `:select` `:hidden` `:toggle` `:range` `:json` — or `nil` for auto-detection.
Options: `name` · `type` · `required` (nil ⇒ inferred from `allow_nil?`) · `visible` · `readonly` ·
`default` · `options` · `position`; `ui`: `label` · `placeholder` · `description` · `class` ·
`rows` · `span` · `extra`.

A `nested_field` outside a `:nested` field fails the build.

## `auto_fields`

```elixir
fields do
  auto_fields do
    except [:id, :archived_at]            # or: only [:name, :status]
    position :end                          # :start | :end
    defaults required: false, visible: true, readonly: false
    ui_defaults do
      boolean_widget :checkbox             # :checkbox | :toggle | :select
      textarea_threshold 255               # a string longer than this becomes a textarea
      number_step 1
      select_prompt "Select..."
      datetime_format :medium
    end
    override :age, type: :range, required: true
    override :bio do ui do label "Biography"; rows 8 end end
  end
end
```

`override`'s `type` accepts the built-ins **except** `:upload`, `:combobox` and `:password` —
declare those as explicit `field`s.

## Rules the compiler enforces

- Every non-`virtual` field name maps to an attribute, relationship, calculation or aggregate.
- `depends_on` names a field declared in the same form.
- A virtual `:relation` / `:select` declares a `resource`.
- `nested_field` appears only inside a `:nested` field.

## TODO
- [ ] Non-virtual field names exist on the resource
- [ ] `virtual true` on `:relation` / `:select` paired with `resource`
- [ ] Virtual many-relations have both `load` and `derive_value`
- [ ] `depends_on` names a field in this form, and `load` reads it from `state.field_values`
- [ ] `nested_field` only inside `:nested`, and only with the narrower type set
- [ ] `show_on` used where a field belongs to one mode only
- [ ] `restricted true` on every master-only field
- [ ] Labels via `fn -> dgettext("mishka_gervaz", "…") end`

## DSL reference

Generated from the schema, always current:

- Resource — [`mishka_gervaz.form.fields`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields) · [`mishka_gervaz.form.fields.field`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-field) · [`mishka_gervaz.form.fields.field.ui`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-field-ui) · [`mishka_gervaz.form.fields.field.preload`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-field-preload) · [`mishka_gervaz.form.fields.field.nested_field`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-field-nested_field) · [`mishka_gervaz.form.fields.field.nested_field.ui`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-field-nested_field-ui) · [`mishka_gervaz.form.fields.auto_fields`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-auto_fields) · [`mishka_gervaz.form.fields.auto_fields.defaults`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-auto_fields-defaults) · [`mishka_gervaz.form.fields.auto_fields.ui_defaults`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-auto_fields-ui_defaults) · [`mishka_gervaz.form.fields.auto_fields.override`](https://hexdocs.pm/mishka_gervaz/dsl-mishkagervaz-resource.html#mishka_gervaz-form-fields-auto_fields-override)

**Schema:** `MishkaGervaz.Form.Entities.Field`, `.Field.Ui`, `.Field.Preload`, `.NestedField`,
`.AutoFields` · **Verifier:** `Form.Verifiers.ValidateFields` ·
**Types:** `MishkaGervaz.Form.Types.Field`
