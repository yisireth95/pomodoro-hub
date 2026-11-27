defmodule PomodoroHub.Tasks.Task do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  embedded_schema do
    field :id, :string
    field :user_id, :string
    field :project_id, :string
    field :title, :string
    field :description, :string
    field :date, :date
    field :priority, :string, default: "media"
    field :status, :string, default: "pendiente"
    field :tags, {:array, :string}, default: []
    field :estimated_minutes, :integer
    field :estimated_pomodoros, :integer
    field :worked_minutes, :integer, default: 0
    field :inserted_at, :utc_datetime_usec
    field :updated_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
  end

  @priorities ~w(baja media alta urgente)
  @statuses ~w(pendiente en_progreso completada cancelada)

  @status_labels %{
    "pendiente" => "Pendiente",
    "en_progreso" => "En progreso",
    "completada" => "Completada",
    "cancelada" => "Cancelada"
  }

  def priorities, do: @priorities
  def statuses, do: @statuses

  @doc "Nombre legible de un estado (`en_progreso` → `En progreso`)."
  def status_label(status), do: Map.get(@status_labels, status, status)

  @doc "Opciones `{etiqueta, valor}` de estado para los selects."
  def status_options, do: Enum.map(@statuses, &{status_label(&1), &1})

  @doc "Opciones `{etiqueta, valor}` de prioridad para los selects."
  def priority_options, do: Enum.map(@priorities, &{String.capitalize(&1), &1})

  def changeset(task, attrs) do
    task
    |> cast(normalize_tags(attrs), [
      :title, :description, :date, :priority, :status,
      :project_id, :estimated_minutes, :estimated_pomodoros, :tags
    ])
    |> validate_required([:title, :date])
    |> validate_length(:title, min: 2, max: 140)
    |> validate_inclusion(:priority, @priorities)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:estimated_minutes, greater_than: 0)
    |> validate_number(:estimated_pomodoros, greater_than: 0)
    |> validate_length(:tags, max: 10, message: "como máximo 10 etiquetas")
  end

  @doc """
  Convierte las etiquetas escritas como texto ("phoenix, Auth , phoenix") en una
  lista limpia, en minúsculas y sin repetidos: `["phoenix", "auth"]`.
  """
  def parse_tags(nil), do: []
  def parse_tags(tags) when is_list(tags), do: tags |> Enum.join(",") |> parse_tags()

  def parse_tags(tags) when is_binary(tags) do
    tags
    |> String.split(",")
    |> Enum.map(&(&1 |> String.trim() |> String.downcase()))
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  defp normalize_tags(%{"tags" => tags} = attrs), do: Map.put(attrs, "tags", parse_tags(tags))
  defp normalize_tags(%{tags: tags} = attrs), do: Map.put(attrs, :tags, parse_tags(tags))
  defp normalize_tags(attrs), do: attrs
end
