defmodule MishkaGervaz.Behaviours.UIAdapter do
  @moduledoc """
  Behaviour for UI component adapters.

  Implement this behaviour to integrate any UI library:

  - Plain Tailwind CSS (default, `MishkaGervaz.UIAdapters.Tailwind`)
  - A custom component library
  - Database-driven dynamic components
  - Anything else with the same per-component shape

  ## Using the macro

  `use MishkaGervaz.Behaviours.UIAdapter` provides default implementations
  that delegate to a fallback module (Tailwind by default). Override only
  the components you need:

      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter

        # Override specific components — everything else uses Tailwind defaults.
        def button(assigns), do: MyAppWeb.Components.Button.button(assigns)
      end

  ## With a components module

  Pass your components module to auto-generate overrides for any function
  it exports:

      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter,
          components: MyAppWeb.Components
      end

  ## With a custom fallback

  Use a different fallback module instead of Tailwind:

      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter,
          fallback: MyAppWeb.Components.Base,
          components: MyAppWeb.Components.Custom
      end

  ## Pieces of your own, passed down a chain of adapters

  A library whose custom template draws pieces gervaz has no callback for names them in `pieces`.
  An adapter that falls back to it then passes those pieces on too, and may override them like any
  gervaz component, so a chain of adapters works at every level:

      defmodule MyLib.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter, pieces: [:finding_row]

        def finding_row(assigns), do: ~H"<div>{@message}</div>"
      end

      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter, fallback: MyLib.UIAdapter

        # Drawn by MyLib.UIAdapter unless overridden here:
        # def finding_row(assigns), do: ...
      end

  `__pieces__/0` lists an adapter's pieces, its own and those it took from its fallback. A piece
  named in `pieces` must be defined by the adapter or passed on by its fallback.

  ## Panels

  The `drawer/1`, `sheet/1` and `window/1` this macro sets up pass the adapter itself to the
  fallback's as `:ui`, so the icon in a panel's head is drawn by the adapter's own `icon/1`: an
  adapter that overrides `icon/1` for its own icon set has its names drawn in its panels' heads too.
  An adapter that overrides a panel and calls `super/1` keeps that.

  ## DSL usage

      presentation do
        ui_adapter MyAppWeb.UIAdapter
      end
  """

  @typedoc "Phoenix LiveView assigns map passed to every component function."
  @type assigns :: map()

  @typedoc "A `{function_name, docstring}` pair."
  @type component :: {atom(), String.t()}

  @components [
    {:text_input, "Render a text input"},
    {:select, "Render a select dropdown"},
    {:multi_select, "Render a multi-select with search support"},
    {:search_select, "Render a single-select with search support"},
    {:load_more_select, "Render a single-select with paginated load-more (no search input)"},
    {:checkbox, "Render a checkbox"},
    {:date_input, "Render a date input"},
    {:datetime_input, "Render a datetime input"},
    {:time_input, "Render a time of day input"},
    {:number_input, "Render a number input"},
    {:textarea, "Render a multi-line text input"},
    {:json_editor, "Render a JSON editor (textarea with formatting)"},
    {:toggle_input, "Render a boolean toggle switch"},
    {:range_input, "Render a range slider input"},
    {:string_list_input, "Render a dynamic string list input with add/remove buttons"},
    {:password_input, "Render a password input (masked text entry)"},
    {:combobox, "Render a combobox (text input with dropdown suggestions)"},
    {:choice_cards,
     "Render one choice as a card per option, each a radio with an optional second line and icon"},
    {:segmented_control, "Render one choice as a segmented control, each option a radio segment"},
    {:button, "Render a button"},
    {:icon, "Render an icon"},
    {:badge, "Render a badge/tag (variant :tag or :pill, optional leading dot)"},
    {:copy_button, "Render a copy-to-clipboard button for a value"},
    {:spinner, "Render a loading spinner"},
    {:nav_link, "Render a navigation link"},
    {:dropdown, "Render a dropdown menu"},
    {:empty_state, "Render empty state"},
    {:error_state, "Render error state"},
    {:loading_state, "Render loading state"},
    {:skeleton,
     "Render placeholder rows or a placeholder block that hold the room of what they stand in for while it loads"},
    {:alert, "Render a static alert/notice (info/warning/error/success/neutral)"},
    {:toast,
     "Render one toast: a short note with a tone, an optional Undo and link, and a Close"},
    {:drawer,
     "Render a drawer from the right side, a bottom sheet below 640px, for a form or a page"},
    {:sheet, "Render a bottom sheet, for a form or a page"},
    {:window,
     "Render a window in the middle of the screen, a bottom sheet below 640px, for a form or a short page"},
    {:question,
     "Render a question window (confirm dialog) with a tone, a title, a sentence, an optional typed answer and its two buttons"},
    {:table, "Render table wrapper"},
    {:table_header, "Render table header row"},
    {:th, "Render a table header cell"},
    {:tr, "Render a table row"},
    {:td, "Render a table cell"},
    {:date_range_container, "Render a date range container"},
    {:cell_empty, "Render empty cell value (nil/missing data)"},
    {:cell_text, "Render text cell value"},
    {:cell_number, "Render number cell value"},
    {:cell_date, "Render date cell value"},
    {:cell_datetime, "Render datetime cell value"},
    {:cell_code, "Render code/monospace cell value"},
    {:cell_array, "Render array/list container"},
    {:cell_tags, "Render a list of tags/chips with a +N inline expand/collapse toggle"},
    {:cell_avatars, "Render an overlapping avatar stack with a +N inline expand/collapse toggle"},
    {:cell_stacked, "Render a two-line cell: a primary line over a quieter secondary one"},
    {:cell_stats, "Render a wrapping row of icon+count markers and chips"},
    {:cell_bars, "Render a bar-gauge cell (a numeric value as filled bars + the number)"},
    {:filter_reset_button, "Render filter reset/clear button"},
    {:archive_toggle, "Render archive status toggle"},
    {:filter_tabs,
     "Render a `:tabs` filter: one tab, segment or chip per option, each with its count of rows"},
    {:bulk_action_bar, "Render bulk actions bar container"},
    {:bulk_action_button, "Render individual bulk action button"},
    {:pagination_container, "Render pagination container with page info"},
    {:pagination_nav_button, "Render pagination nav button (prev/next/first/last)"},
    {:pagination_page_button, "Render pagination page number button"},
    {:template_switcher, "Render template switcher container with buttons"},
    {:template_switcher_button, "Render template switcher button"},
    {:form_container, "Render the main form wrapper (phx-change, phx-submit)"},
    {:form_header, "Render a form header (title + description)"},
    {:form_footer, "Render a form footer (static content below the submit row)"},
    {:field_wrapper, "Render a field wrapper with label, input, and error display"},
    {:field_group, "Render a collapsible group of fields"},
    {:field_error, "Render a field error message display"},
    {:step_indicator, "Render wizard/tabs step progress indicator"},
    {:step_navigation, "Render wizard prev/next/submit navigation controls"},
    {:upload_dropzone, "Render a drag-drop file upload zone"},
    {:upload_preview, "Render a file preview thumbnail"},
    {:upload_progress, "Render an upload progress bar"},
    {:upload_file_input, "Render a styled file input (non-dropzone) upload control"},
    {:upload_existing_file, "Render an existing file card with remove button (for edit mode)"},
    {:nested_fields, "Render a container for nested form fields"},
    {:array_fields, "Render a container for array-of-maps fields"}
  ]

  @component_functions Enum.map(@components, &elem(&1, 0))

  for {name, doc} <- @components do
    @doc doc
    @callback unquote(name)(assigns()) :: Phoenix.LiveView.Rendered.t()
  end

  @optional_callbacks Enum.map(@component_functions, &{&1, 1})

  @doc """
  The list of every component function name on the behaviour. Useful for
  introspection and for tests that want to assert all functions are wired.
  """
  @spec component_functions() :: [atom()]
  def component_functions, do: @component_functions

  @doc """
  Resolves the `{module, function}` target a generated override should call,
  given the consuming module's `:components`, `:nested_components`,
  `:module_prefix`, and `:component_prefix` options.
  """
  @spec resolve_target(atom(), module(), boolean(), String.t() | nil, String.t() | nil) ::
          {module(), atom()}
  def resolve_target(func, components, nested?, module_prefix, component_prefix) do
    {target_module(func, components, nested?, module_prefix),
     target_function(func, component_prefix)}
  end

  defp target_function(func, nil), do: func
  defp target_function(func, prefix), do: String.to_atom("#{prefix}#{func}")

  defp target_module(_func, components, false, _module_prefix), do: components

  defp target_module(func, components, true, module_prefix) do
    submodule =
      func
      |> Atom.to_string()
      |> Macro.camelize()
      |> then(&"#{module_prefix || ""}#{&1}")
      |> String.to_atom()

    Module.concat(components, submodule)
  end

  @doc """
  Sets up an adapter that delegates every component to a fallback module,
  and optionally overrides specific components from a `:components` module.

  ## Options

    * `:fallback` — module providing the default implementations.
      Defaults to `MishkaGervaz.UIAdapters.Tailwind`.

    * `:pieces` — the adapter's own pieces beyond gervaz's callbacks (1-arity functions its
      custom templates draw). An adapter that falls back to this one passes them on as well.

    * `:components` — module to source overrides from. Each component
      function is wired only when the target module is loaded and
      exports the corresponding 1-arity function.

    * `:nested_components` — when `true`, look for each component under a
      submodule (e.g. `Components.Button.button/1`). When `false` (default),
      the components module is flat (e.g. `Components.button/1`).

    * `:module_prefix` — a string prepended to each submodule name when
      `nested_components: true`. Example: `"Mishka"` makes the macro look
      under `Components.MishkaButton.button/1`.

    * `:component_prefix` — a string prepended to each function name.
      Example: `"mc_"` makes the macro look up `mc_button/1` on the target
      module.

  ## Examples

      # All defaults from Tailwind
      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter
      end

      # Flat components module — Components.button/1
      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter,
          components: MyAppWeb.Components
      end

      # Nested style — Components.Button.button/1
      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter,
          components: MyAppWeb.Components,
          nested_components: true
      end

      # Module prefix — Components.MishkaButton.button/1
      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter,
          components: MyAppWeb.Components,
          nested_components: true,
          module_prefix: "Mishka"
      end

      # Function prefix — Components.mc_button/1
      defmodule MyAppWeb.UIAdapter do
        use MishkaGervaz.Behaviours.UIAdapter,
          components: MyAppWeb.Components,
          component_prefix: "mc_"
      end
  """
  defmacro __using__(opts \\ []) do
    fallback =
      opts
      |> Keyword.get(:fallback, MishkaGervaz.UIAdapters.Tailwind)
      |> Macro.expand(__CALLER__)

    components =
      case Keyword.get(opts, :components) do
        nil -> nil
        mod -> Macro.expand(mod, __CALLER__)
      end

    own_pieces = Keyword.get(opts, :pieces, [])
    inherited_pieces = inherited_pieces(fallback)

    piece_delegates =
      for piece <- inherited_pieces, piece not in @component_functions do
        quote do
          defdelegate unquote(piece)(assigns), to: unquote(fallback)
        end
      end

    overridable_pieces =
      for piece <- inherited_pieces, piece not in @component_functions, do: {piece, 1}

    nested_components = Keyword.get(opts, :nested_components, false)
    module_prefix = Keyword.get(opts, :module_prefix)
    component_prefix = Keyword.get(opts, :component_prefix)

    default_delegates =
      for func <- @component_functions do
        delegate(func, fallback)
      end

    component_overrides =
      if components do
        for func <- @component_functions do
          {target_mod, target_func} =
            __MODULE__.resolve_target(
              func,
              components,
              nested_components,
              module_prefix,
              component_prefix
            )

          quote do
            if Code.ensure_loaded?(unquote(target_mod)) and
                 function_exported?(unquote(target_mod), unquote(target_func), 1) do
              def unquote(func)(assigns), do: unquote(target_mod).unquote(target_func)(assigns)
            end
          end
        end
      else
        []
      end

    quote do
      @behaviour MishkaGervaz.Behaviours.UIAdapter
      use Phoenix.Component

      unquote_splicing(default_delegates)
      unquote_splicing(piece_delegates)

      defoverridable unquote(Enum.map(@component_functions, &{&1, 1}) ++ overridable_pieces)

      unquote_splicing(component_overrides)

      @gervaz_own_pieces unquote(own_pieces)
      @gervaz_inherited_pieces unquote(inherited_pieces)
      @before_compile MishkaGervaz.Behaviours.UIAdapter

      @doc false
      def __pieces__, do: Enum.uniq(@gervaz_inherited_pieces ++ @gervaz_own_pieces)
    end
  end

  @doc false
  defmacro __before_compile__(env) do
    own = Module.get_attribute(env.module, :gervaz_own_pieces)
    inherited = Module.get_attribute(env.module, :gervaz_inherited_pieces)

    missing =
      Enum.reject(own, &(&1 in inherited or Module.defines?(env.module, {&1, 1}, :def)))

    if missing != [] do
      raise CompileError,
        file: env.file,
        line: env.line,
        description:
          "#{inspect(env.module)} names #{inspect(missing)} in `pieces` but neither defines " <>
            "them nor takes them from its fallback"
    end
  end

  @doc """
  The pieces beyond gervaz's callbacks that `adapter` draws (`__pieces__/0`), or `[]` for an
  adapter that names none.
  """
  @spec pieces(module()) :: [atom()]
  def pieces(adapter) when is_atom(adapter) do
    if Code.ensure_loaded?(adapter) and function_exported?(adapter, :__pieces__, 0),
      do: adapter.__pieces__(),
      else: []
  end

  defp inherited_pieces(fallback) do
    case Code.ensure_compiled(fallback) do
      {:module, ^fallback} -> pieces(fallback)
      _not_loaded -> []
    end
  end

  @panel_functions [:drawer, :sheet, :window]

  # A drawer, a sheet or a window draws its head's icon through the adapter's own `icon/1`: the
  # adapter passes itself as `:ui`, unless an adapter that falls back to it passed itself first.
  defp delegate(func, fallback) when func in @panel_functions do
    quote do
      def unquote(func)(assigns),
        do: unquote(fallback).unquote(func)(Map.put_new(assigns, :ui, __MODULE__))
    end
  end

  defp delegate(func, fallback) do
    quote do
      defdelegate unquote(func)(assigns), to: unquote(fallback)
    end
  end
end
