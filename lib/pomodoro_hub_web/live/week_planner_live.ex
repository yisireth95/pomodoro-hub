defmodule PomodoroHubWeb.WeekPlannerLive do
  use PomodoroHubWeb, :live_view

  alias PomodoroHub.Calendar
  alias PomodoroHub.Tasks
  alias PomodoroHub.Projects

  @start_hour 6
  @end_hour 23
  @px_per_hour 32

  def mount(params, _session, socket) do
    {:ok, assign_week(socket, parse_date(params["date"]) || PomodoroHubWeb.LocalTime.today(socket))}
  end

  def handle_params(params, _uri, socket) do
    {:noreply, assign_week(socket, parse_date(params["date"]) || socket.assigns.date)}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <div class="flex items-center justify-between flex-wrap gap-2 mb-4">
        <h1 class="text-2xl font-bold">Semana del {to_string(@week_start)} al {to_string(@week_end)}</h1>
        <div class="flex gap-2">
          <.link navigate={~p"/planificador/semana?date=#{Date.to_iso8601(Date.add(@week_start, -7))}"} class="btn btn-ghost btn-sm">
            ← Semana anterior
         </.link>
          <.link navigate={~p"/planificador/semana?date=#{Date.to_iso8601(Date.add(@week_start, 7))}"} class="btn btn-ghost btn-sm">
              Semana siguiente →
          </.link>
        </div>
      </div>

      <div class="flex rounded-lg border border-base-300 overflow-hidden">
        <div class="w-[50px] shrink-0 bg-base-200/40">
          <%!-- Cabecera vacía con la misma altura que la de los días, para que las horas queden alineadas con los bloques --%>
          <div class="text-center text-xs font-bold pb-1 py-1" aria-hidden="true">&nbsp;</div>
          <div class="relative border-t border-base-300" style={"height: #{@total_height}px;"}>
            <div
              :for={hour <- @hours}
              class="absolute text-[11px] text-base-content/40 pl-1"
              style={"top: #{(hour - @start_hour) * @px_per_hour}px;"}
            >
              {String.pad_leading(Integer.to_string(hour), 2, "0")}:00
            </div>
          </div>
        </div>

        <div :for={day <- @days} class="flex-1 border-l border-base-300">
          <div class={[
            "text-center text-xs font-bold pb-1 py-1",
            if(day == @today, do: "bg-primary/10 text-primary", else: "bg-base-200/40")
          ]}>
            <.link navigate={~p"/planificador?date=#{Date.to_iso8601(day)}"} class="hover:underline">
             {day_label(day)}
            </.link>
          </div>

          <div class="relative border-t border-base-300 bg-base-100" style={"height: #{@total_height}px;"}>
            <div
              :for={block <- Map.get(@blocks_by_day, day, [])}
              class="absolute left-0.5 right-0.5 rounded px-1 text-white text-[10px] overflow-hidden"
              style={"top: #{block_top(block)}px; height: #{block_height(block)}px; background-color: #{block_color(block, Map.get(@tasks_by_day, day, %{}), @project_colors)};"}
            >
              {block_title(block, Map.get(@tasks_by_day, day, %{}))}
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp assign_week(socket, date) do
    user_id = current_user_id(socket)
    week_start = Date.beginning_of_week(date, :monday)
    week_end = Date.end_of_week(date, :monday)
    days = for offset <- 0..6, do: Date.add(week_start, offset)

    blocks_by_day =
      Map.new(days, fn day -> {day, Calendar.list_blocks_for_date(user_id, day)} end)

    tasks_by_day =
      Map.new(days, fn day ->
        tasks = Tasks.list_tasks_between(user_id, day, Date.add(day, 1))
        {day, Map.new(tasks, &{&1.id, &1})}
      end)

    project_colors = Projects.project_colors(user_id)

    assign(socket,
      date: date,
      project_colors: project_colors,
      today: PomodoroHubWeb.LocalTime.today(socket),
      week_start: week_start,
      week_end: week_end,
      days: days,
      blocks_by_day: blocks_by_day,
      tasks_by_day: tasks_by_day,
      hours: Enum.to_list(@start_hour..@end_hour),
      start_hour: @start_hour,
      px_per_hour: @px_per_hour,
      total_height: (@end_hour - @start_hour + 1) * @px_per_hour
    )
  end

  defp block_top(block) do
    minutes = (block.start_time.hour - @start_hour) * 60 + block.start_time.minute
    minutes / 60 * @px_per_hour
  end

  defp block_height(block), do: block.duration_minutes / 60 * @px_per_hour

  # Los bloques de una tarea toman el color de su proyecto; los bloques libres mantienen el suyo.
  defp block_color(%{task_id: nil} = block, _tasks_by_id, _project_colors), do: block.color

  defp block_color(block, tasks_by_id, project_colors) do
    with %{project_id: project_id} when not is_nil(project_id) <- Map.get(tasks_by_id, block.task_id),
         color when is_binary(color) <- Map.get(project_colors, project_id) do
      color
    else
      _ -> block.color
    end
  end

  defp block_title(%{task_id: nil, label: label}, _tasks_by_id), do: label

  defp block_title(%{task_id: task_id}, tasks_by_id) do
    case Map.get(tasks_by_id, task_id) do
      nil -> "(tarea)"
      task -> task.title
    end
  end

  defp day_label(date) do
    dias = ~w(Lun Mar Mié Jue Vie Sáb Dom)
    nombre = Enum.at(dias, Date.day_of_week(date) - 1)
    "#{nombre} #{date.day}"
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp current_user_id(socket), do: socket.assigns.current_user.id
end
