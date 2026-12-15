defmodule TokenManager.Contexts.TokensTest do
  use TokenManager.DataCase, async: true

  alias TokenManager.Contexts.{TokenPool, Tokens}
  alias TokenManager.Data.Schemas.{Token, TokenUsage}

  alias TokenManager.Data.Repositories.Tokens.{
    TokenUsageQueries,
    TokenUsageRepository
  }

  setup do
    TokenPool.initialize!()
    :ok
  end

  describe "allocate_token/1" do
    test "fails explicitly when the pool has not been initialized" do
      Repo.delete_all(Token)

      assert {:error, :pool_not_initialized} = Tokens.allocate_token(Ecto.UUID.generate())
      assert {:error, :pool_not_initialized} = Tokens.release_expired()
      assert {:error, :pool_not_initialized} = Tokens.release_all()
      assert Repo.aggregate(TokenUsage, :count) == 0
    end

    test "allocates a token to a user" do
      user_id = Ecto.UUID.generate()

      assert {:ok, usage} = Tokens.allocate_token(user_id)

      assert usage.user_id == user_id
      assert is_nil(usage.released_at)
      assert Repo.get!(TokenUsage, usage.id) == usage
    end

    test "allocates a token for 120 seconds" do
      user_id = Ecto.UUID.generate()

      assert {:ok, usage} = Tokens.allocate_token(user_id)

      assert DateTime.diff(
               usage.expires_at,
               usage.allocated_at,
               :second
             ) == 120
    end

    test "does not allocate a token that is already active" do
      user_id = Ecto.UUID.generate()

      assert {:ok, first_usage} = Tokens.allocate_token(user_id)
      assert {:ok, second_usage} = Tokens.allocate_token(user_id)

      assert first_usage.token_id != second_usage.token_id
    end

    test "reuses an expired token" do
      expired_usage = create_expired_usage()
      user_id = Ecto.UUID.generate()

      assert {:ok, new_usage} = Tokens.allocate_token(user_id)

      previous_usage = Repo.get!(TokenUsage, expired_usage.id)

      assert new_usage.token_id == expired_usage.token_id
      assert new_usage.id != expired_usage.id
      assert new_usage.user_id == user_id
      refute is_nil(previous_usage.released_at)
    end

    test "rejects an invalid user UUID" do
      assert {:error, changeset} =
               Tokens.allocate_token("invalid-uuid")

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :user_id)
      assert Repo.aggregate(TokenUsage, :count) == 0
    end

    test "rolls back expired usage releases when allocation fails" do
      expired_usage = create_expired_usage()

      assert {:error, _changeset} =
               Tokens.allocate_token("invalid-uuid")

      usage = Repo.get!(TokenUsage, expired_usage.id)

      assert is_nil(usage.released_at)
      assert Repo.aggregate(TokenUsage, :count) == 1
    end

    test "reallocates the oldest token when the pool is full" do
      oldest_usage = fill_pool()
      user_id = Ecto.UUID.generate()

      assert {:ok, new_usage} = Tokens.allocate_token(user_id)

      previous_usage = Repo.get!(TokenUsage, oldest_usage.id)

      assert new_usage.token_id == oldest_usage.token_id
      assert new_usage.id != oldest_usage.id
      assert new_usage.user_id == user_id

      refute is_nil(previous_usage.released_at)
      assert is_nil(new_usage.released_at)
      assert DateTime.diff(new_usage.expires_at, new_usage.allocated_at, :second) == 120

      assert Repo.aggregate(Token, :count) == 100
      assert Repo.aggregate(TokenUsage, :count) == 101
      assert count_active_usages() == 100
    end

    test "rolls back reallocation when the new usage fails" do
      oldest_usage = fill_pool()

      assert {:error, changeset} =
               Tokens.allocate_token("invalid-uuid")

      assert Keyword.has_key?(changeset.errors, :user_id)

      previous_usage = Repo.get!(TokenUsage, oldest_usage.id)

      assert is_nil(previous_usage.released_at)
      assert Repo.aggregate(Token, :count) == 100
      assert Repo.aggregate(TokenUsage, :count) == 100
      assert count_active_usages() == 100
    end
  end

  describe "release_expired/0" do
    test "releases expired usages" do
      expired_usage = create_expired_usage()

      assert {:ok, 1} = Tokens.release_expired()

      updated_usage = Repo.get!(TokenUsage, expired_usage.id)

      assert %DateTime{} = updated_usage.released_at
    end

    test "preserves active usages" do
      assert {:ok, active_usage} =
               Tokens.allocate_token(Ecto.UUID.generate())

      expired_usage = create_expired_usage()

      assert {:ok, 1} = Tokens.release_expired()

      assert Repo.get!(TokenUsage, active_usage.id).released_at == nil

      assert %DateTime{} =
               Repo.get!(TokenUsage, expired_usage.id).released_at
    end

    test "returns zero when there are no expired usages" do
      assert {:ok, _usage} =
               Tokens.allocate_token(Ecto.UUID.generate())

      assert {:ok, 0} = Tokens.release_expired()
    end
  end

  describe "list_tokens/0" do
    test "lists all tokens as available when there are no usages" do
      tokens = Tokens.list_tokens()

      assert length(tokens) == 100

      assert Enum.all?(tokens, fn token ->
               token.available and
                 is_nil(token.user_id) and
                 is_nil(token.allocated_at) and
                 is_nil(token.expires_at)
             end)
    end

    test "includes active usage details for occupied tokens" do
      user_id = Ecto.UUID.generate()

      assert {:ok, usage} = Tokens.allocate_token(user_id)

      tokens = Tokens.list_tokens()

      token = Enum.find(tokens, &(&1.id == usage.token_id))

      assert length(tokens) == 100
      assert token.available == false
      assert token.user_id == user_id
      assert token.allocated_at == usage.allocated_at
      assert token.expires_at == usage.expires_at

      assert Enum.count(tokens, & &1.available) == 99
    end

    test "lists tokens with expired open usages as available" do
      usage = create_expired_usage()

      tokens = Tokens.list_tokens()

      token = Enum.find(tokens, &(&1.id == usage.token_id))

      assert token.available == true
      assert token.user_id == nil
      assert token.allocated_at == nil
      assert token.expires_at == nil

      assert Repo.get!(TokenUsage, usage.id).released_at == nil
    end

    test "lists tokens with released usages as available" do
      usage = create_expired_usage()

      assert {:ok, 1} = Tokens.release_expired()

      tokens = Tokens.list_tokens()

      token = Enum.find(tokens, &(&1.id == usage.token_id))

      assert token.available == true
      assert token.user_id == nil
      assert token.allocated_at == nil
      assert token.expires_at == nil
    end
  end

  describe "get_token/1" do
    test "returns an available token" do
      token = Tokens.get_available_token()

      assert {:ok, result} = Tokens.get_token(token.id)

      assert result.id == token.id
      assert result.available == true
      assert result.user_id == nil
      assert result.allocated_at == nil
      assert result.expires_at == nil
    end

    test "returns an occupied token with its active usage details" do
      user_id = Ecto.UUID.generate()

      assert {:ok, usage} = Tokens.allocate_token(user_id)
      assert {:ok, token} = Tokens.get_token(usage.token_id)

      assert token.id == usage.token_id
      assert token.available == false
      assert token.user_id == user_id
      assert token.allocated_at == usage.allocated_at
      assert token.expires_at == usage.expires_at
    end

    test "returns a token with an expired usage as available" do
      usage = create_expired_usage()

      assert {:ok, token} = Tokens.get_token(usage.token_id)

      assert token.available == true
      assert token.user_id == nil
      assert token.allocated_at == nil
      assert token.expires_at == nil
    end

    test "returns an error when the token does not exist" do
      assert {:error, :not_found} =
               Tokens.get_token(Ecto.UUID.generate())
    end

    test "returns an error when the token ID is invalid" do
      assert {:error, :invalid_token_id} =
               Tokens.get_token("invalid-uuid")
    end
  end

  describe "list_token_usages/1" do
    test "returns an empty history for an unused token" do
      token = Tokens.get_available_token()

      assert {:ok, []} = Tokens.list_token_usages(token.id)
    end

    test "returns usage history ordered from newest to oldest" do
      expired_usage = create_expired_usage()

      assert {:ok, current_usage} =
               Tokens.allocate_token(Ecto.UUID.generate())

      assert current_usage.token_id == expired_usage.token_id

      assert {:ok, other_usage} =
               Tokens.allocate_token(Ecto.UUID.generate())

      assert other_usage.token_id != current_usage.token_id

      assert {:ok, [newest, oldest]} =
               Tokens.list_token_usages(current_usage.token_id)

      assert newest.id == current_usage.id
      assert newest.released_at == nil

      assert oldest.id == expired_usage.id
      assert %DateTime{} = oldest.released_at
    end

    test "includes expired usages that have not been released" do
      usage = create_expired_usage()

      assert {:ok, [result]} =
               Tokens.list_token_usages(usage.token_id)

      assert result.id == usage.id
      assert result.released_at == nil
    end

    test "returns an error when the token does not exist" do
      assert {:error, :not_found} =
               Tokens.list_token_usages(Ecto.UUID.generate())
    end

    test "returns an error when the token ID is invalid" do
      assert {:error, :invalid_token_id} =
               Tokens.list_token_usages("invalid-uuid")
    end
  end

  describe "release_all/0" do
    test "releases all active usages and preserves history" do
      usages =
        for _ <- 1..5 do
          assert {:ok, usage} =
                   Tokens.allocate_token(Ecto.UUID.generate())

          usage
        end

      assert {:ok, 5} = Tokens.release_all()

      for usage <- usages do
        assert %DateTime{} =
                 Repo.get!(TokenUsage, usage.id).released_at
      end

      assert Repo.aggregate(Token, :count) == 100
      assert Repo.aggregate(TokenUsage, :count) == 5

      assert Enum.all?(Tokens.list_tokens(), & &1.available)
    end

    test "releases both active and expired open usages" do
      assert {:ok, active_usage} =
               Tokens.allocate_token(Ecto.UUID.generate())

      expired_usage = create_expired_usage()

      assert {:ok, 2} = Tokens.release_all()

      assert %DateTime{} =
               Repo.get!(TokenUsage, active_usage.id).released_at

      assert %DateTime{} =
               Repo.get!(TokenUsage, expired_usage.id).released_at
    end

    test "preserves previously released usages" do
      usage = create_expired_usage()

      assert {:ok, 1} = Tokens.release_expired()

      released_usage = Repo.get!(TokenUsage, usage.id)

      assert {:ok, _} =
               Tokens.allocate_token(Ecto.UUID.generate())

      assert {:ok, 1} = Tokens.release_all()

      assert Repo.get!(TokenUsage, usage.id) == released_usage
    end

    test "returns zero when there are no open usages" do
      assert {:ok, 0} = Tokens.release_all()
    end
  end

  defp create_expired_usage do
    token = Tokens.get_available_token()
    now = DateTime.utc_now()

    {:ok, usage} =
      TokenUsageRepository.insert(%{
        token_id: token.id,
        user_id: Ecto.UUID.generate(),
        allocated_at: DateTime.add(now, -180, :second),
        expires_at: DateTime.add(now, -60, :second)
      })

    usage
  end

  defp fill_pool do
    now = DateTime.utc_now()

    Repo.all(Token)
    |> Enum.with_index()
    |> Enum.map(fn {token, index} ->
      allocated_at =
        if index == 0 do
          DateTime.add(now, -60, :second)
        else
          DateTime.add(now, -30, :second)
        end

      {:ok, usage} =
        TokenUsageRepository.insert(%{
          token_id: token.id,
          user_id: Ecto.UUID.generate(),
          allocated_at: allocated_at,
          expires_at: DateTime.add(allocated_at, 120, :second)
        })

      usage
    end)
    |> List.first()
  end

  defp count_active_usages do
    TokenUsageQueries.query()
    |> TokenUsageQueries.active(DateTime.utc_now())
    |> Repo.aggregate(:count)
  end
end
