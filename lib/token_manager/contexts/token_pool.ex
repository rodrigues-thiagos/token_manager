defmodule TokenManager.Contexts.TokenPool do
  alias TokenManager.Data.Repositories.Tokens.TokenRepository

  @pool_size 100

  def initialize! do
    case TokenRepository.count() do
      0 ->
        now = DateTime.utc_now()

        tokens =
          Enum.map(1..@pool_size, fn _ ->
            %{
              id: Ecto.UUID.generate(),
              inserted_at: now
            }
          end)

        {@pool_size, _} = TokenRepository.insert_all(tokens)

        :ok

      @pool_size ->
        :ok

      count ->
        raise "Expected #{@pool_size} tokens, found #{count}"
    end
  end
end
