defmodule MishkaGervaz.Table.Entities.Realtime do
  @moduledoc """
  Entity struct for realtime configuration.

  `also` holds the other resources the table follows, each a
  `MishkaGervaz.Table.Entities.Realtime.Also`.

  See `MishkaGervaz.Table.Dsl.Realtime`.
  """

  @type t :: %__MODULE__{
          enabled: boolean(),
          pubsub: module() | nil,
          prefix: String.t() | nil,
          events: [String.t()],
          visible: (any(), any() -> boolean()) | nil,
          also: [MishkaGervaz.Table.Entities.Realtime.Also.t()],
          __spark_metadata__: map() | nil
        }

  defstruct enabled: true,
            pubsub: nil,
            prefix: nil,
            events: ["created", "updated", "destroyed"],
            visible: nil,
            also: [],
            __spark_metadata__: nil
end

defmodule MishkaGervaz.Table.Entities.Realtime.Also do
  @moduledoc """
  Entity struct for one other resource a table's realtime follows: a notification of `resource`
  is turned by `rows` into the ids of the table's rows to read again, and with `slide_in` the ids
  of rows the table does not show are read too.

  See `MishkaGervaz.Table.Dsl.Realtime`.
  """

  @type t :: %__MODULE__{
          resource: module(),
          rows: (Ash.Notifier.Notification.t() -> term() | [term()] | nil),
          prefix: String.t() | nil,
          events: [String.t()],
          slide_in: boolean(),
          __spark_metadata__: map() | nil
        }

  defstruct [
    :resource,
    :rows,
    prefix: nil,
    events: ["created", "updated", "destroyed"],
    slide_in: false,
    __spark_metadata__: nil
  ]
end
