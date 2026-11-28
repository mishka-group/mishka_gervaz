defmodule MishkaGervaz.Test.Resources.ViewedOrder do
  @moduledoc """
  An order table with named views: the table shows `:number`, `:customer` and `:total` by number,
  two to a page, and says "No orders found" when it is empty. The `:refunds` view shows `:number`,
  `:refund_reason` and `:amount_refunded` of refunded orders only, newest refund first, and keeps
  the table's empty state. The `:latest` view shows `:number` and `:customer`, says
  "No order yet." when it is empty and keeps no total.
  """
  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  ets do
    private? false
  end

  mishka_gervaz do
    table do
      identity do
        name :viewed_orders
        route "/admin/orders"
      end

      columns do
        default_sort number: :asc

        column :number, sortable: true
        column :customer
        column :total
      end

      pagination type: :numbered, page_size: 2

      empty_state message: "No orders found", icon: "hero-shopping-bag"

      view :refunds do
        filter expr(refunded == true)

        columns do
          default_sort amount_refunded: :desc

          column :number
          column :refund_reason

          column :amount_refunded do
            sortable true
            label "Refunded"
          end
        end
      end

      view :latest do
        show_total false
        empty_state message: "No order yet."

        columns do
          column :number
          column :customer
        end
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :number, :integer, public?: true
    attribute :customer, :string, public?: true
    attribute :total, :integer, public?: true
    attribute :refunded, :boolean, public?: true, default: false
    attribute :refund_reason, :string, public?: true
    attribute :amount_refunded, :integer, public?: true
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]

    read :master_get

    read :master_read do
      pagination offset?: true, keyset?: true, countable: true, required?: false
    end

    read :tenant_read do
      pagination offset?: true, keyset?: true, countable: true, required?: false
    end

    destroy :master_destroy
  end
end
