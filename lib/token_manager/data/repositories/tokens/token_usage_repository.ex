defmodule TokenManager.Data.Repositories.Tokens.TokenUsageRepository do
  alias TokenManager.Repo
  alias TokenManager.Data.Schemas.TokenUsage
  alias TokenManager.Data.Repositories.Tokens.TokenUsageQueries

  def insert(params) do
    %TokenUsage{}
    |> TokenUsage.changeset(params)
    |> Repo.insert()
  end

  def release_expired(now) do
    TokenUsageQueries.query()
    |> TokenUsageQueries.open()
    |> TokenUsageQueries.expired(now)
    |> Repo.update_all(set: [released_at: now])
  end
end
