defmodule TokenManager.Data.Repositories.Tokens.TokenRepository do
  alias TokenManager.Data.Repositories.Tokens.TokenQueries
  alias TokenManager.Data.Schemas.Token
  alias TokenManager.Repo

  def count do
    Repo.one!(TokenQueries.count())
  end

  def insert_all(tokens) do
    {count, _} = Repo.insert_all(Token, tokens)
    count
  end
end
