# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Table.Web.FilterTabsAdapterLiveTest do
  @moduledoc """
  A `:tabs` filter drawn by the table's UI adapter (`filter_tabs/1`): the chips of
  `MishkaGervaz.Test.Web.ChipAdapter` on `MishkaGervaz.Test.Web.AtticPageLive`'s `/attic/own`, where
  the filter has no All option, so the picked chip takes the filter off.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Types.Filter.Tabs
  alias MishkaGervaz.Table.Web.{DataLoader, State}
  alias MishkaGervaz.Test.Web.{AtticItem, ChipAdapter}

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @await 5_000

  setup_all do
    DataLoader.load_filter_counts(State.init("attic", AtticItem, %{id: "m", site_id: nil}))
    :ok
  end

  setup do
    on_exit(fn -> MishkaGervaz.Test.Ets.stop(AtticItem) end)

    for {title, status} <- [{"lamp", :open}, {"shelf", :open}, {"rug", :done}],
        do: Ash.create!(AtticItem, %{title: title, status: status})

    {:ok, view, _html} = live(build_conn(), "/attic/own")
    settle(view)
    %{view: view}
  end

  defp settle(view) do
    render_async(view, @await)
    render_async(view, @await)
  end

  defp press(view, value) do
    view |> element(~s|[data-role="chips"] [data-value="#{value}"]|) |> render_click()
    settle(view)
  end

  defp picked?(view, value),
    do: has_element?(view, ~s|[data-role="chips"] [data-value="#{value}"][aria-pressed="true"]|)

  defp shown(view) do
    html = render(view)
    for title <- ~w(lamp shelf rug), html =~ title, do: title
  end

  test "draws each option with its count, and none of the stock tabs", %{view: view} do
    assert has_element?(view, ~s|[data-role="chips"][aria-label="Status"]|)
    assert has_element?(view, ~s|[data-role="chips"] [data-value="open"]|, ~r/Open\s+2/)
    assert has_element?(view, ~s|[data-role="chips"] [data-value="done"]|, ~r/Done\s+1/)
    refute has_element?(view, ~s|[data-role="gervaz-tabs-filter"]|)
  end

  test "a press picks the chip, another moves the pick, the same again takes it off", %{
    view: view
  } do
    press(view, "done")
    assert picked?(view, "done")
    assert shown(view) == ["rug"]

    press(view, "open")
    refute picked?(view, "done")
    assert shown(view) == ["lamp", "shelf"]

    press(view, "open")
    refute picked?(view, "open")
    assert shown(view) == ["lamp", "shelf", "rug"]
  end

  test "a search keeps the picked chip", %{view: view} do
    press(view, "open")

    view |> element("#attic form[phx-change='filter']") |> render_change(%{"search" => "sh"})
    settle(view)

    assert picked?(view, "open")
    assert shown(view) == ["shelf"]
  end

  test "says that the counts are being read, and draws none for a filter that counts nothing" do
    filter = %{name: :status, options: [{"Open", "open"}], include_all: "Every one"}

    html = fn extra ->
      filter |> Map.merge(extra) |> Tabs.render_input("open", ChipAdapter) |> rendered_to_string()
    end

    assert html.(%{}) =~ ~r/Every one\s+\.\.\./
    refute html.(%{counts: false}) =~ "..."
    assert html.(%{option_counts: %{"" => 4, "open" => 3}}) =~ ~r/Open\s+3/
  end
end
