defmodule TokenManager.Tokens.TokenPool do
  alias TokenManager.Repo
  alias TokenManager.Tokens.Token

  @pool_size 100

  def initialize! do
    case Repo.aggregate(Token, :count) do
      0 ->
        now = DateTime.utc_now()

        tokens =
          Enum.map(1..@pool_size, fn _ ->
            %{
              id: Ecto.UUID.generate(),
              inserted_at: now
            }
          end)

        {@pool_size, _} = Repo.insert_all(Token, tokens)

        :ok

      @pool_size ->
        :ok

      count ->
        raise "Expected #{@pool_size} tokens, found #{count}"
    end
  end
end
