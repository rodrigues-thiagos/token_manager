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
end
