defmodule TokenManager.Data.Schemas.TokenUsageTest do
  use ExUnit.Case, async: true

  alias TokenManager.Data.Schemas.TokenUsage

  describe "changeset/2" do
    test "is valid with valid params" do
      now = DateTime.utc_now()

      params = %{
        token_id: Ecto.UUID.generate(),
        user_id: Ecto.UUID.generate(),
        allocated_at: now,
        expires_at: DateTime.add(now, 120, :second)
      }

      changeset = TokenUsage.changeset(%TokenUsage{}, params)

      assert changeset.valid?
    end

    test "is invalid when required fields are missing" do
      changeset = TokenUsage.changeset(%TokenUsage{}, %{})

      refute changeset.valid?

      assert Keyword.has_key?(changeset.errors, :token_id)
      assert Keyword.has_key?(changeset.errors, :user_id)
      assert Keyword.has_key?(changeset.errors, :allocated_at)
      assert Keyword.has_key?(changeset.errors, :expires_at)
    end

    test "is invalid when user_id is not a valid UUID" do
      now = DateTime.utc_now()

      params = %{
        token_id: Ecto.UUID.generate(),
        user_id: "invalid-uuid",
        allocated_at: now,
        expires_at: DateTime.add(now, 120, :second)
      }

      changeset = TokenUsage.changeset(%TokenUsage{}, params)

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :user_id)
    end

    test "is invalid when token_id is not a valid UUID" do
      now = DateTime.utc_now()

      params = %{
        token_id: "invalid-uuid",
        user_id: Ecto.UUID.generate(),
        allocated_at: now,
        expires_at: DateTime.add(now, 120, :second)
      }

      changeset = TokenUsage.changeset(%TokenUsage{}, params)

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :token_id)
    end

    test "ignores released_at when creating a token usage" do
      now = DateTime.utc_now()

      params = %{
        token_id: Ecto.UUID.generate(),
        user_id: Ecto.UUID.generate(),
        allocated_at: now,
        expires_at: DateTime.add(now, 120, :second),
        released_at: now
      }

      changeset = TokenUsage.changeset(%TokenUsage{}, params)

      assert changeset.valid?
      refute Map.has_key?(changeset.changes, :released_at)
    end
  end
end
