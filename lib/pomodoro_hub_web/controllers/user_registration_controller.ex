defmodule PomodoroHubWeb.UserRegistrationController do
  use PomodoroHubWeb, :controller

  alias PomodoroHub.Accounts
  alias PomodoroHubWeb.UserAuth

  def new(conn, _params) do
    render(conn, :new, changeset: Accounts.change_user_registration())
  end

  def create(conn, %{"user" => user_params}) do
    case Accounts.register_user(user_params) do
      {:ok, user} ->
        conn
        |> UserAuth.log_in_user(user)
        |> redirect(to: "/")

      {:error, changeset} ->
        render(conn, :new, changeset: changeset)
    end
  end
end