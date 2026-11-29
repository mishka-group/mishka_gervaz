defmodule MishkaGervaz.Table.Templates.ToolbarTabsTest do
  @moduledoc """
  A `:tabs` filter in the filter toolbar (`MishkaGervaz.Test.Web.QueueItem`, drawn with a filter
  group so the toolbar is used): a `:segments` filter keeps its own width but never grows past the
  toolbar's, so its options wrap on a narrow screen instead of being clipped by the table's frame,
  and an underlined `:tabs` filter takes the toolbar's whole row.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias MishkaGervaz.Table.Entities.FilterGroup
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.State
  alias MishkaGervaz.Test.Web.QueueItem

  defp render_toolbar do
    state =
      "queue"
      |> State.init(QueueItem, %{id: "master-1", site_id: nil, role: :admin})
      |> State.update(loading: :loaded, has_initial_data?: true)

    static = %{state.static | filter_groups: [%FilterGroup{name: :more, filters: []}]}
    state = %{state | static: static}

    html =
      render_component(&Shared.render_filters/1, %{
        static: static,
        state: state,
        myself: nil,
        __changed__: %{}
      })

    LazyHTML.from_fragment(html)
  end

  defp wrapper_classes(doc, fieldset_id) do
    doc
    |> LazyHTML.query(~s|[data-role="gz-toolbar"] div:has(> fieldset##{fieldset_id})|)
    |> LazyHTML.attribute("class")
    |> Enum.flat_map(&String.split/1)
  end

  defp fieldset_classes(doc, fieldset_id) do
    doc
    |> LazyHTML.query("fieldset##{fieldset_id}")
    |> LazyHTML.attribute("class")
    |> Enum.flat_map(&String.split/1)
  end

  test "segments keep their width but no more than the toolbar's, and wrap their options" do
    doc = render_toolbar()
    wrapper = wrapper_classes(doc, "queue-filter-lane")

    assert "max-w-full" in wrapper
    assert "min-w-0" in wrapper
    assert "flex-none" in wrapper
    refute "basis-full" in wrapper

    assert "flex-wrap" in fieldset_classes(doc, "queue-filter-lane")
    assert "min-w-0" in fieldset_classes(doc, "queue-filter-lane")
  end

  test "underlined tabs take the toolbar's whole row" do
    doc = render_toolbar()

    assert "basis-full" in wrapper_classes(doc, "queue-filter-status")
    assert "flex-wrap" in fieldset_classes(doc, "queue-filter-status")
  end
end
