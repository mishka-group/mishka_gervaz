defmodule MishkaGervaz.Table.Types.Filter.DateRange do
  @moduledoc """
  Date range filter type.

  Renders two date inputs for filtering records within a date range. Either side alone filters
  from or up to its day, and a From after the To is taken the other way round.

  A day of a field that holds a moment is the whole of it, from its midnight to the next one, on the
  clock of the application (`MishkaGervaz.Clock`), UTC unless it names one. A field that holds a
  date is compared by the date.

  ## Example

      filter :created_at, :date_range, source: :inserted_at

      filter :updated_at, :date_range do
        source :updated_at
        ui do label "Last updated" end
      end

  See `MishkaGervaz.Table.Types.Filter` (registry),
  `MishkaGervaz.Table.Behaviours.FilterType`, and
  `MishkaGervaz.Table.Entities.Filter`.
  """

  @behaviour MishkaGervaz.Table.Behaviours.FilterType
  use MishkaGervaz.Messages
  require Ash.Query
  import Ash.Expr

  alias MishkaGervaz.Clock

  @naive [:naive_datetime, :naive_datetime_usec]
  @moments [:utc_datetime, :utc_datetime_usec, :timestamptz, :timestamptz_usec | @naive]

  @doc """
  Draws the pair through the UI adapter's `date_range_container/1`: `<name>_from` and `<name>_to`
  date inputs in the filter style, each labelled "From" and "To" for assistive technology.

  `value` is the filter's current `%{from: _, to: _}`; either side may be missing, and anything
  that is not a map draws both inputs empty. Each input takes the other's day as its `max` or
  `min`, so its calendar greys out the days that would leave the range empty. The filter's
  `ui.extra` is merged into both inputs' assigns, and its `ui.icon` goes on the first.

  The inputs are drawn whole each time the filter's value changes, so a live page shows the value
  the state holds, a reversed range swapped, and each side's new `min` or `max` without a reload.
  Each input's id is the filter's `input_id` (its name when none) with the other side's day, so an
  input whose day a swap changed is drawn anew, since a browser keeps what was typed in the input
  that has focus.
  """
  @impl true
  @spec render_input(map(), term(), module()) :: Phoenix.LiveView.Rendered.t()
  def render_input(filter, value, ui) do
    range = if is_map(value), do: value, else: %{}
    extra = filter[:ui][:extra] || %{}
    from_label = dgettext("mishka_gervaz", "From")
    to_label = dgettext("mishka_gervaz", "To")
    from = format_date(Map.get(range, :from))
    to = format_date(Map.get(range, :to))

    from_input =
      ui.date_input(
        Map.merge(extra, %{
          __changed__: nil,
          id: "#{filter[:input_id] || filter.name}-from-#{to}",
          name: "#{filter.name}_from",
          value: from,
          max: if(to != "", do: to),
          placeholder: from_label,
          aria_label: from_label,
          icon: filter[:ui][:icon],
          search: true,
          variant: :filter
        })
      )

    to_input =
      ui.date_input(
        Map.merge(extra, %{
          __changed__: nil,
          id: "#{filter[:input_id] || filter.name}-to-#{from}",
          name: "#{filter.name}_to",
          value: to,
          min: if(from != "", do: from),
          placeholder: to_label,
          aria_label: to_label,
          search: true,
          variant: :filter
        })
      )

    ui.date_range_container(%{__changed__: nil, from_input: from_input, to_input: to_input})
  end

  @impl true
  @spec parse_value(term(), map()) :: map() | nil
  def parse_value(nil, _filter), do: nil
  def parse_value(%{} = value, filter), do: parse_range(value, filter)
  def parse_value(_, _filter), do: nil

  @spec parse_range(map(), map()) :: map() | nil
  defp parse_range(range, _filter) do
    case {parse_date(Map.get(range, :from)), parse_date(Map.get(range, :to))} do
      {nil, nil} -> nil
      {from, nil} -> %{from: from}
      {nil, to} -> %{to: to}
      {from, to} -> %{from: Enum.min([from, to], Date), to: Enum.max([from, to], Date)}
    end
  end

  @impl true
  @spec build_query(Ash.Query.t(), atom(), term(), map()) :: Ash.Query.t()
  def build_query(query, field, value, _filter \\ %{})

  def build_query(query, field, value, _filter) do
    case moment(query, field) do
      nil ->
        by_date(query, field, value)

      type ->
        query |> from_midnight(field, value[:from], type) |> to_midnight(field, value[:to], type)
    end
  end

  defp from_midnight(query, _field, nil, _type), do: query

  defp from_midnight(query, field, day, type),
    do: Ash.Query.filter(query, ^ref(field) >= ^midnight(day, type))

  defp to_midnight(query, _field, nil, _type), do: query

  defp to_midnight(query, field, day, type),
    do: Ash.Query.filter(query, ^ref(field) < ^midnight(Date.add(day, 1), type))

  defp midnight(day, {type, constraints, stored}) do
    at = Clock.starts_at(day)
    at = if stored in @naive, do: DateTime.to_naive(at), else: at

    case Ash.Type.cast_input(type, at, constraints) do
      {:ok, cast} when not is_nil(cast) -> cast
      _refused -> at
    end
  end

  defp by_date(query, field, %{from: from, to: to}) do
    query
    |> Ash.Query.filter(^ref(field) >= ^from)
    |> Ash.Query.filter(^ref(field) <= ^to)
  end

  defp by_date(query, field, %{from: from}), do: Ash.Query.filter(query, ^ref(field) >= ^from)
  defp by_date(query, field, %{to: to}), do: Ash.Query.filter(query, ^ref(field) <= ^to)
  defp by_date(query, _field, _value), do: query

  @doc "Whether `field` of the query's resource holds a moment, whose day is a whole one, and not a date."
  @spec moment?(Ash.Query.t(), atom()) :: boolean()
  def moment?(query, field), do: moment(query, field) != nil

  defp moment(%{resource: resource}, field) do
    with {type, constraints} <- resource |> Ash.Resource.Info.field(field) |> type(resource),
         stored when stored in @moments <- Ash.Type.storage_type(type, constraints) do
      {type, constraints, stored}
    else
      _no_moment -> nil
    end
  end

  defp type(%Ash.Resource.Aggregate{} = aggregate, resource) do
    case Ash.Query.Aggregate.aggregate_type(resource, aggregate) do
      {:ok, type, constraints} -> {type, constraints}
      _no_type -> nil
    end
  end

  defp type(%{type: type, constraints: constraints}, _resource), do: {type, constraints}
  defp type(_no_value, _resource), do: nil

  @spec parse_date(term()) :: Date.t() | nil
  defp parse_date(nil), do: nil
  defp parse_date(""), do: nil

  defp parse_date(value) when is_binary(value) do
    case Date.from_iso8601(value) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_date(%Date{} = date), do: date
  defp parse_date(_), do: nil

  @spec format_date(term()) :: String.t()
  defp format_date(nil), do: ""
  defp format_date(%Date{} = date), do: Date.to_iso8601(date)
  defp format_date(value) when is_binary(value), do: value
  defp format_date(_), do: ""
end
