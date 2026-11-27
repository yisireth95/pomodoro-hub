import Config

# Base de datos propia para los tests: se vacía en cada test que la usa.
config :pomodoro_hub, :mongo_url, "mongodb://localhost:27018/pomodoro_hub_test"

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :pomodoro_hub, PomodoroHubWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "lF/LX2iWeojPdnLz5tYqLBVYpVRHbAq9CuEYtU5VWNMHKseOMoI7XYu6X8Q2JSzB",
  server: false

# In test we don't send emails
config :pomodoro_hub, PomodoroHub.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true
