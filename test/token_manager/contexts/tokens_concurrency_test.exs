defmodule TokenManager.Contexts.TokensConcurrencyTest do
  use ExUnit.Case, async: false

  import Ecto.Query

  alias Ecto.Adapters.SQL.Sandbox
  alias TokenManager.Contexts.{TokenPool, Tokens}
  alias TokenManager.Data.Repositories.Tokens.TokenRepository
  alias TokenManager.Data.Schemas.{Token, TokenUsage}
  alias TokenManager.Repo

  setup context do
    :ok = Sandbox.checkout(Repo, sandbox: false)

    assert Repo.aggregate(Token, :count) == 0

    # This synchronous module starts with an empty database and commits its fixtures.
    on_exit(fn ->
      :ok = Sandbox.checkout(Repo, sandbox: false)

      assert {:ok, :cleaned} =
               Repo.transact(fn ->
                 Repo.delete_all(TokenUsage)
                 Repo.delete_all(Token)
                 {:ok, :cleaned}
               end)
    end)

    unless context[:empty_pool], do: :ok = TokenPool.initialize!()

    %{supervisor: start_supervised!(Task.Supervisor)}
  end

  @tag :empty_pool
  test "simultaneous initializations preserve the first 100 UUIDs", %{supervisor: supervisor} do
    {first, first_pid} =
      hold_transaction(supervisor, fn ->
        :ok = TokenPool.initialize!()
        {:ok, token_ids()}
      end)

    assert Repo.aggregate(Token, :count) == 0
    {second, second_pid} = start_client(supervisor, &TokenPool.initialize!/0)
    assert_blocked(second_pid, first_pid)

    send(first.pid, :finish)
    assert {:ok, first_ids} = Task.await(first)
    assert :ok = Task.await(second)
    assert length(first_ids) == 100
    assert token_ids() == first_ids
  end

  test "simultaneous allocations create distinct open usages", %{supervisor: supervisor} do
    usages = allocate_concurrently(supervisor, 4)

    assert length(Enum.uniq_by(usages, & &1.token_id)) == 4
    assert Repo.aggregate(TokenUsage, :count) == 4

    assert_open_usages(4)
  end

  test "simultaneous allocations reassign the oldest usages in a full pool", %{
    supervisor: supervisor
  } do
    for _ <- 1..100 do
      assert {:ok, _usage} =
               Tokens.allocate_token(Ecto.UUID.generate())
    end

    oldest =
      Repo.all(
        from usage in TokenUsage,
          order_by: [asc: usage.allocated_at, asc: usage.id],
          limit: 4
      )

    new_usages = allocate_concurrently(supervisor, 4)

    assert Enum.sort(Enum.map(new_usages, & &1.token_id)) ==
             Enum.sort(Enum.map(oldest, & &1.token_id))

    for usage <- oldest do
      assert %DateTime{} = Repo.get!(TokenUsage, usage.id).released_at
    end

    assert Repo.aggregate(Token, :count) == 100
    assert Repo.aggregate(TokenUsage, :count) == 104

    assert_open_usages(100)
  end

  test "an allocation waits for the preceding commit and sees its usage", %{
    supervisor: supervisor
  } do
    {{:ok, committed}, new} = allocate_after_transaction(supervisor, :commit)

    refute new.token_id == committed.token_id
    assert_open_usages(2)
  end

  test "an allocation waits for rollback and can use the same token", %{supervisor: supervisor} do
    {{:error, rolled_back}, new} = allocate_after_transaction(supervisor, :rollback)

    assert new.token_id == rolled_back.token_id
    assert Repo.get(TokenUsage, rolled_back.id) == nil
    assert_open_usages(1)
  end

  test "release all waits for an allocation and preserves its history", %{supervisor: supervisor} do
    {holder, holder_pid} = hold_transaction(supervisor, &allocate/0)
    {release, release_pid} = start_client(supervisor, &Tokens.release_all/0)
    assert_blocked(release_pid, holder_pid)

    send(holder.pid, :finish)
    assert {:ok, usage} = Task.await(holder)
    assert {:ok, 1} = Task.await(release)
    assert %DateTime{} = Repo.get!(TokenUsage, usage.id).released_at
    assert_open_usages(0)
  end

  defp allocate_after_transaction(supervisor, outcome) do
    {holder, holder_pid} =
      hold_transaction(supervisor, fn ->
        {:ok, usage} = allocate()

        case outcome do
          :commit -> {:ok, usage}
          :rollback -> {:error, usage}
        end
      end)

    {waiter, waiter_pid} = start_client(supervisor, &allocate/0)
    assert_blocked(waiter_pid, holder_pid)

    send(holder.pid, :finish)
    holder_result = Task.await(holder)
    assert {:ok, new} = Task.await(waiter)
    {holder_result, new}
  end

  defp allocate_concurrently(supervisor, count) do
    {holder, holder_pid} =
      hold_transaction(supervisor, fn ->
        :ok = TokenRepository.lock_pool()
        {:ok, :locked}
      end)

    clients = for _ <- 1..count, do: start_client(supervisor, &allocate/0)
    pids = Enum.map(clients, &elem(&1, 1))
    assert length(Enum.uniq([holder_pid | pids])) == count + 1

    # PostgreSQL may report an earlier waiter as the blocker for later requests.
    for pid <- pids, do: assert_blocked(pid)

    send(holder.pid, :finish)
    assert {:ok, :locked} = Task.await(holder)

    for {task, _pid} <- clients do
      assert {:ok, usage} = Task.await(task)
      usage
    end
  end

  defp hold_transaction(supervisor, operation) do
    parent = self()

    {task, db_pid} =
      start_client(supervisor, fn ->
        Repo.transact(fn ->
          result = operation.()
          send(parent, {:holding, self()})

          receive do
            :finish -> result
          after
            5_000 -> flunk("transaction was not released")
          end
        end)
      end)

    pid = task.pid
    assert_receive {:holding, ^pid}, 3_000
    {task, db_pid}
  end

  defp start_client(supervisor, operation) do
    parent = self()

    task =
      Task.Supervisor.async_nolink(supervisor, fn ->
        :ok = Sandbox.checkout(Repo, sandbox: false)
        %{rows: [[db_pid]]} = Repo.query!("SELECT pg_backend_pid()")
        send(parent, {:connected, self(), db_pid})
        operation.()
      end)

    pid = task.pid
    assert_receive {:connected, ^pid, db_pid}, 3_000
    {task, db_pid}
  end

  defp assert_blocked(pid, blocker \\ nil) do
    refute pid == blocker
    deadline = System.monotonic_time(:millisecond) + 3_000
    assert blocked?(pid, blocker, deadline), "PostgreSQL backend #{pid} did not wait for the lock"
  end

  defp blocked?(pid, blocker, deadline) do
    %{rows: [[blockers]]} = Repo.query!("SELECT pg_blocking_pids($1)", [pid])

    cond do
      (is_nil(blocker) and blockers != []) or blocker in blockers ->
        true

      System.monotonic_time(:millisecond) < deadline ->
        Process.sleep(10)
        blocked?(pid, blocker, deadline)

      true ->
        false
    end
  end

  defp allocate, do: Tokens.allocate_token(Ecto.UUID.generate())

  defp token_ids do
    Repo.all(from token in Token, order_by: token.id, select: token.id)
  end

  defp assert_open_usages(count) do
    token_ids =
      Repo.all(
        from usage in TokenUsage,
          where: is_nil(usage.released_at),
          select: usage.token_id
      )

    assert length(token_ids) == count
    assert length(Enum.uniq(token_ids)) == count
  end
end
