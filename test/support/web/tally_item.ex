defmodule MishkaGervaz.Test.Web.TallyMark do
  @moduledoc """
  A mark on a `MishkaGervaz.Test.Web.TallyItem`, a resource of its own that the `/tally` table
  follows with `also`: each mark names the item it counts for in `item_id`. It publishes its
  changes through `MishkaGervaz.Test.Web.Endpoint` under `tally_mark:created|updated|destroyed`.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    data_layer: Ash.DataLayer.Ets,
    notifiers: [Ash.Notifier.PubSub]

  pub_sub do
    module MishkaGervaz.Test.Web.Endpoint
    prefix "tally_mark"

    publish_all :create, ["created"]
    publish_all :update, ["updated"]
    publish_all :destroy, ["destroyed"]
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id
    attribute :item_id, :uuid, allow_nil?: false, public?: true
  end
end

defmodule MishkaGervaz.Test.Web.TallyBadge do
  @moduledoc """
  A badge on a `MishkaGervaz.Test.Web.TallyItem`, a resource of its own that the `/tally` table
  follows with `also` and `slide_in true`: each badge names the item it is for in `item_id`, and
  the item's row slides into the table when the table's read returns it, shown or not. It publishes
  its changes through `MishkaGervaz.Test.Web.Endpoint` under `tally_badge:created|updated|destroyed`.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    data_layer: Ash.DataLayer.Ets,
    notifiers: [Ash.Notifier.PubSub]

  pub_sub do
    module MishkaGervaz.Test.Web.Endpoint
    prefix "tally_badge"

    publish_all :create, ["created"]
    publish_all :update, ["updated"]
    publish_all :destroy, ["destroyed"]
  end

  multitenancy do
    strategy :attribute
    attribute :site_id
    global? true
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]
  end

  attributes do
    uuid_primary_key :id
    attribute :item_id, :uuid, allow_nil?: false, public?: true
    attribute :site_id, :string, public?: true
  end
end

defmodule MishkaGervaz.Test.Web.TallyItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.TablePageLive`'s `/tally` table: a numbered list sorted by
  title, with a `:search` text filter on the title synced to the URL. Its realtime follows its own
  changes under `tally_item:*`, `tally_item:changed` among them, and, with `also`, the marks of
  `MishkaGervaz.Test.Web.TallyMark`, each of which reads the row of its `item_id` again if shown,
  and the badges of `MishkaGervaz.Test.Web.TallyBadge` with `slide_in true`, each of which reads
  the row of its `item_id` whether shown or not. Its `on_realtime` tells the page of each
  notification the table is handed (`{:tally_realtime, id}`).
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :tally_items
        route "/tally"
        stream_name :tally_items
      end

      columns do
        default_sort title: :asc

        column :title
      end

      filters do
        filter :search, :text do
          fields [:title]
        end
      end

      realtime do
        prefix "tally_item"
        pubsub MishkaGervaz.Test.PubSub
        events ["created", "updated", "destroyed", "changed"]

        also MishkaGervaz.Test.Web.TallyMark,
          rows: fn notification -> notification.data.item_id end

        also MishkaGervaz.Test.Web.TallyBadge,
          rows: fn notification -> notification.data.item_id end,
          slide_in: true,
          events: ["created", "updated", "destroyed", "changed"]
      end

      url_sync do
        enabled true
        mode :bidirectional
        params [:filters, :search]
      end

      hooks do
        on_realtime fn notification, socket ->
          send(self(), {:tally_realtime, notification.data.id})
          {:cont, socket}
        end
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      pagination offset?: true, keyset?: true, countable: true
    end

    read :master_get
    read :tenant_read
    destroy :master_destroy
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    create_timestamp :inserted_at
  end
end
