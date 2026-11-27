defmodule PomodoroHub.TasksMongoTest do
  use PomodoroHub.MongoCase

  alias PomodoroHub.{Calendar, Tasks}
  alias PomodoroHub.Pomodoro.{Sessions, Timer}

  @user "test-user"

  test "crear, leer y actualizar una tarea con etiquetas" do
    {:ok, task} =
      Tasks.create_task(@user, %{"title" => "Leer OTP", "date" => "2026-11-28", "tags" => "elixir, otp"})

    assert task.tags == ["elixir", "otp"]
    assert task.worked_minutes == 0

    {:ok, updated} = Tasks.update_task(task, %{"status" => "completada"})
    assert updated.status == "completada"
    assert updated.completed_at
    assert updated.tags == ["elixir", "otp"]
  end

  test "un usuario no ve las tareas de otro" do
    {:ok, task} = Tasks.create_task(@user, %{"title" => "Privada", "date" => "2026-11-28"})

    assert Tasks.get_task("otro-usuario", task.id) == nil
    assert Tasks.list_tasks("otro-usuario") == []
  end

  test "add_worked_minutes/3 acumula el tiempo de los pomodoros" do
    {:ok, task} = Tasks.create_task(@user, %{"title" => "Enfoque", "date" => "2026-11-28"})

    Tasks.add_worked_minutes(@user, task.id, 25)
    assert Tasks.add_worked_minutes(@user, task.id, 25).worked_minutes == 50
  end

  test "list_tasks_between/3 incluye el inicio y excluye el final" do
    for date <- ["2026-11-27", "2026-11-28", "2026-11-29"] do
      Tasks.create_task(@user, %{"title" => "Tarea #{date}", "date" => date})
    end

    titles = @user |> Tasks.list_tasks_between(~D[2026-11-28], ~D[2026-11-29]) |> Enum.map(& &1.title)
    assert titles == ["Tarea 2026-11-28"]
  end

  test "un bloque necesita una tarea o un título" do
    assert {:error, changeset} =
             Calendar.create_block(@user, %{"date" => ~D[2026-11-28], "start_time" => ~T[09:00:00], "duration_minutes" => 25})

    assert %{label: _} = Map.new(changeset.errors)

    assert {:ok, block} =
             Calendar.create_block(@user, %{
               "date" => ~D[2026-11-28],
               "start_time" => ~T[09:00:00],
               "duration_minutes" => 50,
               "label" => "Estudio"
             })

    assert block.label == "Estudio"
    assert [_] = Calendar.list_blocks_for_date(@user, ~D[2026-11-28])
  end

  test "el estado del temporizador se guarda y se recupera" do
    timer = %Timer{} |> Timer.start(~U[2026-11-28 10:00:00Z])
    Timer.save(@user, timer)

    loaded = Timer.get(@user)
    assert loaded.running
    assert loaded.phase == :trabajo
    assert DateTime.compare(loaded.ends_at, ~U[2026-11-28 10:25:00Z]) == :eq
  end

  test "las sesiones se filtran por rango de fechas" do
    Sessions.record(@user, %{minutes: 25, completed_at: ~U[2026-11-27 10:00:00Z]})
    Sessions.record(@user, %{minutes: 25, completed_at: ~U[2026-11-28 10:00:00Z]})

    assert [%{minutes: 25}] = Sessions.list_between(@user, ~U[2026-11-28 00:00:00Z], ~U[2026-11-29 00:00:00Z])
  end
end
