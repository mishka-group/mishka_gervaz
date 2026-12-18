defmodule MishkaGervaz.Table.Entities.Filter do
  @moduledoc """
  Entity struct for table filter configuration.

  See `MishkaGervaz.Table.Dsl.Filters`,
  `MishkaGervaz.Table.Entities.Filter.Ui`,
  `MishkaGervaz.Table.Entities.Filter.Preload`,
  `MishkaGervaz.Table.Entities.FilterGroup`,
  `MishkaGervaz.Table.Types.Filter` (type registry), and
  `MishkaGervaz.Table.Web.State.FilterBuilder`.
  """

  @type filter_type ::
          :text
          | :select
          | :boolean
          | :number
          | :date
          | :date_range
          | :relation
          | :tabs

  @type relation_mode :: :static | :search | :search_multi

  @type t :: %__MODULE__{
          name: atom(),
          type: filter_type(),
          source: atom() | nil,
          fields: [atom()] | nil,
          depends_on: atom() | nil,
          visible: boolean() | (map() -> boolean()),
          restricted: boolean() | (map() -> boolean()),
          options: list() | (-> list()) | (map() -> list()) | nil,
          default: any() | nil,
          presets: list() | nil,
          display_field:
            atom() | (struct() -> String.t()) | (struct(), map() -> String.t()) | nil,
          search_field: atom() | nil,
          include_nil: boolean() | String.t(),
          min: integer() | nil,
          max: integer() | nil,
          min_chars: integer(),
          virtual: boolean(),
          resource: module() | nil,
          load_action: atom(),
          load: (Ash.Query.t(), map() -> Ash.Query.t()) | nil,
          apply: (Ash.Query.t(), any(), map() -> Ash.Query.t()) | nil,
          mode: relation_mode(),
          page_size: pos_integer(),
          include_all: boolean() | String.t(),
          counts: boolean() | (Ash.Query.t() -> map()) | (Ash.Query.t(), map() -> map()),
          style: :tabs | :segments,
          ui: __MODULE__.Ui.t() | nil,
          preload: __MODULE__.Preload.t() | nil,
          type_module: module() | nil,
          __spark_metadata__: map() | nil
        }

  defstruct [
    :name,
    :__identifier__,
    type: :text,
    source: nil,
    fields: nil,
    depends_on: nil,
    visible: true,
    restricted: false,
    options: nil,
    default: nil,
    presets: nil,
    display_field: nil,
    search_field: nil,
    include_nil: false,
    min: nil,
    max: nil,
    min_chars: 2,
    virtual: false,
    resource: nil,
    load_action: :read,
    load: nil,
    apply: nil,
    mode: :static,
    page_size: 20,
    include_all: true,
    counts: true,
    style: :tabs,
    ui: nil,
    preload: nil,
    type_module: nil,
    __spark_metadata__: nil
  ]

  @builtin_filter_types [
    :text,
    :select,
    :boolean,
    :number,
    :date,
    :date_range,
    :relation,
    :tabs
  ]

  @opt_schema [
    name: [
      type: :atom,
      required: true,
      doc: "Filter identifier."
    ],
    type: [
      type:
        {:or,
         [{:in, @builtin_filter_types}, {:behaviour, MishkaGervaz.Table.Behaviours.FilterType}]},
      default: :text,
      doc: """
      Filter type. Can be a built-in type atom or a custom module implementing FilterType behaviour.

      Built-in types: #{Enum.map_join(@builtin_filter_types, ", ", &inspect/1)}

      Custom type example:
          filter :category, type: MyApp.Table.Filters.TreeSelect
      """
    ],
    source: [
      type: :atom,
      doc: "Source field if different from name."
    ],
    fields: [
      type: {:list, :atom},
      doc: "Search fields for :text type."
    ],
    depends_on: [
      type: :atom,
      doc: "Parent filter for cascading."
    ],
    visible: [
      type: {:or, [:boolean, {:fun, 1}]},
      default: true,
      doc: "Visibility."
    ],
    restricted: [
      type: {:or, [:boolean, {:fun, 1}]},
      default: false,
      doc: "Master-only filter. Boolean or `fn user -> boolean`."
    ],
    options: [
      type: {:or, [{:list, :any}, {:fun, 0}, {:fun, 1}]},
      doc: """
      Manual options list, or a function that returns one.

      An option is `{label, value}`, `[label: label, value: value]`, or a bare value that is its
      own label.

      A zero-arity function is resolved once at mount time (page load), useful for dynamic options:

          filter :category, :select do
            options fn -> MyApp.Catalog.category_options() end
          end

      A one-arity function takes the table state, resolved once when the table is mounted, so the
      options can follow who is looking: `state.current_user` (its `site_id` is the site the table
      reads, or `nil` for a master across every site) and `state.master_user?`. A site admin is
      then offered only their own site's values:

          filter :language, :select do
            options fn
              %{current_user: %{site_id: site_id}} when is_binary(site_id) ->
                MyApp.Languages.options(site_id)

              _master_across_sites ->
                MyApp.Languages.options_of_every_site()
            end
          end

      It runs as the table mounts, so read what it needs from a cache rather than querying.
      """
    ],
    default: [
      type: :any,
      doc: "Default value for the filter. Will be pre-selected on initial load."
    ],
    presets: [
      type: {:list, :any},
      doc: "Range presets [{label, map}]."
    ],
    display_field: [
      type: {:or, [:atom, {:fun, 1}, {:fun, 2}]},
      doc: """
      Field or function to display for relationship options.

      Can be:
      - An atom (field name)
      - A 1-arity function receiving the record
      - A 2-arity function receiving (record, state) for conditional display

          display_field :name
          display_field fn r -> "\#{r.name} - \#{r.site.name}" end
          display_field fn r, state ->
            if state.master_user?, do: "\#{r.name} - \#{r.site.name}", else: r.name
          end
      """
    ],
    search_field: [
      type: :atom,
      doc: "Field to search in (combobox/async)."
    ],
    include_nil: [
      type: {:or, [:boolean, :string]},
      default: false,
      doc:
        "Include nil option. A search picker shows it on the first page of the unsearched list, never among a typed search's matches."
    ],
    min: [
      type: :integer,
      doc: "Min value for number type."
    ],
    max: [
      type: :integer,
      doc: "Max value for number type."
    ],
    min_chars: [
      type: :integer,
      default: 2,
      doc: "Min chars before search."
    ],
    virtual: [
      type: :boolean,
      default: false,
      doc: "No database column."
    ],
    resource: [
      type: {:behaviour, Ash.Resource},
      doc: "Resource to load options from (for virtual)."
    ],
    load_action: [
      type: :atom,
      default: :read,
      doc: "Action to load options."
    ],
    load: [
      type: {:fun, 2},
      doc: "Scopes the query that loads a relation filter's options: `fn query, state -> query`."
    ],
    apply: [
      type: {:fun, 3},
      doc: "Custom apply function `fn query, value, assigns -> query`."
    ],
    mode: [
      type: {:in, [:static, :load_more, :search, :search_multi]},
      default: :static,
      doc: """
      Loading mode for relation filters.

      - `:static` - Load all options at once (default, for small datasets)
      - `:load_more` - Initial page with "Load more" button
      - `:search` - Type to search with pagination (single select)
      - `:search_multi` - Type to search with pagination (multi select)
      """
    ],
    page_size: [
      type: :pos_integer,
      default: 20,
      doc: "Number of options per page when using paginated modes."
    ],
    include_all: [
      type: {:or, [:boolean, :string]},
      default: true,
      doc: """
      For a `:tabs` filter: draw an All option first, which takes the filter off. `true` names it
      "All", a string names it with that text, `false` draws none.
      """
    ],
    counts: [
      type: {:or, [:boolean, {:fun, 1}, {:fun, 2}]},
      default: true,
      doc: """
      The count of rows behind each option, read after each load and after each burst of realtime
      changes, under the table's other filters but not this one, so each option says how many rows
      picking it shows. They land in the table state's `filter_counts` under the filter's name.

      For a `:tabs` filter, `true` counts every option in one `Ash.aggregate/3` call (one query on a
      data layer such as AshPostgres) and draws the counts beside the options; `false` counts
      nothing. Any filter, a `:select` too, counts with a function, given the table's read query
      without this filter: `fn query -> %{value => count} end`, or
      `fn query, context -> %{value => count} end` with the context an `apply` function gets
      (`current_user`, `master_user?`, `filter_values`, `path_params`, `archive_status`). `""` (or
      `:all`) keys the count with no option picked. The function may hand other facts of the same
      read under keys of its own, for a page that draws the counts itself (in the `filter_actions`
      or `before_table` slot).
      """
    ],
    style: [
      type: {:in, [:tabs, :segments]},
      default: :tabs,
      doc:
        "For a `:tabs` filter: drawn as underlined `:tabs` on a row of their own, or as compact `:segments`."
    ]
  ]

  @doc false
  def opt_schema, do: @opt_schema

  @doc """
  Transform the filter after DSL compilation.
  """
  def transform(%__MODULE__{} = filter) do
    filter = filter |> maybe_set_source() |> resolve_type_module()

    {:ok, filter}
  end

  def transform(filter), do: {:ok, filter}

  defp maybe_set_source(%{source: nil, name: name} = filter) do
    %{filter | source: name}
  end

  defp maybe_set_source(filter), do: filter

  defp resolve_type_module(%{type: type} = filter) do
    type_module = MishkaGervaz.Table.Types.Filter.get_or_passthrough(type)
    %{filter | type_module: type_module}
  end
