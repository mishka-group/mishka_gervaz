defmodule MishkaGervaz.Table.Dsl.Realtime do
  @moduledoc """
  Realtime entity DSL definition for table configuration.

  Defines PubSub configuration for live updates.
  Supports both inline and block syntax:

      # Inline
      realtime prefix: "site"

      # Block
      realtime do
        prefix "site"
        pubsub MyApp.Endpoint
      end

  ## Event names of its own

  A table subscribes to `prefix:created|updated|destroyed`. A resource that publishes under words
  of its own (`publish_all :update, [:site_id, "changed"]`) names them with `events`; a broadcast
  on one carries the Ash notification as any other does, and reads its row the same way.

      realtime do
        prefix "automation:wait"
        events ["changed"]
      end

  ## Following other resources

  A table whose rows show something of another resource, an order count on a customer row say,
  follows that resource with `also`: `rows` turns each of its notifications into the ids of the
  table's rows to read again, a single id, a list or `nil`.

      realtime do
        prefix "customer"
        also MyApp.Order, rows: fn notification -> notification.data.customer_id end
      end

  The table subscribes to the other resource's topics too, `prefix:created|updated|destroyed`
  and, for a user with a site, `prefix:<site_id>:...`, where `prefix` is the `also`'s own or, by
  default, the other resource's `pub_sub` prefix, and its `events` when it names words of its own
  (`also MyApp.Card, prefix: "card", events: ["changed"], rows: ...`). Only rows the table shows are read again, through
  the table's read with its filters, as `MishkaGervaz.Table.Web.Live.touch/2` reads them: a row the
  read still returns is drawn again in its place, one it no longer returns leaves the list, and an
  id of a row not shown is left alone. A notification of the table's own resource is handled as
  before. A table that only follows other resources may leave its own `prefix` out.

  With `slide_in true`, an id of a row not shown is read too, in the same read as the rest of the
  burst: a row the other resource's change brings into the view, a refund on an order a Refunds
  table did not list yet say, slides in first with the highlight of a created row, and one the read
  does not return stays out.

      also MyApp.Refund, rows: fn notification -> notification.data.order_id end, slide_in: true

  A change of a followed resource that belongs to another site than a site user's (its
  multitenancy attribute holds another site) is dropped before `rows` is asked, so it costs that
  user's table no read, as the table's own resource's changes are dropped.
  """

  @also_schema [
    resource: [
      type: :atom,
      required: true,
      doc: "The other resource whose notifications the table follows."
    ],
    rows: [
      type: {:fun, 1},
      required: true,
      doc:
        "Function `fn notification -> ids end` naming the table's rows to read again: an id, a list of ids, or `nil` for none."
    ],
    prefix: [
      type: :string,
      doc: "Topic prefix the other resource publishes under (default: its `pub_sub` prefix)."
    ],
    events: [
      type: {:list, :string},
      default: ["created", "updated", "destroyed"],
      doc: "The event names of the other resource's topics the table subscribes to."
    ],
    slide_in: [
      type: :boolean,
      default: false,
      doc:
        "Read the rows `rows` names that the table does not show too: each the table's read returns slides in first, highlighted as a created row is, and one it does not return stays out."
    ]
  ]

  @schema [
    enabled: [
      type: :boolean,
      default: true,
      doc: "Enable realtime updates."
    ],
    pubsub: [
      type: {:behaviour, Phoenix.PubSub},
      doc: "PubSub module."
    ],
    prefix: [
      type: :string,
      doc: "Topic prefix (e.g., \"component\" -> \"component:created\")."
    ],
    events: [
      type: {:list, :string},
      default: ["created", "updated", "destroyed"],
      doc:
        "The event names of the topics the table subscribes to, `prefix:<event>` and `prefix:<site_id>:<event>`, for a resource that publishes under words of its own (`publish_all :update, [:site_id, \"changed\"]`)."
    ],
    visible: [
      type: {:fun, 2},
      doc: "Function `fn record, user -> boolean` for filtering updates."
    ]
  ]

  @doc false
  def schema, do: @schema

  @doc false
  def also_schema, do: @also_schema

  defp also_entity do
    %Spark.Dsl.Entity{
      name: :also,
      describe: "Another resource whose notifications read some of the table's rows again.",
      target: MishkaGervaz.Table.Entities.Realtime.Also,
      args: [:resource],
      schema: @also_schema
    }
  end

  @doc """
  Returns the realtime entity definition.
  """
  def entity do
    %Spark.Dsl.Entity{
      name: :realtime,
      describe: "PubSub configuration for live updates.",
      target: MishkaGervaz.Table.Entities.Realtime,
      schema: @schema,
      entities: [also: [also_entity()]],
      singleton_entity_keys: [:realtime]
    }
  end
end
