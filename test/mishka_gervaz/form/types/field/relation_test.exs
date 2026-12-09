defmodule MishkaGervaz.Form.Types.Field.RelationTest.UIStub do
  @moduledoc false

  def select(assigns), do: dispatch(:select, assigns)
  def search_select(assigns), do: dispatch(:search_select, assigns)
  def load_more_select(assigns), do: dispatch(:load_more_select, assigns)
  def multi_select(assigns), do: dispatch(:multi_select, assigns)

  defp dispatch(name, assigns) do
    send(self(), {:dispatched, name, assigns})
    assigns
  end
end

defmodule MishkaGervaz.Form.Types.Field.RelationTest do
  @moduledoc """
  Direct tests for the `:relation` field type — covers the four
  `FieldType` callbacks and `render_input/4`'s mode → adapter dispatch.

  Run-time relation loading is exercised separately by
  `data_loader/relation_loader_test.exs`.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.Form.Types.Field.Relation

  describe "behaviour callbacks" do
    test "render/2 returns assigns unchanged" do
      assert Relation.render(%{}, %{}) == %{}
    end

    test "parse_params/2 passes through" do
      assert Relation.parse_params("v", %{}) == "v"
    end

    test "default_ui/0" do
      assert Relation.default_ui() == %{type: :relation}
    end
  end

  describe "render_input/4 — adapter dispatch by mode" do
    setup do
      ui = stub_ui_module()

      field = %{name: :site_id}
      rel_data = %{options: [{"Acme", "1"}]}
      state_assigns = %{form_field: nil, myself: nil, current_value: ""}

      %{ui: ui, field: field, rel_data: rel_data, state_assigns: state_assigns}
    end

    test ":static → ui.select", %{ui: ui, field: field, rel_data: rel, state_assigns: st} do
      Relation.render_input(Map.put(field, :mode, :static), rel, st, ui)
      assert_received {:dispatched, :select, _}
    end

    test "no mode (default :static) → ui.select", %{
      ui: ui,
      field: field,
      rel_data: rel,
      state_assigns: st
    } do
      Relation.render_input(field, rel, st, ui)
      assert_received {:dispatched, :select, _}
    end

    test ":static hands the select the field's empty choice", %{
      ui: ui,
      field: field,
      rel_data: rel,
      state_assigns: st
    } do
      Relation.render_input(Map.put(field, :required, true), rel, st, ui)
      assert_received {:dispatched, :select, %{prompt: nil}}

      Relation.render_input(Map.put(field, :required, false), rel, st, ui)
      assert_received {:dispatched, :select, %{prompt: "Select..."}}
    end

    test ":search → ui.search_select", %{ui: ui, field: field, rel_data: rel, state_assigns: st} do
      Relation.render_input(Map.put(field, :mode, :search), rel, st, ui)
      assert_received {:dispatched, :search_select, _}
    end

    test ":load_more → ui.load_more_select", %{
      ui: ui,
      field: field,
      rel_data: rel,
      state_assigns: st
    } do
      Relation.render_input(Map.put(field, :mode, :load_more), rel, st, ui)
      assert_received {:dispatched, :load_more_select, _}
    end

    test ":search_multi → ui.multi_select", %{
      ui: ui,
      field: field,
      rel_data: rel,
      state_assigns: st
    } do
      Relation.render_input(Map.put(field, :mode, :search_multi), rel, st, ui)
      assert_received {:dispatched, :multi_select, %{show_selected: true}}
    end

    test "unknown mode falls back to ui.select", %{
      ui: ui,
      field: field,
      rel_data: rel,
      state_assigns: st
    } do
      Relation.render_input(Map.put(field, :mode, :weird), rel, st, ui)
      assert_received {:dispatched, :select, _}
    end
  end

  describe "render_input/4 — assigns shape" do
    test ":search_multi shape includes :selected and :search_term" do
      ui = stub_ui_module()

      field = %{
        name: :tag_ids,
        mode: :search_multi,
        ui: %{placeholder: "Search...", debounce: 500}
      }

      rel_data = %{
        options: [],
        selected_options: [{"Existing", "1"}],
        search_term: "abc"
      }

      state_assigns = %{
        form_field: nil,
        field_values: %{tag_ids: ["existing-1"]},
        myself: nil
      }

      Relation.render_input(field, rel_data, state_assigns, ui)
      assert_received {:dispatched, :multi_select, assigns}

      assert assigns.placeholder == "Search..."
      assert assigns.debounce == 500
      assert assigns.search_term == "abc"
      assert assigns.selected == ["existing-1"]
      assert assigns.selected_options == [{"Existing", "1"}]
    end

    test "the searchable modes hand the adapter the field's empty_text, resolved" do
      ui = stub_ui_module()
      state_assigns = %{form_field: nil, field_values: %{}, myself: nil}

      for {mode, adapter} <- [
            search: :search_select,
            load_more: :load_more_select,
            search_multi: :multi_select
          ],
          {text, shown} <- [
            {"No sites yet", "No sites yet"},
            {fn -> "Nothing here" end, "Nothing here"}
          ] do
        field = %{name: :site_id, mode: mode, ui: %{empty_text: text}}

        Relation.render_input(field, %{}, state_assigns, ui)
        assert_received {:dispatched, ^adapter, %{empty_text: ^shown}}
      end

      Relation.render_input(%{name: :site_id, mode: :search}, %{}, state_assigns, ui)
      assert_received {:dispatched, :search_select, %{empty_text: nil}}
    end

    test "the searchable modes hand the adapter the field's no_match_text, resolved" do
      ui = stub_ui_module()
      state_assigns = %{form_field: nil, field_values: %{}, myself: nil}

      for {mode, adapter} <- [
            search: :search_select,
            load_more: :load_more_select,
            search_multi: :multi_select
          ],
          {text, shown} <- [
            {"No site matches", "No site matches"},
            {fn -> "Nothing matches" end, "Nothing matches"}
          ] do
        field = %{
          name: :site_id,
          mode: mode,
          ui: %{empty_text: "No sites yet", no_match_text: text}
        }

        Relation.render_input(field, %{search_term: "zz"}, state_assigns, ui)

        assert_received {:dispatched, ^adapter,
                         %{empty_text: "No sites yet", no_match_text: ^shown, search_term: "zz"}}
      end

      Relation.render_input(%{name: :site_id, mode: :search}, %{}, state_assigns, ui)
      assert_received {:dispatched, :search_select, %{no_match_text: nil}}
    end

    # A ui block that names no placeholder still holds the key, as nil: the box reads the mode's
    # default rather than nothing.
    test "a search box with no placeholder of its own reads Search..." do
      ui = stub_ui_module()
      state_assigns = %{form_field: nil, field_values: %{}, myself: nil}

      for mode <- [:search, :search_multi] do
        field = %{name: :site_id, mode: mode, ui: %{placeholder: nil}}
        Relation.render_input(field, %{}, state_assigns, ui)
        assert_received {:dispatched, _adapter, %{placeholder: "Search..."}}
      end

      field = %{name: :site_id, mode: :search, ui: %{placeholder: "Search sites"}}
      Relation.render_input(field, %{}, state_assigns, ui)
      assert_received {:dispatched, :search_select, %{placeholder: "Search sites"}}
    end

    test ":static is named after the form field and shows field_values over the form's value" do
      ui = stub_ui_module()
      field = %{name: :site_id, mode: :static}
      form_field = %{name: "form[site_id]", id: "f_site_id"}

      state_assigns = %{
        form_field: form_field,
        field_values: %{site_id: "picked"},
        current_value: "stale",
        myself: nil
      }

      Relation.render_input(field, %{}, state_assigns, ui)
      assert_received {:dispatched, :select, %{name: "form[site_id]", value: "picked"}}

      Relation.render_input(field, %{}, %{state_assigns | field_values: %{}}, ui)
      assert_received {:dispatched, :select, %{value: "stale"}}
    end

    test "readonly forces dropdown_open? false even when rel_data says open" do
      ui = stub_ui_module()
      field = %{name: :site_id, mode: :static}
      rel_data = %{dropdown_open?: true, options: []}
      state_assigns = %{form_field: nil, myself: nil, readonly: true, current_value: ""}

      Relation.render_input(field, rel_data, state_assigns, ui)
      assert_received {:dispatched, :select, assigns}

      assert assigns.dropdown_open? == false
      assert assigns.disabled == true
    end
  end

  defp stub_ui_module, do: MishkaGervaz.Form.Types.Field.RelationTest.UIStub
end
