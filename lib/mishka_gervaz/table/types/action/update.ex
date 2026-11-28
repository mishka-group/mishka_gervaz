defmodule MishkaGervaz.Table.Types.Action.Update do
  @moduledoc """
  Update action type - renders a button that triggers an Ash update action.

  ## Usage

      row_actions do
        action :activate, type: :update, action: :activate
        action :set_master, type: :update, action: {:master_set_master, :set_master}
      end

  See `MishkaGervaz.Table.Types.Action` (registry),
  `MishkaGervaz.Table.Behaviours.ActionType`,
  `MishkaGervaz.Table.Entities.RowAction`, and
  `MishkaGervaz.Table.Entities.BulkAction`.

  `MishkaGervaz.Table.Behaviours.ActionType` documents what may go in the assigns map.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ActionType
  use Phoenix.Component

  alias MishkaGervaz.Question

  import MishkaGervaz.Helpers,
    only: [action_loading_label: 1, action_label: 1, dynamic_component: 1, maybe_assign: 3]

  @impl true
  def render(_assigns, action, record, ui, target) do
    event = action[:event] || to_string(action[:name])

    assigns =
      %{__changed__: %{}}
      |> assign(:module, ui)
      |> assign(:function, :button)
      |> maybe_assign(:loading_label, action_loading_label(action))
      |> assign(:variant, :default)
      |> assign(:label, action_label(action))
      |> maybe_assign(:icon, action[:ui][:icon])
      |> maybe_assign(:class, action[:ui][:class])
      |> assign(:phx_click, "row_action")
      |> assign(:phx_value_event, event)
      |> assign(:phx_value_id, record.id)
      |> assign(:phx_target, target)
      |> Question.bind(action, record)

    ~H"""
    <.dynamic_component {assigns} />
    """
  end
end
