defmodule TokenManager.Data.Schemas.TokenUsagePersistenceTest do
  use TokenManager.DataCase, async: true

  alias TokenManager.Data.Schemas.{Token, TokenUsage}
  alias TokenManager.Repo

  setup do
    token = Repo.insert!(%Token{})
    now = DateTime.utc_now()

    params = %{
      token_id: token.id,
      user_id: Ecto.UUID.generate(),
      allocated_at: now,
      expires_at: DateTime.add(now, 120, :second)
    }

    %{params: params}
  end

  describe "token usage persistence" do
    test "persists a valid token usage", %{params: params} do
      assert {:ok, %TokenUsage{}} = insert_usage(params)
    end

    test "rejects a nonexistent token", %{params: params} do
      params = %{params | token_id: Ecto.UUID.generate()}

      assert {:error, changeset} = insert_usage(params)
      assert Keyword.has_key?(changeset.errors, :token_id)
    end

    test "rejects multiple open usages for the same token", %{params: params} do
      assert {:ok, _usage} = insert_usage(params)

      params = %{params | user_id: Ecto.UUID.generate()}

      assert {:error, changeset} = insert_usage(params)
      assert Keyword.has_key?(changeset.errors, :token_id)
    end

    test "allows a new usage after release", %{params: params} do
      assert {:ok, usage} = insert_usage(params)

      usage
      |> Ecto.Changeset.change(released_at: DateTime.utc_now())
      |> Repo.update!()

      params = %{params | user_id: Ecto.UUID.generate()}

      assert {:ok, %TokenUsage{}} = insert_usage(params)
    end

    test "rejects invalid expiration", %{params: params} do
      params = %{params | expires_at: params.allocated_at}

      assert {:error, changeset} = insert_usage(params)
      assert Keyword.has_key?(changeset.errors, :expires_at)
    end
  end

  defp insert_usage(params) do
    %TokenUsage{}
    |> TokenUsage.changeset(params)
    |> Repo.insert()
  end
end
