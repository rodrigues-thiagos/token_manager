defmodule TokenManager.Contexts.TokenPoolTest do
  use TokenManager.DataCase, async: false

  alias TokenManager.Contexts.TokenPool
  alias TokenManager.Data.Schemas.Token
  alias TokenManager.Repo

  describe "initialize!/0" do
    test "creates exactly 100 tokens" do
      assert :ok = TokenPool.initialize!()

      assert Repo.aggregate(Token, :count) == 100
    end

    test "creates tokens with unique UUIDs" do
      TokenPool.initialize!()

      ids = Repo.all(Token) |> Enum.map(& &1.id)

      assert length(Enum.uniq(ids)) == 100

      assert Enum.all?(ids, fn id ->
               match?({:ok, _}, Ecto.UUID.cast(id))
             end)
    end

    test "preserves existing tokens when initialized again" do
      TokenPool.initialize!()

      original_ids =
        Repo.all(Token)
        |> Enum.map(& &1.id)
        |> Enum.sort()

      assert :ok = TokenPool.initialize!()

      current_ids =
        Repo.all(Token)
        |> Enum.map(& &1.id)
        |> Enum.sort()

      assert current_ids == original_ids
      assert Repo.aggregate(Token, :count) == 100
    end

    test "raises when the pool has an unexpected size" do
      Repo.insert!(%Token{})

      assert_raise RuntimeError, "Expected 100 tokens, found 1", fn ->
        TokenPool.initialize!()
      end
    end
  end
end
