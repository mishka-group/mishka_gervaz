defmodule MishkaGervaz.Form.Web.MoveNestedRowsTest do
  @moduledoc """
  The rows of a `movable` nested list are put in another order, one place a press: the form holds
  the new order, its `on_validate` hook hears it, and each row's head draws the two buttons, whose
  press takes the focus to where the row goes.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Form.Web.Events
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Test.Resources.{ConstrainedMapForm, NestedForm}

  @slots %{"0" => %{"name" => "a"}, "1" => %{"name" => "b"}, "2" => %{"name" => "c"}}

  defp slots(rows \\ @slots, movable? \\ true, hooks \\ %{}) do
    form =
      ConstrainedMapForm
      |> AshPhoenix.Form.for_create(:create, forms: [auto?: false])
      |> AshPhoenix.Form.validate(%{"title" => "t", "slots" => rows})
      |> Phoenix.Component.to_form()

    field = %{FormInfo.field(ConstrainedMapForm, :slots) | movable: movable?}
    state(form, field, hooks)
  end

  defp items(names) do
    form =
      NestedForm
      |> AshPhoenix.Form.for_create(:create, forms: [auto?: true])
      |> then(
        &Enum.reduce(names, &1, fn _name, form -> AshPhoenix.Form.add_form(form, [:items]) end)
      )
      |> AshPhoenix.Form.validate(%{
        "title" => "t",
        "items" =>
          names |> Enum.with_index() |> Map.new(fn {n, i} -> {"#{i}", %{"name" => n}} end)
      })
      |> Phoenix.Component.to_form()

    state(form, %{FormInfo.field(NestedForm, :items) | movable: true}, %{})
  end

  defp state(form, field, hooks) do
    [fields: [field], groups: [], hooks: hooks]
    |> then(&build_state(static_opts: &1, mode: :create, form: form))
    |> build_socket()
  end

  defp move(socket, params) do
    {:noreply, socket} = Events.handle("move_nested", params, socket)
    socket
  end

  defp slot(index, to), do: %{"field" => "slots", "index" => index, "to" => to}

  defp item(index, to), do: %{"field" => "items", "index" => index, "to" => to}

  defp order(socket) do
    rows = AshPhoenix.Form.params(socket.assigns.form_state.form.source)["slots"]
    for i <- 0..(map_size(rows) - 1)//1, do: rows["#{i}"]["name"]
  end

  defp item_order(socket) do
    for item <- socket.assigns.form_state.form.source.forms.items,
        do: AshPhoenix.Form.value(item, :name)
  end

  defp saved_items(socket) do
    form = socket.assigns.form_state.form.source
    {:ok, saved} = AshPhoenix.Form.submit(form, params: AshPhoenix.Form.params(form))
    Enum.map(saved.items, & &1.name)
  end

  defp render_form(socket) do
    state = socket.assigns.form_state
    static = %{state.static | notices: []}

    render_component(&Standard.render/1, %{
      static: static,
      state: %{state | static: static},
      ui: MishkaGervaz.UIAdapters.Tailwind,
      myself: nil,
      uploads: %{}
    })
  end

  describe "a list of maps" do
    test "a row goes up and down one place, and the form holds a change" do
      assert slots() |> move(slot("2", "up")) |> order() == ~w(a c b)
      moved = slots() |> move(slot("0", "down"))
      assert order(moved) == ~w(b a c)
      assert moved.assigns.form_state.dirty?
    end

    test "the on_validate hook hears the new order" do
      me = self()
      hook = fn params, _state -> tap(params, &send(me, {:heard, &1})) end

      slots(@slots, true, %{on_validate: hook}) |> move(slot("0", "down"))

      assert_received {:heard, %{"_target" => ["form", "slots"], "form" => %{"slots" => slots}}}
      assert %{"0" => %{"name" => "b"}, "1" => %{"name" => "a"}} = slots
    end

    test "a move past an end, of no row or in no direction changes nothing" do
      socket = slots()

      for params <- [
            slot("0", "up"),
            slot("2", "down"),
            slot("3", "up"),
            slot("7", "up"),
            slot("-1", "down"),
            slot("x", "up"),
            slot("1", "sideways"),
            %{slot("1", "up") | "field" => "no_such_field"}
          ],
          do: assert(move(socket, params) == socket)
    end

    test "a list that is not movable keeps its order" do
      socket = slots(@slots, false)
      assert move(socket, slot("1", "up")) == socket
    end
  end

  describe "an embedded list" do
    test "a row goes up and down one place, and is saved there" do
      up = ~w(a b c) |> items() |> move(item("2", "up"))
      assert item_order(up) == ~w(a c b)
      assert saved_items(up) == ~w(a c b)

      down = ~w(a b c) |> items() |> move(item("0", "down"))
      assert item_order(down) == ~w(b a c)
    end

    test "a move past an end or of no row changes nothing" do
      socket = items(~w(a b))

      assert socket |> move(item("0", "up")) |> item_order() ==
               ~w(a b)

      assert socket |> move(item("1", "down")) |> item_order() ==
               ~w(a b)

      assert move(socket, item("9", "up")) == socket
      assert move(socket, item("1", "sideways")) == socket
    end
  end

  describe "the buttons" do
    test "each row has both, named for the row, and the ends' are off" do
      html = LazyHTML.from_fragment(render_form(slots()))
      names = html |> LazyHTML.query("[data-role=gervaz-move-up]") |> LazyHTML.attribute("title")

      assert names == ["Move Slots 1 up", "Move Slots 2 up", "Move Slots 3 up"]

      off =
        html |> LazyHTML.query("[data-role^=gervaz-move][disabled]") |> LazyHTML.attribute("id")

      assert [first, last] = off
      assert String.ends_with?(first, "_slots-0-move-up")
      assert String.ends_with?(last, "_slots-2-move-down")
    end

    test "a press takes the focus to the row's button in its new place" do
      html = LazyHTML.from_fragment(render_form(slots()))
      [first, second, _third] = html |> LazyHTML.query("[data-role=gervaz-move-down]") |> clicks()

      assert first =~ "_slots-1-move-down"
      assert second =~ "_slots-2-move-up"
    end

    test "one row, a list that is not movable and an embedded one's" do
      refute render_form(slots(%{"0" => %{"name" => "a"}})) =~ "gervaz-move"
      refute render_form(slots(@slots, false)) =~ "gervaz-move"
      assert render_form(items(~w(a b))) =~ "gervaz-move-down"
    end
  end

  defp clicks(nodes), do: LazyHTML.attribute(nodes, "phx-click")
end
