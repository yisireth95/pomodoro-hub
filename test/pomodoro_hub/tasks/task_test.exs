defmodule PomodoroHub.Tasks.TaskTest do
  use ExUnit.Case, async: true

  alias PomodoroHub.Tasks
  alias PomodoroHub.Tasks.Task

  describe "changeset/2" do
    test "es válido con título y fecha" do
      assert Task.changeset(%Task{}, %{"title" => "Leer", "date" => "2026-11-28"}).valid?
    end

    test "exige título, fecha y valores de prioridad y estado conocidos" do
      changeset = Task.changeset(%Task{}, %{"title" => "", "priority" => "rarísima", "status" => "x"})

      refute changeset.valid?
      assert %{title: [_], date: [_], priority: [_], status: [_]} = errors_on(changeset)
    end

    test "convierte las etiquetas escritas como texto en una lista limpia" do
      changeset =
        Task.changeset(%Task{}, %{"title" => "Leer", "date" => "2026-11-28", "tags" => " Phoenix, auth ,phoenix,, "})

      assert Ecto.Changeset.get_field(changeset, :tags) == ["phoenix", "auth"]
    end
  end

  test "parse_tags/1 acepta nil, texto y listas" do
    assert Task.parse_tags(nil) == []
    assert Task.parse_tags("a, B") == ["a", "b"]
    assert Task.parse_tags(["a", "a, c"]) == ["a", "c"]
  end

  test "status_label/1 da un nombre legible" do
    assert Task.status_label("en_progreso") == "En progreso"
    assert Task.status_label("pendiente") == "Pendiente"
  end

  describe "Tasks.filter_tasks/3" do
    @today ~D[2026-11-28]

    setup do
      tasks = [
        %Task{title: "Hoy", date: @today, status: "pendiente", project_id: "p1", tags: ["phoenix"]},
        %Task{title: "Dentro de 3 días", date: Date.add(@today, 3), status: "en_progreso", project_id: nil, tags: []},
        %Task{title: "Atrasada", date: Date.add(@today, -2), status: "pendiente", project_id: "p1", tags: []},
        %Task{title: "Hecha ayer", date: Date.add(@today, -1), status: "completada", project_id: "p2", tags: []}
      ]

      %{tasks: tasks}
    end

    defp titles(tasks), do: Enum.map(tasks, & &1.title)

    test "sin filtros devuelve todo", %{tasks: tasks} do
      assert length(Tasks.filter_tasks(tasks, %{}, @today)) == 4
    end

    test "por proyecto y sin proyecto", %{tasks: tasks} do
      assert titles(Tasks.filter_tasks(tasks, %{"project_id" => "p1"}, @today)) == ["Hoy", "Atrasada"]
      assert titles(Tasks.filter_tasks(tasks, %{"project_id" => "none"}, @today)) == ["Dentro de 3 días"]
    end

    test "por estado", %{tasks: tasks} do
      assert titles(Tasks.filter_tasks(tasks, %{"status" => "completada"}, @today)) == ["Hecha ayer"]
    end

    test "por periodo", %{tasks: tasks} do
      assert titles(Tasks.filter_tasks(tasks, %{"period" => "hoy"}, @today)) == ["Hoy"]
      assert titles(Tasks.filter_tasks(tasks, %{"period" => "semana"}, @today)) == ["Hoy", "Dentro de 3 días"]
      # Las completadas no cuentan como vencidas
      assert titles(Tasks.filter_tasks(tasks, %{"period" => "vencidas"}, @today)) == ["Atrasada"]
    end

    test "búsqueda por título o etiqueta, sin distinguir mayúsculas", %{tasks: tasks} do
      assert titles(Tasks.filter_tasks(tasks, %{"q" => "ATRAS"}, @today)) == ["Atrasada"]
      assert titles(Tasks.filter_tasks(tasks, %{"q" => "phoe"}, @today)) == ["Hoy"]
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
  end
end
