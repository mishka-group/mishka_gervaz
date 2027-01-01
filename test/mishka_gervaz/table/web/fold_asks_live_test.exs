# SPDX-FileCopyrightText: 2027 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Table.Web.FoldAsksLiveTest do
  @moduledoc """
  An unfolded row that holds a form, driven the way a reader drives it on
  `MishkaGervaz.Test.Web.FoldPageLive`.

  With nothing typed a caret and Close fold the row at once. While a form in it holds changes they ask
  "Discard your changes?": Keep editing leaves the row with the text, Discard does what was pressed and
  the page hears that the form holds no change. A page that pushes the event itself is not asked.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Test.Web.FoldItem

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @window "#folds-question"
  @close ~s|#folds [phx-click="close_expanded"]|

  setup do
    on_exit(fn -> MishkaGervaz.Test.Ets.stop(FoldItem) end)

    %{
      lamp: Ash.create!(FoldItem, %{title: "Lamp"}),
      rug: Ash.create!(FoldItem, %{title: "Rug"})
    }
  end

  defp open(row, path \\ "/folds") do
    {:ok, view, _html} = live(build_conn(), path)
    render_async(view)
    press(view, row)
    assert unfolded?(view, row)
    view
  end

  defp press(view, %{id: id}),
    do: press(view, ~s|#folds [phx-click="expand_row"][phx-value-id="#{id}"]|)

  defp press(view, selector) do
    view |> element(selector) |> render_click()
    settle(view)
  end

  # The press and the forms answer in messages to the page itself, and the forms read their records.
  defp settle(view) do
    render(view)
    render_async(view)
  end

  defp type(view, form, title) do
    view |> element("##{form}-form") |> render_change(%{"form" => %{"title" => title}})
  end

  defp unfolded?(view, %{id: id}),
    do: has_element?(view, "#folds_fold_items-#{id} #row-forms")

  defp typed?(view, form, title),
    do: has_element?(view, ~s|##{form}-form input[value="#{title}"]|)

  defp keep_editing(view), do: press(view, ~s|#{@window} [data-role="gervaz-question-cancel"]|)

  defp discard(view) do
    view |> form("#{@window}-dialog") |> render_submit()
    settle(view)
  end

  describe "with nothing typed" do
    test "the caret, another row's and Close fold the row and ask nothing", %{
      lamp: lamp,
      rug: rug
    } do
      view = open(lamp)

      press(view, rug)
      assert unfolded?(view, rug)
      refute unfolded?(view, lamp)

      press(view, rug)
      refute unfolded?(view, rug)

      press(view, lamp)
      press(view, @close)
      refute unfolded?(view, lamp)
      refute has_element?(view, @window)
    end
  end

  describe "with typed text" do
    test "the open row's caret, another row's and Close ask, and Keep editing keeps the text", %{
      lamp: lamp,
      rug: rug
    } do
      view = open(lamp)
      type(view, "fold-form", "A new lamp")

      for pressed <- [lamp, rug, @close] do
        press(view, pressed)
        assert has_element?(view, "#{@window}-title", "Discard your changes?")

        keep_editing(view)
        refute has_element?(view, @window)
        assert unfolded?(view, lamp)
        assert typed?(view, "fold-form", "A new lamp")
      end
    end

    test "Discard unfolds the other row, and the page hears of no change left", %{
      lamp: lamp,
      rug: rug
    } do
      view = open(lamp)
      type(view, "fold-form", "A new lamp")
      assert has_element?(view, "#dirty", "true")

      press(view, rug)
      discard(view)

      assert unfolded?(view, rug)
      refute unfolded?(view, lamp)
      refute has_element?(view, @window)
      assert has_element?(view, "#dirty", "false")
      assert typed?(view, "fold-form", "Rug")
    end

    test "Discard after Close folds the row, which shows what is saved when unfolded again", %{
      lamp: lamp
    } do
      view = open(lamp)
      type(view, "fold-form", "A new lamp")

      press(view, @close)
      discard(view)
      refute unfolded?(view, lamp)
      assert has_element?(view, "#dirty", "false")

      press(view, lamp)
      assert typed?(view, "fold-form", "Lamp")
    end

    test "a second form of the row is asked about too", %{lamp: lamp} do
      view = open(lamp, "/folds?second=1")
      type(view, "fold-second", "A new lamp")

      press(view, lamp)
      assert has_element?(view, @window)

      discard(view)
      refute unfolded?(view, lamp)
    end

    test "a page that pushes the event itself folds the row at once", %{lamp: lamp} do
      view = open(lamp)
      type(view, "fold-form", "A new lamp")

      view |> with_target("#folds") |> render_click("close_expanded", %{})
      refute unfolded?(view, lamp)
      refute has_element?(view, @window)
    end
  end
end
