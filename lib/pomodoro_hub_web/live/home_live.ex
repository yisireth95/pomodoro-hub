defmodule PomodoroHubWeb.HomeLive do
  use PomodoroHubWeb, :live_view

  @duration_options [25, 45, 60]

  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       duration_options: @duration_options,
       work_minutes: 25,
       remaining_seconds: 25 * 60,
       running: false,
       finished: false
     )}
  end

  def handle_event("start", _params, socket) do
    if socket.assigns.running do
      {:noreply, socket}
    else
      Process.send_after(self(), :tick, 1000)
      {:noreply, assign(socket, running: true, finished: false)}
    end
  end

  def handle_event("pause", _params, socket) do
    {:noreply, assign(socket, running: false)}
  end

  def handle_event("reset", _params, socket) do
    {:noreply,
     assign(socket,
       remaining_seconds: socket.assigns.work_minutes * 60,
       running: false,
       finished: false
     )}
  end

  def handle_event("select_duration", %{"minutes" => minutes_str}, socket) do
    if socket.assigns.running do
      {:noreply, socket}
    else
      minutes = String.to_integer(minutes_str)
      {:noreply, assign(socket, work_minutes: minutes, remaining_seconds: minutes * 60, finished: false)}
    end
  end

  def handle_info(:tick, socket) do
    if socket.assigns.running do
      new_remaining = socket.assigns.remaining_seconds - 1

      if new_remaining <= 0 do
        {:noreply, assign(socket, remaining_seconds: 0, running: false, finished: true)}
      else
        Process.send_after(self(), :tick, 1000)
        {:noreply, assign(socket, remaining_seconds: new_remaining)}
      end
    else
      {:noreply, socket}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <div class="max-w-md mx-auto text-center">
        <h1 class="text-4xl font-bold mb-2">Podaily 🍂</h1>
        <p class="text-base-content/60 mb-8">
          Organiza tus proyectos, tareas y sesiones de enfoque en un solo lugar.
        </p>

        <div class="join mb-6">
          <button
            :for={minutes <- @duration_options}
            type="button"
            phx-click="select_duration"
            phx-value-minutes={minutes}
            disabled={@running}
            class={["btn btn-sm join-item", if(@work_minutes == minutes, do: "btn-primary", else: "btn-ghost")]}
          >
            {minutes} min
          </button>
        </div>

        <div class="card bg-base-100 shadow-xl mb-8">
          <div class="card-body items-center">
            <p class="text-7xl font-bold tabular-nums my-4">{format_time(@remaining_seconds)}</p>

            <p :if={@finished} class="text-sm text-success mb-2">
              ¡Sesión completada! Crea una cuenta para llevar el registro de tus pomodoros.
            </p>

            <div class="flex gap-3">
              <button :if={not @running} phx-click="start" class="btn btn-primary btn-wide">
                Iniciar
              </button>
              <button :if={@running} phx-click="pause" class="btn btn-warning btn-wide">
                Pausar
              </button>
              <button phx-click="reset" class="btn btn-ghost">Reiniciar</button>
            </div>
          </div>
        </div>

        <div :if={@current_user} class="flex justify-center">
          <.link navigate={~p"/calendario"} class="btn btn-primary btn-wide">
            Ir a mi calendario
          </.link>
        </div>

        <div :if={!@current_user} class="flex justify-center gap-3">
          <.link href={~p"/users/log_in"} class="btn btn-primary btn-wide">
            Iniciar sesión
          </.link>
          <.link href={~p"/users/register"} class="btn btn-outline btn-wide">
            Crear cuenta
          </.link>
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp format_time(seconds) do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{String.pad_leading(Integer.to_string(minutes), 2, "0")}:#{String.pad_leading(Integer.to_string(secs), 2, "0")}"
  end
end
