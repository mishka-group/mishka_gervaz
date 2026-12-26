# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Clock do
  @moduledoc """
  The clock a person reads and types times on. UTC, unless the application names a time zone.

  An application that shows its times in a time zone names a function of no arguments that returns it, so a
  time a person types means the clock they see:

      config :mishka_gervaz, :time_zone, {MyApp.Clock, :zone}
      config :mishka_gervaz, :time_zone_name, {MyApp.Clock, :name}

      defmodule MyApp.Clock do
        def zone, do: Process.get(:time_zone, "Etc/UTC")
        def name(zone), do: zone |> String.split("/") |> List.last()
      end

  The function is called in the process that draws the form, answers its events or builds the
  table's query, so it may answer for the reader (`MishkaGervaz.Messages.carry_process_keys/1`
  takes a key of the process dictionary into the tasks). `:time_zone_name` words the zone for a
  person; left out, it is the IANA name.

  With a time zone that is not UTC:

    * a form's `:datetime` field shows and takes its value on that clock, says the zone under it, and
      holds, posts and saves UTC as before. So does the `:datetime` sub-field of a `:nested` one;
    * the calendar of a `:date` or `:datetime` field marks that clock's today, and a `Date` as `min` or `max`
      is a day on it;
    * a table's `:date_range` filter counts its days on it, from a midnight to the next one, `"Etc/UTC"` included.

  A time the clock leaves out as summer time begins is taken as the first one after it, and one it tells
  twice as the first of the two. With no hook, `"Etc/UTC"`, or a zone nobody knows, every time is in
  UTC. A zone needs a time zone database (`config :elixir, :time_zone_database`).

  How a table writes a moment is the `:date_formatter` hook's (`MishkaGervaz.Helpers.format_date/2`).
  """

  @utc "Etc/UTC"

  @doc "The time zone of the clock, `nil` for UTC."
  @spec zone() :: String.t() | nil
  def zone do
    case Application.get_env(:mishka_gervaz, :time_zone) do
      {module, function} -> module |> apply(function, []) |> known()
      nil -> nil
    end
  end

  defp known(zone) when zone in [nil, @utc, "UTC"], do: nil

  defp known(zone) do
    case DateTime.now(zone) do
      {:ok, _now} -> zone
      {:error, _unknown} -> nil
    end
  end

  @doc "Whether the application names its clock, UTC or another."
  @spec hook?() :: boolean()
  def hook?, do: Application.get_env(:mishka_gervaz, :time_zone) != nil

  @doc "What a person calls the time zone of the clock, `nil` for UTC."
  @spec name() :: String.t() | nil
  def name do
    case {zone(), Application.get_env(:mishka_gervaz, :time_zone_name)} do
      {nil, _hook} -> nil
      {zone, {module, function}} -> apply(module, function, [zone])
      {zone, nil} -> zone
    end
  end

  @doc "The day it is now on the clock."
  @spec today() :: Date.t()
  def today do
    case zone() do
      nil -> Date.utc_today()
      zone -> zone |> DateTime.now!() |> DateTime.to_date()
    end
  end

  @doc """
  What the clock shows at a moment, a `DateTime` or a `NaiveDateTime` in UTC.
  """
  @spec shown(DateTime.t() | NaiveDateTime.t()) :: NaiveDateTime.t()
  def shown(at), do: shown(at, zone())

  defp shown(%NaiveDateTime{} = at, nil), do: at
  defp shown(%NaiveDateTime{} = at, zone), do: at |> DateTime.from_naive!(@utc) |> shown(zone)
  defp shown(%DateTime{} = at, nil), do: DateTime.to_naive(at)
  defp shown(%DateTime{} = at, zone), do: at |> DateTime.shift_zone!(zone) |> DateTime.to_naive()

  @doc """
  The moment, in UTC, the clock shows `wall`: the first one after it for a time the clock leaves
  out, and the first of the two for one it tells twice.
  """
  @spec moment(NaiveDateTime.t()) :: NaiveDateTime.t()
  def moment(%NaiveDateTime{} = wall), do: moment(wall, zone())

  defp moment(wall, nil), do: wall

  defp moment(wall, zone),
    do: wall |> on(zone) |> DateTime.shift_zone!(@utc) |> DateTime.to_naive()

  defp on(wall, zone) do
    case DateTime.from_naive(wall, zone) do
      {:ok, at} -> at
      {:ambiguous, first, _second} -> first
      {:gap, _before, just_after} -> just_after
    end
  end

  @doc "The moment, in UTC, `day` begins on the clock."
  @spec starts_at(Date.t()) :: DateTime.t()
  def starts_at(%Date{} = day),
    do: day |> NaiveDateTime.new!(~T[00:00:00.000000]) |> moment() |> DateTime.from_naive!(@utc)
end
