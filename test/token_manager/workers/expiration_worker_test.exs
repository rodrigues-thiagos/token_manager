defmodule TokenManager.Workers.ExpirationWorkerTest do
  use TokenManager.DataCase, async: false

  alias TokenManager.Contexts.{TokenPool, Tokens}
  alias TokenManager.Data.Schemas.{Token, TokenUsage}
  alias TokenManager.Data.Repositories.Tokens.TokenUsageRepository
  alias TokenManager.Workers.ExpirationWorker
  alias TokenManager.Repo

  setup do
    :ok = TokenPool.initialize!()
    :ok
  end

  test "starts the expiration worker" do
    pid = start_supervised!({ExpirationWorker, interval: 10})

    assert Process.alive?(pid)
  end

  test "keeps the same process running when the pool is initialized later" do
    Repo.delete_all(Token)
    pid = start_supervised!({ExpirationWorker, interval: 60_000})

    send(pid, :release_expired)
    assert :sys.get_state(pid) == 60_000

    :ok = TokenPool.initialize!()
    usage = create_expired_usage()

    send(pid, :release_expired)
    assert :sys.get_state(pid) == 60_000
    assert %DateTime{} = Repo.get!(TokenUsage, usage.id).released_at
  end

  test "automatically releases expired usages" do
    usage = create_expired_usage()

    assert usage.released_at == nil

    start_supervised!({ExpirationWorker, interval: 10})

    assert eventually_released?(usage.id)
  end

  test "continues releasing expired usages periodically" do
    first_usage = create_expired_usage()

    start_supervised!({ExpirationWorker, interval: 10})

    assert eventually_released?(first_usage.id)

    second_usage = create_expired_usage()

    assert eventually_released?(second_usage.id)
  end

  defp create_expired_usage do
    token = Tokens.get_available_token()
    now = DateTime.utc_now()

    {:ok, usage} =
      TokenUsageRepository.insert(%{
        token_id: token.id,
        user_id: Ecto.UUID.generate(),
        allocated_at: DateTime.add(now, -180, :second),
        expires_at: DateTime.add(now, -60, :second)
      })

    usage
  end

  defp eventually_released?(usage_id, attempts \\ 100)

  defp eventually_released?(_usage_id, 0), do: false

  defp eventually_released?(usage_id, attempts) do
    usage = Repo.get!(TokenUsage, usage_id)

    if is_nil(usage.released_at) do
      Process.sleep(10)
      eventually_released?(usage_id, attempts - 1)
    else
      true
    end
  end
end
