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
      now = DateTime.utc_now()

      TokenUsageRepository.release_expired(now)

      case TokenRepository.get_available_token(now) do
        nil ->
          {:error, :no_available_tokens}

        token ->
          TokenUsageRepository.insert(%{
            token_id: token.id,
            user_id: user_id,
            allocated_at: now,
            expires_at: DateTime.add(now, @token_duration, :second)
          })
      end
    end)
  end
end
