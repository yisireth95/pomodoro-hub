defmodule PomodoroHubWeb.CalendarLive do
  use PomodoroHubWeb, :live_view

  alias PomodoroHub.Tasks

  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(selected_task: nil)
      |> assign_month(Date.beginning_of_month(PomodoroHubWeb.LocalTime.today(socket)))

    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <div class="font-['Patrick_Hand'] text-lg">
        <h2 class="text-3xl font-bold mb-4">Calendario</h2>

        <div class="flex items-center justify-between mb-4">
          <button phx-click="prev_month" class="btn btn-ghost btn-sm">← Mes anterior</button>
          <span class="text-2xl font-bold capitalize">{month_label(@month)}</span>
          <button phx-click="next_month" class="btn btn-ghost btn-sm">Mes siguiente →</button>
        </div>

        <div class="grid grid-cols-7 gap-2">
          <div
            :for={label <- ~w(Lun Mar Mié Jue Vie Sáb Dom)}
            class="text-center text-sm font-semibold text-base-content/50 uppercase tracking-wide pb-2"
          >
            {label}
          </div>

          <div
            :for={day <- @days}
            class={[
              "relative rounded-lg min-h-[130px] p-2 transition-colors",
              if(day.in_month, do: "bg-base-100", else: "bg-base-200/50 opacity-50"),
              if(day.today, do: "border-2 border-primary", else: "border border-base-300")
            ]}
          >
            <.link
              navigate={~p"/tareas?date=#{Date.to_iso8601(day.date)}"}
              class={[
                "inline-flex items-center justify-center w-7 h-7 rounded-full text-sm font-semibold mb-1 hover:bg-primary hover:text-primary-content transition-colors",
                if(day.today, do: "bg-primary text-primary-content", else: "")
              ]}
            >
              {day.date.day}
            </.link>

            <div
              :for={task <- day.tasks}
              class={[
                "truncate rounded px-1.5 py-0.5 cursor-pointer hover:bg-primary/10 transition-colors",
                if(@selected_task && @selected_task.id == task.id, do: "bg-primary/20 font-bold", else: "")
              ]}
              phx-click="select_task"
              phx-value-id={task.id}
            >
              • {task.title}
            </div>

            <div
              :if={@selected_task && @selected_task.id in Enum.map(day.tasks, & &1.id)}
              phx-click-away="close_popover"
              class="absolute z-20 top-full left-0 mt-1 w-56 rounded-lg border border-base-300 bg-base-100 shadow-xl p-3 space-y-2"
            >
              <p class="font-bold text-lg">{@selected_task.title}</p>
              <p class="text-sm text-base-content/60">{Date.to_string(@selected_task.date)}</p>

              <.link navigate={~p"/pomodoro?task_id=#{@selected_task.id}"} class="btn btn-primary btn-sm w-full">
                Iniciar Pomodoro
              </.link>

              <button phx-click="close_popover" class="btn btn-ghost btn-sm w-full">Cerrar</button>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  def handle_event("prev_month", _params, socket) do
    prev = socket.assigns.month |> Date.add(-1) |> Date.beginning_of_month()
    {:noreply, assign_month(socket, prev)}
  end

  def handle_event("next_month", _params, socket) do
    next = socket.assigns.month |> Date.end_of_month() |> Date.add(1)
    {:noreply, assign_month(socket, next)}
  end

  def handle_event("select_task", %{"id" => id}, socket) do
    task =
      socket.assigns.days
      |> Enum.flat_map(& &1.tasks)
      |> Enum.find(&(&1.id == id))

    {:noreply, assign(socket, selected_task: task)}
  end

  def handle_event("close_popover", _params, socket) do
    {:noreply, assign(socket, selected_task: nil)}
  end

  defp assign_month(socket, %Date{} = first_of_month) do
    month = Date.beginning_of_month(first_of_month)
    range_start = Date.beginning_of_week(month, :monday)
    range_end = Date.end_of_week(Date.end_of_month(month), :monday)

    tasks = Tasks.list_tasks_between(current_user_id(socket), range_start, Date.add(range_end, 1))
    tasks_by_date = Enum.group_by(tasks, & &1.date)
    today = PomodoroHubWeb.LocalTime.today(socket)

    days =
      Date.range(range_start, range_end)
      |> Enum.map(fn date ->
        %{
          date: date,
          in_month: date.month == month.month,
          today: date == today,
          tasks: Map.get(tasks_by_date, date, [])
        }
      end)

    assign(socket, month: month, days: days)
  end

  defp month_label(%Date{} = date) do
    meses = ~w(enero febrero marzo abril mayo junio julio agosto septiembre octubre noviembre diciembre)
    "#{Enum.at(meses, date.month - 1)} #{date.year}"
  end

  defp current_user_id(socket), do: socket.assigns.current_user.id
end
