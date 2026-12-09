defmodule DevRound.Repo.Migrations.AddMissingForeignKeyIndexes do
  use Ecto.Migration

  def change do
    # Join tables only had composite indexes led by the other column, so the
    # FK column itself could not be used for FK maintenance or lookups.
    create_if_not_exists index(:event_hosts, [:user_id])
    create_if_not_exists index(:event_attendees, [:user_id])
    create_if_not_exists index(:event_langs, [:lang_id])
    create_if_not_exists index(:event_attendees_langs, [:lang_id])
    create_if_not_exists index(:team_member_langs, [:lang_id])

    # references(:event_sessions, on_delete: :nilify_all) was added without an index.
    create_if_not_exists index(:events, [:last_live_session_id])
  end
end
