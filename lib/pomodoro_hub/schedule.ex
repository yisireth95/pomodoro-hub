defmodule PomodoroHub.Schedule do
  @moduledoc "Bloques de estudio del día."

  @collection "study_blocks"

  def list_blocks do
    :mongo
    |> Mongo.find(@collection, %{})
    |> Enum.sort_by(& &1["start_time"])
  end

  def seed_default_blocks do
    blocks = [
      %{topic: "Elixir/Phoenix", start_time: "10:00", end_time: "12:00"},
      %{topic: "MongoDB", start_time: "12:15", end_time: "14:15"},
      %{topic: "Docker", start_time: "15:15", end_time: "17:15"},
      %{topic: "Integración práctica", start_time: "17:30", end_time: "19:30"}
    ]

    Mongo.insert_many(:mongo, @collection, blocks)
  end
end
