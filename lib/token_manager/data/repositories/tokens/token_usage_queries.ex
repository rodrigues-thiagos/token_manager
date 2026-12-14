defmodule TokenManager.Data.Repositories.Tokens.TokenUsageQueries do
  import Ecto.Query

  alias TokenManager.Data.Schemas.TokenUsage

  def query do
    from usage in TokenUsage, as: :usage
  end

  def open(query) do
    where(query, [usage: usage], is_nil(usage.released_at))
  end

  def expired(query, now) do
    where(query, [usage: usage], usage.expires_at <= ^now)
  end
end
