# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_gervaz/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaGervaz.Form.Web.Events.LatePicks do
  @moduledoc """
  Keeps a pick in a form when a change of another field was posted before the pick was drawn.

  The form's `picks` count the picks in a searched select, a combobox, a calendar and a searched key of
  a key map or key list, as `MishkaGervaz.LatePicks` says. Of each change and each save, `settle/2` puts
  the picks its page had not drawn into the posted values, before any hook reads them.

  A value a person gives the same field after the pick, such as a text typed in the combobox, stands
  over the pick. A relation's hidden input is no part of the form's values, so a posted one changes
  nothing.

  `MishkaGervaz.Form.Web.Live` calls both functions around each event of the form.
  """

  alias MishkaGervaz.Form.Web.Events.KeyPickerHandler
  alias MishkaGervaz.Form.Web.State
  alias MishkaGervaz.LatePicks

  @picks ~w(relation_select relation_toggle relation_clear combobox_select field_change) ++
           ~w(picker_day picker_time picker_clear)

  @mark LatePicks.name()
  @empty [nil, "", []]

  @doc """
  The params of a posted form with the picks its page had not drawn put into `params["form"]`, and
  the state that waits only for the picks that are still not drawn. Params that carry no count come back as they are.

  A pick is put in only where the form posts the field, as the browser posts it: nothing picked is `""`.
  """
  @spec settle(map(), State.t()) :: {map(), State.t()}
  def settle(%{@mark => _drawn} = params, %{picks: picks} = state) do
    {late, params} = LatePicks.posted(params, picks)
    waiting = Map.reject(late, fn {path, _pick} -> touched?(params["_target"], path) end)

    {Enum.reduce(waiting, params, &put_pick(&2, elem(&1, 0), state)),
     State.update(state, picks: %{picks | late: waiting})}
  end

  def settle(params, state), do: {params, state}

  @doc """
  The state after `event`, with the values a pick changed counted: the picked field's own, those of the
  fields it emptied, and those the form's hook made from it. Of a change, the fields it emptied because
  they wait for the changed one are counted.

  A key map or a key list is counted by the key that was picked in it, so what is typed beside that key
  stays.
  """
  @spec note(State.t(), State.t(), String.t(), map()) :: State.t()
  def note(state, before, event, params) when event in @picks do
    fields = for %{name: name} <- state.static.fields, do: [to_string(name)]

    (List.wrap(key_path(params["filter"], state)) ++ fields)
    |> Enum.filter(&changed?(held(state, &1), held(before, &1)))
    |> counted(state)
  end

  def note(state, before, "validate", params) do
    waiting =
      for %{name: name, depends_on: parent} when parent != nil <- state.static.fields,
          do: [to_string(name)]

    waiting
    |> Enum.reject(&touched?(params["_target"], &1))
    |> Enum.filter(&(held(state, &1) in @empty and held(before, &1) not in @empty))
    |> counted(state)
  end

  def note(state, _before, _event, _params), do: state

  defp counted([], state), do: state
  defp counted(paths, state), do: State.update(state, picks: LatePicks.made(state.picks, paths))

  defp changed?(value, before), do: value != before and not rows?(value)

  defp key_path(filter, state) do
    if KeyPickerHandler.place(filter, state), do: [String.split(filter, ".")]
  end

  defp rows?(value) when is_list(value), do: Enum.any?(value, &rows?/1)
  defp rows?(value), do: is_map(value) and not is_struct(value)

  defp held(state, [name]) do
    field = Enum.find(state.static.fields, &(to_string(&1.name) == name))
    State.Helpers.held_value(state, field)
  end

  defp held(state, key_path) do
    case key_path |> Enum.join(".") |> KeyPickerHandler.place(state) do
      nil -> nil
      place -> KeyPickerHandler.value(place, state)
    end
  end

  defp put_pick(%{"form" => %{} = form} = params, path, state) do
    case posted?(form, path) do
      true -> put_in(params, ["form" | path], state |> held(path) |> written())
      false -> params
    end
  end

  defp put_pick(params, _path, _state), do: params

  defp posted?(%{} = form, [key]), do: is_map_key(form, key)
  defp posted?(%{} = form, [key | keys]), do: posted?(form[key], keys)
  defp posted?(_text, _keys), do: false

  defp written(nil), do: ""
  defp written(values) when is_list(values), do: Enum.map(values, &to_string/1)
  defp written(value), do: to_string(value)

  defp touched?(["form" | touched], path), do: List.starts_with?(touched, path)
  defp touched?(_other, _path), do: false
end
