defmodule MishkaGervaz.Form.Web.UntouchedFieldTest do
  @moduledoc """
  A form of a record that is there says what is wrong with a field from the first change on, but an empty
  field the person was not in yet (the browser sends `_unused_<name>` with it) waits for the first save.
  """
  use ExUnit.Case, async: false

  @moduletag :capture_log

  alias MishkaGervaz.Form.Web.DataLoader.RecordLoader
  alias MishkaGervaz.Form.Web.{DataLoader, Events, State}
  alias MishkaGervaz.Test.Resources.CountedEntry

  @user %{id: "user-1", role: :admin}

  setup do
    entry = Ash.create!(CountedEntry, %{name: "Mug"})
    on_exit(fn -> CountedEntry |> Ash.read!() |> Enum.each(&Ash.destroy!/1) end)
    %{socket: opened(entry)}
  end

  defp opened(%{id: id}) do
    state = "counted-entry" |> State.init(CountedEntry, @user) |> State.update(mode: :update)
    {:ok, form} = RecordLoader.Default.load_for_edit(state, id, actor: @user)

    socket = %Phoenix.LiveView.Socket{
      assigns: %{__changed__: %{}, flash: %{}, form_state: state},
      transport_pid: self()
    }

    DataLoader.Default.handle_async_result(:load_record, {:ok, {:ok, form}}, socket)
  end

  defp does(socket, event, params) do
    {:noreply, socket} = Events.handle(event, %{"form" => params}, socket)
    socket
  end

  defp errors(socket), do: socket.assigns.form_state.errors

  test "says nothing of an empty field nobody was in, as another one changes", %{socket: socket} do
    socket = does(socket, "validate", %{"name" => "Cup", "units" => "", "_unused_units" => ""})
    assert errors(socket) == %{}

    assert errors(does(socket, "validate", %{"name" => "Bowl"})) == %{}
  end

  test "says what is wrong once the person was in it, and goes on saying it", %{socket: socket} do
    socket = does(socket, "validate", %{"name" => "Cup", "units" => ""})
    assert %{units: ["is required"]} = errors(socket)

    socket = does(socket, "validate", %{"name" => "Bowl", "units" => "", "_unused_units" => ""})
    assert %{units: ["is required"]} = errors(socket)
  end

  test "says what is wrong with a value nobody typed here", %{socket: socket} do
    socket = does(socket, "validate", %{"name" => "Cup", "units" => "-1", "_unused_units" => ""})
    assert %{units: [_too_low]} = errors(socket)
  end

  test "says everything after a refused save", %{socket: socket} do
    socket = does(socket, "save", %{"name" => "Cup", "units" => "", "_unused_units" => ""})
    assert %{units: ["is required"]} = errors(socket)

    socket = does(socket, "validate", %{"name" => "Bowl", "units" => "", "_unused_units" => ""})
    assert %{units: ["is required"]} = errors(socket)
  end
end
