defmodule MishkaGervaz.Table.Types.Filter.Tabs do
  @moduledoc """
  Tabs filter type: one tab, or segment, per option, each with the count of rows behind it, so a
  list's status tabs are part of the table's own filters.

  The UI adapter draws it (`filter_tabs/1`), so an extension gives its tabs a look of their own, such
  as chips, with an adapter of its own. By default the options are drawn as a group of radio inputs in
  the table's filter form, so choosing one filters the table as a select does, the arrow keys move
  between them, and a screen reader reads them as one group named by the filter's label. An All
  option comes first unless `include_all false`; it takes the filter off.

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
  use MishkaGervaz.Messages

  import MishkaGervaz.Helpers, only: [normalize_options: 1, translate_text: 1]

  alias Phoenix.LiveView.JS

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
  Draws the filter with the UI adapter's `filter_tabs/1`, given:

    * `:id` - the filter's `input_id`, its name when none; `:name` - the filter's name
    * `:label` - names the group for a screen reader
    * `:style` - `:tabs` or `:segments`
    * `:value` - the picked option's value as text, `""` while none is
    * `:counting?` - whether the counts are still being read: the filter counts (its `counts` is not
      `false`) and its `:option_counts` is `nil`
    * `:options` - one map per option, the All option first with the value `""`:
      * `:id` - the group's id with the option's place
      * `:label`, `:value` - its words, translated, and its value as text
      * `:count` - the rows behind it, from the filter's `:option_counts` (a map by the option's
        value as text); `nil` when there is none
      * `:picked?` - whether it is the current `value`
      * `:on_press` - the `Phoenix.LiveView.JS` that picks it with the table's `set_filter` event,
        sent to the filter's `:target`; on the picked option it takes the filter off

  The adapter draws a control named `:name` that holds the value, as the table's filter form reads
  every filter from its inputs: radio inputs, or buttons with `:on_press` and one hidden input.
  """
  @impl true
  @spec render_input(map(), term(), module()) :: Phoenix.LiveView.Rendered.t()
  def render_input(filter, value, ui) do
    id = to_string(filter[:input_id] || filter.name)
    counts = filter[:option_counts]
    picked = if is_nil(value), do: "", else: to_string(value)

    ui.filter_tabs(%{
      __changed__: nil,
      id: id,
      name: filter.name,
      label: filter[:label] || translate_text(Phoenix.Naming.humanize(filter.name)),
      style: filter[:style] || :tabs,
      value: picked,
      counting?: is_nil(counts) and Map.get(filter, :counts, true) != false,
      options:
        filter
        |> options()
        |> Enum.with_index(&option(&1, "#{id}-#{&2}", filter, counts || %{}, picked))
    })
  end

  defp option({label, value}, id, filter, counts, picked) do
    %{
      id: id,
      label: translate_text(label),
      value: value,
      count: if(is_integer(counts[value]), do: counts[value]),
      picked?: value == picked,
      on_press: press(filter, if(value == picked, do: "", else: value))
    }
  end

  defp press(%{target: target} = filter, value) when not is_nil(target),
    do: JS.push("set_filter", value: %{name: filter.name, value: value}, target: target)

  defp press(filter, value),
    do: JS.push("set_filter", value: %{name: filter.name, value: value})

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
