defmodule PomodoroHubWeb.UserAuth do
  import Plug.Conn
  import Phoenix.Controller

  alias PomodoroHub.Accounts

  def log_in_user(conn, user) do
    conn
    |> configure_session(renew: true)
    |> put_session(:user_id, user.id)
  end

  def log_out_user(conn) do
    configure_session(conn, drop: true)
  end

  def fetch_current_user(conn, _opts) do
    user_id = get_session(conn, :user_id)
    user = user_id && Accounts.get_user(user_id)
    assign(conn, :current_user, user)
  end

  def require_authenticated_user(conn, _opts) do
    if conn.assigns[:current_user] do
      conn
    else
      conn
      |> put_flash(:error, "Tienes que iniciar sesión primero.")
      |> redirect(to: "/users/log_in")
      |> halt()
    end
  end

  def redirect_if_user_is_authenticated(conn, _opts) do
    if conn.assigns[:current_user] do
      conn |> redirect(to: "/") |> halt()
    else
      conn
    end
  end

  # --- callbacks para LiveView (no pasan por los plugs de arriba) ---

  def on_mount(:ensure_authenticated, _params, session, socket) do
    socket = mount_current_user(session, socket)

    if socket.assigns.current_user do
      {:cont, socket}
    else
      {:halt,
       socket
       |> Phoenix.LiveView.put_flash(:error, "Tienes que iniciar sesión primero.")
       |> Phoenix.LiveView.redirect(to: "/users/log_in")}
    end
  end
  def on_mount(:mount_current_user, _params, session, socket) do
  {:cont, mount_current_user(session, socket)}
  end

  defp mount_current_user(session, socket) do
    Phoenix.Component.assign_new(socket, :current_user, fn ->
      if user_id = session["user_id"], do: Accounts.get_user(user_id)
    end)
  end
end