end

defmodule MishkaGervaz.Table.Entities.Filter.Ui do
  @moduledoc """
  UI configuration for a filter.
  """

  @type t :: %__MODULE__{
          label: String.t() | (-> String.t()) | nil,
          placeholder: String.t() | nil,
          prompt: String.t(),
          disabled_prompt: String.t() | (-> String.t()) | nil,
          icon: String.t() | nil,
          debounce: integer(),
          extra: map(),
          __spark_metadata__: map() | nil
        }

  defstruct label: nil,
            placeholder: nil,
            prompt: "Select...",
            disabled_prompt: nil,
            icon: nil,
            debounce: 300,
            extra: %{},
            __spark_metadata__: nil

  @opt_schema [
    label: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Filter label. String or `fn -> gettext(...) end` for i18n."
    ],
    placeholder: [
      type: {:or, [:string, {:fun, 0}]},
      doc: "Placeholder text. String or `fn -> gettext(...) end` for i18n."
    ],
    prompt: [
      type: :string,
      default: "Select...",
      doc: "Select prompt."
    ],
    disabled_prompt: [
      type: {:or, [{:fun, 0}, :string]},
      doc:
        "Prompt when disabled. Can be a string or a zero-arity function. If not set, will show 'Select {parent label} first'."
    ],
    icon: [
      type: :string,
      doc: "Icon identifier."
    ],
    debounce: [
      type: :integer,
      default: 300,
      doc: "Debounce in milliseconds."
    ],
    extra: [
      type: :map,
      default: %{},
      doc: "Template-specific options."
    ]
  ]

  @doc false
  def opt_schema, do: @opt_schema

  @doc false
  def transform(ui), do: {:ok, ui}
