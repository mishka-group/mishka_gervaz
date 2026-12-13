defmodule MishkaGervaz.Test.Web.QueueItem do
  @moduledoc """
  The resource of `MishkaGervaz.Test.Web.TablePageLive`'s `/queue` table: a list sorted by title
  with two `:tabs` filters and a `:search` text filter on the title, all synced to the URL.

    * `:status` — tabs of the `one_of` values of its atom attribute (Open, Done, Held) after an
      All tab, each counted by the default aggregate;
    * `:lane` — segments of North and South after an "Every lane" option, counted by a `counts`
      function that sends the test process `{:lane_counts, query}` and answers
      `%{"north" => 7, :all => 9}`, standing for an aggregate the resource gives;
    * `:pick` — a `:select` of the status, counted by a two-argument `counts` function that sends
      the test process `{:pick_counts, query, context}` and answers the count of each status read
      from the query, with the titles it counted under the extra key `"titles"`.

  `put_counts_target/1` names the process the `:lane` and `:pick` counts are sent to.
  """

  use Ash.Resource,
    domain: MishkaGervaz.Test.Domain,
    extensions: [MishkaGervaz.Resource],
    data_layer: Ash.DataLayer.Ets

  @doc "Names `pid` as the process the `:lane` filter's counts function sends its query to."
  @spec put_counts_target(pid()) :: :ok
  def put_counts_target(pid), do: :persistent_term.put({__MODULE__, :target}, pid)

  @doc false
  def lane_counts(query) do
    case :persistent_term.get({__MODULE__, :target}, nil) do
      pid when is_pid(pid) -> send(pid, {:lane_counts, query})
      _none -> :ok
    end

    %{"north" => 7, :all => 9}
  end

  @doc false
  def pick_counts(query, context) do
    case :persistent_term.get({__MODULE__, :target}, nil) do
      pid when is_pid(pid) -> send(pid, {:pick_counts, query, context})
      _none -> :ok
    end

    %{results: rows} = Ash.read!(query, page: [limit: 100])
    by_status = Enum.frequencies_by(rows, &to_string(&1.status))

    Map.merge(by_status, %{
      :all => length(rows),
      "titles" => rows |> Enum.map(& &1.title) |> Enum.sort()
    })
  end

  mishka_gervaz do
    table do
      identity do
        name :queue_items
        route "/queue"
        stream_name :queue_items
      end

      columns do
        default_sort title: :asc

        column :title
        column :status
      end

      filters do
        filter :search, :text do
          fields [:title]
        end

        filter :status, :tabs

        filter :lane, :tabs do
          options [{"North", "north"}, {"South", "south"}]
          include_all("Every lane")
          style :segments
          counts(&MishkaGervaz.Test.Web.QueueItem.lane_counts/1)
        end

        filter :pick, :select do
          source :status
          options [{"Open", "open"}, {"Done", "done"}, {"Held", "held"}]
          counts(&MishkaGervaz.Test.Web.QueueItem.pick_counts/2)
        end
      end

      realtime do
        prefix "queue_item"
      end

      url_sync do
        enabled true
        mode :bidirectional
        params [:filters, :search]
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

    attribute :status, :atom,
      constraints: [one_of: [:open, :done, :held]],
      default: :open,
      public?: true

    attribute :lane, :string, default: "north", public?: true
    create_timestamp :inserted_at
  end
end
