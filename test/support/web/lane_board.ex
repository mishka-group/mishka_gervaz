defmodule MishkaGervaz.Test.Web.LaneBoard do
  @moduledoc """
  A board template for `MishkaGervaz.Test.Web.LaneItem`: each card a `data-role="lane-card"` item
  of the table's stream with its lane in `data-lane`, and under them each lane's More button,
  which loads more of that lane in place (`"load_more_group"`) while `state.groups` says it has
  more. Its root is `data-template="lane_board"`, after the template switcher.
  """

  use MishkaGervaz.Table.Behaviours.Template

  alias MishkaGervaz.Table.Templates.Shared

  @impl true
  def name, do: :lane_board

  @impl true
  def label, do: "Board"

  @impl true
  def icon, do: "hero-view-columns"

  @impl true
  def description, do: "Cards in lanes"

  @impl true
  def features, do: []

  @impl true
  def default_options, do: []

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@static.id} data-template="lane_board">
      <Shared.render_template_switcher
        switchable_templates={@static.switchable_templates}
        current_template={@state.template}
        ui_adapter={@static.ui_adapter}
        myself={@myself}
      />
      <ul id={"#{@static.id}-cards"} phx-update="stream">
        <.render_item :for={{id, record} <- @stream} id={id} record={record} />
      </ul>
      <button
        :for={lane <- ["todo", "done"]}
        :if={get_in(@state.groups, [lane, :more?]) != false}
        type="button"
        data-role="lane-more"
        data-lane={lane}
        phx-click="load_more_group"
        phx-value-group={lane}
        phx-target={@myself}
      >
        More
      </button>
    </div>
    """
  end

  @impl true
  def render_item(assigns) do
    ~H"""
    <li id={@id} data-role="lane-card" data-lane={@record.lane}>{@record.title}</li>
    """
  end
end
