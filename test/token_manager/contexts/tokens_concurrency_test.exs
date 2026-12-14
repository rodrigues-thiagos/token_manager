defmodule TokenManager.Contexts.TokensConcurrencyTest do
  use ExUnit.Case, async: false

  import Ecto.Query

  alias Ecto.Adapters.SQL.Sandbox
  alias TokenManager.Contexts.{TokenPool, Tokens}
  alias TokenManager.Data.Schemas.{Token, TokenUsage}
  alias TokenManager.Repo

  setup do
    :ok = Sandbox.checkout(Repo, sandbox: false)

    assert Repo.aggregate(Token, :count) == 0

    :ok = TokenPool.initialize!()

    token_ids = Repo.all(from token in Token, select: token.id)

    on_exit(fn ->
      :ok = Sandbox.checkout(Repo, sandbox: false)

      Repo.transact(fn ->
        Repo.delete_all(
          from usage in TokenUsage,
            where: usage.token_id in ^token_ids
        )

        Repo.delete_all(
          from token in Token,
            where: token.id in ^token_ids
        )

        {:ok, :cleaned}
      end)
    end)

    :ok
  end

  test "simultaneous allocations create distinct open usages" do
    usages = allocate_concurrently(4)

    assert length(Enum.uniq_by(usages, & &1.token_id)) == 4
    assert Repo.aggregate(TokenUsage, :count) == 4

    assert_open_usages(4)
  end

  test "simultaneous allocations reassign the oldest usages in a full pool" do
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

    new_usages = allocate_concurrently(4)

    assert Enum.sort(Enum.map(new_usages, & &1.token_id)) ==
             Enum.sort(Enum.map(oldest, & &1.token_id))

    for usage <- oldest do
      assert %DateTime{} = Repo.get!(TokenUsage, usage.id).released_at
    end

    assert Repo.aggregate(Token, :count) == 100
    assert Repo.aggregate(TokenUsage, :count) == 104

    assert_open_usages(100)
  end

  defp allocate_concurrently(count) do
    tasks =
      for _ <- 1..count do
        Task.async(fn ->
          :ok = Sandbox.checkout(Repo, sandbox: false)

          Tokens.allocate_token(Ecto.UUID.generate())
        end)
      end

    for task <- tasks do
      assert {:ok, usage} = Task.await(task)
      usage
    end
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
