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

  @doc "Serializes pool initialization until the caller's transaction ends."
  def lock_pool_initialization do
    Repo.query!("LOCK TABLE tokens IN SHARE ROW EXCLUSIVE MODE")
    :ok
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
    token =
      TokenQueries.query()
      |> TokenQueries.order_by_id()
      |> TokenQueries.limit_one()
      |> TokenQueries.for_update()
      |> Repo.one()

    case token do
      nil -> {:error, :pool_not_initialized}
      %Token{} -> :ok
    end
  end

  def list_tokens(now) do
    TokenQueries.query()
    |> TokenQueries.with_active_usage(now)
    |> TokenQueries.order_by_id()
    |> TokenQueries.select_details()
    |> Repo.all()
  end

  def get_token(token_id, now) do
    TokenQueries.query()
    |> TokenQueries.by_id(token_id)
    |> TokenQueries.with_active_usage(now)
    |> TokenQueries.select_details()
    |> Repo.one()
  end
end
