defmodule MishkaGervaz.MessagesTest do
  @moduledoc """
  Work `MishkaGervaz.Messages` hands to another process runs in the Gettext locales of the process
  that handed it over.
  """
  use ExUnit.Case, async: true

  alias MishkaGervaz.Messages

  @backend MishkaGervaz.Test.Gettext
  @tenant {__MODULE__, :tenant}
  @unregistered {__MODULE__, :unregistered}
  @scope {__MODULE__, :scope}

  @doc false
  def read_scope, do: Process.get(@scope, :unset)

  @doc false
  def in_scope(value, fun) do
    previous = Process.get(@scope, :unset)
    Process.put(@scope, {:inside, value})

    try do
      fun.()
    after
      Process.put(@scope, previous)
    end
  end

  defp socket do
    %Phoenix.LiveView.Socket{
      transport_pid: self(),
      private: %{live_temp: %{}, lifecycle: %Phoenix.LiveView.Lifecycle{}}
    }
  end

  defp locales, do: {Gettext.get_locale(), Gettext.get_locale(@backend)}

  defp held, do: {Process.get(@tenant, :unset), Process.get(@unregistered, :unset)}

  # The task sends its result to the socket's transport before it exits, so once it is down the
  # result is already in the mailbox.
  defp await_task(socket, key) do
    {_ref, pid, _kind} = socket.private.live_async[key]
    monitor = Process.monitor(pid)
    assert_receive {:DOWN, ^monitor, :process, ^pid, _reason}, 60_000
  end

  setup do
    Gettext.put_locale("de")
    Gettext.put_locale(@backend, "ar")
    :ok
  end

  test "a task runs in the caller's locales" do
    assert {"de", "ar"} == Task.async(Messages.in_caller_locale(&locales/0)) |> Task.await()

    assert [ok: {:x, {"de", "ar"}}] ==
             Task.async_stream([:x], Messages.in_caller_locale(&{&1, locales()}))
             |> Enum.to_list()
  end

  test "a task started with no locale set runs in the default one" do
    Process.delete(Gettext)
    Process.delete(@backend)

    assert {"en", "en"} == Task.async(Messages.in_caller_locale(&locales/0)) |> Task.await()
  end

  test "start_async runs its function in the caller's locales" do
    socket() |> Messages.start_async(:probe, &locales/0) |> await_task(:probe)

    assert_received {:phoenix, :async_result, {:start, {_ref, _cid, :probe, {:ok, {"de", "ar"}}}}}
  end

  test "assign_async runs its function in the caller's locales" do
    socket()
    |> Messages.assign_async(:probe, fn -> {:ok, %{probe: locales()}} end)
    |> await_task([:probe])

    assert_received {:phoenix, :async_result,
                     {:assign, {_ref, _cid, [:probe], {:ok, {:ok, %{probe: {"de", "ar"}}}}}}}
  end

  describe "a registered process dictionary key" do
    setup do
      :ok = Messages.carry_process_keys([@tenant])
      Process.put(@tenant, "acme")
      Process.put(@unregistered, "kept here")
      :ok
    end

    test "is carried into a task with its caller's value, and an unregistered one is not" do
      assert {"acme", :unset} == Task.async(Messages.in_caller_locale(&held/0)) |> Task.await()

      assert [ok: {:x, {"acme", :unset}}] ==
               Task.async_stream([:x], Messages.in_caller_locale(&{&1, held()}))
               |> Enum.to_list()
    end

    test "is carried by start_async, beside the locales" do
      socket()
      |> Messages.start_async(:probe, fn -> {held(), locales()} end)
      |> await_task(:probe)

      assert_received {:phoenix, :async_result,
                       {:start, {_ref, _cid, :probe, {:ok, {{"acme", :unset}, {"de", "ar"}}}}}}
    end

    test "is carried by assign_async" do
      socket()
      |> Messages.assign_async(:probe, fn -> {:ok, %{probe: held()}} end)
      |> await_task([:probe])

      assert_received {:phoenix, :async_result,
                       {:assign, {_ref, _cid, [:probe], {:ok, {:ok, %{probe: {"acme", :unset}}}}}}}
    end

    test "is read when the function is wrapped" do
      wrapped = Messages.in_caller_locale(&held/0)
      Process.put(@tenant, "changed after")

      assert {"acme", :unset} == Task.async(wrapped) |> Task.await()
    end

    test "is not carried while the caller holds no value for it" do
      Process.delete(@tenant)

      assert {:unset, :unset} == Task.async(Messages.in_caller_locale(&held/0)) |> Task.await()
    end

    test "is listed once however often it is registered" do
      :ok = Messages.carry_process_keys([@tenant, @tenant])

      assert Enum.count(Messages.carried_process_keys(), &(&1 == @tenant)) == 1
    end
  end

  describe "a registered wrapper" do
    setup do
      :ok = Messages.carry_wrapper(&__MODULE__.read_scope/0, &__MODULE__.in_scope/2)
      Process.put(@scope, "ar")
      :ok
    end

    test "runs a task inside it, with what its read gave in the caller" do
      assert {:inside, "ar"} ==
               Task.async(Messages.in_caller_locale(&read_scope/0)) |> Task.await()

      assert [ok: {:x, {:inside, "ar"}}] ==
               Task.async_stream([:x], Messages.in_caller_locale(&{&1, read_scope()}))
               |> Enum.to_list()
    end

    test "is used by start_async and assign_async, beside the locales" do
      socket()
      |> Messages.start_async(:probe, fn -> {read_scope(), locales()} end)
      |> await_task(:probe)

      assert_received {:phoenix, :async_result,
                       {:start, {_ref, _cid, :probe, {:ok, {{:inside, "ar"}, {"de", "ar"}}}}}}

      socket()
      |> Messages.assign_async(:probe, fn -> {:ok, %{probe: read_scope()}} end)
      |> await_task([:probe])

      assert_received {:phoenix, :async_result,
                       {:assign, {_ref, _cid, [:probe], {:ok, {:ok, %{probe: {:inside, "ar"}}}}}}}
    end

    test "reads the caller's value when the function is wrapped" do
      wrapped = Messages.in_caller_locale(&read_scope/0)
      Process.put(@scope, "changed after")

      assert {:inside, "ar"} == Task.async(wrapped) |> Task.await()
    end

    test "returns what the work returns and is listed once however often it is registered" do
      :ok = Messages.carry_wrapper(&__MODULE__.read_scope/0, &__MODULE__.in_scope/2)

      assert :done == Messages.in_caller_locale(fn -> :done end).()

      pair = {&__MODULE__.read_scope/0, &__MODULE__.in_scope/2}

      assert Enum.count(Messages.carried_wrappers(), fn registered -> registered == pair end) == 1
    end
  end
end
