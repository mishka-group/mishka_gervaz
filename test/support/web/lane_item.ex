defmodule MishkaGervaz.Test.Web.LaneItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.LanePageLive`'s `/lanes` table: cards in two lanes
  (`lane`, `"todo"` or `"done"`), read two at a time, newest first, and drawn by the stock
  `MishkaGervaz.Table.Templates.Table` or by `MishkaGervaz.Test.Web.LaneBoard`, which puts each
  card in its lane and loads more of one lane in place (`"load_more_group"`, `on_load_group`).

  Its URL is the page's own (`url_sync` in `:read_only` mode): the template switcher's press is
  handed to the page by the `on_template_switch` hook, which skips the table's own switch, and the
  page writes it into the URL.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  require Ash.Query

  mishka_gervaz do
    table do
      identity do
        name :lane_items
        route "/lanes"
        stream_name :lane_items
      end

      columns do
        default_sort position: :asc

        column :title
      end

      presentation do
        switchable_templates [
          MishkaGervaz.Table.Templates.Table,
          MishkaGervaz.Test.Web.LaneBoard
        ]
      end

      pagination do
        type :numbered
        page_size 2
      end

      hooks do
        on_load_group fn query, lane, _state -> Ash.Query.filter(query, lane == ^lane) end

        on_template_switch fn name, socket ->
          send(self(), {:lane_template, name})
          {:halt, socket}
        end
      end

      url_sync do
        enabled true
        mode :read_only
        params [:filters, :template]
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]

    read :master_read do
      pagination offset?: true, countable: true, required?: false
    end

    read :master_get
    read :tenant_read
    destroy :master_destroy
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    attribute :lane, :string, allow_nil?: false, public?: true
    attribute :position, :integer, allow_nil?: false, public?: true
  end
end
