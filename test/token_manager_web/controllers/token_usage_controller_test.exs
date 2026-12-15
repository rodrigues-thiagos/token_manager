defmodule TokenManagerWeb.TokenUsageControllerTest do
  use TokenManagerWeb.ConnCase, async: true

  alias TokenManager.Contexts.{TokenPool, Tokens}
  alias TokenManager.Data.Schemas.Token
  alias TokenManager.Repo

  setup do
    :ok = TokenPool.initialize!()
    :ok
  end

  describe "GET /api/tokens/:token_id/usages" do
    test "returns an empty history for an unused token", %{conn: conn} do
      token = Tokens.get_available_token()

      conn = get(conn, "/api/tokens/#{token.id}/usages")

      assert json_response(conn, 200) == %{"data" => []}
    end

    test "returns usage history ordered from newest to oldest", %{conn: conn} do
      assert {:ok, previous_usage} =
               Tokens.allocate_token(Ecto.UUID.generate())

      assert {:ok, 1} = Tokens.release_all()

      assert {:ok, current_usage} =
               Tokens.allocate_token(Ecto.UUID.generate())

      assert current_usage.token_id == previous_usage.token_id

      conn = get(conn, "/api/tokens/#{current_usage.token_id}/usages")

      assert %{"data" => [newest, oldest]} = json_response(conn, 200)

      assert newest["id"] == current_usage.id
      assert newest["token_id"] == current_usage.token_id
      assert newest["user_id"] == current_usage.user_id

      assert newest["allocated_at"] ==
               DateTime.to_iso8601(current_usage.allocated_at)

      assert newest["expires_at"] ==
               DateTime.to_iso8601(current_usage.expires_at)

      assert newest["released_at"] == nil

      assert oldest["id"] == previous_usage.id
      assert oldest["token_id"] == previous_usage.token_id
      assert oldest["user_id"] == previous_usage.user_id
      assert {:ok, _, _} = DateTime.from_iso8601(oldest["released_at"])
    end

    test "returns 404 when the token does not exist", %{conn: conn} do
      token_id = Ecto.UUID.generate()

      conn = get(conn, "/api/tokens/#{token_id}/usages")

      assert json_response(conn, 404) == %{
               "errors" => %{"detail" => "Token not found"}
             }
    end

    test "returns 400 when the token ID is invalid", %{conn: conn} do
      conn = get(conn, "/api/tokens/invalid-uuid/usages")

      assert json_response(conn, 400) == %{
               "errors" => %{"detail" => "Invalid token ID"}
             }
    end
  end

  describe "POST /api/token-usages" do
    test "allocates a token and returns its usage details", %{conn: conn} do
      user_id = Ecto.UUID.generate()

      conn = post(conn, "/api/token-usages", %{user_id: user_id})

      assert %{"data" => usage} = json_response(conn, 201)

      assert {:ok, _} = Ecto.UUID.dump(usage["id"])
      assert {:ok, _} = Ecto.UUID.dump(usage["token_id"])
      assert usage["user_id"] == user_id
      assert usage["released_at"] == nil

      assert {:ok, allocated_at, _} =
               DateTime.from_iso8601(usage["allocated_at"])

      assert {:ok, expires_at, _} =
               DateTime.from_iso8601(usage["expires_at"])

      assert DateTime.diff(expires_at, allocated_at, :second) == 120

      assert {:ok, token} = Tokens.get_token(usage["token_id"])
      assert token.available == false
      assert token.user_id == user_id
    end

    test "returns 400 when the user ID is invalid", %{conn: conn} do
      conn = post(conn, "/api/token-usages", %{user_id: "invalid-uuid"})

      assert json_response(conn, 400) == %{
               "errors" => %{"detail" => "Invalid user ID"}
             }
    end

    test "returns 400 when the user ID is missing", %{conn: conn} do
      conn = post(conn, "/api/token-usages", %{})

      assert json_response(conn, 400) == %{
               "errors" => %{"detail" => "User ID is required"}
             }
    end

    test "returns 400 when the user ID is null", %{conn: conn} do
      conn = post(conn, "/api/token-usages", %{user_id: nil})

      assert json_response(conn, 400) == %{
               "errors" => %{"detail" => "Invalid user ID"}
             }
    end

    test "returns 400 when the user ID is not a string", %{conn: conn} do
      conn = post(conn, "/api/token-usages", %{user_id: 123})

      assert json_response(conn, 400) == %{
               "errors" => %{"detail" => "Invalid user ID"}
             }
    end

    test "requires the user ID in the body even when present in the query", %{conn: conn} do
      conn = post(conn, "/api/token-usages?user_id=#{Ecto.UUID.generate()}", %{})

      assert json_response(conn, 400) == %{
               "errors" => %{"detail" => "User ID is required"}
             }
    end

    test "uses the JSON body user ID when it conflicts with the query", %{conn: conn} do
      user_id = Ecto.UUID.generate()
      body = Jason.encode!(%{user_id: user_id})

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/token-usages?user_id=#{Ecto.UUID.generate()}", body)

      assert %{"data" => %{"user_id" => ^user_id}} = json_response(conn, 201)
    end

    test "returns 503 when the pool is not initialized", %{conn: conn} do
      Repo.delete_all(Token)
      conn = post(conn, "/api/token-usages", %{user_id: Ecto.UUID.generate()})

      assert json_response(conn, 503) == %{
               "errors" => %{"detail" => "Token pool is not initialized"}
             }
    end
  end
end
