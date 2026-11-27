defmodule PomodoroHubWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use PomodoroHubWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
 attr :flash, :map, required: true, doc: "the map of flash messages"

attr :current_scope, :map,
  default: nil,
  doc: "the current [scope](https://phoenix.hexdocs.pm/scopes.html)"

attr :current_user, :map, default: nil, doc: "the currently authenticated user, if any"

slot :inner_block, required: true

def app(assigns) do
  ~H"""
  <div class="pointer-events-none fixed inset-0 overflow-hidden -z-10" aria-hidden="true">
    <span class="leaf" style="left: 5%; animation-delay: 0s; animation-duration: 12s;">🍁</span>
    <span class="leaf" style="left: 18%; animation-delay: 3s; animation-duration: 15s; font-size: 1.2rem;">🍂</span>
    <span class="leaf" style="left: 32%; animation-delay: 6s; animation-duration: 10s; font-size: 0.9rem;">🍁</span>
    <span class="leaf" style="left: 47%; animation-delay: 1s; animation-duration: 14s;">🍂</span>
    <span class="leaf" style="left: 60%; animation-delay: 8s; animation-duration: 11s; font-size: 1.1rem;">🍁</span>
    <span class="leaf" style="left: 74%; animation-delay: 4s; animation-duration: 13s;">🍂</span>
    <span class="leaf" style="left: 88%; animation-delay: 10s; animation-duration: 16s; font-size: 0.8rem;">🍁</span>
  </div>

  <header class="navbar bg-secondary text-secondary-content px-4 sm:px-6 lg:px-8 shadow-md">
  <a href="/calendario" class="flex-1 flex w-fit items-center gap-2">
    <img src="/images/launchericon-512x512.png" alt="Podaily" class="h-20 w-20 rounded-md" />
    <span class="text-lg font-bold">Podaily</span>
  </a>
  <div class="flex-none">
    <ul class="flex flex-column px-1 space-x-4 items-center">
      <li :if={@current_user} class="text-sm">
        Hola, {@current_user.name}
      </li>
      <li><.theme_toggle /></li>
      <li :if={@current_user}>
        <.link
          href={~p"/users/log_out"}
          method="delete"
          class="btn btn-ghost btn-sm text-secondary-content hover:bg-secondary-content/10"
        >
          Cerrar sesión
        </.link>
      </li>
    </ul>
  </div>
  </header>

  <div class="flex">
  <aside
    :if={@current_user}
    class="w-64 shrink-0 bg-secondary text-secondary-content min-h-screen px-3 py-6"
  >
    <ul class="menu menu-md gap-1">
      <li class="menu-title text-xs uppercase tracking-wide text-secondary-content/70">Menú</li>

      <li>
        <.link navigate={~p"/calendario"} class="flex items-center gap-3 rounded-lg hover:bg-secondary-content/10">
          <.icon name="hero-calendar-days" class="size-5" /> Calendario
        </.link>
      </li>
      <li>
        <.link navigate={~p"/proyectos"} class="flex items-center gap-3 rounded-lg hover:bg-secondary-content/10">
          <.icon name="hero-folder" class="size-5" /> Proyectos
        </.link>
      </li>
      <li>
        <.link navigate={~p"/tareas"} class="flex items-center gap-3 rounded-lg hover:bg-secondary-content/10">
          <.icon name="hero-check-circle" class="size-5" /> Tareas
        </.link>
      </li>
      <li>
        <.link navigate={~p"/notas"} class="flex items-center gap-3 rounded-lg hover:bg-secondary-content/10">
          <.icon name="hero-document-text" class="size-5" /> Notas
        </.link>
      </li>

      <li>
        <details>
          <summary class="flex items-center gap-3 rounded-lg hover:bg-secondary-content/10">
            <.icon name="hero-clipboard-document-list" class="size-5" /> Planificador
          </summary>
          <ul>
            <li><.link navigate={~p"/planificador"} class="hover:bg-secondary-content/10">Diario</.link></li>
            <li><.link navigate={~p"/planificador/semana"} class="hover:bg-secondary-content/10">Semanal</.link></li>
          </ul>
        </details>
      </li>

      <li>
        <.link navigate={~p"/pomodoro"} class="flex items-center gap-3 rounded-lg hover:bg-secondary-content/10">
          <.icon name="hero-clock" class="size-5" /> Pomodoro
        </.link>
      </li>
      <li>
        <.link navigate={~p"/estadisticas"} class="flex items-center gap-3 rounded-lg hover:bg-secondary-content/10">
          <.icon name="hero-chart-bar" class="size-5" /> Estadísticas
        </.link>
      </li>
    </ul>
  </aside>

  <main class="flex-1 px-4 py-20 sm:px-6 lg:px-8">
    <div class="mx-auto max-w-5xl space-y-4">
      {render_slot(@inner_block)}
    </div>
  </main>
  </div>

  <.flash_group flash={@flash} />
  """
end
  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 [[data-theme-source=system]_&]:!left-0 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
