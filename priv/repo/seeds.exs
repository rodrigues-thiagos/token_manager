# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     TokenManager.Repo.insert!(%TokenManager.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

alias TokenManager.Repo
alias TokenManager.Tokens.Token

case Repo.aggregate(Token, :count) do
  0 ->
    now = DateTime.utc_now()

    tokens =
      Enum.map(1..100, fn _ ->
        %{
          id: Ecto.UUID.generate(),
          inserted_at: now
        }
      end)

    Repo.insert_all(Token, tokens)

  100 ->
    :ok

  count ->
    raise "Expected 100 tokens, found #{count}"
end
