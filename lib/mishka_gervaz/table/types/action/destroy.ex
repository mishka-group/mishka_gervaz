defmodule MishkaGervaz.Table.Types.Action.Destroy do
  @moduledoc """
  Destroy action type - renders a delete button with confirmation.

  Used for delete actions that destroy a record.

  ## Usage

      row_actions do
        action :delete, type: :destroy
        action :remove, type: :destroy, confirm: "Delete this item permanently?"
      end

  See `MishkaGervaz.Table.Types.Action` (registry),
  `MishkaGervaz.Table.Behaviours.ActionType`,
  `MishkaGervaz.Table.Entities.RowAction`, and
  `MishkaGervaz.Table.Entities.BulkAction`.

  `MishkaGervaz.Table.Behaviours.ActionType` documents what may go in the assigns map.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ActionType
  use Phoenix.Component
  use MishkaGervaz.Messages

  alias MishkaGervaz.Question

  import MishkaGervaz.Helpers,
    only: [action_loading_label: 1, dynamic_component: 1, maybe_assign: 3, resolve_label: 1]

  @impl true
  def render(_assigns, action, record, ui, target) do
    assigns =
      %{__changed__: %{}}
      |> assign(:module, ui)
      |> assign(:function, :button)
      |> maybe_assign(:loading_label, action_loading_label(action))
      |> assign(:variant, :destroy)
      |> assign(:label, resolve_label(action[:ui][:label]) || dgettext("mishka_gervaz", "Delete"))
      |> assign(:icon, action[:ui][:icon] || "hero-trash")
      |> maybe_assign(:class, action[:ui][:class])
      |> assign(:phx_click, "delete")
      |> assign(:phx_value_id, record.id)
      |> assign(:phx_value_action, to_string(action[:name]))
      |> assign(:phx_target, target)
      |> Question.bind(action, record, dgettext("mishka_gervaz", "Are you sure?"))

    ~H"""
    <.dynamic_component {assigns} />
    """
  end
end
