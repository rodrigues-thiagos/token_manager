defmodule TokenManager.Tokens.TokenUsage do
  use Ecto.Schema

  import Ecto.Changeset

  alias TokenManager.Tokens.Token

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "token_usages" do
    belongs_to :token, Token

    field :user_id, Ecto.UUID
    field :allocated_at, :utc_datetime_usec
    field :expires_at, :utc_datetime_usec
    field :released_at, :utc_datetime_usec
  end

  def changeset(token_usage, params) do
    token_usage
    |> cast(params, [:token_id, :user_id, :allocated_at, :expires_at])
    |> validate_required([:token_id, :user_id, :allocated_at, :expires_at])
    |> foreign_key_constraint(:token_id)
    |> unique_constraint(:token_id, name: :unique_open_token_usage)
    |> check_constraint(:expires_at, name: :valid_expiration)
  end
end
