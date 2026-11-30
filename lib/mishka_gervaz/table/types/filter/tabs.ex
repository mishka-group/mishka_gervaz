defmodule MishkaGervaz.Table.Types.Filter.Tabs do
  @moduledoc """
  Tabs filter type: one tab, or segment, per option, each with the count of rows behind it, so a
  list's status tabs are part of the table's own filters.

  The options are drawn as a group of radio inputs in the table's filter form, so choosing one
  filters the table as a select does, the arrow keys move between them, and a screen reader reads
  them as one group named by the filter's label. An All option comes first unless `include_all
  false`; it takes the filter off.

  ## Example

      filter :status, :tabs do
        options [{"Paid", "paid"}, {"Refunded", "refunded"}, {"Failed", "failed"}]
        include_all "All orders"
        style :segments
      end

  An attribute with a `one_of` constraint gives its values as options when none are set.

  ## Counts

  The counts are read after each load of the table, and after each burst of realtime changes, in
  a task of their own, so the rows draw first and the counts follow
  (`MishkaGervaz.Table.Web.DataLoader.count_filters/1`). They are read under the table's other
  filters, search, view, `path_params`, `on_load` hook and tenant, not this filter's own value, so
  each tab says how many rows choosing it shows. By default one `Ash.aggregate/3` call counts
  every option, one count per option with the option's filter, which a data layer such as
  AshPostgres reads in one query. A resource that gives its own aggregate counts them with
  `counts fn query -> %{value => count} end`; `counts false` draws none.

  See `MishkaGervaz.Table.Types.Filter` (registry),
  `MishkaGervaz.Table.Behaviours.FilterType`, and
  `MishkaGervaz.Table.Entities.Filter`.
  """

  @behaviour MishkaGervaz.Table.Behaviours.FilterType
  use Phoenix.Component
  use MishkaGervaz.Messages

  import MishkaGervaz.Helpers, only: [normalize_options: 1, translate_text: 1]

  @doc """
  The filter's options as `{label, value}` with the value as text, the All option first as
  `{label, ""}` unless the filter's `include_all` is `false`.
  """
  @spec options(map()) :: [{String.t(), String.t()}]
  def options(filter) do
    own = normalize_options(filter[:options] || [])

    case Map.get(filter, :include_all, true) do
      false -> own
      true -> [{dgettext("mishka_gervaz", "All"), ""} | own]
      label when is_binary(label) -> [{label, ""} | own]
    end
  end

  @doc """
  Draws the options as a group of radio inputs named after the filter, the checked one the
  current `value`, each with its count from the filter's `:option_counts` (a map by the option's
  value as text, `""` for All). While `:option_counts` is `nil` and the filter counts (its
  `counts` is not `false`), each option shows a small placeholder instead and the group is marked
  `aria-busy`. The group's id is the filter's `input_id` (its name when none), each option's that
  id with its place; `:label` names the group for a screen reader.
  """
  @impl true
  @spec render_input(map(), term(), module()) :: Phoenix.LiveView.Rendered.t()
  def render_input(filter, value, _ui) do
    id = to_string(filter[:input_id] || filter.name)
    counts = filter[:option_counts]
    style = filter[:style] || :tabs

    assigns = %{
      __changed__: nil,
      id: id,
      name: filter.name,
      checked: if(is_nil(value), do: "", else: to_string(value)),
      options:
        Enum.with_index(options(filter), fn {label, value}, index ->
          {translate_text(label), value, index}
        end),
      counts: counts || %{},
      counting?: is_nil(counts) and Map.get(filter, :counts, true) != false,
      label: filter[:label] || translate_text(Phoenix.Naming.humanize(filter.name)),
      style: style
    }

    ~H"""
    <fieldset
      id={@id}
      data-role="gervaz-tabs-filter"
      data-style={@style}
      aria-busy={@counting? && "true"}
      class={group_class(@style)}
    >
      <legend class="sr-only">{@label}</legend>
      <label
        :for={{label, value, index} <- @options}
        id={"#{@id}-#{index}"}
        data-role="gervaz-tabs-option"
        class={option_class(@style)}
      >
        <input
          type="radio"
          name={@name}
          value={value}
          checked={value == @checked}
          class="sr-only"
        />
        <span>{label}</span>
        <span
          :if={is_integer(@counts[value])}
          data-role="gervaz-filter-count"
          class="rounded-full bg-[#f1f0ec] px-1.5 text-[10.5px] font-semibold tabular-nums text-[#8a877f]"
        >
          {@counts[value]}
        </span>
        <span
          :if={@counting?}
          aria-hidden="true"
          data-role="gervaz-filter-count-loading"
          class="h-[14px] w-4 animate-pulse rounded-full bg-[#f1f0ec]"
        />
      </label>
    </fieldset>
    """
  end

  defp group_class(:segments),
    do:
      "m-0 inline-flex min-w-0 flex-wrap items-center gap-[3px] rounded-[11px] border border-[#ecebe6] bg-[#f6f5f2] p-[3px]"

  defp group_class(_tabs),
    do: "m-0 flex min-w-0 flex-wrap items-end gap-1 border-0 border-b border-[#ecebe6] p-0"

  defp option_class(:segments),
    do:
      "inline-flex h-[34px] cursor-pointer items-center gap-1.5 rounded-[8px] px-3 text-[12px] font-semibold text-[#8a877f] transition-colors hover:text-[#3a382f] has-checked:bg-white has-checked:text-[#3a382f] has-checked:shadow-[0_1px_2px_rgba(30,28,24,0.08)] has-focus-visible:ring-2 has-focus-visible:ring-[#c3c1f0]"

  defp option_class(_tabs),
    do:
      "-mb-px inline-flex cursor-pointer items-center gap-1.5 border-b-2 border-transparent px-3 py-2 text-[12.5px] font-semibold text-[#8a877f] transition-colors hover:text-[#3a382f] has-checked:border-[#5b57d6] has-checked:text-[#3a382f] has-focus-visible:ring-2 has-focus-visible:ring-[#c3c1f0]"

  @impl true
  @spec parse_value(term(), map()) :: term()
  def parse_value(nil, _filter), do: nil
  def parse_value("", _filter), do: nil
  def parse_value(value, _filter), do: value

  @impl true
  @spec build_query(Ash.Query.t(), atom(), term(), map()) :: Ash.Query.t()
  def build_query(query, field, value, _filter \\ %{})

  def build_query(query, field, value, _filter) when value not in [nil, ""],
    do: Ash.Query.filter_input(query, %{field => %{eq: value}})

  def build_query(query, _field, _value, _filter), do: query
end
