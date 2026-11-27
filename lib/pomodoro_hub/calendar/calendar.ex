defmodule PomodoroHub.Calendar do
  alias PomodoroHub.Calendar.CalendarBlock

  @collection "calendar_blocks"

  def list_blocks_for_date(user_id, %Date{} = date) do
    :mongo
    |> Mongo.find(@collection, %{"user_id" => user_id, "date" => date_to_bson(date)}, sort: %{"start_time" => 1})
    |> Enum.map(&to_block/1)
  end

  def get_block(user_id, id) do
    case Mongo.find_one(:mongo, @collection, %{"_id" => BSON.ObjectId.decode!(id), "user_id" => user_id}) do
      nil -> nil
      doc -> to_block(doc)
    end
  rescue
    _ -> nil
  end

  def change_block(block \\ %CalendarBlock{}, attrs \\ %{}) do
    CalendarBlock.changeset(block, attrs)
  end

  def create_block(user_id, attrs) do
    changeset = CalendarBlock.changeset(%CalendarBlock{}, attrs)

    if changeset.valid? do
      block = Ecto.Changeset.apply_changes(changeset)
      now = DateTime.utc_now()

      doc = %{
        user_id: user_id,
        task_id: blank_to_nil(block.task_id),
        label: blank_to_nil(block.label),
        date: date_to_bson(block.date),
        start_time: time_to_bson(block.start_time),
        duration_minutes: block.duration_minutes,
        color: block.color,
        inserted_at: now,
        updated_at: now
      }

      {:ok, %{inserted_id: id}} = Mongo.insert_one(:mongo, @collection, doc)
      {:ok, get_block(user_id, BSON.ObjectId.encode!(id))}
    else
      {:error, %{changeset | action: :insert}}
    end
  end

  def update_block_start_time(%CalendarBlock{} = block, %Time{} = new_start_time) do
  Mongo.update_one(
    :mongo,
    @collection,
    %{"_id" => BSON.ObjectId.decode!(block.id), "user_id" => block.user_id},
    %{"$set" => %{start_time: time_to_bson(new_start_time), updated_at: DateTime.utc_now()}},
    []
  )

  get_block(block.user_id, block.id)
  end

    def update_block_duration(%CalendarBlock{} = block, duration_minutes)
      when is_integer(duration_minutes) and duration_minutes > 0 do
    Mongo.update_one(
      :mongo,
      @collection,
      %{"_id" => BSON.ObjectId.decode!(block.id), "user_id" => block.user_id},
      %{"$set" => %{duration_minutes: duration_minutes, updated_at: DateTime.utc_now()}},
      []
    )

    get_block(block.user_id, block.id)
  end

  def delete_block(%CalendarBlock{} = block) do
    Mongo.delete_one(:mongo, @collection, %{"_id" => BSON.ObjectId.decode!(block.id), "user_id" => block.user_id}, [])
    :ok
  end

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(v), do: v

  defp date_to_bson(nil), do: nil
  defp date_to_bson(%Date{} = date), do: DateTime.new!(date, ~T[00:00:00], "Etc/UTC")

  defp bson_to_date(nil), do: nil
  defp bson_to_date(%DateTime{} = dt), do: DateTime.to_date(dt)

  # misma idea que con date_to_bson: BSON no tiene "solo hora", usamos una fecha ancla fija
  defp time_to_bson(%Time{} = time), do: DateTime.new!(~D[2000-01-01], time, "Etc/UTC")

  defp bson_to_time(nil), do: nil
  defp bson_to_time(%DateTime{} = dt), do: DateTime.to_time(dt)

  defp to_block(doc) do
    %CalendarBlock{
      id: BSON.ObjectId.encode!(doc["_id"]),
      user_id: doc["user_id"],
      task_id: doc["task_id"],
      label: doc["label"],
      date: bson_to_date(doc["date"]),
      start_time: bson_to_time(doc["start_time"]),
      duration_minutes: doc["duration_minutes"] || 25,
      color: doc["color"] || "#E4572E",
      inserted_at: doc["inserted_at"],
      updated_at: doc["updated_at"]
    }
  end
end
