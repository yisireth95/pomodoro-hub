defmodule PomodoroHub.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # MONGO_URL manda (producción); si no está, usamos la base de cada entorno (config/*.exs).
    mongo_url =
      System.get_env("MONGO_URL") ||
        Application.get_env(:pomodoro_hub, :mongo_url, "mongodb://localhost:27018/pomodoro_hub_dev")

    children = [
      PomodoroHubWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:pomodoro_hub, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: PomodoroHub.PubSub},
      # Conexión a MongoDB: el resto de la app la usa como Mongo.find(:mongo, "coleccion", %{})
      {Mongo, name: :mongo, url: mongo_url},
      # Start to serve requests, typically the last entry
      PomodoroHubWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PomodoroHub.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    PomodoroHubWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
