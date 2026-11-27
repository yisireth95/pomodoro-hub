defmodule PomodoroHubWeb.PomodoroLive do
  use PomodoroHubWeb, :live_view

  alias PomodoroHub.Tasks
  alias PomodoroHub.Pomodoro.{Sessions, Timer}
  alias PomodoroHubWeb.LocalTime

  @duration_options [25, 45, 60]

  def mount(params, _session, socket) do
    user_id = current_user_id(socket)
    tasks = open_tasks(user_id)
    timer = Timer.get(user_id)

    # Si llega una tarea por la URL (desde el calendario o la lista), la asociamos.
    timer =
      case params["task_id"] do
        nil -> timer
        task_id -> if Enum.any?(tasks, &(&1.id == task_id)), do: %{timer | task_id: task_id}, else: timer
      end

    socket =
      socket
      |> assign(duration_options: @duration_options, tasks: tasks, timer: timer)
      |> maybe_finish_phase()
      |> assign_today_count()
      |> assign_remaining()

    if connected?(socket) and socket.assigns.timer.running, do: schedule_tick()

    {:ok, socket}
  end

  def handle_event("start", _params, socket) do
    timer = Timer.start(socket.assigns.timer, DateTime.utc_now())
    schedule_tick()
    {:noreply, save(socket, timer)}
  end

  def handle_event("pause", _params, socket) do
    {:noreply, save(socket, Timer.pause(socket.assigns.timer, DateTime.utc_now()))}
  end

  def handle_event("reset", _params, socket) do
    {:noreply, save(socket, Timer.reset(socket.assigns.timer))}
  end

  def handle_event("select_task", %{"task_id" => task_id}, socket) do
    task_id = if task_id == "", do: nil, else: task_id
    {:noreply, save(socket, %{socket.assigns.timer | task_id: task_id})}
  end

  def handle_event("select_duration", %{"minutes" => minutes}, socket) do
    timer = Timer.set_work_minutes(socket.assigns.timer, String.to_integer(minutes))
    {:noreply, save(socket, timer)}
  end

  def handle_info(:tick, socket) do
    timer = socket.assigns.timer

    cond do
      not timer.running ->
        {:noreply, socket}

      Timer.finished?(timer, DateTime.utc_now()) ->
        {:noreply, socket |> maybe_finish_phase() |> assign_today_count() |> assign_remaining()}

      true ->
        schedule_tick()
        {:noreply, assign_remaining(socket)}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <div class="max-w-md mx-auto text-center">
        <h1 class="text-3xl font-bold mb-6">Pomodoro</h1>

        <form phx-change="select_task" class="mb-4 text-left">
          <label class="form-control w-full">
            <span class="label-text mb-1">Tarea asociada</span>
            <select name="task_id" class="select select-bordered w-full">
              <option value="">Sin tarea asociada</option>
              <option :for={task <- @tasks} value={task.id} selected={@timer.task_id == task.id}>
                {task.title}
              </option>
            </select>
          </label>
        </form>

        <p :if={@timer.task_id} class="text-sm text-base-content/60 mb-4">
          Minutos trabajados en esta tarea: {selected_task_worked_minutes(@tasks, @timer.task_id)}
        </p>

        <div class="join mb-6">
          <button
            :for={minutes <- @duration_options}
            type="button"
            phx-click="select_duration"
            phx-value-minutes={minutes}
            disabled={@timer.running}
            class={["btn btn-sm join-item", if(@timer.work_minutes == minutes, do: "btn-primary", else: "btn-ghost")]}
          >
            {minutes} min
          </button>
        </div>

        <div
          id="pomodoro-timer"
          phx-hook="PomodoroTimer"
          data-remaining={format_time(@remaining)}
          data-phase={phase_label(@timer.phase)}
          data-running={to_string(@timer.running)}
          class="card bg-base-100 shadow-xl"
        >
          <div class="card-body items-center">
            <span class={["badge badge-lg", phase_badge_class(@timer.phase)]}>{phase_label(@timer.phase)}</span>

            <p class="text-7xl font-bold tabular-nums my-4">{format_time(@remaining)}</p>

            <p class="text-sm text-base-content/60 mb-4">
              Pomodoros completados hoy: {@today_count}
            </p>

            <div class="flex gap-3">
              <button
                :if={not @timer.running}
                phx-click="start"
                data-request-notifications
                class="btn btn-primary btn-wide"
              >
                {if @remaining < Timer.seconds_for(@timer.phase, @timer.work_minutes), do: "Reanudar", else: "Iniciar"}
              </button>
              <button :if={@timer.running} phx-click="pause" class="btn btn-warning btn-wide">
                Pausar
              </button>
              <button phx-click="reset" class="btn btn-ghost">Reiniciar</button>
            </div>
          </div>
        </div>

        <p class="text-xs text-base-content/50 mt-4">
          El temporizador sigue contando aunque cambies de sección o recargues la página.
        </p>
      </div>
    </Layouts.app>
    """
  end

  # Si la fase en curso ya terminó (también estando en otra página), la cerramos:
  # registramos la sesión, sumamos los minutos a la tarea y pasamos a la siguiente fase.
  defp maybe_finish_phase(socket) do
    timer = socket.assigns.timer

    if Timer.finished?(timer, DateTime.utc_now()) do
      user_id = current_user_id(socket)

      if timer.phase == :trabajo, do: record_work_session(user_id, timer)

      next = Timer.advance(timer)

      socket
      |> assign(tasks: open_tasks(user_id))
      |> save(next)
      |> push_event("pomodoro:finished", %{message: finished_message(timer.phase, next.phase)})
    else
      socket
    end
  end

  defp record_work_session(user_id, timer) do
    task = timer.task_id && Tasks.get_task(user_id, timer.task_id)

    if task, do: Tasks.add_worked_minutes(user_id, task.id, timer.work_minutes)

    Sessions.record(user_id, %{
      task_id: task && task.id,
      project_id: task && task.project_id,
      minutes: timer.work_minutes,
      completed_at: timer.ends_at
    })
  end

  defp finished_message(:trabajo, :descanso_largo), do: "¡Pomodoro completado! Toca un descanso largo."
  defp finished_message(:trabajo, _), do: "¡Pomodoro completado! Tómate un descanso corto."
  defp finished_message(_, _), do: "Se acabó el descanso. ¿Seguimos?"

  defp save(socket, timer) do
    Timer.save(current_user_id(socket), timer)
    socket |> assign(timer: timer) |> assign_remaining()
  end

  defp assign_remaining(socket) do
    assign(socket, remaining: Timer.remaining_seconds(socket.assigns.timer, DateTime.utc_now()))
  end

  defp assign_today_count(socket) do
    {from, to} = LocalTime.day_range_utc(LocalTime.today(socket), LocalTime.offset(socket))
    count = socket |> current_user_id() |> Sessions.list_between(from, to) |> length()
    assign(socket, today_count: count)
  end

  defp schedule_tick, do: Process.send_after(self(), :tick, 1000)

  defp open_tasks(user_id) do
    user_id |> Tasks.list_tasks() |> Enum.reject(&(&1.status in ["completada", "cancelada"]))
  end

  defp phase_label(:trabajo), do: "Trabajo"
  defp phase_label(:descanso_corto), do: "Descanso corto"
  defp phase_label(:descanso_largo), do: "Descanso largo"

  defp phase_badge_class(:trabajo), do: "badge-primary"
  defp phase_badge_class(:descanso_corto), do: "badge-info"
  defp phase_badge_class(:descanso_largo), do: "badge-success"

  defp format_time(seconds) do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{String.pad_leading(Integer.to_string(minutes), 2, "0")}:#{String.pad_leading(Integer.to_string(secs), 2, "0")}"
  end

  defp selected_task_worked_minutes(tasks, task_id) do
    case Enum.find(tasks, &(&1.id == task_id)) do
      nil -> 0
      task -> task.worked_minutes
    end
  end

  defp current_user_id(socket), do: socket.assigns.current_user.id
end
