defmodule MishkaGervaz.Form.Web.Events.KeyPickerHandler do
  @moduledoc """
  The events of a `:select` key in `:search` mode inside a top-level `:key_map` field, or inside
  each row of a top-level `:key_list` field (`MishkaGervaz.Form.Types.Field.KeyMap`): the same
  `relation_*` events a relation's search picker sends, `focus`, `search`, `load_more`,
  `close_dropdown`, `select` and `clear`, told apart by their `filter`.

  A key's `filter` is its place: `"<field>.<key>"` in a key map, `"<field>.<row>.<key>"` in a key
  list, the row counted from 0. The open list of each place is kept in `state.relation_options`
  under that text, as a relation's under its field. Its options are the key's own `options`,
  searched in their labels without regard to case and shown `page_size` at a time (15 when the key
  sets none), as `MishkaGervaz.Form.Web.DataLoader.RelationLoader.page_of/3` pages a search select.

  A pick or a clear writes the value into the row of the form's params and validates the form, as
  a relation's pick does (`MishkaGervaz.Form.Web.Events.RelationHandler.revalidate_form/2`); the
  row's own hidden input then posts it with the form. A click away from a shut list changes
  nothing, and nothing is written into a read-only or restricted field.
  """

  alias MishkaGervaz.Form.Types.Field.{KeyList, KeyMap}
  alias MishkaGervaz.Form.Web.DataLoader.RelationLoader
  alias MishkaGervaz.Form.Web.Events.{RelationHandler, SubmitHandler}
  alias MishkaGervaz.Form.Web.State

  @type place :: %{
          path: String.t(),
          field: map(),
          key: map(),
          row: non_neg_integer() | nil
        }

  @doc """
  The `{label, value}` options of a `:search` key, its bare values their own labels.
  """
  @spec options(map()) :: list()
  def options(key), do: RelationLoader.field_options(%{options: key.options}, %{})

  @doc """
  The place `filter` names when it is a `:search` key of a top-level key map or key list row of the
  form, `nil` otherwise.
  """
  @spec place(term(), State.t()) :: place() | nil
  def place(filter, state) when is_binary(filter) do
    with [field_name | rest] <- String.split(filter, "."),
         %{} = field <- Enum.find(state.static.fields, &(Atom.to_string(&1.name) == field_name)),
         {:ok, row, key_name} <- row_and_key(field.type, rest),
         %{type: :select, mode: :search} = key <- find_key(field, key_name, state) do
      %{path: filter, field: field, key: key, row: row}
    else
      _not_a_key -> nil
    end
  end

  def place(_filter, _state), do: nil

  defp row_and_key(:key_map, [key_name]), do: {:ok, nil, key_name}

  defp row_and_key(:key_list, [row, key_name]) do
    case Integer.parse(row) do
      {index, ""} when index >= 0 -> {:ok, index, key_name}
      _not_an_index -> :error
    end
  end

  defp row_and_key(_type, _rest), do: :error

  defp find_key(%{type: :key_map} = field, name, state),
    do: Enum.find(KeyMap.keys(field, state), &(to_string(&1.name) == name))

  defp find_key(%{type: :key_list} = field, name, state),
    do: Enum.find(KeyList.keys(field, state), &(to_string(&1.name) == name))

  @doc "The value the form holds at `place`, `nil` when its row or its key holds none."
  @spec value(place(), State.t()) :: term()
  def value(_place, %{form: nil}), do: nil

  def value(%{field: field, key: key, row: row}, %{form: form}) do
    held = Phoenix.HTML.Form.input_value(form, field.name)
    row = if row, do: held |> KeyList.rows() |> Enum.at(row), else: held
    row |> plain() |> Map.get(to_string(key.name))
  end

  @doc """
  Handles the `relation_<action>` event of a key picker at `place`.
  """
  @spec handle(String.t(), map(), place(), State.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle("focus", _params, place, state, socket),
    do: {:noreply, show(socket, state, place, nil, 1, [])}

  def handle("search", params, place, state, socket) do
    term = params["_search_" <> place.path] || params["value"] || ""
    term = if term == "", do: nil, else: term
    {:noreply, show(socket, state, place, term, 1, [])}
  end

  def handle("load_more", _params, place, state, socket) do
    held = held(state, place)

    new_socket =
      show(socket, state, place, held[:search_term], (held[:page] || 1) + 1, held[:options] || [])

    {:noreply, new_socket}
  end

  def handle("close_dropdown", _params, place, state, socket) do
    case held(state, place) do
      %{dropdown_open?: true} = held ->
        shut = %{held | dropdown_open?: false} |> Map.merge(%{options: [], search_term: nil})
        {:noreply, put_held(socket, state, place, Map.update(shut, :drawn, 1, &(&1 + 1)))}

      _shut ->
        {:noreply, socket}
    end
  end

  def handle(action, params, place, state, socket) when action in ["select", "clear"] do
    case SubmitHandler.field_protected?(place.field, state) do
      true ->
        {:noreply, socket}

      false ->
        value = if action == "select", do: params["id"] || params["value"] || "", else: nil
        held = held(state, place)
        drawn = Map.get(held, :drawn, 0)
        drawn = if action == "select", do: drawn + 1, else: drawn

        new_state =
          state
          |> State.update(
            relation_options:
              Map.put(state.relation_options, place.path, %{dropdown_open?: false, drawn: drawn}),
            dirty?: true
          )
          |> RelationHandler.revalidate_form(%{place.field.name => written(state, place, value)})

        {:noreply, Phoenix.Component.assign(socket, :form_state, new_state)}
    end
  end

  def handle(_action, _params, _place, _state, socket), do: {:noreply, socket}

  defp show(socket, state, place, term, page, shown) do
    matched =
      case term do
        nil -> options(place.key)
        term -> place.key |> options() |> RelationLoader.matching_options(term)
      end

    {options, more?} =
      RelationLoader.page_of(matched, %{mode: :search, page_size: place.key.page_size}, page)

    held = %{
      options: RelationLoader.append_page(shown, options),
      has_more?: more?,
      page: page,
      search_term: term,
      dropdown_open?: true,
      drawn: Map.get(held(state, place), :drawn, 0)
    }

    put_held(socket, state, place, held)
  end

  defp held(state, place), do: Map.get(state.relation_options || %{}, place.path, %{})

  defp put_held(socket, state, place, held) do
    new_state =
      State.update(state, relation_options: Map.put(state.relation_options, place.path, held))

    Phoenix.Component.assign(socket, :form_state, new_state)
  end

  # The whole value of the field with `value` written under the place's key, as params: a key
  # map's map, or a key list's rows, each a map with string keys.
  defp written(state, %{row: nil} = place, value) do
    state.form
    |> Phoenix.HTML.Form.input_value(place.field.name)
    |> plain()
    |> Map.put(to_string(place.key.name), value)
  end

  defp written(state, %{row: row} = place, value) do
    state.form
    |> Phoenix.HTML.Form.input_value(place.field.name)
    |> KeyList.rows()
    |> Enum.map(&plain/1)
    |> List.update_at(row, &Map.put(&1, to_string(place.key.name), value))
  end

  defp plain(%{} = held) when not is_struct(held),
    do: Map.new(held, fn {key, value} -> {to_string(key), value} end)

  defp plain(_none), do: %{}
end