end

defmodule MishkaGervaz.Table.Entities.Filter.Preload do
  @moduledoc """
  Preload configuration for relation filters.

  Defines which relationships to load for display_field rendering,
  with support for different preloads based on user type.

  ## Example

      filter :media_category_id, :relation do
        display_field fn r -> "\#{r.name} - \#{r.site.name}" end

        preload do
          always [:site]
          tenant [:category]
          master master_category: :category
        end
      end
  """

  @type preload_spec :: atom() | {atom(), atom()} | list()

  @type t :: %__MODULE__{
          always: list(preload_spec()) | nil,
          tenant: list(preload_spec()) | nil,
          master: list(preload_spec()) | nil,
          __spark_metadata__: map() | nil
        }

  defstruct always: nil,
            tenant: nil,
            master: nil,
            __spark_metadata__: nil

  @opt_schema [
    always: [
      type: {:list, :any},
      doc: """
      Relationships to always load, regardless of user type.

      Example: `always [:site, :category]`
      """
    ],
    tenant: [
      type: {:list, :any},
      doc: """
      Relationships to load for tenant users.

      Example: `tenant [:category]`
      """
    ],
    master: [
      type: {:list, :any},
      doc: """
      Relationships to load for master users. Supports renamed relationships.

      Example: `master [:category]` or `master [master_category: :category]`
      """
    ]
  ]

  @doc false
  def opt_schema, do: @opt_schema

  @doc false
  def transform(preload), do: {:ok, preload}
end
