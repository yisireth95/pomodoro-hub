defmodule PomodoroHub.Calendar.CalendarBlock do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  embedded_schema do
    field :id, :string
    field :user_id, :string
    field :task_id, :string
    field :label, :string
    field :date, :date
    field :start_time, :time
    field :duration_minutes, :integer, default: 25
    field :color, :string, default: "#E4572E"
    field :inserted_at, :utc_datetime_usec
    field :updated_at, :utc_datetime_usec
  end

  def changeset(block, attrs) do
    block
    |> cast(attrs, [:task_id, :label, :date, :start_time, :duration_minutes, :color])
    |> validate_required([:date, :start_time, :duration_minutes])
    |> validate_number(:duration_minutes, greater_than: 0)
    |> validate_label_or_task()
  end

  # Un bloque necesita venir de una tarea, o tener su propio título si es "libre"
  defp validate_label_or_task(changeset) do
    if blank?(get_field(changeset, :task_id)) and blank?(get_field(changeset, :label)) do
      add_error(changeset, :label, "escribe un título o elige una tarea")
    else
      changeset
    end
  end

  defp blank?(nil), do: true
  defp blank?(""), do: true
  defp blank?(_), do: false
end
