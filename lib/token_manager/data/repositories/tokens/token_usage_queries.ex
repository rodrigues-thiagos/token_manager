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

  def active(query, now) do
    query
    |> open()
    |> where([usage: usage], usage.expires_at > ^now)
  end

  def order_by_oldest(query) do
    order_by(query, [usage: usage],
      asc: usage.allocated_at,
      asc: usage.id
    )
  end

  def limit_one(query) do
    limit(query, 1)
  end
end
