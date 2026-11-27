defmodule PomodoroHub.MongoCase do
  @moduledoc """
  Caso de test para pruebas que usan MongoDB. Vacía las colecciones de la base de
  test antes de cada prueba. Requiere MongoDB en marcha (`docker compose up -d`);
  para saltarlas: `mix test --exclude mongo`.
  """
  use ExUnit.CaseTemplate

  @collections ~w(users tasks projects notes calendar_blocks pomodoro_sessions timer_states)

  using do
    quote do
      @moduletag :mongo
    end
  end

  setup do
    url = Application.get_env(:pomodoro_hub, :mongo_url, "")

    # Salvaguarda: nunca borrar datos fuera de una base de test.
    unless String.contains?(url, "_test") and is_nil(System.get_env("MONGO_URL")) do
      raise "Los tests de MongoDB solo se ejecutan contra la base de test (url actual: #{url})"
    end

    Enum.each(@collections, &Mongo.delete_many(:mongo, &1, %{}))
    :ok
  end
end
