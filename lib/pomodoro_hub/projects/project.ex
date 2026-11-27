defmodule PomodoroHub.Projects.Project do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  embedded_schema do
    field :id, :string
    field :user_id, :string
    field :name, :string
    field :description, :string
    field :color, :string, default: "#E4572E"
    field :status, :string, default: "activo"
    field :inserted_at, :utc_datetime_usec
    field :updated_at, :utc_datetime_usec
  end

  @statuses ~w(activo archivado)

  def changeset(project, attrs) do
    project
    |> cast(attrs, [:name, :description, :color, :status])
    |> validate_required([:name])
    |> validate_length(:name, min: 2, max: 80)
    |> validate_inclusion(:status, @statuses)
  end
end
