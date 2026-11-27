defmodule PomodoroHubWeb.NotesLive do
  use PomodoroHubWeb, :live_view

  alias PomodoroHub.Notes

  def mount(_params, _session, socket) do
    user_id = current_user_id(socket)

    {:ok,
     socket
     |> assign(:notes, Notes.list_notes(user_id))
     |> assign(:editing_id, nil)}
  end

  def handle_event("save", %{"title" => title, "date" => date, "content" => content}, socket) do
    user_id = current_user_id(socket)
    attrs = %{"title" => title, "date" => date, "content" => content}

    case Notes.create_note(user_id, attrs) do
      {:ok, _note} ->
        {:noreply, assign(socket, :notes, Notes.list_notes(user_id))}

      {:error, _changeset} ->
        {:noreply, socket}
    end
  end

  def handle_event("edit", %{"id" => id}, socket) do
    {:noreply, assign(socket, :editing_id, id)}
  end

  def handle_event("cancel_edit", _params, socket) do
    {:noreply, assign(socket, :editing_id, nil)}
  end

  def handle_event(
        "update",
        %{"note_id" => id, "title" => title, "date" => date, "content" => content},
        socket
      ) do
    user_id = current_user_id(socket)
    attrs = %{"title" => title, "date" => date, "content" => content}

    case Notes.get_note(user_id, id) do
      nil ->
        {:noreply, socket}

      note ->
        case Notes.update_note(note, attrs) do
          {:ok, _note} ->
            {:noreply,
             socket
             |> assign(:notes, Notes.list_notes(user_id))
             |> assign(:editing_id, nil)}

          {:error, _changeset} ->
            {:noreply, socket}
        end
    end
  end

  def handle_event("delete", %{"id" => id}, socket) do
    user_id = current_user_id(socket)

    case Notes.get_note(user_id, id) do
      nil -> :ok
      note -> Notes.delete_note(note)
    end

    {:noreply, assign(socket, :notes, Notes.list_notes(user_id))}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <h1 class="text-3xl font-bold mb-4">Notas</h1>

      <div class="card bg-base-100 shadow-md mb-6">
        <div class="card-body">
          <h2 class="card-title text-lg">Nueva nota</h2>

          <form phx-submit="save" class="space-y-3">
            <input type="text" name="title" placeholder="Título" required class="input input-bordered w-full" />
            <input type="date" name="date" class="input input-bordered w-full sm:w-auto" />
            <textarea
              name="content"
              placeholder="Escribe tu nota..."
              rows="3"
              class="textarea textarea-bordered w-full"
            ></textarea>
            <button type="submit" class="btn btn-primary">Guardar</button>
          </form>
        </div>
      </div>

      <ul class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        <li :for={note <- @notes} class="card bg-base-100 shadow-md">
          <div class="card-body font-['Patrick_Hand'] text-lg">
            <div :if={@editing_id != note.id}>
              <h3 class="text-xl font-bold">{note.title}</h3>
              <p :if={note.date} class="text-sm text-base-content/60 mb-2">{to_string(note.date)}</p>
              <p class="whitespace-pre-line">{note.content}</p>

              <div class="card-actions justify-end mt-3">
                <button phx-click="edit" phx-value-id={note.id} class="btn btn-ghost btn-sm">
                  Editar
                </button>
                <button
                  phx-click="delete"
                  phx-value-id={note.id}
                  data-confirm="¿Borrar esta nota?"
                  class="btn btn-ghost btn-sm text-error"
                >
                  Borrar
                </button>
              </div>
            </div>

            <form :if={@editing_id == note.id} phx-submit="update" class="space-y-2">
              <input type="hidden" name="note_id" value={note.id} />
              <input type="text" name="title" value={note.title} required class="input input-bordered w-full" />
              <input
                type="date"
                name="date"
                value={note.date && to_string(note.date)}
                class="input input-bordered w-full"
              />
              <textarea name="content" class="textarea textarea-bordered w-full" rows="3">{note.content}</textarea>
              <div class="flex gap-2">
                <button type="submit" class="btn btn-primary btn-sm">Guardar cambios</button>
                <button type="button" phx-click="cancel_edit" class="btn btn-ghost btn-sm">Cancelar</button>
              </div>
            </form>
          </div>
        </li>
      </ul>
    </Layouts.app>
    """
  end

  defp current_user_id(socket), do: socket.assigns.current_user.id
end
