defmodule MishkaGervaz.Form.Types.Field.DateTime do
  @moduledoc """
  DateTime picker field type. Accepts both ISO-8601 naive and zoned strings, and the minutes a
  browser's `datetime-local` input sends (`"2024-09-09T22:45"`), which it completes to
  `"2024-09-09T22:45:00"`.

  `min` and `max` bound the times the picker offers and the save takes: days outside them are
  greyed out, and a value outside them gets a field error. A function is read each time, so
  `fn -> DateTime.utc_now() end` is always now; `fn state -> value end` gets the form state, so
  `fn %{mode: :create} -> DateTime.utc_now(); _state -> nil end` bounds only a new record, and
  `nil` is no bound. `ui` `step` sets the minutes between the times
  offered, and `first_day_of_week` the day each week of the calendar starts on.

  The value is in UTC, whatever clock it is shown on. Where the application names a time zone
  (`MishkaGervaz.Clock`), the field shows and takes the time there and says the zone under it.

  ## Example

      field :published_at, :datetime do
        min fn -> DateTime.utc_now() end

        ui do
          label "Publish time"
          step 15
        end
      end

  See `MishkaGervaz.Form.Behaviours.FieldType` and `MishkaGervaz.Form.Types.Field`.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType
  use MishkaGervaz.Messages

  alias MishkaGervaz.Clock

  @impl true
  def render(assigns, _config), do: assigns

  @impl true
  def validate(value, config) when is_binary(value) and value != "" do
    value = with_seconds(value)

    case naive(value) do
      {:ok, at} -> within(value, at, config, :datetime)
      :error -> {:error, dgettext_noop("errors", "must be a valid date and time")}
    end
  end

  def validate(%Elixir.DateTime{} = value, config),
    do: within(value, utc(value), config, :datetime)

  def validate(%NaiveDateTime{} = value, config), do: within(value, value, config, :datetime)

  def validate(value, _config), do: {:ok, value}

  @impl true
  def parse_params(value, _config) when is_binary(value), do: with_seconds(value)
  def parse_params(value, _config), do: value

  @impl true
  def sanitize(value, _config) when is_binary(value), do: value |> String.trim() |> with_seconds()
  def sanitize(value, _config), do: value

  defp with_seconds(
         <<_date::binary-size(10), sep, _hour::binary-size(2), ?:, _minute::binary-size(2)>> =
           value
       )
       when sep in [?T, ?\s],
       do: value <> ":00"

  defp with_seconds(value), do: value

  @impl true
  def default_ui, do: %{type: :datetime}

  @doc """
  The day and the time of day a value holds — a `DateTime`, a `NaiveDateTime`, a `Date` or an
  ISO-8601 string — as `{date, {hour, minute}}`; `{nil, {0, 0}}` for a value that is none of them.
  """
  @spec parts(term()) :: {Date.t() | nil, {0..23, 0..59}}
  def parts(%struct{} = value) when struct in [Elixir.DateTime, NaiveDateTime],
    do: {struct.to_date(value), {value.hour, value.minute}}

  def parts(%Date{} = date), do: {date, {0, 0}}

  def parts(value) when is_binary(value) do
    with :error <- naive(with_seconds(String.trim(value))),
         {:ok, date} <- Date.from_iso8601(String.trim(value)) do
      {date, {0, 0}}
    else
      {:ok, %NaiveDateTime{} = at} -> parts(at)
      _none -> {nil, {0, 0}}
    end
  end

  def parts(_value), do: {nil, {0, 0}}

  @doc """
  The day and the time of day a person reads for the value of a `:datetime` field, on the clock of
  the application (`MishkaGervaz.Clock`), as `parts/1` gives them; for a `:date` field the day it holds.
  """
  @spec shown_parts(term(), :date | :datetime) :: {Date.t() | nil, {0..23, 0..59}}
  def shown_parts(value, :date), do: parts(value)

  def shown_parts(%struct{} = value, :datetime) when struct in [Elixir.DateTime, NaiveDateTime],
    do: value |> Clock.shown() |> parts()

  def shown_parts(value, :datetime) when is_binary(value) do
    case value |> String.trim() |> with_seconds() |> naive() do
      {:ok, at} -> at |> Clock.shown() |> parts()
      :error -> parts(value)
    end
  end

  def shown_parts(value, :datetime), do: parts(value)

  @doc """
  The value of a `:datetime` field as a native date and time input takes it,
  `"2024-09-09T22:45:00"`, on the clock of the application; `""` for none.
  """
  @spec shown_value(term()) :: String.t()
  def shown_value(value) do
    case shown_parts(value, :datetime) do
      {nil, _time} -> ""
      {day, time} -> value(day, time, :datetime)
    end
  end

  @doc """
  The value, in UTC, of a time typed on the clock of the application in a native date and time input that
  held `was`: `was` itself when the input still shows it, so its seconds and the second of two equal
  times stay. A text that is no time is returned as it is, for `validate/2` to refuse.
  """
  @spec typed(term(), term()) :: term()
  def typed(at, was) when is_binary(at) do
    with {:ok, wall} <- at |> String.trim() |> with_seconds() |> naive(),
         false <- parts(wall) == shown_parts(was, :datetime) do
      wall |> Clock.moment() |> NaiveDateTime.to_iso8601()
    else
      true -> was
      :error -> at
    end
  end

  def typed(at, _was), do: at

  @doc """
  The value of a `:datetime` field (`"2024-09-09T22:45:00"`) or a `:date` field (`"2024-09-09"`)
  for a day and a time of day.
  """
  @spec value(Date.t(), {0..23, 0..59}, :datetime | :date) :: String.t()
  def value(%Date{} = date, _time, :date), do: Date.to_iso8601(date)

  def value(%Date{} = date, {hour, minute}, :datetime),
    do: date |> NaiveDateTime.new!(Time.new!(hour, minute, 0)) |> NaiveDateTime.to_iso8601()

  @doc """
  The `min` or `max` of a `:date` or `:datetime` field as its input's attribute, `"2024-09-09"` or
  `"2024-09-09T22:45:00"` by `kind`; `nil` when the field sets none. A function is called, so the
  bound is the one of this moment, on the clock the field is read on (`MishkaGervaz.Clock`). A
  `min` time is taken to the start of its minute, the finest the picker offers, and a `Date`
  `max` to the end of its day.
  """
  @spec bound(map(), :min | :max, :date | :datetime) :: String.t() | nil
  def bound(field, side, kind) do
    case {limit(field, side, kind), kind} do
      {nil, _kind} -> nil
      {at, :date} -> written(at, :date)
      {at, :datetime} -> at |> Clock.shown() |> written(:datetime)
    end
  end

  defp written(%NaiveDateTime{} = at, kind),
    do: value(NaiveDateTime.to_date(at), {at.hour, at.minute}, kind)

  @doc """
  The day the `today` of a `:date` or `:datetime` field says it is, `nil` when the field says none.
  A function is called, so it is the day of this moment.
  """
  @spec today(map()) :: Date.t() | nil
  def today(field) do
    case Map.get(field, :today) do
      fun when is_function(fun, 0) -> fun.()
      %Date{} = day -> day
      _none -> nil
    end
  end

  @doc """
  `{:ok, value}` when the time `at` of `value`, in UTC, is within the `min` and `max` of
  `field`, compared by the day for a `:date` field; otherwise the field's error.
  """
  @spec within(term(), NaiveDateTime.t(), map(), :date | :datetime) ::
          {:ok, term()} | {:error, String.t()}
  def within(value, %NaiveDateTime{} = at, field, kind) do
    cond do
      before?(at, limit(field, :min, kind), kind) ->
        {:error, dgettext_noop("errors", "is too early")}

      before?(limit(field, :max, kind), at, kind) ->
        {:error, dgettext_noop("errors", "is too late")}

      true ->
        {:ok, value}
    end
  end

  @doc """
  The value of a `:date` or `:datetime` `field` for a day and a time of day a person picked, as
  `value/3` gives it, moved to the field's `min` or `max` when it falls outside them. The time is
  one of the clock the field is read on, and the value is in UTC (`MishkaGervaz.Clock`).
  """
  @spec clamp(map(), Date.t(), {0..23, 0..59}) :: String.t()
  def clamp(%{type: kind} = field, %Date{} = day, {hour, minute}) do
    at = day |> NaiveDateTime.new!(Time.new!(hour, minute, 0)) |> picked(kind)
    first = limit(field, :min, kind)
    last = limit(field, :max, kind)

    cond do
      before?(at, first, kind) -> written(first, kind)
      before?(last, at, kind) -> written(last, kind)
      true -> written(at, kind)
    end
  end

  defp picked(at, :date), do: at
  defp picked(at, :datetime), do: Clock.moment(at)

  defp before?(_at, nil, _kind), do: false
  defp before?(nil, _at, _kind), do: false

  defp before?(at, other, :date),
    do: Date.before?(NaiveDateTime.to_date(at), NaiveDateTime.to_date(other))

  defp before?(at, other, :datetime), do: NaiveDateTime.before?(at, other)

  defp limit(field, side, kind) do
    case Map.get(field || %{}, side) do
      fun when is_function(fun, 0) -> edge(fun.(), side, kind)
      other -> edge(other, side, kind)
    end
  end

  defp edge(%Date{} = day, :min, kind),
    do: day |> NaiveDateTime.new!(~T[00:00:00]) |> picked(kind)

  defp edge(%Date{} = day, :max, kind),
    do: day |> NaiveDateTime.new!(~T[23:59:59]) |> picked(kind)

  defp edge(%struct{} = at, side, :date) when struct in [Elixir.DateTime, NaiveDateTime],
    do: at |> Clock.shown() |> whole(side)

  defp edge(%struct{} = at, side, :datetime) when struct in [Elixir.DateTime, NaiveDateTime],
    do: at |> utc() |> whole(side)

  defp edge(_none, _side, _kind), do: nil

  defp whole(at, :min), do: %{NaiveDateTime.truncate(at, :second) | second: 0}
  defp whole(at, :max), do: NaiveDateTime.truncate(at, :second)

  defp utc(%NaiveDateTime{} = at), do: at

  defp utc(%Elixir.DateTime{} = at) do
    case Clock.zone() do
      nil -> Elixir.DateTime.to_naive(at)
      _zone -> at |> Elixir.DateTime.shift_zone!("Etc/UTC") |> Elixir.DateTime.to_naive()
    end
  end

  defp naive(text) do
    case NaiveDateTime.from_iso8601(text) do
      {:ok, at} -> {:ok, at}
      {:error, _} -> zoned(text)
    end
  end

  defp zoned(text) do
    case Elixir.DateTime.from_iso8601(text) do
      {:ok, at, _offset} -> {:ok, Elixir.DateTime.to_naive(at)}
      {:error, _} -> :error
    end
  end
end
