defmodule MishkaGervaz.Test.Web.PinItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.PinPageLive`'s table: the pins of `pins/0`, handed to its
  read in memory on `Ash.DataLayer.Simple`, so the read costs no query and the table reads in the
  LiveView's own process (`read_in_process true`).

    * `:board` — a `:select` filter with `visible false`, which the page's own buttons set with
      the table's `set_filter` event, as a template draws tabs beside its search box;
    * `:search` — a `:text` filter on the title.

  Its `on_filter` hook sends the page `{:pins_filtered, filter_values}`, so the page can hand them
  back as the `filters` the table opens with when it draws it again.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  @pins [
    {"lamp", "Desk lamp", "work"},
    {"chair", "Office chair", "work"},
    {"plant", "Desk plant", "home"},
    {"rug", "Kitchen rug", "home"}
  ]

  mishka_gervaz do
    table do
      identity do
        name :pin_items
        route "/pins"
        stream_name :pin_items
      end

      source do
        read_in_process true

        actions do
          read :read
          get :read
          destroy :read
        end
      end

      pagination do
        type :load_more
        page_size 100

        ui do
          show_total false
        end
      end

      columns do
        default_sort position: :asc

        column :title
      end

      filters do
        filter :board, :select do
          visible false
          options [{"Work", "work"}, {"Home", "home"}]
        end

        filter :search, :text do
          fields [:title]
        end
      end

      empty_state message: "No pin yet", filtered_message: "No pin matches"

      realtime do
        enabled false
      end

      url_sync do
        enabled false
      end

      hooks do
        on_filter fn values, socket ->
          send(self(), {:pins_filtered, values})
          socket
        end
      end
    end
  end

  actions do
    read :read do
      primary? true

      pagination offset?: true,
                 required?: false,
                 countable: false,
                 default_limit: 100,
                 max_page_size: 100

      prepare fn query, _context -> Ash.DataLayer.Simple.set_data(query, __MODULE__.pins()) end
    end
  end

  attributes do
    attribute :id, :string do
      primary_key? true
      allow_nil? false
      public? true
    end

    attribute :title, :string, public?: true
    attribute :board, :string, public?: true
    attribute :position, :integer, public?: true
  end

  @doc "The pins the read hands the data layer, in their order."
  @spec pins() :: [Ash.Resource.Record.t()]
  def pins do
    for {{id, title, board}, position} <- Enum.with_index(@pins),
        do: struct(__MODULE__, id: id, title: title, board: board, position: position)
  end
end
