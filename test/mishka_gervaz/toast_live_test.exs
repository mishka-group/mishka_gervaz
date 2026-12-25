defmodule MishkaGervaz.ToastLiveTest do
  @moduledoc """
  `MishkaGervaz.Toast`, driven the way a page uses it (`MishkaGervaz.Test.Web.ToastPageLive` on
  `/toasts`): a toast pushed from the page or sent from a component in it shows in the page's
  toasts, leaves by itself when its time is up, and leaves at once on its Close. Its Undo leaves it
  and hands the page what it stands for. A page keeps at most four.
  """
  use ExUnit.Case, async: true

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @toast ~s|#gervaz-toasts [data-role="gervaz-toast"]|

  defp open do
    {:ok, view, _html} = live(build_conn(), "/toasts")
    view
  end

  defp press(view, id), do: view |> element("##{id}") |> render_click()

  # The page's process takes the messages in its mailbox in order: once it answers this call, every
  # message that reached it before, such as a toast's timer, has been handled, and its redraw sent
  # to the test's client.
  defp handled(view), do: :sys.get_state(view.pid)

  test "a pushed toast shows its sentence in its tone" do
    view = open()

    press(view, "saved")

    assert has_element?(view, ~s|#{@toast}[data-tone="ok"]|, "Saved.")
    assert has_element?(view, ~s|#gervaz-toasts[aria-live="polite"]|)
  end

  test "the toasts' container is the page's one live region, so a toast is read once" do
    view = open()

    press(view, "saved")
    doc = view |> render() |> LazyHTML.from_fragment()

    regions = LazyHTML.query(doc, "[aria-live], [role=status], [role=alert], [role=log]")
    assert regions |> LazyHTML.attribute("id") == ["gervaz-toasts"]
  end

  test "the toasts keep off an open panel's buttons: above a drawer's or a sheet's, beside a window's" do
    view = open()

    [class] =
      view
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#gervaz-toasts")
      |> LazyHTML.attribute("class")

    lifts = String.split(class)

    assert "[body[data-gervaz-panel=drawer]_&]:bottom-[108px]" in lifts
    assert "[body[data-gervaz-panel=sheet]_&]:bottom-[108px]" in lifts
    assert "max-[640px]:[body[data-gervaz-panel=window]_&]:bottom-[108px]" in lifts
    refute "[body[data-gervaz-panel=window]_&]:bottom-[108px]" in lifts

    for word <- ~w(start-6 end-auto items-start),
        do: assert("min-[641px]:[body[data-gervaz-panel=window]_&]:#{word}" in lifts)
  end

  test "leaves by itself when its time is up" do
    view = open()
    :erlang.trace(view.pid, true, [:receive])

    press(view, "brief")
    assert_receive {:trace, _page, :receive, {:gervaz_toast_expire, _id, 0}}
    handled(view)

    refute has_element?(view, @toast)
  end

  test "stays while its time runs" do
    view = open()

    press(view, "saved")
    handled(view)

    assert has_element?(view, @toast, "Saved.")
  end

  test "its Close takes it away" do
    view = open()
    press(view, "saved")

    view |> element(~s|#gervaz-toasts [data-role="gervaz-toast-close"]|) |> render_click()

    refute has_element?(view, @toast)
  end

  test "its Undo takes it away and hands the page what it stands for" do
    view = open()
    press(view, "deleted")

    assert has_element?(view, ~s|#{@toast}[data-tone="info"]|, "Item deleted.")

    view |> element(~s|#gervaz-toasts [data-role="gervaz-toast-undo"]|) |> render_click()

    refute has_element?(view, @toast)
    assert has_element?(view, "#undone", "item-42")
  end

  test "a toast with an Undo stays longer than one with a link, and a plain one the shortest" do
    times =
      for opts <- [[], [href: "/exports/1.csv"], [undo: :it], [undo: :it, ms: 50]] do
        %{assigns: %{gervaz_toasts: [%{ms: ms}]}} =
          MishkaGervaz.Toast.push(%Phoenix.LiveView.Socket{}, :info, "Item deleted.", opts)

        ms
      end

    assert times == [5_000, 8_000, 20_000, 50]
  end

  test "F8 brings the keyboard to the toasts, and the region says so" do
    view = open()

    assert has_element?(
             view,
             ~s|#gervaz-toasts[role=region][aria-label="Notifications"][aria-keyshortcuts="F8"]|
           )

    assert view |> element(~s|#gervaz-toasts[phx-key="F8"]|) |> render() =~ "focus_first"
  end

  test "carries a link" do
    view = open()

    press(view, "exported")

    assert has_element?(
             view,
             ~s|#{@toast} [data-role="gervaz-toast-link"][href="/exports/1.csv"]|,
             "Download"
           )
  end

  test "a toast with an Undo takes the place of an earlier one with an Undo, so they never stack" do
    view = open()

    press(view, "saved")
    press(view, "exported")
    press(view, "removed")
    press(view, "removed")

    assert Enum.count(shown(view)) == 3
    assert has_element?(view, @toast, "Saved.")
    assert has_element?(view, @toast, "Your file is ready.")
    assert has_element?(view, @toast, "Item 2 removed.")
    refute has_element?(view, @toast, "Item 1 removed.")
    assert Enum.count(LazyHTML.query(shown(view), ~s|[data-role="gervaz-toast-undo"]|)) == 1

    view |> element(~s|#gervaz-toasts [data-role="gervaz-toast-undo"]|) |> render_click()
    assert has_element?(view, "#undone", "item-2")
  end

  test "a component in the page sends one" do
    view = open()

    view |> element("#from-component") |> render_click()

    assert has_element?(view, ~s|#{@toast}[data-tone="error"]|, "Could not save.")
  end

  defp shown(view), do: view |> render() |> LazyHTML.from_fragment() |> LazyHTML.query(@toast)

  test "keeps the four newest" do
    view = open()

    for _press <- 1..5, do: press(view, "counted")
    press(view, "deleted")

    assert Enum.count(shown(view)) == 4
    assert has_element?(view, @toast, "Item deleted.")
    assert has_element?(view, @toast, "Saved 5.")
    refute has_element?(view, @toast, "Saved 2.")
  end

  test "the same sentence again takes the place of the one shown, as the newest" do
    view = open()

    for _press <- 1..3, do: press(view, "saved")
    assert Enum.count(shown(view)) == 1

    press(view, "deleted")
    press(view, "saved")

    assert view |> shown() |> Enum.map(&(LazyHTML.text(&1) =~ "Saved.")) == [false, true]
  end

  test "the timer of the toast it took the place of does not take it away" do
    view = open()

    press(view, "saved")
    [first] = view |> shown() |> LazyHTML.attribute("id")
    press(view, "saved")
    [second] = view |> shown() |> LazyHTML.attribute("id")
    assert first != second

    "gervaz-toasts-" <> id = first
    send(view.pid, {:gervaz_toast_expire, String.to_integer(id)})
    handled(view)

    assert has_element?(view, "##{second}", "Saved.")
  end
end

defmodule MishkaGervaz.ToastHoldTest do
  @moduledoc """
  A toast with an action (an Undo or a link) stays while the pointer is on it or focus is in it,
  and its time starts again, whole, when they leave (#162). A toast with no action keeps its time.
  """
  use ExUnit.Case, async: true

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint MishkaGervaz.Test.Web.Endpoint
  @toast ~s|#gervaz-toasts [data-role="gervaz-toast"]|

  defp open do
    {:ok, view, _html} = live(build_conn(), "/toasts")
    view
  end

  defp press(view, id), do: view |> element("##{id}") |> render_click()
  defp handled(view), do: :sys.get_state(view.pid)

  defp held(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(~s|#gervaz-toasts [phx-hook]|)
  end

  defp toast_id(view) do
    [id] = view |> held() |> LazyHTML.attribute("data-toast-id")
    String.to_integer(id)
  end

  defp hold(view, event, id),
    do:
      view
      |> element(~s|#gervaz-toasts [data-toast-id="#{id}"]|)
      |> render_hook(event, %{"id" => id})

  test "only a toast with an Undo or a link is held by the pointer or focus" do
    view = open()
    press(view, "saved")
    assert Enum.count(held(view)) == 0

    press(view, "deleted")
    press(view, "exported")

    assert view |> held() |> LazyHTML.attribute("phx-hook") |> Enum.uniq() == [
             "MishkaGervaz.Toast.Hold"
           ]

    assert Enum.count(held(view)) == 2
  end

  test "its time running out while it is held does not take it away; leaving starts it again" do
    view = open()
    press(view, "deleted")
    id = toast_id(view)

    hold(view, "gervaz_toast_hold", id)
    send(view.pid, {:gervaz_toast_expire, id, 0})
    handled(view)
    assert has_element?(view, @toast, "Item deleted.")

    hold(view, "gervaz_toast_release", id)

    for round <- [0, 1], do: send(view.pid, {:gervaz_toast_expire, id, round})
    handled(view)

    assert has_element?(view, @toast, "Item deleted."),
           "neither the old time nor the hold's limit counts once it is let go"

    send(view.pid, {:gervaz_toast_expire, id, 2})
    handled(view)
    refute has_element?(view, @toast)
  end

  test "a hold that is never let go ends at its limit, so a stuck pointer cannot keep it" do
    view = open()
    :erlang.trace(view.pid, true, [:receive])
    press(view, "deleted")
    id = toast_id(view)

    hold(view, "gervaz_toast_hold", id)
    send(view.pid, {:gervaz_toast_expire, id, 1})
    assert_receive {:trace, _page, :receive, {:gervaz_toast_expire, ^id, 1}}
    handled(view)

    refute has_element?(view, @toast)
  end

  test "a release of a toast that is not held leaves its time as it was" do
    view = open()
    press(view, "deleted")
    id = toast_id(view)

    hold(view, "gervaz_toast_release", id)
    send(view.pid, {:gervaz_toast_expire, id, 0})
    handled(view)

    refute has_element?(view, @toast)
  end

  test "its time starts as the browser has drawn it, once" do
    view = open()
    press(view, "deleted")
    id = toast_id(view)

    hold(view, "gervaz_toast_drawn", id)
    send(view.pid, {:gervaz_toast_expire, id, 0})
    handled(view)
    assert has_element?(view, @toast, "Item deleted.")

    hold(view, "gervaz_toast_drawn", id)
    send(view.pid, {:gervaz_toast_expire, id, 1})
    handled(view)
    refute has_element?(view, @toast)
  end

  test "a hold or a release of a toast already gone changes nothing" do
    view = open()
    press(view, "deleted")
    id = toast_id(view)
    view |> element(~s|#gervaz-toasts [data-role="gervaz-toast-close"]|) |> render_click()

    render_hook(view, "gervaz_toast_hold", %{"id" => id})
    render_hook(view, "gervaz_toast_release", %{"id" => "nope"})
    refute has_element?(view, @toast)
  end
end
