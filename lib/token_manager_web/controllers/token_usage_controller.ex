defmodule TokenManagerWeb.TokenUsageController do
  use TokenManagerWeb, :controller

  alias TokenManager.Contexts.Tokens

  action_fallback TokenManagerWeb.FallbackController

  def index(conn, %{"token_id" => token_id}) do
    with {:ok, usages} <- Tokens.list_token_usages(token_id) do
      render(conn, :index, usages: usages)
    end
  end

  def create(%{body_params: %{"user_id" => user_id}} = conn, _params) do
    with :ok <- validate_user_id(user_id),
         {:ok, usage} <- Tokens.allocate_token(user_id) do
      conn
      |> put_status(:created)
      |> render(:show, usage: usage)
    end
  end

  def create(_conn, _params) do
    {:error, :missing_user_id}
  end

  defp validate_user_id(user_id) do
    case Ecto.UUID.dump(user_id) do
      {:ok, _uuid} -> :ok
      :error -> {:error, :invalid_user_id}
    end
  end
end
