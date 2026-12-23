defmodule MishkaGervaz.Test.Web.LoadGate do
  @moduledoc """
  A `MishkaGervaz.Table.Web.DataLoader.PaginationHandler` whose loads wait while the gate is closed,
  and fail while it is broken.

  Start it with `start_supervised!(LoadGate)`; it starts open. After `close/0` every load that
  reaches `load_page/5` waits, until `open/0` lets the waiting ones and every later one through.
  After `refuse/0` every load's read answers with an error, as a read the database refuses does, and
  after `break/0` every load raises, as a hook with a bug does, until `open/0`. With no gate running,
  loads go straight through.

      LoadGate.close()
      # the reader picks a filter: its load waits here
      LoadGate.open()
      render_async(view)

  A load asked for while another runs starts once that one has answered. `await_held/0` returns when
  a load waits at the gate and `let_held/0` lets that one alone through, so a test puts the two
  answers in order:

      LoadGate.await_held()
      # the reader asks again while the first load waits
      LoadGate.let_held()
      LoadGate.await_held()
      # the first load has answered, and the second waits
  """

  use GenServer
  use MishkaGervaz.Table.Web.DataLoader.PaginationHandler

  @refused "the database refused the read"

  @spec start_link(term()) :: GenServer.on_start()
  def start_link(_opts), do: GenServer.start_link(__MODULE__, :open, name: __MODULE__)

  @doc "Holds every load that starts from now on."
  @spec close() :: :ok
  def close, do: GenServer.call(__MODULE__, :close)

  @doc "Lets the held loads and every later one through."
  @spec open() :: :ok
  def open, do: GenServer.call(__MODULE__, :open)

  @doc "Returns once a load waits at the closed gate, at once when one does."
  @spec await_held() :: :ok
  def await_held, do: GenServer.call(__MODULE__, :await_held)

  @doc "Lets the held loads through, and holds every later one."
  @spec let_held() :: :ok
  def let_held, do: GenServer.call(__MODULE__, :let_held)

  @doc "Makes the read of every load that starts from now on answer with an error, until `open/0`."
  @spec refuse() :: :ok
  def refuse, do: GenServer.call(__MODULE__, :refuse)

  @doc "Makes every load that starts from now on raise, until `open/0`."
  @spec break() :: :ok
  def break, do: GenServer.call(__MODULE__, :break)

  @doc """
  The processes of the loads the broken gate failed. Each logs its exception as it exits, so a test
  that waits for them to exit has the log.
  """
  @spec failed() :: [pid()]
  def failed, do: GenServer.call(__MODULE__, :failed)

  @doc "The message of the error a load answers with, or raises, while the gate refuses or is broken."
  @spec refused() :: String.t()
  def refused, do: @refused

  def load_page(state, query, page, action, tenant) do
    super(state, pass(query), page, action, tenant)
  end

  defp pass(query) do
    case GenServer.whereis(__MODULE__) do
      nil -> query
      gate -> gate |> GenServer.call(:pass, :infinity) |> through(query)
    end
  end

  defp through(:ok, query), do: query
  defp through(:refused, query), do: Ash.Query.add_error(query, @refused)
  defp through(:broken, _query), do: raise(@refused)

  @impl GenServer
  def init(position), do: {:ok, %{position: position, held: [], waiting: [], failed: []}}

  @impl GenServer
  def handle_call(:pass, from, %{position: :closed} = gate) do
    Enum.each(gate.waiting, &GenServer.reply(&1, :ok))
    {:noreply, %{gate | held: [from | gate.held], waiting: []}}
  end

  def handle_call(:pass, {pid, _tag}, %{position: :broken} = gate),
    do: {:reply, :broken, %{gate | failed: [pid | gate.failed]}}

  def handle_call(:pass, _from, %{position: :refused} = gate), do: {:reply, :refused, gate}
  def handle_call(:pass, _from, %{position: :open} = gate), do: {:reply, :ok, gate}

  def handle_call(:await_held, from, %{held: []} = gate),
    do: {:noreply, %{gate | waiting: [from | gate.waiting]}}

  def handle_call(:await_held, _from, gate), do: {:reply, :ok, gate}

  def handle_call(:close, _from, gate), do: {:reply, :ok, %{gate | position: :closed}}
  def handle_call(:break, _from, gate), do: {:reply, :ok, %{gate | position: :broken}}
  def handle_call(:refuse, _from, gate), do: {:reply, :ok, %{gate | position: :refused}}
  def handle_call(:failed, _from, gate), do: {:reply, gate.failed, gate}
  def handle_call(:let_held, _from, gate), do: {:reply, :ok, let_through(gate)}

  def handle_call(:open, _from, gate),
    do: {:reply, :ok, let_through(%{gate | position: :open})}

  defp let_through(gate) do
    Enum.each(gate.held, &GenServer.reply(&1, :ok))
    %{gate | held: []}
  end
end
