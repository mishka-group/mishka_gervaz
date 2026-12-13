defmodule MishkaGervaz.Test.Web.LineItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.FilterPageLive`: lines of a log keyed by `seq`, not `id`,
  which the page lists itself. Its table declares only filters: a search, a select, a select only a
  master sees, a `:tabs` filter that counts nothing, a searchable `:relation` filter that reads its
  own options two at a time, and two the filter bar leaves out because they need the table's read:
  a `:static` `:relation` filter and a `:tabs` filter that counts its options.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  mishka_gervaz do
    table do
      identity do
        name :line_items
        route "/lines"
      end

      columns do
        column :message
      end

      filters do
        filter :q, :text do
          fields [:message]
        end

        filter :by, :select do
          options [{"The engine", "engine"}, {"A person", "person"}]
        end

        filter :site, :select do
          restricted true
          options [{"Shop", "shop"}, {"Blog", "blog"}]
        end

        filter :level, :tabs do
          options [{"Warn", "warn"}, {"Error", "error"}]
          counts false
        end

        filter :kind, :tabs do
          options [{"Run", "run"}, {"Step", "step"}]
        end

        filter :owner, :relation do
          source :message
          resource MishkaGervaz.Test.Web.GatedItem
          display_field :title
          load_action :read
        end

        filter :item, :relation do
          resource MishkaGervaz.Test.Web.GatedItem
          mode :search
          display_field :title
          search_field :title
          min_chars 1
          page_size 2
          load_action :master_read
        end
      end
    end
  end

  actions do
    defaults [:read, create: :*]

    read :master_read
    read :master_get
    read :tenant_read
  end

  attributes do
    integer_primary_key :seq
    attribute :message, :string, allow_nil?: false, public?: true
    attribute :by, :string, public?: true
    attribute :site, :string, public?: true
    attribute :level, :string, public?: true
    attribute :kind, :string, public?: true
  end
end
