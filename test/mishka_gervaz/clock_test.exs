# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.ClockTest do
  @moduledoc """
  The clock of the application (`MishkaGervaz.Clock`) where a person meets it: a form's calendar and
  its nested rows, driven on a mounted page (`MishkaGervaz.Test.Web.SlotPageLive`), and a table's date
  range.

  `async: false`: the hook and the time zone database are the application's.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Clock
  alias MishkaGervaz.Form.Types.Field.DateTime, as: DateTimeField
  alias MishkaGervaz.Table.Types.Filter.Date, as: DayFilter
  alias MishkaGervaz.Table.Types.Filter.DateRange
  alias MishkaGervaz.Test.Clocks
  alias MishkaGervaz.Test.Web.SlotItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @form "#slot-form"
  @field "#slot-form_starts_at"

  setup do
    on_exit(fn -> SlotItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)
  end

  defp slot!(attrs), do: SlotItem |> Ash.Changeset.for_create(:create, attrs) |> Ash.create!()

  defp open(slot \\ nil) do
    {:ok, view, _html} = live(build_conn(), "/slots" <> ((slot && "?id=" <> slot.id) || ""))
    render_async(view)
    view
  end

  defp day(view, date) do
    if not has_element?(view, "#{@field}-month"), do: view |> element(@field) |> render_click()
    view |> element("#{@field}-day-#{date}") |> render_click()
  end

  defp time(view, part, value) do
    view
    |> element("#{@field}-#{part}")
    |> render_change(%{"_gvz_picker" => %{"starts_at" => %{part => value}}})
  end

  defp save(view, values \\ %{}) do
    view |> form(@form, %{"form" => values}) |> render_submit()
    render_async(view)
  end

  defp starts_at do
    [%{starts_at: at}] = Ash.read!(SlotItem)
    DateTime.truncate(at, :second)
  end

  describe "a date and time field on a clock that is not UTC" do
    setup do: Clocks.tell(:berlin)

    test "shows the stored moment there, says the zone, and keeps the moment when nothing changes" do
      slot = slot!(%{name: "Launch", starts_at: ~U[2026-07-01 08:15:30.000000Z]})
      view = open(slot)

      assert has_element?(view, @field, "1 Jul 2026, 10:15")
      assert has_element?(view, "#{@field}-time-zone", "Europe/Berlin")
      assert has_element?(view, "#{@field}[aria-describedby='slot-form_starts_at-time-zone']")

      save(view, %{"name" => "Launch party"})
      assert %{name: "Launch party"} = Ash.get!(SlotItem, slot.id)
      assert starts_at() == ~U[2026-07-01 08:15:00Z]
    end

    test "takes the time a person picks as the time they see, winter and summer" do
      for {date, stored} <- [
            {"2026-07-01", ~U[2026-07-01 07:30:00Z]},
            {"2026-12-01", ~U[2026-12-01 08:30:00Z]}
          ] do
        slot =
          slot!(%{
            name: "Launch",
            starts_at: DateTime.new!(Date.from_iso8601!(date), ~T[12:00:00])
          })

        view = open(slot)
        view |> element(@field) |> render_click()
        time(view, "hour", "9")
        time(view, "minute", "30")

        assert has_element?(view, @field, "09:30")
        save(view)
        assert starts_at() == stored
        Ash.destroy!(slot)
      end
    end

    test "a pick next to midnight stays on the day that was pressed" do
      view = open(slot!(%{starts_at: ~U[2026-07-10 12:00:00Z]}))
      view |> element(@field) |> render_click()
      time(view, "hour", "0")
      time(view, "minute", "30")
      day(view, "2026-07-02")

      assert has_element?(view, @field, "2 Jul 2026, 00:30")
      save(view)
      assert starts_at() == ~U[2026-07-01 22:30:00Z]
    end

    test "an hour summer time leaves out becomes the next one, and is shown before the save" do
      view = open(slot!(%{starts_at: ~U[2026-03-28 01:30:00Z]}))
      day(view, "2026-03-29")

      assert has_element?(view, @field, "29 Mar 2026, 03:00")
      save(view)
      assert starts_at() == ~U[2026-03-29 01:00:00Z]
    end

    test "an hour told twice is the first, and a stored second one stays when it is not touched" do
      view = open(slot!(%{starts_at: ~U[2026-10-24 00:30:00Z]}))
      day(view, "2026-10-25")
      assert has_element?(view, @field, "25 Oct 2026, 02:30")
      save(view)
      assert starts_at() == ~U[2026-10-25 00:30:00Z]

      SlotItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1)
      view = open(slot!(%{starts_at: ~U[2026-10-25 01:30:00Z]}))
      assert has_element?(view, @field, "25 Oct 2026, 02:30")
      save(view, %{"name" => "Second"})
      assert starts_at() == ~U[2026-10-25 01:30:00Z]
    end

    test "counts its first and last day there" do
      field = %{type: :datetime, min: ~D[2026-07-01], max: ~D[2026-07-01]}

      assert {:ok, _} = DateTimeField.validate("2026-06-30T22:00:00", field)
      assert {:error, _} = DateTimeField.validate("2026-06-30T21:59:00", field)
      assert {:ok, _} = DateTimeField.validate("2026-07-01T21:59:00", field)
      assert {:error, _} = DateTimeField.validate("2026-07-01T22:00:00", field)

      assert DateTimeField.bound(field, :min, :datetime) == "2026-07-01T00:00:00"

      assert DateTimeField.bound(%{max: ~U[2026-07-01 08:15:00Z]}, :max, :datetime) ==
               "2026-07-01T10:15:00"

      assert DateTimeField.clamp(field, ~D[2026-06-01], {5, 0}) == "2026-06-30T22:00:00"
    end

    test "a day field keeps the day, and is bounded by the day of its moments there" do
      view = open(slot!(%{day: ~D[2026-07-01]}))
      assert has_element?(view, "#slot-form_day", "1 Jul 2026")
      refute has_element?(view, "#slot-form_day-time-zone")

      late = %{type: :date, min: ~U[2026-06-30 23:00:00Z]}
      assert DateTimeField.bound(late, :min, :date) == "2026-07-01"
    end

    test "the zone is worded by the application's own function" do
      Application.put_env(:mishka_gervaz, :time_zone_name, {Clocks, :words})
      assert has_element?(open(), "#{@field}-time-zone", "Central European Time, Berlin")
    end
  end

  describe "a time in a nested row" do
    setup do: Clocks.tell(:berlin)

    @opens ~s|input[type="datetime-local"][name="form[windows][0][opens_at]"]|

    test "is shown, typed and saved on the clock" do
      slot = slot!(%{windows: [%{label: "Early", opens_at: ~U[2026-07-01 08:15:30.000000Z]}]})
      view = open(slot)

      assert view |> element(@opens) |> render() =~ ~s(value="2026-07-01T10:15:00")
      assert has_element?(view, ~s|[data-role="gervaz-time-zone"]|, "Europe/Berlin")

      typed = %{"windows" => %{"0" => %{"label" => "Early", "opens_at" => "2026-07-01T09:00"}}}
      view |> form(@form, %{"form" => typed}) |> render_change()
      assert view |> element(@opens) |> render() =~ ~s(value="2026-07-01T09:00:00")

      save(view)
      assert [%{opens_at: at}] = Ash.get!(SlotItem, slot.id).windows
      assert DateTime.compare(at, ~U[2026-07-01 07:00:00Z]) == :eq
    end

    test "keeps its seconds, and the second of two equal times, when only its row changes" do
      for at <- [~U[2026-07-01 08:15:30.123456Z], ~U[2026-10-25 01:30:00.000000Z]] do
        slot = slot!(%{windows: [%{label: "Early", opens_at: at}]})
        view = open(slot)
        change = %{"windows" => %{"0" => %{"label" => "Late"}}}
        view |> form(@form, %{"form" => change}) |> render_change()
        save(view)

        assert [%{label: "Late", opens_at: ^at}] = Ash.get!(SlotItem, slot.id).windows
        Ash.destroy!(slot)
      end
    end

    test "emptied is empty" do
      slot = slot!(%{windows: [%{label: "Early", opens_at: ~U[2026-07-01 08:15:00Z]}]})
      view = open(slot)
      save(view, %{"windows" => %{"0" => %{"opens_at" => ""}}})
      assert [%{opens_at: nil}] = Ash.get!(SlotItem, slot.id).windows
    end
  end

  describe "a date range" do
    setup do
      for at <- [
            ~U[2026-06-30 21:59:59Z],
            ~U[2026-06-30 22:00:00Z],
            ~U[2026-07-01 21:59:59Z],
            ~U[2026-07-01 22:00:00Z]
          ],
          do: slot!(%{name: DateTime.to_iso8601(at), starts_at: at, day: DateTime.to_date(at)})

      :ok
    end

    defp found(field, range) do
      SlotItem
      |> Ash.Query.new()
      |> DateRange.build_query(field, range)
      |> Ash.read!()
      |> Enum.map(& &1.name)
      |> Enum.sort()
    end

    test "counts whole days on the clock" do
      Clocks.tell(:berlin)
      day = ~D[2026-07-01]

      assert found(:starts_at, %{from: day, to: day}) ==
               ["2026-06-30T22:00:00Z", "2026-07-01T21:59:59Z"]

      assert found(:starts_at, %{from: ~D[2026-07-02]}) == ["2026-07-01T22:00:00Z"]
      assert found(:starts_at, %{to: ~D[2026-06-30]}) == ["2026-06-30T21:59:59Z"]
    end

    test "counts whole days in UTC for a clock that says so" do
      Clocks.tell(:utc)
      day = ~D[2026-06-30]

      assert found(:starts_at, %{from: day, to: day}) ==
               ["2026-06-30T21:59:59Z", "2026-06-30T22:00:00Z"]
    end

    test "of a single day is that day on the clock" do
      Clocks.tell(:berlin)

      found =
        SlotItem
        |> Ash.Query.new()
        |> DayFilter.build_query(:starts_at, ~D[2026-07-01])
        |> Ash.read!()

      assert [_, _] = found

      assert Enum.all?(
               found,
               &(DateTime.to_date(DateTime.add(&1.starts_at, 2, :hour)) == ~D[2026-07-01])
             )
    end

    test "reads what a calculation or an aggregate holds, and leaves another field to its dates" do
      Clocks.tell(:berlin)
      query = Ash.Query.new(SlotItem)

      assert DateRange.on_clock?(query, :starts_at)
      assert DateRange.on_clock?(query, :ends_at)
      refute DateRange.on_clock?(query, :day)
      refute DateRange.on_clock?(query, :nowhere)
    end

    test "compares a date by the date" do
      Clocks.tell(:berlin)
      day = ~D[2026-07-01]
      assert [_, _] = found(:day, %{from: day, to: day})
    end
  end

  describe "with no clock named, UTC or a zone nobody knows" do
    test "a time is in UTC and nothing is said" do
      for clock <- [nil, :utc, :nowhere] do
        if clock, do: Clocks.tell(clock)

        slot =
          slot!(%{
            starts_at: ~U[2026-07-01 08:15:00Z],
            windows: [%{opens_at: ~U[2026-07-01 08:15:00Z]}]
          })

        view = open(slot)

        assert has_element?(view, @field, "1 Jul 2026, 08:15")
        refute has_element?(view, ~s|[data-role="gervaz-time-zone"]|)
        refute render(view) =~ "_gvz_utc_"
        assert Clock.zone() == nil
        assert Clock.name() == nil
        assert Clock.today() == Date.utc_today()
        Ash.destroy!(slot)
      end
    end
  end

  test "a time posted beside a key that is no text, or for a field that is not there, does no harm" do
    Clocks.tell(:berlin)
    alias MishkaGervaz.Form.Web.Events.Helpers

    assert Helpers.read_clock(%{"_gvz_utc_opens_at" => "x"}) == %{}

    assert Helpers.read_clock(%{"_gvz_utc_opens_at" => %{}, "opens_at" => "soon"}) ==
             %{"opens_at" => "soon"}

    assert Helpers.read_clock(%{"_gvz_utc_opens_at" => nil, "opens_at" => %{"a" => 1}}) ==
             %{"opens_at" => %{"a" => 1}}
  end
end
