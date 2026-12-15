defmodule TokenManager.Contexts.Tokens do
  alias TokenManager.Repo

  alias TokenManager.Data.Repositories.Tokens.{
    TokenRepository,
    TokenUsageRepository
  }

  @token_duration 120

  def get_available_token do
    TokenRepository.get_available_token(DateTime.utc_now())
  end

  def allocate_token(user_id) do
    Repo.transact(fn ->
      with :ok <- TokenRepository.lock_pool() do
        now = DateTime.utc_now()

        TokenUsageRepository.release_expired(now)

        with {:ok, token_id} <- select_token(now) do
          create_usage(token_id, user_id, now)
        end
      end
    end)
  end

  defp select_token(now) do
    case TokenRepository.get_available_token(now) do
      nil -> reclaim_oldest_token(now)
      token -> {:ok, token.id}
    end
  end

  defp reclaim_oldest_token(now) do
    case TokenUsageRepository.get_oldest_active(now) do
      nil ->
        {:error, :no_available_tokens}

      usage ->
        with {:ok, released_usage} <-
               TokenUsageRepository.release(usage, now) do
          {:ok, released_usage.token_id}
        end
    end
  end

  defp create_usage(token_id, user_id, now) do
    TokenUsageRepository.insert(%{
      token_id: token_id,
      user_id: user_id,
      allocated_at: now,
      expires_at: DateTime.add(now, @token_duration, :second)
    })
  end

  def release_expired do
    Repo.transact(fn ->
      with :ok <- TokenRepository.lock_pool() do
        {count, _} = TokenUsageRepository.release_expired(DateTime.utc_now())
        {:ok, count}
      end
    end)
  end

  def list_tokens do
    TokenRepository.list_tokens(DateTime.utc_now())
  end

  def get_token(token_id) do
    case Ecto.UUID.dump(token_id) do
      {:ok, _binary} ->
        case TokenRepository.get_token(token_id, DateTime.utc_now()) do
          nil -> {:error, :not_found}
          token -> {:ok, token}
        end

      :error ->
        {:error, :invalid_token_id}
    end
  end

  def list_token_usages(token_id) do
    with {:ok, _token} <- get_token(token_id) do
      {:ok, TokenUsageRepository.list_by_token_id(token_id)}
    end
  end

  def release_all do
    Repo.transact(fn ->
      with :ok <- TokenRepository.lock_pool() do
        {count, _} = TokenUsageRepository.release_all(DateTime.utc_now())
        {:ok, count}
      end
    end)
  end
end
