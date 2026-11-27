defmodule PomodoroHub.Pomodoro.Sessions do
  @moduledoc """
  Historial de pomodoros completados. Cada sesión de trabajo terminada se guarda
  con su duración, la tarea y el proyecto, y alimenta las estadísticas.
  """

  @collection "pomodoro_sessions"

  @doc "Registra una sesión de trabajo completada."
  def record(user_id, attrs) do
    doc = %{
      user_id: user_id,
      task_id: attrs[:task_id],
      project_id: attrs[:project_id],
      minutes: attrs[:minutes],
      completed_at: attrs[:completed_at] || DateTime.utc_now()
    }

    {:ok, _} = Mongo.insert_one(:mongo, @collection, doc)
    :ok
  end

  @doc "Sesiones completadas entre dos instantes UTC (el segundo excluido)."
  def list_between(user_id, %DateTime{} = from, %DateTime{} = to) do
    :mongo
    |> Mongo.find(@collection, %{"user_id" => user_id, "completed_at" => %{"$gte" => from, "$lt" => to}},
      sort: %{"completed_at" => 1}
    )
    |> Enum.map(&to_session/1)
  end

  defp to_session(doc) do
    %{
      task_id: doc["task_id"],
      project_id: doc["project_id"],
      minutes: doc["minutes"] || 0,
      completed_at: doc["completed_at"]
    }
  end
end
