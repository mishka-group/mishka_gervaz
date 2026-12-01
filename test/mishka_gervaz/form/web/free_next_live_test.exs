defmodule MishkaGervaz.Form.Web.FreeNextLiveTest do
  @moduledoc """
  A `:tabs` form with `navigation :free` and `free_next true`
  (`MishkaGervaz.Test.Web.TourItem` on `MishkaGervaz.Test.Web.TourPageLive`): Next opens the next
  tab and saves nothing, it is gone on the last tab, and Save stands on every tab. A page that
  draws its own buttons in a window's footer, with `submit={:external}`, gets the same Next from
  `MishkaGervaz.Form.Web.Live.next_step/2` and `step_after/2`.
  """
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias MishkaGervaz.Form.Web.Live
  alias MishkaGervaz.Test.Web.{PlanItem, TourItem}

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @form "#tour-form"
  @next ~s|#tour-form [data-role="gervaz-step-next"]|
  @save ~s|#tour-form button[type="submit"]:not([data-role])|

  setup do
    on_exit(fn -> TourItem |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)
  end

  defp open(path) do
    {:ok, view, _html} = live(build_conn(), path)
    render_async(view)
    view
  end

  defp shown_step(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(~s|#{@form} [data-step]:not([hidden])|)
    |> LazyHTML.attribute("data-step")
  end

  describe "the form's own submit row" do
    test "Next opens each next tab, and is gone on the last, with Save on every tab" do
      view = open("/tours")
      assert shown_step(view) == ["basics"]

      for step <- ~w(route notes) do
        assert has_element?(view, @save)
        view |> element(@next) |> render_click()
        assert shown_step(view) == [step]
      end

      refute has_element?(view, @next)
      assert has_element?(view, @save)
      refute has_element?(view, ~s|#{@form} [data-role="gervaz-step-back"]|)
    end

    test "Next keeps what was typed and saves nothing" do
      view = open("/tours")
      view |> form(@form, %{"form" => %{"title" => "Old town"}}) |> render_change()

      view |> element(@next) |> render_click()

      assert Ash.read!(TourItem) == []
      assert has_element?(view, ~s|#{@form} input[name="form[title]"][value="Old town"]|)
    end

    test "the Save of any tab saves" do
      view = open("/tours")
      view |> element(@next) |> render_click()

      view |> form(@form, %{"form" => %{"title" => "Old town"}}) |> render_submit()

      assert [%{title: "Old town"}] = Ash.read!(TourItem)
    end
  end

  describe "a footer bar the page draws" do
    test "Next opens each next tab and is gone on the last; Create saves from there" do
      view = open("/tours/window")
      refute has_element?(view, ~s|#tour-window [data-role="gervaz-form-submit"]|)

      for step <- ~w(route notes) do
        view |> element("#tour-next") |> render_click()
        assert shown_step(view) == [step]
      end

      refute has_element?(view, "#tour-next")

      assert has_element?(
               view,
               ~s|#tour-window [data-role="gervaz-panel-footer"] #tour-create[form="tour-form"]|
             )

      view |> form(@form, %{"form" => %{"title" => "Harbour"}}) |> render_submit()

      assert [%{title: "Harbour"}] = Ash.read!(TourItem)
    end
  end

  describe "step_after/2" do
    test "names the step after the one given, the second for nil, and nil after the last" do
      assert Live.step_after(TourItem, nil) == :route
      assert Live.step_after(TourItem, :route) == :notes
      assert Live.step_after(TourItem, "basics") == :route
      assert Live.step_after(TourItem, :notes) == nil
    end
  end

  test "free tabs without free_next draw no Next" do
    {:ok, view, _html} = live(build_conn(), "/plans")
    render_async(view)

    refute has_element?(view, ~s|#plan-form [data-role="gervaz-step-next"]|)
    assert PlanItem |> MishkaGervaz.Resource.Info.Form.free_next?() == false
    assert MishkaGervaz.Resource.Info.Form.free_next?(TourItem)
  end
end
