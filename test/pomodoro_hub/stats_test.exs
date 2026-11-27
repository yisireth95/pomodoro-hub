defmodule PomodoroHub.StatsTest do
  use ExUnit.Case, async: true

  alias PomodoroHub.Stats
  alias PomodoroHub.Tasks.Task

  # Madrid en invierno: getTimezoneOffset() = -60
  @offset -60

  defp session(at, minutes \\ 25, project_id \\ nil) do
    %{completed_at: at, minutes: minutes, project_id: project_id, task_id: nil}
  end

  describe "daily/3" do
    test "agrupa por día local, no por día UTC" do
      sessions = [
        session(~U[2026-11-27 10:00:00Z]),
        # 23:30 UTC del 27 son las 00:30 del 28 en Madrid
        session(~U[2026-11-27 23:30:00Z]),
        session(~U[2026-11-28 09:00:00Z], 45)
      ]

      result = Stats.daily(sessions, [~D[2026-11-26], ~D[2026-11-27], ~D[2026-11-28]], @offset)

      assert result == [
               %{date: ~D[2026-11-26], minutes: 0, pomodoros: 0},
               %{date: ~D[2026-11-27], minutes: 25, pomodoros: 1},
               %{date: ~D[2026-11-28], minutes: 70, pomodoros: 2}
             ]
    end
  end

  describe "by_project/2" do
    test "suma minutos por proyecto, ordena de mayor a menor y agrupa lo que no tiene proyecto" do
      projects = [%{id: "p1", name: "Elixir", color: "#111111"}, %{id: "p2", name: "Web", color: "#222222"}]

      sessions = [
        session(~U[2026-11-28 09:00:00Z], 25, "p1"),
        session(~U[2026-11-28 10:00:00Z], 25, "p2"),
        session(~U[2026-11-28 11:00:00Z], 50, "p2"),
        session(~U[2026-11-28 12:00:00Z], 25, nil)
      ]

      assert [
               %{name: "Web", minutes: 75, color: "#222222"},
               %{name: "Elixir", minutes: 25},
               %{name: "Sin proyecto", minutes: 25}
             ] = Stats.by_project(sessions, projects)
    end
  end

  describe "estimate_vs_actual/2" do
    test "calcula el porcentaje real sobre el estimado y omite tareas sin datos" do
      tasks = [
        %Task{id: "1", title: "A", estimated_minutes: 100, worked_minutes: 50},
        %Task{id: "2", title: "B", estimated_minutes: nil, worked_minutes: 30},
        %Task{id: "3", title: "C", estimated_minutes: nil, worked_minutes: 0}
      ]

      assert [%{title: "A", percent: 50}, %{title: "B", percent: nil}] = Stats.estimate_vs_actual(tasks)
    end
  end

  describe "streak/3" do
    test "cuenta días seguidos hasta hoy" do
      sessions = Enum.map([~U[2026-11-26 10:00:00Z], ~U[2026-11-27 10:00:00Z], ~U[2026-11-28 10:00:00Z]], &session/1)
      assert Stats.streak(sessions, ~D[2026-11-28], @offset) == 3
    end

    test "si hoy aún no hay pomodoros, la racha cuenta hasta ayer" do
      sessions = Enum.map([~U[2026-11-26 10:00:00Z], ~U[2026-11-27 10:00:00Z]], &session/1)
      assert Stats.streak(sessions, ~D[2026-11-28], @offset) == 2
    end

    test "un hueco corta la racha" do
      sessions = Enum.map([~U[2026-11-25 10:00:00Z], ~U[2026-11-28 10:00:00Z]], &session/1)
      assert Stats.streak(sessions, ~D[2026-11-28], @offset) == 1
      assert Stats.streak([], ~D[2026-11-28], @offset) == 0
    end
  end

  test "status_counts/1 incluye todos los estados aunque estén a cero" do
    tasks = [%Task{status: "pendiente"}, %Task{status: "pendiente"}, %Task{status: "completada"}]

    assert Stats.status_counts(tasks) == %{
             "pendiente" => 2,
             "en_progreso" => 0,
             "completada" => 1,
             "cancelada" => 0
           }
  end

  test "format_minutes/1" do
    assert Stats.format_minutes(45) == "45 min"
    assert Stats.format_minutes(60) == "1 h"
    assert Stats.format_minutes(85) == "1 h 25 min"
  end
end
