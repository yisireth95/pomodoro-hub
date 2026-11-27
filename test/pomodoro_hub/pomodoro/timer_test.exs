defmodule PomodoroHub.Pomodoro.TimerTest do
  use ExUnit.Case, async: true

  alias PomodoroHub.Pomodoro.Timer

  @now ~U[2026-11-28 10:00:00Z]

  test "un temporizador nuevo empieza en 25 minutos de trabajo, parado" do
    timer = %Timer{}
    assert timer.phase == :trabajo
    refute timer.running
    assert Timer.remaining_seconds(timer, @now) == 25 * 60
  end

  test "start/2 fija la hora de fin y el tiempo se calcula con el reloj" do
    timer = Timer.start(%Timer{}, @now)

    assert timer.running
    assert timer.ends_at == ~U[2026-11-28 10:25:00Z]
    assert Timer.remaining_seconds(timer, ~U[2026-11-28 10:10:00Z]) == 15 * 60
  end

  test "el tiempo restante nunca es negativo y finished?/2 lo detecta" do
    timer = Timer.start(%Timer{}, @now)
    later = ~U[2026-11-28 11:00:00Z]

    assert Timer.remaining_seconds(timer, later) == 0
    assert Timer.finished?(timer, later)
    refute Timer.finished?(timer, @now)
  end

  test "pause/2 conserva el tiempo restante y start/2 lo reanuda" do
    paused = %Timer{} |> Timer.start(@now) |> Timer.pause(~U[2026-11-28 10:05:00Z])

    refute paused.running
    assert paused.ends_at == nil
    assert paused.remaining_seconds == 20 * 60

    resumed = Timer.start(paused, ~U[2026-11-28 12:00:00Z])
    assert resumed.ends_at == ~U[2026-11-28 12:20:00Z]
  end

  test "reset/1 vuelve al inicio de la fase" do
    timer = %Timer{} |> Timer.start(@now) |> Timer.pause(~U[2026-11-28 10:05:00Z]) |> Timer.reset()
    assert timer.remaining_seconds == 25 * 60
    refute timer.running
  end

  test "tras un trabajo toca descanso corto y cada 4 pomodoros uno largo" do
    after_first = Timer.advance(%Timer{})
    assert after_first.phase == :descanso_corto
    assert after_first.completed_pomodoros == 1
    assert after_first.remaining_seconds == 5 * 60

    back_to_work = Timer.advance(after_first)
    assert back_to_work.phase == :trabajo
    assert back_to_work.remaining_seconds == 25 * 60

    fourth = Timer.advance(%Timer{completed_pomodoros: 3})
    assert fourth.phase == :descanso_largo
    assert fourth.remaining_seconds == 15 * 60
  end

  test "set_work_minutes/2 cambia la duración solo con el temporizador parado" do
    assert Timer.set_work_minutes(%Timer{}, 45).remaining_seconds == 45 * 60

    running = Timer.start(%Timer{}, @now)
    assert Timer.set_work_minutes(running, 60) == running

    assert Timer.set_work_minutes(%Timer{}, 7) == %Timer{}
  end

  test "la duración elegida se respeta al volver al trabajo" do
    timer = %Timer{} |> Timer.set_work_minutes(45) |> Timer.advance() |> Timer.advance()
    assert timer.phase == :trabajo
    assert timer.remaining_seconds == 45 * 60
  end
end
