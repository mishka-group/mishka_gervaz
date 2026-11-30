defmodule MishkaGervaz.Table.Types.Action.Edit do
  @moduledoc """
  Edit action type - renders a button that sends the record to the form component.

  Dispatches a `row_action` event with the action name and record ID, which is
  intercepted by the table events handler to send directly to the form component
  via `send_update`, with `reset: true`: the form reads the record again even when it is the one
  already open, and drops what was typed into it.

  ## Usage

      row_actions do
        action :edit, type: :edit
        action :edit, type: :edit, js: fn _record -> JS.exec("data-show-modal", to: "#form-modal") end
      end

  ## JS Hook

  When `js` is set, the user's JS commands run first, then the push event is chained:

      action :edit, type: :edit, js: fn _record ->
        JS.exec("data-show-modal", to: "#form-modal")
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
  alias Phoenix.LiveView.JS

  import MishkaGervaz.Helpers,
    only: [action_loading_label: 1, action_label: 1, dynamic_component: 1, maybe_assign: 3]

  @impl true
  def render(_assigns, action, record, ui, target) do
    event_name = to_string(action[:name])
    push_value = %{event: event_name, id: record.id}

    {event, value} =
      if Question.question?(action[:confirm]),
        do:
          {"ask",
           Map.merge(push_value, %{ask: "row_action", question: event_name, record: record.id})},
        else: {"row_action", push_value}

    click_js =
      case action[:js] do
        func when is_function(func, 1) ->
          record |> func.() |> JS.push(event, value: value, target: target)

        _ ->
          JS.push(event, value: value, target: target)
      end

    assigns =
      %{__changed__: %{}}
      |> assign(:module, ui)
      |> assign(:function, :button)
      |> maybe_assign(:loading_label, action_loading_label(action))
      |> assign(:variant, :default)
      |> assign(:label, action_label(action))
      |> assign(:icon, action[:ui][:icon] || "hero-pencil-square")
      |> maybe_assign(:class, action[:ui][:class])
      |> assign(:phx_click, click_js)
      |> assign(:data_confirm, MishkaGervaz.Helpers.resolve_confirm(action[:confirm], record))

    ~H"""
    <.dynamic_component {assigns} />
    """
  end
end
