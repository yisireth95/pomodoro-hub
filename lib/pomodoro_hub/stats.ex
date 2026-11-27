defmodule PomodoroHub.Stats do
  @moduledoc """
  Cálculos de productividad a partir de las sesiones Pomodoro y las tareas.

  Todas las funciones son puras (reciben listas y devuelven listas), así que se
  pueden probar sin base de datos. Las fechas de las sesiones están en UTC y se
  convierten a la fecha local del usuario con su desfase horario.
  """

  alias PomodoroHubWeb.LocalTime

  @doc "Minutos y pomodoros por día local para cada fecha de `dates`."
  def daily(sessions, dates, offset_minutes) do
    by_date = Enum.group_by(sessions, &LocalTime.to_local_date(&1.completed_at, offset_minutes))

    Enum.map(dates, fn date ->
      day = Map.get(by_date, date, [])
      %{date: date, minutes: sum_minutes(day), pomodoros: length(day)}
    end)
  end

  @doc "Minutos por proyecto, de mayor a menor. Las sesiones sin proyecto se agrupan aparte."
  def by_project(sessions, projects) do
    projects_by_id = Map.new(projects, &{&1.id, &1})

    sessions
    |> Enum.group_by(& &1.project_id)
    |> Enum.map(fn {project_id, group} ->
      project = project_id && Map.get(projects_by_id, project_id)

      %{
        name: if(project, do: project.name, else: "Sin proyecto"),
        color: if(project, do: project.color, else: "#9CA3AF"),
        minutes: sum_minutes(group)
      }
    end)
    # De más a menos minutos; en caso de empate, "Sin proyecto" al final y el resto por nombre.
    |> Enum.sort_by(&{-&1.minutes, &1.name == "Sin proyecto", &1.name})
  end

  @doc """
  Tiempo estimado frente al real de las tareas con estimación o tiempo trabajado,
  ordenadas por tiempo trabajado. `percent` es el real sobre el estimado.
  """
  def estimate_vs_actual(tasks, limit \\ 8) do
    tasks
    |> Enum.filter(&((&1.estimated_minutes || 0) > 0 or (&1.worked_minutes || 0) > 0))
    |> Enum.map(fn task ->
      estimated = task.estimated_minutes || 0
      worked = task.worked_minutes || 0

      %{
        id: task.id,
        title: task.title,
        status: task.status,
        estimated: estimated,
        worked: worked,
        percent: if(estimated > 0, do: round(worked * 100 / estimated), else: nil)
      }
    end)
    |> Enum.sort_by(&{-&1.worked, &1.title})
    |> Enum.take(limit)
  end

  @doc "Número de tareas por estado."
  def status_counts(tasks) do
    counts = Enum.frequencies_by(tasks, & &1.status)
    Map.new(~w(pendiente en_progreso completada cancelada), &{&1, Map.get(counts, &1, 0)})
  end

  @doc """
  Racha: días seguidos con al menos un pomodoro, terminando hoy (o ayer, si hoy
  todavía no se ha hecho ninguno).
  """
  def streak(sessions, %Date{} = today, offset_minutes) do
    days =
      sessions
      |> Enum.map(&LocalTime.to_local_date(&1.completed_at, offset_minutes))
      |> MapSet.new()

    start = if MapSet.member?(days, today), do: today, else: Date.add(today, -1)
    count_back(days, start, 0)
  end

  defp count_back(days, date, acc) do
    if MapSet.member?(days, date), do: count_back(days, Date.add(date, -1), acc + 1), else: acc
  end

  @doc "Minutos totales de una lista de sesiones."
  def sum_minutes(sessions), do: Enum.reduce(sessions, 0, &((&1.minutes || 0) + &2))

  @doc "Formatea minutos como `1 h 25 min`."
  def format_minutes(minutes) when minutes < 60, do: "#{minutes} min"

  def format_minutes(minutes) do
    case rem(minutes, 60) do
      0 -> "#{div(minutes, 60)} h"
      rest -> "#{div(minutes, 60)} h #{rest} min"
    end
  end
end
