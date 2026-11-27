defmodule PomodoroHubWeb.Router do
  use PomodoroHubWeb, :router

  import PomodoroHubWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PomodoroHubWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", PomodoroHubWeb do
    pipe_through [:browser, :redirect_if_user_is_authenticated]

    get "/users/register", UserRegistrationController, :new
    post "/users/register", UserRegistrationController, :create
    get "/users/log_in", UserSessionController, :new
    post "/users/log_in", UserSessionController, :create
  end

  scope "/", PomodoroHubWeb do
    pipe_through :browser

    delete "/users/log_out", UserSessionController, :delete

    live_session :require_authenticated_user,
      on_mount: [{PomodoroHubWeb.UserAuth, :ensure_authenticated}, PomodoroHubWeb.LocalTime] do


      live "/calendario", CalendarLive
      live "/proyectos", ProjectsLive
      live "/tareas", TasksLive
      live "/notas", NotesLive
      live "/planificador", PlannerLive
      live "/planificador/semana", WeekPlannerLive
      live "/pomodoro", PomodoroLive
      live "/estadisticas", DashboardLive
    end
    live_session :public,
    on_mount: [{PomodoroHubWeb.UserAuth, :mount_current_user}, PomodoroHubWeb.LocalTime] do
    live "/", HomeLive
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", PomodoroHubWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:pomodoro_hub, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: PomodoroHubWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
