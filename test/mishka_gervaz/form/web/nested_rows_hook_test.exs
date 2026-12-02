defmodule MishkaGervaz.Form.Web.NestedRowsHookTest do
  @moduledoc """
  Adding or removing a row of a constrained-map field is a change of the form like a typed one:
  the form's `on_validate` hook gets the form's params with the rows as they now are, so a form
  that keeps its values as they are typed keeps a removed row removed.
  """
  use ExUnit.Case, async: true

  import MishkaGervaz.Test.FormWebHelpers

  alias MishkaGervaz.Form.Web.Events
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.Test.Resources.ConstrainedMapForm

  defp socket_with(rows, hook) do
    form =
      ConstrainedMapForm
      |> AshPhoenix.Form.for_create(:create, forms: [auto?: false])
      |> AshPhoenix.Form.validate(%{"title" => "t", "slots" => rows})
      |> Phoenix.Component.to_form()

    [
      fields: [FormInfo.field(ConstrainedMapForm, :slots)],
      groups: [],
      hooks: %{on_validate: hook}
    ]
    |> then(&build_state(static_opts: &1, mode: :create, form: form))
    |> build_socket()
  end

  defp hook do
    test_pid = self()

    fn params, _state ->
      send(test_pid, {:on_validate, params})
      params
    end
  end

  test "removing a row runs the on_validate hook with the rows left" do
    socket =
      socket_with(%{"0" => %{"name" => "inner_block"}, "1" => %{"name" => "footer"}}, hook())

    {:noreply, _socket} =
      Events.handle("remove_nested", %{"field" => "slots", "index" => "0"}, socket)

    assert_received {:on_validate,
                     %{"_target" => ["form", "slots"], "form" => %{"slots" => slots}}}

    assert [%{"name" => "footer"}] = Map.values(slots)
  end

  test "adding a row runs the on_validate hook with the new empty row" do
    socket = socket_with(%{"0" => %{"name" => "inner_block"}}, hook())

    {:noreply, _socket} = Events.handle("add_nested", %{"field" => "slots"}, socket)

    assert_received {:on_validate, %{"form" => %{"slots" => slots}}}
    assert map_size(slots) == 2
  end
end
