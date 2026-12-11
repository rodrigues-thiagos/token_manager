defmodule TokenManager.Repo.Migrations.CreateTokenUsages do
  use Ecto.Migration

  def change do
    create table(:token_usages, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :token_id,
          references(:tokens, type: :binary_id, on_delete: :restrict),
          null: false

      add :user_id, :uuid, null: false
      add :allocated_at, :utc_datetime_usec, null: false
      add :expires_at, :utc_datetime_usec, null: false
      add :released_at, :utc_datetime_usec
    end

    create index(:token_usages, [:token_id, :allocated_at])

    create unique_index(:token_usages, [:token_id],
             where: "released_at IS NULL",
             name: :unique_open_token_usage
           )

    create index(:token_usages, [:allocated_at], where: "released_at IS NULL")

    create constraint(:token_usages, :valid_expiration, check: "expires_at > allocated_at")
  end
end
