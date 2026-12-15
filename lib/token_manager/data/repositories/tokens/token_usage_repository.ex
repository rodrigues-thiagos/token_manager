defmodule TokenManager.Data.Repositories.Tokens.TokenUsageRepository do
  alias TokenManager.Repo
  alias TokenManager.Data.Schemas.TokenUsage
  alias TokenManager.Data.Repositories.Tokens.TokenUsageQueries

  def insert(params) do
    %TokenUsage{}
    |> TokenUsage.changeset(params)
    |> Repo.insert()
  end

  def get_oldest_active(now) do
    TokenUsageQueries.query()
    |> TokenUsageQueries.active(now)
    |> TokenUsageQueries.order_by_oldest()
    |> TokenUsageQueries.limit_one()
    |> Repo.one()
  end

  def release(usage, now) do
    usage
    |> Ecto.Changeset.change(released_at: now)
    |> Repo.update()
  end

  def release_expired(now) do
    TokenUsageQueries.query()
    |> TokenUsageQueries.open()
    |> TokenUsageQueries.expired(now)
    |> Repo.update_all(set: [released_at: now])
  end

  def list_by_token_id(token_id) do
    TokenUsageQueries.query()
    |> TokenUsageQueries.by_token_id(token_id)
    |> TokenUsageQueries.order_by_newest()
    |> Repo.all()
  end

  def release_all(now) do
    TokenUsageQueries.query()
    |> TokenUsageQueries.open()
    |> Repo.update_all(set: [released_at: now])
  end
end
