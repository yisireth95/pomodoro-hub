defmodule PomodoroHubWeb.PageController do
  use PomodoroHubWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
