defmodule PomodoroHub.Notes.Note do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  embedded_schema do
    field :id, :string
    field :user_id, :string
    field :title, :string
    field :content, :string
    field :date, :date
    field :inserted_at, :utc_datetime_usec
    field :updated_at, :utc_datetime_usec
  end

  def changeset(note, attrs) do
    note
    |> cast(attrs, [:title, :content, :date])
    |> validate_required([:title])
  end
end
