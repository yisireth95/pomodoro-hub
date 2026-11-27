defmodule PomodoroHubWeb.TasksLive do
  use PomodoroHubWeb, :live_view

  alias PomodoroHub.Tasks
  alias PomodoroHub.Tasks.Task
  alias PomodoroHub.Projects
  alias PomodoroHubWeb.LocalTime

  @empty_filters %{"project_id" => "", "status" => "", "period" => "todas", "q" => ""}

  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Tareas")
      |> assign(:projects, Projects.list_projects(current_user_id(socket)))
      |> assign(:filters, @empty_filters)
      |> assign_tasks()

    {:ok, socket}
  end

  def handle_params(params, _uri, socket) do
    {:noreply, maybe_prefill_date(socket, params["date"])}
  end

  defp maybe_prefill_date(socket, nil), do: socket

  defp maybe_prefill_date(socket, date_string) do
    if is_nil(socket.assigns.editing_id) do
      case Date.from_iso8601(date_string) do
        {:ok, date} -> assign(socket, form: to_form(Tasks.change_task(%Task{}, %{"date" => date})))
        _ -> socket
      end
    else
      socket
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <h1 class="text-3xl font-bold mb-4">Tareas</h1>

      <div class="card bg-base-100 shadow-md mb-6">
        <div class="card-body">
          <h2 class="card-title text-lg">
            {if @editing_id, do: "Editar tarea", else: "Nueva tarea"}
          </h2>

          <.form for={@form} phx-submit="save" class="space-y-3">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <.input field={@form[:title]} type="text" label="Título" />
              <.input field={@form[:description]} type="text" label="Descripción" />
              <.input field={@form[:date]} type="date" label="Fecha" />
              <.input field={@form[:priority]} type="select" label="Prioridad" options={Task.priority_options()} />
              <.input field={@form[:status]} type="select" label="Estado" options={Task.status_options()} />
              <.input
                field={@form[:project_id]}
                type="select"
                label="Proyecto"
                options={[{"Sin proyecto", ""} | Enum.map(@projects, &{&1.name, &1.id})]}
              />
              <.input field={@form[:estimated_minutes]} type="number" label="Minutos estimados" />
              <.input field={@form[:estimated_pomodoros]} type="number" label="Pomodoros estimados" />
              <div class="sm:col-span-2">
                <.input
                  id="task_tags"
                  name="task[tags]"
                  value={tags_value(@form[:tags].value)}
                  type="text"
                  label="Etiquetas"
                  placeholder="Separadas por comas: phoenix, mongodb"
                  errors={Enum.map(@form[:tags].errors, &translate_error/1)}
                />
              </div>
            </div>

            <div class="flex items-center gap-3 pt-2">
              <.button phx-disable-with="Guardando...">
                {if @editing_id, do: "Guardar cambios", else: "Crear tarea"}
              </.button>
              <.link :if={@editing_id} phx-click="cancel_edit" class="link link-hover text-sm">
                Cancelar
              </.link>
            </div>
          </.form>
        </div>
      </div>

      <form id="task-filters" phx-change="filter" phx-submit="filter" class="flex flex-wrap items-end gap-2 mb-3">
        <label class="form-control">
          <span class="label-text text-xs mb-1">Buscar</span>
          <input
            type="search"
            name="q"
            value={@filters["q"]}
            placeholder="Título o etiqueta"
            phx-debounce="300"
            class="input input-bordered input-sm w-48"
          />
        </label>
        <label class="form-control">
          <span class="label-text text-xs mb-1">Proyecto</span>
          <select name="project_id" class="select select-bordered select-sm">
            <option value="" selected={@filters["project_id"] == ""}>Todos</option>
            <option value="none" selected={@filters["project_id"] == "none"}>Sin proyecto</option>
            <option :for={p <- @projects} value={p.id} selected={@filters["project_id"] == p.id}>{p.name}</option>
          </select>
        </label>
        <label class="form-control">
          <span class="label-text text-xs mb-1">Estado</span>
          <select name="status" class="select select-bordered select-sm">
            <option value="" selected={@filters["status"] == ""}>Todos</option>
            <option :for={{label, value} <- Task.status_options()} value={value} selected={@filters["status"] == value}>
              {label}
            </option>
          </select>
        </label>
        <label class="form-control">
          <span class="label-text text-xs mb-1">Fecha</span>
          <select name="period" class="select select-bordered select-sm">
            <option :for={{label, value} <- period_options()} value={value} selected={@filters["period"] == value}>
              {label}
            </option>
          </select>
        </label>
        <button :if={@filters != empty_filters()} type="button" phx-click="clear_filters" class="btn btn-ghost btn-sm">
          Quitar filtros
        </button>
        <span class="text-sm text-base-content/60 ml-auto">
          {length(@visible_tasks)} de {length(@tasks)} tareas
        </span>
      </form>

      <p :if={@visible_tasks == []} class="text-sm text-base-content/60">
        No hay tareas que coincidan con los filtros.
      </p>

      <ul class="space-y-2">
        <li
          :for={task <- @visible_tasks}
          class="flex flex-wrap items-center gap-2 rounded-lg border border-base-300 bg-base-100 p-3"
        >
          <div class="flex-1 min-w-[180px]">
            <p class={["font-semibold", task.status == "completada" && "line-through text-base-content/50"]}>
              {task.title}
            </p>
            <div class="flex flex-wrap gap-1 mt-1">
              <span class="badge badge-ghost badge-sm">{task.date}</span>
              <span class={["badge badge-sm", priority_badge_class(task.priority)]}>{String.capitalize(task.priority)}</span>
              <span class="badge badge-outline badge-sm">{project_name(@projects, task.project_id)}</span>
              <span :if={task.worked_minutes > 0} class="badge badge-ghost badge-sm">
                {task.worked_minutes} min trabajados
              </span>
              <span :for={tag <- task.tags} class="badge badge-sm badge-secondary badge-soft">#{tag}</span>
            </div>
          </div>

          <select
            phx-change="change_status"
            phx-value-id={task.id}
            aria-label="Estado"
            class="select select-bordered select-sm w-auto"
          >
            <option :for={{label, value} <- Task.status_options()} value={value} selected={value == task.status}>
              {label}
            </option>
          </select>

          <.link
            :if={task.status not in ["completada", "cancelada"]}
            navigate={~p"/pomodoro?task_id=#{task.id}"}
            class="btn btn-ghost btn-sm"
            title="Trabajar en esta tarea con el Pomodoro"
          >
            <.icon name="hero-play" class="size-4" /> Pomodoro
          </.link>
          <button phx-click="edit" phx-value-id={task.id} class="btn btn-ghost btn-sm">
            Editar
          </button>
          <button
            phx-click="delete"
            phx-value-id={task.id}
            data-confirm="¿Seguro que quieres borrar esta tarea?"
            class="btn btn-ghost btn-sm text-error"
          >
            Borrar
          </button>
        </li>
      </ul>
    </Layouts.app>
    """
  end

  def handle_event("save", %{"task" => params}, socket) do
    save_task(socket, socket.assigns.editing_id, params)
  end

  def handle_event("edit", %{"id" => id}, socket) do
    task = Tasks.get_task(current_user_id(socket), id)
    {:noreply, assign(socket, editing_id: task.id, form: to_form(Tasks.change_task(task)))}
  end

  def handle_event("cancel_edit", _params, socket) do
    {:noreply, reset_form(socket)}
  end

  def handle_event("filter", params, socket) do
    filters = Map.merge(@empty_filters, Map.take(params, Map.keys(@empty_filters)))
    {:noreply, socket |> assign(:filters, filters) |> assign_visible()}
  end

  def handle_event("clear_filters", _params, socket) do
    {:noreply, socket |> assign(:filters, @empty_filters) |> assign_visible()}
  end

  def handle_event("change_status", %{"id" => id, "value" => status}, socket) do
    case Tasks.get_task(current_user_id(socket), id) do
      nil -> :ok
      task -> Tasks.update_status(task, status)
    end

    {:noreply, assign_tasks(socket)}
  end

  def handle_event("delete", %{"id" => id}, socket) do
    case Tasks.get_task(current_user_id(socket), id) do
      nil -> :ok
      task -> Tasks.delete_task(task)
    end

    {:noreply, assign_tasks(socket)}
  end

  defp save_task(socket, nil, params) do
    case Tasks.create_task(current_user_id(socket), params) do
      {:ok, _task} -> {:noreply, socket |> assign_tasks() |> reset_form()}
      {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_task(socket, editing_id, params) do
    current = Tasks.get_task(current_user_id(socket), editing_id)

    case Tasks.update_task(current, params) do
      {:ok, _task} -> {:noreply, socket |> assign_tasks() |> reset_form()}
      {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp assign_tasks(socket) do
    socket
    |> assign(:tasks, Tasks.list_tasks(current_user_id(socket)))
    |> assign_visible()
    |> reset_form()
  end

  defp assign_visible(socket) do
    visible = Tasks.filter_tasks(socket.assigns.tasks, socket.assigns.filters, LocalTime.today(socket))
    assign(socket, :visible_tasks, visible)
  end

  defp reset_form(socket) do
    assign(socket, editing_id: nil, form: to_form(Tasks.change_task()))
  end

  defp empty_filters, do: @empty_filters

  defp period_options do
    [{"Todas", "todas"}, {"Hoy", "hoy"}, {"Próximos 7 días", "semana"}, {"Vencidas", "vencidas"}]
  end

  defp tags_value(tags) when is_list(tags), do: Enum.join(tags, ", ")
  defp tags_value(tags) when is_binary(tags), do: tags
  defp tags_value(_), do: ""

  defp project_name(_projects, nil), do: "Sin proyecto"

  defp project_name(projects, project_id) do
    case Enum.find(projects, &(&1.id == project_id)) do
      nil -> "Sin proyecto"
      project -> project.name
    end
  end

  defp priority_badge_class("baja"), do: "badge-ghost"
  defp priority_badge_class("media"), do: "badge-info"
  defp priority_badge_class("alta"), do: "badge-warning"
  defp priority_badge_class("urgente"), do: "badge-error"
  defp priority_badge_class(_), do: "badge-ghost"

  defp current_user_id(socket), do: socket.assigns.current_user.id
end
