defmodule MishkaGervaz.Test.Web.PickItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.TablePageLive`'s `/pick` table: a list sorted by title
  whose rows send `"pick_row"` with their title when pressed, and carry a Delete action.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :pick_items
        route "/pick"
        stream_name :pick_items
      end

      columns do
        default_sort title: :asc

        column :title
      end

      row do
        event "pick_row"
        payload fn record -> %{title: record.title} end
      end

      row_actions do
        action :delete, type: :destroy
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      pagination offset?: true, countable: true
    end

    read :master_get
    destroy :master_destroy
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
  end
end
