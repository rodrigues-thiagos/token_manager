defmodule TokenManagerWeb.FallbackController do
  use TokenManagerWeb, :controller

  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> json(%{error: "Token not found"})
  end

  def call(conn, {:error, :invalid_token_id}) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Invalid token ID"})
  end

  def call(conn, {:error, :missing_user_id}) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "User ID is required"})
  end

  def call(conn, {:error, :invalid_user_id}) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Invalid user ID"})
  end

  def call(conn, {:error, :no_available_tokens}) do
    conn
    |> put_status(:service_unavailable)
    |> json(%{error: "No available tokens"})
  end

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    errors =
      Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
        Regex.replace(~r"%{(\w+)}", message, fn _, key ->
          opts
          |> Keyword.get(String.to_existing_atom(key), key)
          |> to_string()
        end)
      end)

    conn
    |> put_status(422)
    |> json(%{errors: errors})
  end
end
