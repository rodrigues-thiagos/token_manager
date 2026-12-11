defmodule TokenManager.Repo.Migrations.CreateTokens do
  use Ecto.Migration

  def change do
    create table(:tokens, primary_key: false) do
      add :id, :binary_id, primary_key: true

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end
  end
end
