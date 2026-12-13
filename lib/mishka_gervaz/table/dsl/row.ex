defmodule MishkaGervaz.Table.Dsl.Row do
  @moduledoc """
  Row section DSL definition for table configuration.

  Defines row styling and behavior including click handling and selection.
  """

  alias MishkaGervaz.Table.Entities.RowOverride

  @row_class_schema [
    possible: [
      type: {:list, :string},
      default: [],
      doc: "Possible classes for Tailwind JIT extraction."
    ],
    apply: [
      type: {:fun, 1},
      doc: "Function `fn record -> [class | nil]`."
    ]
  ]

  defp row_class_section do
    %Spark.Dsl.Section{
      name: :class,
      describe: "Row class configuration for dynamic styling.",
      schema: @row_class_schema
    }
  end

  defp row_override_entity do
    %Spark.Dsl.Entity{
      name: :override,
      describe: "Row override configuration for custom rendering.",
      target: RowOverride,
      schema: RowOverride.opt_schema(),
      transform: {RowOverride, :transform, []}
    }
  end

  @row_schema [
    event: [
      type: :string,
      doc:
        "The event the whole row sends to the LiveView that mounts the table when it is pressed. The default table template draws it as a button over the row, reached with Tab and pressed with Enter; the row's checkbox, caret and actions stay above it. A row with a `path` opens its path instead."
    ],
    payload: [
      type: {:or, [{:fun, 1}, :map]},
      doc:
        "The values the row's `event` sends: a map, or `fn record -> map end`. `%{id: record.id}` when left out."
    ],
    path: [
      type: {:or, [{:fun, 1}, {:fun, 2}]},
      doc:
        "The path the whole row opens, `fn record -> path end` or `fn record, state -> path end`; `nil` leaves that row without one. The default table template draws it as a link over the row, reached with Tab and opened with Enter; the row's checkbox, caret and actions stay above it."
    ],
    selectable: [
      type: :boolean,
      default: false,
      doc: "Enable row selection checkboxes."
    ]
  ]

  @doc false
  def schema, do: @row_schema

  @doc """
  Returns the row section definition.
  """
  def section do
    %Spark.Dsl.Section{
      name: :row,
      describe: "Row styling and behavior.",
      schema: @row_schema,
      sections: [row_class_section()],
      entities: [row_override_entity()]
    }
  end
end
