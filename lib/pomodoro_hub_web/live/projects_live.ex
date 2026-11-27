defmodule PomodoroHubWeb.ProjectsLive do
  use PomodoroHubWeb, :live_view

  alias PomodoroHub.Projects

  def mount(_params, _session, socket) do
    {:ok, assign_projects(socket)}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <h1 class="text-3xl font-bold mb-4">Proyectos</h1>

      <div class="card bg-base-100 shadow-md mb-6">
        <div class="card-body">
          <h2 class="card-title text-lg">
            {if @editing_id, do: "Editar proyecto", else: "Nuevo proyecto"}
          </h2>

          <.form for={@form} phx-submit="save" class="space-y-3">
            <.input field={@form[:name]} type="text" label="Nombre" />
            <.input field={@form[:description]} type="text" label="Descripción" />
            <.input field={@form[:color]} type="color" label="Color" />

            <div class="flex items-center gap-3 pt-2">
              <.button phx-disable-with="Guardando...">
                {if @editing_id, do: "Guardar cambios", else: "Crear proyecto"}
              </.button>
              <.link :if={@editing_id} phx-click="cancel_edit" class="link link-hover text-sm">
                Cancelar
              </.link>
            </div>
          </.form>
        </div>
      </div>

      <ul class="space-y-2">
        <li
          :for={project <- @projects}
          class="flex items-center gap-3 rounded-lg border border-base-300 bg-base-100 p-3"
        >
          <span class="w-3 h-3 rounded-full shrink-0" style={"background-color: #{project.color}"}></span>

          <div class="flex-1 min-w-0">
            <p class="font-semibold truncate">{project.name}</p>
            <p class="text-xs text-base-content/60">{project.status}</p>
          </div>

          <button phx-click="edit" phx-value-id={project.id} class="btn btn-ghost btn-sm">
            Editar
          </button>
          <button
            phx-click="delete"
            phx-value-id={project.id}
            data-confirm="¿Seguro que quieres borrar este proyecto?"
            class="btn btn-ghost btn-sm text-error"
          >
            Borrar
          </button>
        </li>
      </ul>
    </Layouts.app>
    """
  end

  def handle_event("save", %{"project" => params}, socket) do
    save_project(socket, socket.assigns.editing_id, params)
  end

  def handle_event("edit", %{"id" => id}, socket) do
    project = Projects.get_project(current_user_id(socket), id)

    {:noreply,
     assign(socket, editing_id: project.id, form: to_form(Projects.change_project(project)))}
  end

  def handle_event("cancel_edit", _params, socket) do
    {:noreply, reset_form(socket)}
  end

  def handle_event("delete", %{"id" => id}, socket) do
    case Projects.get_project(current_user_id(socket), id) do
      nil -> :ok
      project -> Projects.delete_project(project)
    end

    {:noreply, assign_projects(socket)}
  end

  defp save_project(socket, nil, params) do
    case Projects.create_project(current_user_id(socket), params) do
      {:ok, _project} -> {:noreply, socket |> assign_projects() |> reset_form()}
      {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_project(socket, editing_id, params) do
    current = Projects.get_project(current_user_id(socket), editing_id)

    case Projects.update_project(current, params) do
      {:ok, _project} -> {:noreply, socket |> assign_projects() |> reset_form()}
      {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp assign_projects(socket) do
    socket
    |> assign(:projects, Projects.list_projects(current_user_id(socket)))
    |> reset_form()
  end

  defp reset_form(socket) do
    assign(socket, editing_id: nil, form: to_form(Projects.change_project()))
  end

  defp current_user_id(socket), do: socket.assigns.current_user.id
end
