defmodule PomodoroHub.Pomodoro.Timer do
  @moduledoc """
  Estado del temporizador Pomodoro de cada usuario.

  Se guarda en MongoDB para que no se pierda al recargar la página o cambiar de
  sección. Mientras corre guardamos la hora de fin (`ends_at`) y no un contador:
  así el tiempo restante se calcula siempre a partir del reloj y no se desvía.

  Las funciones sin acceso a base de datos (`remaining_seconds/2`, `start/2`,
  `pause/2`, `advance/1`…) son puras y están cubiertas por tests.
  """

  @collection "timer_states"

  @default_work_minutes 25
  @short_break_minutes 5
  @long_break_minutes 15
  @pomodoros_before_long_break 4

  defstruct phase: :trabajo,
            work_minutes: @default_work_minutes,
            running: false,
            ends_at: nil,
            remaining_seconds: @default_work_minutes * 60,
            completed_pomodoros: 0,
            task_id: nil

  @type phase :: :trabajo | :descanso_corto | :descanso_largo
  @type t :: %__MODULE__{}

  ## Lógica pura

  @doc "Duración en segundos de una fase."
  def seconds_for(:trabajo, work_minutes), do: work_minutes * 60
  def seconds_for(:descanso_corto, _), do: @short_break_minutes * 60
  def seconds_for(:descanso_largo, _), do: @long_break_minutes * 60

  @doc "Segundos que quedan en el instante `now`."
  def remaining_seconds(%__MODULE__{running: true, ends_at: %DateTime{} = ends_at}, %DateTime{} = now) do
    max(DateTime.diff(ends_at, now, :second), 0)
  end

  def remaining_seconds(%__MODULE__{remaining_seconds: seconds}, _now), do: seconds

  @doc "¿Ha terminado la fase en curso?"
  def finished?(%__MODULE__{running: true} = timer, now), do: remaining_seconds(timer, now) == 0
  def finished?(_timer, _now), do: false

  @doc "Arranca (o reanuda) el temporizador."
  def start(%__MODULE__{running: true} = timer, _now), do: timer

  def start(%__MODULE__{} = timer, %DateTime{} = now) do
    %{timer | running: true, ends_at: DateTime.add(now, timer.remaining_seconds, :second)}
  end

  @doc "Pausa el temporizador conservando el tiempo restante."
  def pause(%__MODULE__{running: false} = timer, _now), do: timer

  def pause(%__MODULE__{} = timer, %DateTime{} = now) do
    %{timer | running: false, remaining_seconds: remaining_seconds(timer, now), ends_at: nil}
  end

  @doc "Vuelve al inicio de la fase actual, parado."
  def reset(%__MODULE__{} = timer) do
    %{timer | running: false, ends_at: nil, remaining_seconds: seconds_for(timer.phase, timer.work_minutes)}
  end

  @doc "Cambia la duración del trabajo (solo con el temporizador parado)."
  def set_work_minutes(%__MODULE__{running: true} = timer, _minutes), do: timer

  def set_work_minutes(%__MODULE__{} = timer, minutes) when minutes in [25, 45, 60] do
    timer = %{timer | work_minutes: minutes}
    if timer.phase == :trabajo, do: %{timer | remaining_seconds: minutes * 60}, else: timer
  end

  def set_work_minutes(timer, _minutes), do: timer

  @doc """
  Pasa a la fase siguiente y deja el temporizador parado. Tras cada trabajo toca
  descanso corto, y cada #{@pomodoros_before_long_break} pomodoros, uno largo.
  """
  def advance(%__MODULE__{phase: :trabajo} = timer) do
    completed = timer.completed_pomodoros + 1

    next =
      if rem(completed, @pomodoros_before_long_break) == 0, do: :descanso_largo, else: :descanso_corto

    %{timer | phase: next, completed_pomodoros: completed, running: false, ends_at: nil,
      remaining_seconds: seconds_for(next, timer.work_minutes)}
  end

  def advance(%__MODULE__{} = timer) do
    %{timer | phase: :trabajo, running: false, ends_at: nil,
      remaining_seconds: seconds_for(:trabajo, timer.work_minutes)}
  end

  ## Persistencia

  @doc "Estado guardado del usuario (o uno nuevo por defecto)."
  def get(user_id) do
    case Mongo.find_one(:mongo, @collection, %{"user_id" => user_id}) do
      nil -> %__MODULE__{}
      doc -> from_doc(doc)
    end
  end

  @doc "Guarda el estado del usuario."
  def save(user_id, %__MODULE__{} = timer) do
    doc = %{
      user_id: user_id,
      phase: Atom.to_string(timer.phase),
      work_minutes: timer.work_minutes,
      running: timer.running,
      ends_at: timer.ends_at,
      remaining_seconds: timer.remaining_seconds,
      completed_pomodoros: timer.completed_pomodoros,
      task_id: timer.task_id,
      updated_at: DateTime.utc_now()
    }

    Mongo.update_one(:mongo, @collection, %{"user_id" => user_id}, %{"$set" => doc}, upsert: true)
    timer
  end

  defp from_doc(doc) do
    %__MODULE__{
      phase: parse_phase(doc["phase"]),
      work_minutes: doc["work_minutes"] || @default_work_minutes,
      running: doc["running"] || false,
      ends_at: doc["ends_at"],
      remaining_seconds: doc["remaining_seconds"] || @default_work_minutes * 60,
      completed_pomodoros: doc["completed_pomodoros"] || 0,
      task_id: doc["task_id"]
    }
  end

  defp parse_phase("descanso_corto"), do: :descanso_corto
  defp parse_phase("descanso_largo"), do: :descanso_largo
  defp parse_phase(_), do: :trabajo
end
