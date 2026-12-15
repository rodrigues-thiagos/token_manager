defmodule TokenManagerWeb.FallbackController do
  use TokenManagerWeb, :controller

  def call(conn, {:error, :not_found}) do
    respond(conn, :not_found, "Token not found")
  end

  def call(conn, {:error, :invalid_token_id}) do
    respond(conn, :bad_request, "Invalid token ID")
  end

  def call(conn, {:error, :missing_user_id}) do
    respond(conn, :bad_request, "User ID is required")
  end

  def call(conn, {:error, :invalid_user_id}) do
    respond(conn, :bad_request, "Invalid user ID")
  end

  def call(conn, {:error, :no_available_tokens}) do
    respond(conn, :service_unavailable, "No available tokens")
  end

  def call(conn, {:error, :pool_not_initialized}) do
    respond(conn, :service_unavailable, "Token pool is not initialized")
  end

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    fields =
      Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
        Regex.replace(~r"%{(\w+)}", message, fn _, key ->
          opts
          |> Keyword.get(String.to_existing_atom(key), key)
          |> to_string()
        end)
      end)

    conn
    |> put_status(422)
    |> json(%{errors: %{detail: "Validation failed", fields: fields}})
  end

  defp respond(conn, status, detail) do
    conn
    |> put_status(status)
    |> json(%{errors: %{detail: detail}})
  end
end
