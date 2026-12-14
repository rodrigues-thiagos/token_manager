defmodule TokenManager.Data.Repositories.Tokens.TokenQueries do
  import Ecto.Query

  alias TokenManager.Data.Schemas.{Token, TokenUsage}

  def query do
    from token in Token, as: :token
  end

  def available(query, now) do
    from [token: token] in query,
      left_join: usage in TokenUsage,
      on:
        usage.token_id == token.id and
          is_nil(usage.released_at) and
          usage.expires_at > ^now,
      where: is_nil(usage.id)
  end

  def order_by_id(query) do
    order_by(query, [token: token], asc: token.id)
  end

  def limit_one(query) do
    limit(query, 1)
  end
end
