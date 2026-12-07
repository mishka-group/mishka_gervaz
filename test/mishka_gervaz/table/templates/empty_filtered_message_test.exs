defmodule MishkaGervaz.Table.Templates.EmptyFilteredMessageTest do
  @moduledoc """
  An empty table says its `message` while no filter or search is set, so it can say that nothing
  exists yet, and its `filtered_message` once one is set. A table with no `filtered_message`
  says its `message` either way.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Templates.Shared

  @set %{message: "No product yet", filtered_message: "No product matches", icon: nil}

  defp said(empty_state, filter_values) do
    assigns = %{
      __changed__: nil,
      empty_state: empty_state,
      ui_adapter: MishkaGervaz.UIAdapters.Tailwind,
      state: %{filter_values: filter_values, loading: :loaded}
    }

    assigns |> Shared.render_empty_state() |> rendered_to_string()
  end

  test "with no filter set it says its message, with one its filtered message" do
    assert said(@set, %{}) =~ "No product yet"
    refute said(@set, %{}) =~ "No product matches"

    assert said(@set, %{search: "lamp"}) =~ "No product matches"
    refute said(@set, %{search: "lamp"}) =~ "No product yet"
  end

  test "with no filtered message it says its message whatever is set" do
    plain = Map.delete(@set, :filtered_message)
    assert said(plain, %{search: "lamp"}) =~ "No product yet"
  end
end
