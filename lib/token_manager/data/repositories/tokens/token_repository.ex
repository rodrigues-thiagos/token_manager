defmodule TokenManager.Data.Repositories.Tokens.TokenRepository do
  alias TokenManager.Repo
  alias TokenManager.Data.Schemas.Token
  alias TokenManager.Data.Repositories.Tokens.TokenQueries

  def count do
    Repo.aggregate(Token, :count)
  end

  def insert_all(tokens) do
    Repo.insert_all(Token, tokens)
  end

  def get_available_token(now) do
    TokenQueries.query()
    |> TokenQueries.available(now)
    |> TokenQueries.order_by_id()
    |> TokenQueries.limit_one()
    |> Repo.one()
  end

  @doc "Locks the first permanent token until the caller's transaction ends."
  def lock_pool do
    TokenQueries.query()
    |> TokenQueries.order_by_id()
    |> TokenQueries.limit_one()
    |> TokenQueries.for_update()
    |> Repo.one!()

    :ok
  end
end
