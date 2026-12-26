# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Table.Types.Filter.WholeDaysTest do
  @moduledoc """
  A table's `:date` and `:date_range` filters over each type that holds a moment, and over a date: a day is
  the whole of it, to its last second.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.Table.Types.Filter
  alias MishkaGervaz.Test.Resources.MomentRow

  @moments [
    :utc_datetime,
    :utc_datetime_usec,
    :datetime,
    :naive_datetime,
    :naive_datetime_usec,
    :calculated
  ]

  setup do
    rows =
      for {name, at} <- [
            before: ~U[2026-06-30 23:59:59.000000Z],
            first: ~U[2026-07-01 00:00:00.000000Z],
            noon: ~U[2026-07-01 12:00:00.000000Z],
            last: ~U[2026-07-02 23:59:59.000000Z],
            next: ~U[2026-07-03 00:00:00.000000Z]
          ] do
        naive = DateTime.to_naive(at)

        MomentRow
        |> Ash.Changeset.for_create(:create, %{
          name: to_string(name),
          day: DateTime.to_date(at),
          utc_datetime: at,
          utc_datetime_usec: at,
          datetime: at,
          naive_datetime: naive,
          naive_datetime_usec: naive
        })
        |> Ash.create!()
      end

    on_exit(fn -> Enum.each(rows, &Ash.destroy!/1) end)
  end

  defp found(type, field, value) do
    MomentRow
    |> Ash.Query.new()
    |> type.build_query(field, type.parse_value(value, %{}), %{})
    |> Ash.read!()
    |> Enum.map(& &1.name)
    |> Enum.sort()
  end

  for field <- @moments ++ [:day] do
    test "a range over #{field} takes in the whole of its last day" do
      field = unquote(field)

      assert found(Filter.DateRange, field, %{from: "2026-07-01", to: "2026-07-02"}) ==
               ["first", "last", "noon"]

      assert found(Filter.DateRange, field, %{from: "2026-07-02"}) == ["last", "next"]
      assert found(Filter.DateRange, field, %{to: "2026-07-01"}) == ["before", "first", "noon"]
    end

    test "a day over #{field} finds the whole of it" do
      assert found(Filter.Date, unquote(field), "2026-07-01") == ["first", "noon"]
    end
  end
end
