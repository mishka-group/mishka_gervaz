defmodule MishkaGervaz.Table.Web.DataLoader.Helpers do
  @moduledoc """
  Pure data helpers for `MishkaGervaz.Table.Web.DataLoader`.

  Extracted from the `__using__` macro so the same primitives are
  reusable in user overrides and directly testable.
  """

  @type sort_entry :: {atom(), :asc | :desc}
  @type mode_state :: %{
          filter_values: map(),
          sort_fields: [sort_entry()],
          selected_ids: MapSet.t(any()),
          excluded_ids: MapSet.t(any()),
          select_all?: boolean()
        }

  require Logger

  alias MishkaGervaz.Errors.Data.LoadFailed
  alias MishkaGervaz.Table.Web.State

  @log_length 500

  @doc """
  Logs a load whose read answered with an error as one warning: the resource, the page and the start
  of the error's message.
  """
  @spec log_failed_load(Exception.t()) :: :ok
  def log_failed_load(%LoadFailed{reason: reason} = error) do
    summary = reason |> reason_text() |> String.split() |> Enum.join(" ")

    Logger.warning(
      "[mishka_gervaz] " <>
        Exception.message(%{error | reason: String.slice(summary, 0, @log_length)})
    )
  end

  defp reason_text(reason) when is_exception(reason), do: Exception.message(reason)
  defp reason_text(reason), do: inspect(reason)

  @doc """
  Rewrites the order of every entry in `sorts` whose field belongs to
  `db_fields`, leaving the rest untouched.
  """
  @spec toggle_sort_group([sort_entry()], [atom()], :asc | :desc) :: [sort_entry()]
  def toggle_sort_group(sorts, db_fields, new_order) do
    Enum.map(sorts, fn {f, ord} ->
      if f in db_fields, do: {f, new_order}, else: {f, ord}
    end)
  end

  @doc """
  Drops every entry from `sorts` whose field is in `db_fields`.
  """
  @spec remove_sort_group([sort_entry()], [atom()]) :: [sort_entry()]
  def remove_sort_group(sorts, db_fields) do
    Enum.reject(sorts, fn {f, _} -> f in db_fields end)
  end

  @doc """
  The empty starting state for one of the two archive-status modes
  (`:active` or `:archived`). Used by `switch_archive_status/2` to
  swap state when toggling between modes.
  """
  @spec default_mode_state() :: mode_state()
  def default_mode_state do
    %{
      filter_values: %{},
      sort_fields: [],
      selected_ids: MapSet.new(),
      excluded_ids: MapSet.new(),
      select_all?: false
    }
  end

  @doc """
  The table state in the view `status`, `:active` or `:archived`, before it reads its rows. The view
  it leaves keeps its filters, sort and picks, and the one it opens takes back its own, or none the
  first time. The values the page fixed for its mount (`fixed_filters`) hold in both views.
  """
  @spec switch_archive_status(State.t(), :active | :archived) :: State.t()
  def switch_archive_status(%State{archive_status: status} = state, status), do: state

  def switch_archive_status(%State{} = state, status) do
    left = Map.take(state, Map.keys(default_mode_state()))
    opened = Map.get(state, saved_key(status)) || default_mode_state()

    state
    |> State.update(opened)
    |> State.update(archive_status: status)
    |> State.update([{saved_key(state.archive_status), left}])
    |> Map.update!(:filter_values, &Map.merge(&1, state.fixed_filters || %{}))
  end

  defp saved_key(:active), do: :saved_active_state
  defp saved_key(:archived), do: :saved_archived_state
end
