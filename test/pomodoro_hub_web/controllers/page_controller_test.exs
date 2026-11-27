defmodule PomodoroHubWeb.PageControllerTest do
  use PomodoroHubWeb.ConnCase

  import Phoenix.LiveViewTest

  test "GET / muestra la portada de Podaily", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Podaily"
  end

  test "las secciones privadas redirigen al inicio de sesión", %{conn: conn} do
    for path <- [~p"/tareas", ~p"/pomodoro", ~p"/estadisticas"] do
      assert {:error, {:redirect, %{to: "/users/log_in"}}} = live(conn, path)
    end
  end
end
