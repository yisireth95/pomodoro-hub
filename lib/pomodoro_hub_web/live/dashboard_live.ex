defmodule PomodoroHubWeb.DashboardLive do
  @moduledoc "Estadísticas de productividad: pomodoros, minutos por día y por proyecto, y estimado frente a real."
  use PomodoroHubWeb, :live_view

  alias PomodoroHub.{Projects, Stats, Tasks}
  alias PomodoroHub.Pomodoro.Sessions
  alias PomodoroHubWeb.LocalTime

  @ranges [{"7", "Últimos 7 días"}, {"30", "Últimos 30 días"}]

  def mount(_params, _session, socket) do
    {:ok, socket |> assign(page_title: "Estadísticas", ranges: @ranges) |> load_stats(7)}
  end

  def handle_event("set_range", %{"days" => days}, socket) when days in ["7", "30"] do
    {:noreply, load_stats(socket, String.to_integer(days))}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <div class="flex items-center justify-between flex-wrap gap-3 mb-2">
        <h1 class="text-3xl font-bold">Estadísticas</h1>
        <div class="join">
          <button
            :for={{days, label} <- @ranges}
            phx-click="set_range"
            phx-value-days={days}
            class={["btn btn-sm join-item", if(Integer.to_string(@days) == days, do: "btn-primary", else: "btn-ghost")]}
          >
            {label}
          </button>
        </div>
      </div>

      <div class="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <.stat_card label="Pomodoros hoy" value={@today.pomodoros} />
        <.stat_card label="Tiempo de enfoque hoy" value={Stats.format_minutes(@today.minutes)} />
        <.stat_card label={"Enfoque en #{@days} días"} value={Stats.format_minutes(@range_minutes)} />
        <.stat_card label="Racha" value={"#{@streak} #{if @streak == 1, do: "día", else: "días"}"} />
      </div>

      <div class="card bg-base-100 shadow-md">
        <div class="card-body">
          <h2 class="card-title text-lg">Minutos de enfoque por día</h2>
          <p :if={@range_minutes == 0} class="text-sm text-base-content/60">
            Todavía no hay pomodoros en este periodo. Completa uno y aparecerá aquí.
          </p>
          <div class="flex items-end gap-1 h-48 mt-2" role="img" aria-label="Minutos de enfoque por día">
            <div :for={day <- @daily} class="flex-1 flex flex-col items-center justify-end h-full min-w-0">
              <span :if={day.minutes > 0} class="text-[10px] text-base-content/60 mb-1">{day.minutes}</span>
              <div
                class={["w-full rounded-t", if(day.date == @today_date, do: "bg-primary", else: "bg-primary/50")]}
                style={"height: #{bar_height(day.minutes, @max_daily)}%;"}
                title={"#{day.date}: #{day.minutes} min, #{day.pomodoros} pomodoros"}
              >
              </div>
              <span :if={@days <= 7 or rem(day.date.day, 5) == 0} class="text-[10px] text-base-content/60 mt-1 truncate">
                {day_label(day.date, @days)}
              </span>
            </div>
          </div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <div class="card bg-base-100 shadow-md">
          <div class="card-body">
            <h2 class="card-title text-lg">Tiempo por proyecto</h2>
            <p :if={@by_project == []} class="text-sm text-base-content/60">Sin datos en este periodo.</p>
            <div :for={row <- @by_project} class="space-y-1">
              <div class="flex justify-between text-sm">
                <span class="flex items-center gap-2">
                  <span class="inline-block size-3 rounded-full" style={"background-color: #{row.color};"}></span>
                  {row.name}
                </span>
                <span class="text-base-content/70">{Stats.format_minutes(row.minutes)}</span>
              </div>
              <div class="h-2 rounded-full bg-base-200">
                <div class="h-2 rounded-full" style={"width: #{bar_height(row.minutes, @max_project)}%; background-color: #{row.color};"}></div>
              </div>
            </div>
          </div>
        </div>

        <div class="card bg-base-100 shadow-md">
          <div class="card-body">
            <h2 class="card-title text-lg">Estado de las tareas</h2>
            <div class="grid grid-cols-2 gap-3">
              <div :for={{status, label} <- status_labels()} class="rounded-lg bg-base-200/60 p-3">
                <p class="text-2xl font-bold">{Map.get(@status_counts, status, 0)}</p>
                <p class="text-sm text-base-content/70">{label}</p>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="card bg-base-100 shadow-md">
        <div class="card-body">
          <h2 class="card-title text-lg">Estimado frente a real</h2>
          <p class="text-sm text-base-content/60">
            Minutos estimados de cada tarea comparados con los que llevas trabajados con el Pomodoro.
          </p>
          <p :if={@estimates == []} class="text-sm text-base-content/60">
            Añade una estimación a tus tareas para ver la comparación.
          </p>
          <div :if={@estimates != []} class="overflow-x-auto">
            <table class="table table-sm">
              <thead>
                <tr>
                  <th>Tarea</th>
                  <th class="text-right">Estimado</th>
                  <th class="text-right">Real</th>
                  <th class="w-1/3">Progreso</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={row <- @estimates}>
                  <td>{row.title}</td>
                  <td class="text-right">{Stats.format_minutes(row.estimated)}</td>
                  <td class="text-right">{Stats.format_minutes(row.worked)}</td>
                  <td>
                    <div :if={row.percent} class="flex items-center gap-2">
                      <progress
                        class={["progress w-full", if(row.percent > 100, do: "progress-warning", else: "progress-primary")]}
                        value={min(row.percent, 100)}
                        max="100"
                      >
                      </progress>
                      <span class="text-xs w-10 text-right">{row.percent}%</span>
                    </div>
                    <span :if={is_nil(row.percent)} class="text-xs text-base-content/50">Sin estimación</span>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  attr :label, :string, required: true
  attr :value, :any, required: true

  defp stat_card(assigns) do
    ~H"""
    <div class="card bg-base-100 shadow-md">
      <div class="card-body p-4">
        <p class="text-sm text-base-content/60">{@label}</p>
        <p class="text-2xl font-bold">{@value}</p>
      </div>
    </div>
    """
  end

  defp load_stats(socket, days) do
    user_id = socket.assigns.current_user.id
    offset = LocalTime.offset(socket)
    today = LocalTime.today(socket)
    first_day = Date.add(today, -(days - 1))
    dates = Enum.to_list(Date.range(first_day, today))

    # Pedimos 60 días para poder calcular la racha aunque el periodo visible sea corto.
    {from, to} = LocalTime.range_utc(Date.add(today, -59), 60, offset)
    all_sessions = Sessions.list_between(user_id, from, to)
    {range_from, _} = LocalTime.day_range_utc(first_day, offset)
    sessions = Enum.filter(all_sessions, &(DateTime.compare(&1.completed_at, range_from) != :lt))

    daily = Stats.daily(sessions, dates, offset)
    today_stats = List.last(daily)
    by_project = Stats.by_project(sessions, Projects.list_projects(user_id))
    tasks = Tasks.list_tasks(user_id)

    assign(socket,
      days: days,
      today_date: today,
      daily: daily,
      max_daily: daily |> Enum.map(& &1.minutes) |> Enum.max(fn -> 0 end),
      today: today_stats,
      range_minutes: Stats.sum_minutes(sessions),
      streak: Stats.streak(all_sessions, today, offset),
      by_project: by_project,
      max_project: by_project |> Enum.map(& &1.minutes) |> Enum.max(fn -> 0 end),
      status_counts: Stats.status_counts(tasks),
      estimates: Stats.estimate_vs_actual(tasks)
    )
  end

  defp bar_height(_value, 0), do: 0
  defp bar_height(value, max), do: max(round(value * 100 / max), if(value > 0, do: 2, else: 0))

  @weekdays ~w(Lun Mar Mié Jue Vie Sáb Dom)
  defp day_label(date, 7), do: "#{Enum.at(@weekdays, Date.day_of_week(date) - 1)} #{date.day}"
  defp day_label(date, _days), do: "#{date.day}/#{date.month}"

  defp status_labels do
    [{"pendiente", "Pendientes"}, {"en_progreso", "En progreso"}, {"completada", "Completadas"}, {"cancelada", "Canceladas"}]
  end
end
