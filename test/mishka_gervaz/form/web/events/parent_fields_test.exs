# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Form.Web.Events.ParentFieldsTest do
  @moduledoc """
  A field that waits for another one (`depends_on`) opens on the value a person gives that one, whatever control it
  is: `MishkaGervaz.Test.Resources.ParentFieldEntry` has a picker under each kind that posts its value with the form.

  A new value empties the picker and reads its list again, and a value that is only written another way does not.
  """
  use ExUnit.Case, async: false

  import MishkaGervaz.Test.FormWebHelpers, only: [build_socket: 1]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaGervaz.Form.Web.{DataLoader, Events, State}
  alias MishkaGervaz.Form.Web.DataLoader.RecordLoader
  alias MishkaGervaz.Test.Resources.{ParentFieldEntry, PickerRegion}

  @user %{id: "user-1", role: :admin}

  setup do
    for resource <- [ParentFieldEntry, PickerRegion],
        do: resource |> Ash.read!() |> Enum.each(&Ash.destroy!/1)

    %{north: Ash.create!(PickerRegion, %{name: "North"})}
  end

  defp create_form do
    state = State.init("parents", ParentFieldEntry, @user)
    DataLoader.new_record(build_socket(state), state)
  end

  defp edit_form(entry) do
    state = "parents" |> State.init(ParentFieldEntry, @user) |> State.update(mode: :update)
    {:ok, form} = RecordLoader.Default.load_for_edit(state, entry.id, actor: @user)
    DataLoader.Default.handle_async_result(:load_record, {:ok, {:ok, form}}, build_socket(state))
  end

  defp change(socket, params) do
    [name | _more] = Map.keys(params)
    params = %{"form" => params, "_target" => ["form", name]}
    {:noreply, socket} = Events.handle("validate", params, socket)
    socket
  end

  defp held(socket, field), do: Map.get(socket.assigns.form_state.field_values, field)

  # Whether the picker under `parent` is shut and asks for a value of it first.
  defp shut?(socket, parent) do
    (&MishkaGervaz.Form.Web.Renderer.render/1)
    |> render_component(%{form_state: socket.assigns.form_state})
    |> LazyHTML.from_fragment()
    |> LazyHTML.text()
    |> String.contains?("Select #{Phoenix.Naming.humanize(parent)} first")
  end

  defp loading(socket) do
    for {name, %{loading?: true}} <- socket.assigns.form_state.relation_options, do: name
  end

  for {parent, value, held} <- [
        {:kind, "north", "north"},
        {:billing, "yearly", "yearly"},
        {:plan, "large", "large"},
        {:tier, "pro", "pro"},
        {:channels, ["", "feed"], ["feed"]},
        {:listed, "true", "true"},
        {:code, "A-1", "A-1"},
        {:price, "1.50", "1.50"}
      ] do
    test "a value given to #{parent} opens the picker that waits for it" do
      parent = unquote(parent)
      waiting = :"#{parent}_region"
      socket = change(create_form(), %{to_string(parent) => unquote(value)})

      assert held(socket, parent) == unquote(held)
      assert waiting in loading(socket)
      refute shut?(socket, parent)
    end

    test "a new value of #{parent} empties the picker that waits for it", %{north: north} do
      parent = unquote(parent)
      waiting = :"#{parent}_region"
      entry = Ash.create!(ParentFieldEntry, %{waiting => north.id})

      socket = change(edit_form(entry), %{to_string(parent) => unquote(value)})
      refute held(socket, waiting)

      {:noreply, socket} =
        Events.handle("save", %{"form" => %{to_string(parent) => unquote(value)}}, socket)

      refute socket.assigns.form_state.errors[waiting]
      assert %{^waiting => nil} = Ash.get!(ParentFieldEntry, entry.id)
    end
  end

  test "a picker is shut until its parent has a value, and again when that is taken away" do
    socket = create_form()

    for parent <- [:kind, :plan, :channels, :listed, :code, :price],
        do: assert(shut?(socket, parent))

    for {parent, value, empty} <- [
          {"kind", "north", ""},
          {"plan", "large", ""},
          {"channels", ["", "feed"], [""]},
          {"code", "A-1", ""}
        ] do
      given = change(socket, %{parent => value})
      refute shut?(given, String.to_existing_atom(parent))
      assert given |> change(%{parent => empty}) |> shut?(String.to_existing_atom(parent))
    end
  end

  test "a value the form starts with opens the picker: a default, and the option a select shows as picked" do
    socket = create_form()

    assert held(socket, :billing) == :monthly
    assert held(socket, :tier) == :basic
    assert Enum.sort(loading(socket)) == [:billing_region, :tier_region]
  end

  test "a change of another field empties nothing on a record's form", %{north: north} do
    values = %{
      kind: :north,
      billing: :yearly,
      plan: :small,
      tier: :pro,
      channels: [:feed, :store],
      code: "A < B <i>c</i> ",
      price: Decimal.new("1.5")
    }

    waiting = Map.new([:listed | Map.keys(values)], &{:"#{&1}_region", north.id})
    entry = Ash.create!(ParentFieldEntry, Map.merge(values, waiting))
    socket = edit_form(entry)

    posted = %{
      "title" => "Kit",
      "kind" => "north",
      "billing" => "yearly",
      "plan" => "small",
      "tier" => "pro",
      "channels" => ["", "store", "feed"],
      "listed" => "false",
      "code" => "A < B <i>c</i> ",
      "price" => "1.50"
    }

    params = %{"form" => posted, "_target" => ["form", "title"]}
    {:noreply, socket} = Events.handle("validate", params, socket)

    for {field, id} <- waiting, do: assert({field, held(socket, field)} == {field, id})
  end
end
