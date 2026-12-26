# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Test.Clocks do
  @moduledoc """
  Clocks for the tests of `MishkaGervaz.Clock`: functions its `:time_zone` hook names, and a time zone
  database that knows Berlin through 2026, with both changes of its summer time (29 March, 25 October),
  and Tokyo.

      setup do
        MishkaGervaz.Test.Clocks.tell(:berlin)
      end
  """

  @behaviour Calendar.TimeZoneDatabase

  @doc "Puts the tests' time zone database and the clock `name` in place until the test ends."
  @spec tell(atom()) :: :ok
  def tell(name) do
    database = Calendar.get_time_zone_database()
    Calendar.put_time_zone_database(__MODULE__)
    Application.put_env(:mishka_gervaz, :time_zone, {__MODULE__, name})

    ExUnit.Callbacks.on_exit(fn ->
      Calendar.put_time_zone_database(database)
      Application.delete_env(:mishka_gervaz, :time_zone)
      Application.delete_env(:mishka_gervaz, :time_zone_name)
    end)
  end

  def berlin, do: "Europe/Berlin"
  def tokyo, do: "Asia/Tokyo"
  def utc, do: "Etc/UTC"
  def nowhere, do: "Mars/Olympus"

  @doc "The words of a zone, as the `:time_zone_name` hook gives them."
  def words("Europe/Berlin"), do: "Central European Time, Berlin"

  @winter %{utc_offset: 3600, std_offset: 0, zone_abbr: "CET"}
  @summer %{utc_offset: 3600, std_offset: 3600, zone_abbr: "CEST"}
  @utc %{utc_offset: 0, std_offset: 0, zone_abbr: "UTC"}
  @japan %{utc_offset: 32_400, std_offset: 0, zone_abbr: "JST"}

  @impl true
  def time_zone_period_from_utc_iso_days(at, "Europe/Berlin") do
    utc = naive(at)

    if NaiveDateTime.before?(utc, ~N[2026-03-29 01:00:00]) or
         not NaiveDateTime.before?(utc, ~N[2026-10-25 01:00:00]),
       do: {:ok, @winter},
       else: {:ok, @summer}
  end

  def time_zone_period_from_utc_iso_days(_at, "Asia/Tokyo"), do: {:ok, @japan}
  def time_zone_period_from_utc_iso_days(_at, "Etc/UTC"), do: {:ok, @utc}
  def time_zone_period_from_utc_iso_days(_at, _zone), do: {:error, :time_zone_not_found}

  @impl true
  def time_zone_periods_from_wall_datetime(wall, "Europe/Berlin") do
    cond do
      within?(wall, ~N[2026-03-29 02:00:00], ~N[2026-03-29 03:00:00]) ->
        {:gap, {@winter, ~N[2026-03-29 02:00:00]}, {@summer, ~N[2026-03-29 03:00:00]}}

      within?(wall, ~N[2026-10-25 02:00:00], ~N[2026-10-25 03:00:00]) ->
        {:ambiguous, @summer, @winter}

      within?(wall, ~N[2026-03-29 03:00:00], ~N[2026-10-25 02:00:00]) ->
        {:ok, @summer}

      true ->
        {:ok, @winter}
    end
  end

  def time_zone_periods_from_wall_datetime(_wall, "Asia/Tokyo"), do: {:ok, @japan}
  def time_zone_periods_from_wall_datetime(_wall, "Etc/UTC"), do: {:ok, @utc}
  def time_zone_periods_from_wall_datetime(_wall, _zone), do: {:error, :time_zone_not_found}

  defp within?(wall, from, to),
    do: NaiveDateTime.compare(wall, from) != :lt and NaiveDateTime.compare(wall, to) == :lt

  defp naive(iso_days) do
    {year, month, day, hour, minute, second, microsecond} =
      Calendar.ISO.naive_datetime_from_iso_days(iso_days)

    NaiveDateTime.new!(year, month, day, hour, minute, second, microsecond)
  end
end
