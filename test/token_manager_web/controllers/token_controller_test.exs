defmodule TokenManagerWeb.TokenControllerTest do
  use TokenManagerWeb.ConnCase, async: true

  alias TokenManager.Contexts.{TokenPool, Tokens}
  alias TokenManager.Data.Schemas.Token
  alias TokenManager.Repo

  setup do
    :ok = TokenPool.initialize!()
    :ok
  end

  describe "GET /api/tokens" do
    test "lists all available tokens", %{conn: conn} do
      conn = get(conn, "/api/tokens")

      assert %{"data" => tokens} = json_response(conn, 200)

      assert length(tokens) == 100

      assert Enum.all?(tokens, fn token ->
               token["available"] == true and
                 is_nil(token["user_id"]) and
                 is_nil(token["allocated_at"]) and
                 is_nil(token["expires_at"])
             end)
    end

    test "includes active usage details for occupied tokens", %{conn: conn} do
      user_id = Ecto.UUID.generate()

      assert {:ok, usage} = Tokens.allocate_token(user_id)

      conn = get(conn, "/api/tokens")

      assert %{"data" => tokens} = json_response(conn, 200)

      token = Enum.find(tokens, &(&1["id"] == usage.token_id))

      assert length(tokens) == 100
      assert token["available"] == false
      assert token["user_id"] == user_id
      assert token["allocated_at"] == DateTime.to_iso8601(usage.allocated_at)
      assert token["expires_at"] == DateTime.to_iso8601(usage.expires_at)
    end
  end

  describe "GET /api/tokens/:id" do
    test "returns an available token", %{conn: conn} do
      token = Tokens.get_available_token()

      conn = get(conn, "/api/tokens/#{token.id}")

      assert %{
               "data" => %{
                 "id" => token_id,
                 "available" => true,
                 "user_id" => nil,
                 "allocated_at" => nil,
                 "expires_at" => nil
               }
             } = json_response(conn, 200)

      assert token_id == token.id
    end

    test "returns active usage details for an occupied token", %{conn: conn} do
      user_id = Ecto.UUID.generate()

      assert {:ok, usage} = Tokens.allocate_token(user_id)

      conn = get(conn, "/api/tokens/#{usage.token_id}")

      assert %{"data" => token} = json_response(conn, 200)

      assert token["id"] == usage.token_id
      assert token["available"] == false
      assert token["user_id"] == user_id
      assert token["allocated_at"] == DateTime.to_iso8601(usage.allocated_at)
      assert token["expires_at"] == DateTime.to_iso8601(usage.expires_at)
    end

    test "returns 404 when the token does not exist", %{conn: conn} do
      token_id = Ecto.UUID.generate()

      conn = get(conn, "/api/tokens/#{token_id}")

      assert json_response(conn, 404) == %{
               "errors" => %{"detail" => "Token not found"}
             }
    end

    test "returns 400 when the token ID is invalid", %{conn: conn} do
      conn = get(conn, "/api/tokens/invalid-uuid")

      assert json_response(conn, 400) == %{
               "errors" => %{"detail" => "Invalid token ID"}
             }
    end
  end

  describe "POST /api/tokens/release-all" do
    test "releases all tokens and returns the released count", %{conn: conn} do
      for _ <- 1..5 do
        assert {:ok, _} = Tokens.allocate_token(Ecto.UUID.generate())
      end

      conn = post(conn, "/api/tokens/release-all")

      assert json_response(conn, 200) == %{
               "data" => %{"released_count" => 5}
             }

      assert Enum.all?(Tokens.list_tokens(), & &1.available)
    end

    test "returns zero when there are no open usages", %{conn: conn} do
      conn = post(conn, "/api/tokens/release-all")

      assert json_response(conn, 200) == %{
               "data" => %{"released_count" => 0}
             }
    end

    test "returns 503 when the pool is not initialized", %{conn: conn} do
      Repo.delete_all(Token)
      conn = post(conn, "/api/tokens/release-all")

      assert json_response(conn, 503) == %{
               "errors" => %{"detail" => "Token pool is not initialized"}
             }
    end
  end
end
