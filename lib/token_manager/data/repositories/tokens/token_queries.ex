defmodule TokenManager.Data.Repositories.Tokens.TokenQueries do
  import Ecto.Query

  alias TokenManager.Data.Schemas.{Token, TokenUsage}

  def query do
    from token in Token, as: :token
  end

  def available(query, now) do
    from [token: token] in query,
      where:
        not exists(
          from usage in TokenUsage,
            where:
              usage.token_id == parent_as(:token).id and
                is_nil(usage.released_at) and
                usage.expires_at > ^now,
            select: 1
        )
  end

  def order_by_id(query) do
    order_by(query, [token: token], asc: token.id)
  end

  def limit_one(query) do
    limit(query, 1)
  end

  def for_update(query) do
    lock(query, "FOR UPDATE")
  end

  def with_active_usage(query, now) do
    from [token: token] in query,
      left_join: usage in TokenUsage,
      as: :active_usage,
      on:
        usage.token_id == token.id and
          is_nil(usage.released_at) and
          usage.expires_at > ^now
  end

  def select_details(query) do
    select(query, [token: token, active_usage: usage], %{
      id: token.id,
      available: is_nil(usage.id),
      user_id: usage.user_id,
      allocated_at: usage.allocated_at,
      expires_at: usage.expires_at
    })
  end

  def by_id(query, token_id) do
    where(query, [token: token], token.id == ^token_id)
  end
end
