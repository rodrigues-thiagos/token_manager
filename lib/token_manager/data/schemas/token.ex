defmodule TokenManager.Data.Schemas.Token do
  use Ecto.Schema

  alias TokenManager.Data.Schemas.TokenUsage

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "tokens" do
    has_many :usages, TokenUsage

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end
end
