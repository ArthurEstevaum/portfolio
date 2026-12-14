defmodule Portfolio.Repo.Migrations.CreateStamps do
  use Ecto.Migration

  def change do
    create table(:stamps) do
      add :kind, :string, null: false
      add :city, :string
      add :country_code, :string, size: 2
      add :rotation, :float, null: false
      add :offset_x, :integer, null: false
      add :offset_y, :integer, null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:stamps, [:inserted_at])
  end
end
