defmodule MishkaGervaz.Form.Web.Events.RelationHandler do
  @moduledoc """
  Handles relation field events for search, multi-select, and dropdown state.

  Follows the same pattern as `MishkaGervaz.Table.Web.Events.RelationFilterHandler`.

  ## Events Handled

  - `search` - Search options by term (debounced)
  - `focus` - Open dropdown and load initial options
  - `close_dropdown` - Close dropdown on click-away; the search box is drawn anew (`:drawn`), so
    text typed into it and not picked is dropped and the box shows what the field holds. A shut
    list changes nothing: the click-away fires on every click outside the select, and a redraw
    there would close a native `<select>` of the same form that the click just opened
  - `select` - Single select (for :search mode): the picked option picked again empties a
    relation's picker, and keeps a `:select`'s pick, as a native select does
  - `toggle` - Toggle selection (for :search_multi mode)
  - `clear` - Clear all selections; the search box keeps its place (`:drawn` is kept), so the
    clear button of a search select can hand the focus back to it
  - `load_more` - Load next page of options; a group the page before ended in goes on under the
    one heading

  A `:select` in `:search` mode (`MishkaGervaz.Form.Types.Field.Select.search?/1`) is handled here
  as a relation in `:search` mode with no resource.

  ## Customization

      defmodule MyApp.Form.RelationHandler do
        use MishkaGervaz.Form.Web.Events.RelationHandler

        def handle("toggle", params, state, socket) do
          super("toggle", params, state, socket)
        end
      end

  Top-level helpers (`get_field/2`, `get_search_term/2`,
  `validate_min_chars/2`, `resolve_selected_options/3`, `revalidate_form/3`,
  `update_relation_state/5`, `reload_dependent_fields/3`, etc.) are public
  so user overrides can reuse them — they live outside the `__using__`
  macro to avoid per-consumer compile cost.

  See `MishkaGervaz.Form.Web.Events`,
  `MishkaGervaz.Form.Web.DataLoader.RelationLoader`, and the sibling
  sub-handlers.
  """

  alias MishkaGervaz.Form.Types.Field.Select
  alias MishkaGervaz.Form.Web.{State, DataLoader}
  alias MishkaGervaz.Form.Web.Events.ValidationHandler

  @type state :: State.t()
  @type socket :: Phoenix.LiveView.Socket.t()
  @type params :: map()

  @callback handle(action :: String.t(), params :: params(), state :: state(), socket :: socket()) ::
              {:noreply, socket()}

  @doc false
  def do_handle("search", params, state, socket) do
    with {:ok, field_atom, field} <- get_field(params, state),
         {:ok, search_term} <- get_search_term(params, field_atom) do
      if validate_min_chars(search_term, params) == :ok do
        relation_mod = relation_loader(state)

        case relation_mod.search_options(field, state, search_term) do
          {:ok, options, has_more?} ->
            socket =
              update_relation_state(
                socket,
                state,
                field_atom,
                %{
                  options: options,
                  has_more?: has_more?,
                  page: 1
                },
                selected_options: resolve_selected_options(field, state, field_atom),
                dropdown_open?: true,
                search_term: search_term
              )

            {:noreply, socket}

          {:error, _reason} ->
            {:noreply, socket}
        end
      else
        selected_options = resolve_selected_options(field, state, field_atom)
        relation_mod = relation_loader(state)

        case relation_mod.load_options(field, state) do
          {:ok, options, has_more?} ->
            merged = prepend_selected(selected_options, options)

            socket =
              update_relation_state(
                socket,
                state,
                field_atom,
                %{
                  options: merged,
                  has_more?: has_more?,
                  page: 1
                },
                selected_options: selected_options,
                dropdown_open?: true,
                search_term: nil
              )

            {:noreply, socket}

          {:error, _reason} ->
            {:noreply, socket}
        end
      end
    else
      _ -> {:noreply, socket}
    end
  end

  def do_handle("focus", params, state, socket) do
    with {:ok, field_atom, field} <- get_field(params, state) do
      selected_options = resolve_selected_options(field, state, field_atom)
      relation_mod = relation_loader(state)

      case relation_mod.load_options(field, state) do
        {:ok, options, has_more?} ->
          merged = prepend_selected(selected_options, options)

          socket =
            update_relation_state(
              socket,
              state,
              field_atom,
              %{
                options: merged,
                has_more?: has_more?,
                page: 1
              },
              selected_options: selected_options,
              dropdown_open?: true,
              search_term: nil
            )

          {:noreply, socket}

        {:error, _reason} ->
          {:noreply, socket}
      end
    else
      _ -> {:noreply, socket}
    end
  end

  def do_handle("close_dropdown", params, state, socket) do
    with {:ok, field_atom, _field} <- get_field(params, state),
         current_opts = get_current_opts(state, field_atom),
         true <- Map.get(current_opts, :dropdown_open?, false) do
      selected_options = Map.get(current_opts, :selected_options, [])

      relation_options =
        Map.put(state.relation_options, field_atom, %{
          options: [],
          has_more?: false,
          page: 1,
          selected_options: selected_options,
          dropdown_open?: false,
          drawn: Map.get(current_opts, :drawn, 0) + 1
        })

      state = State.update(state, relation_options: relation_options)
      socket = Phoenix.Component.assign(socket, :form_state, state)
      {:noreply, socket}
    else
      _ -> {:noreply, socket}
    end
  end

  def do_handle("select", params, state, socket) do
    with {:ok, field_atom, field} <- get_field(params, state) do
      value = params["id"] || params["value"] || ""
      label = params["label"] || ""
      current_value = Map.get(state.field_values, field_atom)

      {new_field_values, new_selected_options, form_value} =
        if to_string(current_value) == to_string(value) and not Select.search?(field) do
          {Map.delete(state.field_values, field_atom), [], nil}
        else
          {Map.put(state.field_values, field_atom, value), [{label, value}], value}
        end

      relation_options =
        Map.put(state.relation_options, field_atom, %{
          options: [],
          has_more?: false,
          page: 1,
          selected_options: new_selected_options,
          dropdown_open?: false,
          drawn: state |> get_current_opts(field_atom) |> Map.get(:drawn, 0)
        })

      state =
        State.update(state,
          field_values: new_field_values,
          relation_options: relation_options,
          dirty?: true
        )

      state = revalidate_form(state, field_atom, form_value)
      socket = Phoenix.Component.assign(socket, :form_state, state)
      socket = reload_dependent_fields(socket, state, field_atom)

      {:noreply, socket}
    else
      _ -> {:noreply, socket}
    end
  end

  def do_handle("toggle", params, state, socket) do
    with {:ok, field_atom, _field} <- get_field(params, state),
         {:ok, value, label} <- get_toggle_params(params) do
      current_list = get_current_selected_list(state, field_atom)
      is_selected = value in current_list

      new_list = toggle_value(current_list, value, is_selected)

      new_selected_options =
        toggle_selected_option(state, field_atom, value, label, is_selected)

      current_opts = get_current_opts(state, field_atom)

      relation_options =
        Map.put(state.relation_options, field_atom, %{
          options: Map.get(current_opts, :options, []),
          has_more?: Map.get(current_opts, :has_more?, false),
          page: Map.get(current_opts, :page, 1),
          selected_options: new_selected_options,
          dropdown_open?: Map.get(current_opts, :dropdown_open?, false),
          drawn: Map.get(current_opts, :drawn, 0)
        })

      new_field_values =
        if new_list == [],
          do: Map.delete(state.field_values, field_atom),
          else: Map.put(state.field_values, field_atom, new_list)

      state =
        State.update(state,
          field_values: new_field_values,
          relation_options: relation_options,
          dirty?: true
        )

      state = revalidate_form(state, field_atom, new_list)
      socket = Phoenix.Component.assign(socket, :form_state, state)
      socket = reload_dependent_fields(socket, state, field_atom)

      # The browser empties the search box at a pick, so the list goes back to every option too.
      case current_opts do
        %{dropdown_open?: true, search_term: term} when term not in [nil, ""] ->
          every_option = %{"filter" => params["filter"], "value" => ""}
          do_handle("search", every_option, socket.assigns.form_state, socket)

        _not_searched ->
          {:noreply, socket}
      end
    else
      _ -> {:noreply, socket}
    end
  end

  def do_handle("clear", params, state, socket) do
    with {:ok, field_atom, _field} <- get_field(params, state) do
      relation_options =
        Map.put(state.relation_options, field_atom, %{
          options: [],
          has_more?: false,
          page: 1,
          selected_options: [],
          dropdown_open?: false,
          drawn: Map.get(get_current_opts(state, field_atom), :drawn, 0)
        })

      state =
        state
        |> State.update(
          field_values: Map.delete(state.field_values, field_atom),
          relation_options: relation_options,
          dirty?: true
        )
        |> revalidate_form(field_atom, nil)

      socket = Phoenix.Component.assign(socket, :form_state, state)
      socket = reload_dependent_fields(socket, state, field_atom)
      {:noreply, socket}
    else
      _ -> {:noreply, socket}
    end
  end

  def do_handle("load_more", params, state, socket) do
    with {:ok, field_atom, field} <- get_field(params, state) do
      current_opts = get_current_opts(state, field_atom)
      current_page = Map.get(current_opts, :page, 1)
      search_term = Map.get(current_opts, :search_term)
      relation_mod = relation_loader(state)

      result =
        if search_term do
          relation_mod.search_options(field, state, search_term, page: current_page + 1)
        else
          relation_mod.load_options(field, state, page: current_page + 1)
        end

      case result do
        {:ok, options, has_more?} ->
          selected_options = Map.get(current_opts, :selected_options, [])
          filtered_new = reject_selected(selected_options, options)

          merged =
            DataLoader.RelationLoader.append_page(
              Map.get(current_opts, :options, []),
              filtered_new
            )

          socket =
            update_relation_state(
              socket,
              state,
              field_atom,
              %{
                options: merged,
                has_more?: has_more?,
                page: current_page + 1
              },
              keep_selected: true,
              dropdown_open?: true,
              search_term: search_term
            )

          {:noreply, socket}

        {:error, _reason} ->
          {:noreply, socket}
      end
    else
      _ -> {:noreply, socket}
    end
  end

  def do_handle(_action, _params, _state, socket) do
    {:noreply, socket}
  end

  @doc """
  The relation loader the form of `state` reads its options through: the one its resource's
  `data_loader` names (`relation MyApp.Form.RelationLoader`), else the default, so a search, a
  focus, a page more and a picked label read as the form's first load does.
  """
  @spec relation_loader(state()) :: module()
  def relation_loader(%{static: %{resource: resource}})
      when is_atom(resource) and not is_nil(resource) do
    case MishkaGervaz.Resource.Info.Form.data_loader(resource) do
      %{relation: loader} when is_atom(loader) and not is_nil(loader) -> loader
      _default -> DataLoader.Default.relation_loader()
    end
  end

  def relation_loader(_state), do: DataLoader.Default.relation_loader()

  @doc false
  def get_field(params, state) do
    field_name = params["filter"] || params["field"]
    field_atom = String.to_existing_atom(field_name)
    field = Enum.find(state.static.fields, &(&1.name == field_atom))

    if field do
      {:ok, field_atom, field}
    else
      {:error, :field_not_found}
    end
  rescue
    ArgumentError -> {:error, :invalid_field_name}
  end

  @doc false
  def get_search_term(params, field_atom) do
    search_key = "_search_#{field_atom}"
    search_term = params[search_key] || params["value"] || ""
    {:ok, search_term}
  end

  @doc false
  def validate_min_chars(search_term, params) do
    min_chars = String.to_integer(params["min-chars"] || "1")

    if String.length(search_term) >= min_chars do
      :ok
    else
      {:error, :below_min_chars}
    end
  end

  @doc false
  def get_toggle_params(params) do
    value = to_string(params["id"] || "")
    label = params["label"] || ""
    {:ok, value, label}
  end

  @doc false
  def get_current_opts(state, field_atom) do
    Map.get(state.relation_options, field_atom, %{})
  end

  @doc false
  def get_current_selected_list(state, field_atom) do
    case Map.get(state.field_values, field_atom) do
      nil -> []
      "" -> []
      [] -> []
      list when is_list(list) -> Enum.map(list, &to_string/1) |> Enum.reject(&(&1 == ""))
      single -> [to_string(single)]
    end
  end

  @doc false
  def resolve_selected_options(field, state, field_atom) do
    known = state |> get_current_opts(field_atom) |> Map.get(:selected_options, [])

    state
    |> get_current_selected_list(field_atom)
    |> named_picks(known, &relation_loader(state).resolve_selected(field, state, &1))
  end

  @doc """
  The state with the label of what each searched relation or select of `names` holds, for a value that
  came with the form or from the page instead of from the field's list, which brings its label along.
  A label already known is not read again.
  """
  @spec name_picks(state(), [atom()]) :: state()
  def name_picks(%{static: %{fields: fields}} = state, names) do
    named =
      for %{name: name, type: type, mode: mode} = field <- fields,
          name in names and type in [:relation, :select],
          mode in [:search, :search_multi, :load_more],
          get_current_selected_list(state, name) != [],
          into: %{} do
        picks = resolve_selected_options(field, state, name)
        {name, state |> get_current_opts(name) |> Map.put(:selected_options, picks)}
      end

    State.update(state, relation_options: Map.merge(state.relation_options, named))
  end

  @doc """
  The `{label, value}` of each id of `picked`: from `known`, what the open or shut list was last drawn
  with, else from `resolve`, asked once for the ids `known` does not hold. So a list that a search
  narrows still says what is picked, and only a label that is not known costs a read.

      iex> resolve = fn ids -> {:ok, Enum.map(ids, &{"Name of " <> &1, &1})} end
      iex> MishkaGervaz.Form.Web.Events.RelationHandler.named_picks(["2"], [{"One", "1"}], resolve)
      [{"Name of 2", "2"}]
  """
  @spec named_picks([String.t()], list(), ([String.t()] -> {:ok, list()} | {:error, term()})) ::
          list()
  def named_picks([], known, _resolve), do: known

  def named_picks(picked, known, resolve) do
    kept = Enum.filter(known, fn {_label, value} -> to_string(value) in picked end)

    case picked -- Enum.map(kept, fn {_label, value} -> to_string(value) end) do
      [] ->
        kept

      missing ->
        case resolve.(missing) do
          {:ok, resolved} -> kept ++ resolved
          {:error, _reason} -> kept
        end
    end
  end

  @doc false
  def prepend_selected([], options), do: options
  def prepend_selected(selected, options), do: selected ++ reject_selected(selected, options)

  @doc false
  def reject_selected([], options), do: options

  def reject_selected(selected, options) do
    selected_values = MapSet.new(selected, fn {_, v} -> to_string(v) end)
    selected? = fn {_, v} -> MapSet.member?(selected_values, to_string(v)) end

    Enum.flat_map(options, fn
      {group_label, opts} when is_list(opts) ->
        case Enum.reject(opts, selected?) do
          [] -> []
          rest -> [{group_label, rest}]
        end

      option ->
        if selected?.(option), do: [], else: [option]
    end)
  end

  @doc false
  def toggle_value(current_list, value, true), do: Enum.reject(current_list, &(&1 == value))
  def toggle_value(current_list, value, false), do: current_list ++ [value]

  @doc false
  def toggle_selected_option(state, field_atom, value, label, is_selected) do
    current_opts = get_current_opts(state, field_atom)
    current_selected = Map.get(current_opts, :selected_options, [])

    if is_selected do
      Enum.reject(current_selected, fn {_, v} -> to_string(v) == value end)
    else
      current_selected ++ [{label, value}]
    end
  end

  @doc false
  def revalidate_form(state, field_atom, value),
    do: revalidate_form(state, %{field_atom => value})

  @doc """
  Validates the form with the relation `values` picked, after the form's `on_validate` hook, as a
  typed change is: the hook gets the form's params with the picks in them, and `_target` naming the
  first one, so a value made from a picked relation (a slug made with the picked site's languages)
  follows the pick. Errors the hook returns are the ones shown; otherwise the form's validation
  handler builds them, as it does for a typed change: before a new record's first save, those of
  the fields that declare `live_errors`.
  """
  @spec revalidate_form(MishkaGervaz.Form.Web.State.t(), map()) ::
          MishkaGervaz.Form.Web.State.t()
  def revalidate_form(state, values) when is_map(values) do
    case state.form do
      nil ->
        state

      form ->
        picked =
          Enum.reduce(values, AshPhoenix.Form.params(form.source), fn {field_atom, value}, acc ->
            Map.put(acc, to_string(field_atom), if(value == "__nil__", do: nil, else: value))
          end)

        {form_params, hook_errors} = run_on_validate(state, picked, Map.keys(values))

        validated =
          form.source
          |> AshPhoenix.Form.validate(form_params)
          |> Phoenix.Component.to_form()

        handler = MishkaGervaz.Form.Web.Events.validation_handler(state)

        errors =
          cond do
            is_map(hook_errors) ->
              hook_errors

            form.source.submitted_once? or form.source.type != :create ->
              handler.build_errors(validated)

            true ->
              ValidationHandler.unsaved_errors(handler, state, validated, form_params)
          end

        State.update(state, form: validated, errors: errors)
    end
  end

  defp run_on_validate(state, form_params, [field_atom | _rest]) do
    params = %{"_target" => ["form", to_string(field_atom)], "form" => form_params}

    case MishkaGervaz.Form.Web.Events.run_hook(state, :on_validate, [params, state]) do
      {%{"form" => %{} = result}, errors} when is_map(errors) -> {result, errors}
      %{"form" => %{} = result} -> {result, nil}
      _no_hook -> {form_params, nil}
    end
  end

  defp run_on_validate(_state, form_params, []), do: {form_params, nil}

  @doc false
  def update_relation_state(socket, state, field_atom, result, opts \\ []) do
    current_opts = get_current_opts(state, field_atom)

    selected_options =
      if Keyword.get(opts, :keep_selected, false) do
        Map.get(current_opts, :selected_options, [])
      else
        Keyword.get(opts, :selected_options, [])
      end

    dropdown_open? = Keyword.get(opts, :dropdown_open?, true)

    search_term =
      if Keyword.has_key?(opts, :search_term) do
        Keyword.get(opts, :search_term)
      else
        Map.get(current_opts, :search_term)
      end

    relation_options =
      Map.put(state.relation_options, field_atom, %{
        options: result.options,
        has_more?: result.has_more?,
        page: result.page,
        selected_options: selected_options,
        dropdown_open?: dropdown_open?,
        search_term: search_term,
        drawn: Map.get(current_opts, :drawn, 0)
      })

    state = State.update(state, relation_options: relation_options)
    Phoenix.Component.assign(socket, :form_state, state)
  end

  @doc """
  Empties every field that depends on `changed_field_atom`, directly or down the chain, and loads
  the options each one can offer now.

  Each dependent loses its value in `state.field_values` and is set to `nil` in the form's params,
  so a value picked under the old parent is never saved. A dependent is loaded again when its own
  parent still has a value, or when its options come from the state.
  """
  @spec reload_dependent_fields(socket(), state(), atom()) :: socket()
  def reload_dependent_fields(socket, state, changed_field_atom) do
    fields = state.static.fields

    dependents =
      MishkaGervaz.Helpers.find_all_dependents(MapSet.new([changed_field_atom]), fields)

    case MapSet.to_list(dependents) do
      [] ->
        socket

      names ->
        cleared = State.update(state, field_values: Map.drop(state.field_values, names))

        to_load =
          Enum.filter(fields, fn field ->
            MapSet.member?(dependents, field.name) and
              DataLoader.Helpers.loadable_dependent?(field, cleared)
          end)

        load_names = MapSet.new(to_load, & &1.name)

        relation_options =
          Enum.reduce(names, state.relation_options, fn name, acc ->
            Map.put(acc, name, %{
              options: [],
              has_more?: false,
              loading?: MapSet.member?(load_names, name),
              page: 1,
              selected_options: [],
              dropdown_open?: false
            })
          end)

        state =
          cleared
          |> State.update(relation_options: relation_options)
          |> revalidate_form(Map.new(names, &{&1, nil}))

        socket = Phoenix.Component.assign(socket, :form_state, state)

        Enum.reduce(to_load, socket, fn field, acc ->
          DataLoader.load_relation_options(acc, state, field.name)
        end)
    end
  end

  defmacro __using__(_opts) do
    quote do
      @behaviour MishkaGervaz.Form.Web.Events.RelationHandler

      @impl true
      def handle(action, params, state, socket) do
        MishkaGervaz.Form.Web.Events.RelationHandler.do_handle(action, params, state, socket)
      end

      defoverridable handle: 4
    end
  end
end

defmodule MishkaGervaz.Form.Web.Events.RelationHandler.Default do
  @moduledoc false
  use MishkaGervaz.Form.Web.Events.RelationHandler
end
