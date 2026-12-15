defmodule TokenManagerWeb.TokenController do
  use TokenManagerWeb, :controller

  alias TokenManager.Contexts.Tokens

  action_fallback TokenManagerWeb.FallbackController

  def index(conn, _params) do
    tokens = Tokens.list_tokens()

    render(conn, :index, tokens: tokens)
  end

  def show(conn, %{"id" => id}) do
    with {:ok, token} <- Tokens.get_token(id) do
      render(conn, :show, token: token)
    end
  end

  def release_all(conn, _params) do
    with {:ok, count} <- Tokens.release_all() do
      render(conn, :release_all, count: count)
    end
  end
end
