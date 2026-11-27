defmodule PomodoroHubWeb.PlannerLive do
  use PomodoroHubWeb, :live_view

  alias PomodoroHub.Calendar
  alias PomodoroHub.Tasks
  alias PomodoroHub.Projects

  @start_hour 6
  @end_hour 23
  @px_per_hour 48

  def mount(params, _session, socket) do
    {:ok, assign_day(socket, parse_date(params["date"]) || PomodoroHubWeb.LocalTime.today(socket))}
  end

  def handle_params(params, _uri, socket) do
    {:noreply, assign_day(socket, parse_date(params["date"]) || socket.assigns.date)}
  end

  def handle_event("move_block", %{"id" => id, "start_time" => start_time_str}, socket) do
    with block when not is_nil(block) <- Calendar.get_block(current_user_id(socket), id),
         {:ok, time} <- Time.from_iso8601(start_time_str <> ":00") do
      Calendar.update_block_start_time(block, time)
    end

    {:noreply, assign_day(socket, socket.assigns.date)}
  end

  def handle_event(
        "open_new_block_form",
        %{"start_time" => start_time_str, "duration_minutes" => duration_minutes},
        socket
      ) do
    with {:ok, time} <- Time.from_iso8601(start_time_str <> ":00") do
      {:noreply,
       assign(socket,
         show_new_block_form: true,
         new_block_start_time: time,
         new_block_duration_minutes: duration_minutes,
         new_block_mode: "tarea",
         new_block_error: nil
       )}
    else
      _ -> {:noreply, socket}
    end
  end

  def handle_event("set_new_block_mode", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, new_block_mode: mode)}
  end

  def handle_event("cancel_new_block", _params, socket) do
    {:noreply, assign(socket, show_new_block_form: false, new_block_error: nil)}
  end

  def handle_event("save_new_block", params, socket) do
    attrs = %{
      "date" => socket.assigns.date,
      "start_time" => socket.assigns.new_block_start_time,
      "duration_minutes" => socket.assigns.new_block_duration_minutes,
      "task_id" => if(params["mode"] == "tarea", do: blank_to_nil(params["task_id"]), else: nil),
      "label" => if(params["mode"] == "libre", do: blank_to_nil(params["label"]), else: nil)
    }

    case Calendar.create_block(current_user_id(socket), attrs) do
      {:ok, _block} ->
        {:noreply, assign_day(socket, socket.assigns.date)}

      {:error, changeset} ->
        {:noreply, assign(socket, new_block_error: changeset)}
    end
  end

  def handle_event("resize_block", %{"id" => id, "duration_minutes" => duration_minutes}, socket) do
    case Calendar.get_block(current_user_id(socket), id) do
      nil -> :ok
      block -> Calendar.update_block_duration(block, duration_minutes)
    end

    {:noreply, assign_day(socket, socket.assigns.date)}
  end

  def handle_event("delete_block", %{"id" => id}, socket) do
    case Calendar.get_block(current_user_id(socket), id) do
      nil -> :ok
      block -> Calendar.delete_block(block)
    end

    {:noreply, assign_day(socket, socket.assigns.date)}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <div class="flex items-center justify-between flex-wrap gap-2 mb-4">
        <h1 class="text-3xl font-bold">Planificador — {@date}</h1>
        <div class="flex gap-2">
         <.link navigate={~p"/planificador?date=#{Date.to_iso8601(Date.add(@date, -1))}"} class="btn btn-ghost btn-sm">
         ← Día anterior
        </.link>
        <.link navigate={~p"/planificador?date=#{Date.to_iso8601(Date.add(@date, 1))}"} class="btn btn-ghost btn-sm">
         Día siguiente →
        </.link>
        <.link navigate={~p"/planificador/semana?date=#{Date.to_iso8601(@date)}"} class="btn btn-ghost btn-sm">
        Ver semana
        </.link>
        </div>
      </div>

      <div
        id="planner-grid"
        phx-hook="PlannerGrid"
        data-px-per-hour={@px_per_hour}
        data-start-hour={@start_hour}
        class="relative rounded-lg border border-base-300 bg-base-100"
        style={"height: #{@total_height}px;"}
      >
        <div
          :for={hour <- @hours}
          class="absolute left-0 right-0 border-t border-base-300 text-[11px] text-base-content/40 pl-1"
          style={"top: #{(hour - @start_hour) * @px_per_hour}px;"}
        >
          {String.pad_leading(Integer.to_string(hour), 2, "0")}:00
        </div>

        <div
          :for={block <- @blocks}
          id={"block-#{block.id}"}
          phx-hook="PlannerBlock"
          data-block-id={block.id}
          data-px-per-hour={@px_per_hour}
          data-start-hour={@start_hour}
          class="absolute left-[60px] right-2 rounded px-1.5 py-0.5 text-white text-xs overflow-hidden cursor-grab shadow-sm"
          style={"top: #{block_top(block)}px; height: #{block_height(block)}px; background-color: #{block_color(block, @tasks_by_id, @project_colors)};"}
        >
          {block_title(block, @tasks_by_id)}

          <button
            type="button"
            data-delete-block
            phx-click="delete_block"
            phx-value-id={block.id}
            data-confirm="¿Eliminar este bloque?"
            class="absolute top-0.5 right-1 bg-transparent border-none text-white cursor-pointer text-xs leading-none p-0 hover:opacity-70"
          >
            ×
          </button>

          <div
            id={"resize-#{block.id}"}
            phx-hook="PlannerBlockResize"
            data-px-per-hour={@px_per_hour}
            class="absolute left-0 right-0 bottom-0 h-1.5 cursor-ns-resize"
          >
          </div>
        </div>
      </div>

      <div :if={@show_new_block_form} class="card bg-base-100 shadow-md mt-4">
        <div class="card-body">
          <h3 class="card-title text-base">
            Nuevo bloque — {to_string(@new_block_start_time)} ({@new_block_duration_minutes} min)
          </h3>

          <form phx-submit="save_new_block" class="space-y-3">
            <div class="flex gap-4">
              <label class="label cursor-pointer gap-2">
                <input
                  type="radio"
                  name="mode"
                  value="tarea"
                  checked={@new_block_mode == "tarea"}
                  phx-click="set_new_block_mode"
                  phx-value-mode="tarea"
                  class="radio radio-sm"
                />
                <span class="label-text">Vincular a una tarea</span>
              </label>
              <label class="label cursor-pointer gap-2">
                <input
                  type="radio"
                  name="mode"
                  value="libre"
                  checked={@new_block_mode == "libre"}
                  phx-click="set_new_block_mode"
                  phx-value-mode="libre"
                  class="radio radio-sm"
                />
                <span class="label-text">Bloque libre</span>
              </label>
            </div>

            <div :if={@new_block_mode == "tarea"}>
              <select name="task_id" class="select select-bordered w-full">
                <option :for={task <- @unscheduled_tasks} value={task.id}>{task.title}</option>
              </select>
              <p :if={@unscheduled_tasks == []} class="text-sm text-base-content/60 mt-1">
                No tienes tareas sin franja asignada para este día.
              </p>
            </div>

            <div :if={@new_block_mode == "libre"}>
              <input
                type="text"
                name="label"
                placeholder="Ej: Almuerzo, Descanso, Estudio..."
                class="input input-bordered w-full"
              />
            </div>

            <div class="flex gap-2">
              <button type="submit" class="btn btn-primary btn-sm">Guardar</button>
              <button type="button" phx-click="cancel_new_block" class="btn btn-ghost btn-sm">
                Cancelar
              </button>
            </div>
          </form>

          <p :if={@new_block_error} class="text-error text-sm mt-2">
            Hubo un error al guardar el bloque. Revisa que hayas elegido una tarea o escrito una etiqueta.
          </p>
        </div>
      </div>

      <h2 class="text-xl font-bold mt-6 mb-2">Tareas de este día sin franja asignada</h2>
      <ul class="space-y-1">
        <li :for={task <- @unscheduled_tasks} class="text-sm px-3 py-2 rounded-lg border border-base-300 bg-base-100">
          {task.title}
        </li>
      </ul>
    </Layouts.app>
    """
  end

  defp assign_day(socket, date) do
    user_id = current_user_id(socket)
    blocks = Calendar.list_blocks_for_date(user_id, date)
    tasks = Tasks.list_tasks_between(user_id, date, Date.add(date, 1))
    tasks_by_id = Map.new(tasks, &{&1.id, &1})

    scheduled_ids =
      blocks |> Enum.map(& &1.task_id) |> Enum.reject(&is_nil/1) |> MapSet.new()

    unscheduled_tasks = Enum.reject(tasks, &MapSet.member?(scheduled_ids, &1.id))

    assign(socket,
      date: date,
      project_colors: Projects.project_colors(user_id),
      blocks: blocks,
      tasks_by_id: tasks_by_id,
      unscheduled_tasks: unscheduled_tasks,
      hours: Enum.to_list(@start_hour..@end_hour),
      start_hour: @start_hour,
      px_per_hour: @px_per_hour,
      total_height: (@end_hour - @start_hour + 1) * @px_per_hour,
      show_new_block_form: false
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

  defp parse_date(nil), do: nil

  defp parse_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(v), do: v

  defp current_user_id(socket), do: socket.assigns.current_user.id
end
