defmodule MishkaGervaz.Form.Types.Field.Time do
  @moduledoc """
  Time of day field type, for a `:time` attribute or argument: the browser's time input, which
  sends the hours and minutes (`"22:00"`) and is completed here to `"22:00:00"`, the shape a
  `:time` attribute takes. `ui` `step` sets the minutes between the times it offers.

  ## Example

      field :quiet_from, :time do
        default ~T[22:00:00]

        ui do
          label "From"
          step 15
        end
      end

  See `MishkaGervaz.Form.Behaviours.FieldType` and `MishkaGervaz.Form.Types.Field`.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType
  use MishkaGervaz.Messages

  @impl true
  def render(assigns, _config), do: assigns

  @impl true
  def validate(value, _config) when is_binary(value) and value != "" do
    case Elixir.Time.from_iso8601(with_seconds(value)) do
      {:ok, _time} -> {:ok, value}
      {:error, _reason} -> {:error, dgettext_noop("errors", "must be a valid time")}
    end
  end

  def validate(value, _config), do: {:ok, value}

  @impl true
  def parse_params(value, _config) when is_binary(value), do: with_seconds(value)
  def parse_params(value, _config), do: value

  @impl true
  def sanitize(value, _config) when is_binary(value), do: value |> String.trim() |> with_seconds()
  def sanitize(value, _config), do: value

  @impl true
  def default_ui, do: %{type: :time}

  @doc """
  A time the browser sent with its hours and minutes only (`"22:00"`) with its seconds added
  (`"22:00:00"`); any other value as it is.

  ## Examples

      iex> MishkaGervaz.Form.Types.Field.Time.with_seconds("07:30")
      "07:30:00"

      iex> MishkaGervaz.Form.Types.Field.Time.with_seconds("07:30:15")
      "07:30:15"
  """
  @spec with_seconds(term()) :: term()
  def with_seconds(<<_hour::binary-size(2), ?:, _minute::binary-size(2)>> = value),
    do: value <> ":00"

  def with_seconds(value), do: value

  @doc """
  The hours and minutes of a value as the browser's time input shows them (`"22:00"`): a `Time`,
  or a string the input or the form holds; `nil` for nothing.

  ## Examples

      iex> MishkaGervaz.Form.Types.Field.Time.shown(~T[22:00:00])
      "22:00"

      iex> MishkaGervaz.Form.Types.Field.Time.shown("07:30:00")
      "07:30"

      iex> MishkaGervaz.Form.Types.Field.Time.shown(nil)
      nil
  """
  @spec shown(term()) :: String.t() | nil
  def shown(%Elixir.Time{} = time), do: time |> Elixir.Time.to_iso8601() |> binary_part(0, 5)

  def shown(<<hour::binary-size(2), ?:, minute::binary-size(2), _rest::binary>>),
    do: hour <> ":" <> minute

  def shown(value) when value in [nil, ""], do: nil
  def shown(value), do: value
end
