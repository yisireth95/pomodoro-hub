defmodule PomodoroHubWeb.UserSessionController do
  use PomodoroHubWeb, :controller

  alias PomodoroHub.Accounts
  alias PomodoroHubWeb.UserAuth

  def new(conn, _params) do
    render(conn, :new, error_message: nil)
  end

  def create(conn, %{"user" => %{"email" => email, "password" => password}}) do
    case Accounts.authenticate_user(email, password) do
      {:ok, user} ->
        conn
        |> UserAuth.log_in_user(user)
        |> redirect(to: "/calendario")

      {:error, _reason} ->
        render(conn, :new, error_message: "Email o contraseña incorrectos")
    end
  end

  def delete(conn, _params) do
    conn
    |> UserAuth.log_out_user()
    |> redirect(to: "/")
  end
end
