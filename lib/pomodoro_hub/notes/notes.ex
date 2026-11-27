defmodule PomodoroHub.Notes do
  alias PomodoroHub.Notes.Note

  @collection "notes"

  def list_notes(user_id) do
    :mongo
    |> Mongo.find(@collection, %{"user_id" => user_id}, sort: %{"date" => -1, "inserted_at" => -1})
    |> Enum.map(&to_note/1)
  end

  def get_note(user_id, id) do
    case Mongo.find_one(:mongo, @collection, %{"_id" => BSON.ObjectId.decode!(id), "user_id" => user_id}) do
      nil -> nil
      doc -> to_note(doc)
    end
  rescue
    _ -> nil
  end

  def create_note(user_id, attrs) do
    changeset = Note.changeset(%Note{}, normalize(attrs))

    if changeset.valid? do
      note = Ecto.Changeset.apply_changes(changeset)
      now = DateTime.utc_now()

      doc = %{
        user_id: user_id,
        title: note.title,
        content: note.content,
        date: date_to_bson(note.date),
        inserted_at: now,
        updated_at: now
      }

      {:ok, %{inserted_id: id}} = Mongo.insert_one(:mongo, @collection, doc)
      {:ok, get_note(user_id, BSON.ObjectId.encode!(id))}
    else
      {:error, %{changeset | action: :insert}}
    end
  end

  def update_note(%Note{} = current, attrs) do
    changeset = Note.changeset(current, normalize(attrs))

    if changeset.valid? do
      note = Ecto.Changeset.apply_changes(changeset)

      set = %{
        title: note.title,
        content: note.content,
        date: date_to_bson(note.date),
        updated_at: DateTime.utc_now()
      }

      Mongo.update_one(
        :mongo,
        @collection,
        %{"_id" => BSON.ObjectId.decode!(current.id), "user_id" => current.user_id},
        %{"$set" => set},
        []
      )

      {:ok, get_note(current.user_id, current.id)}
    else
      {:error, %{changeset | action: :update}}
    end
  end

  def delete_note(%Note{} = note) do
    Mongo.delete_one(
      :mongo,
      @collection,
      %{"_id" => BSON.ObjectId.decode!(note.id), "user_id" => note.user_id},
      []
    )

    :ok
  end

  defp normalize(attrs) do
    Map.update(attrs, "date", nil, &blank_to_nil/1)
  end

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(v), do: v

  defp date_to_bson(nil), do: nil
  defp date_to_bson(%Date{} = date), do: DateTime.new!(date, ~T[00:00:00], "Etc/UTC")

  defp bson_to_date(nil), do: nil
  defp bson_to_date(%DateTime{} = dt), do: DateTime.to_date(dt)

  defp to_note(doc) do
    %Note{
      id: BSON.ObjectId.encode!(doc["_id"]),
      user_id: doc["user_id"],
      title: doc["title"],
      content: doc["content"],
      date: bson_to_date(doc["date"]),
      inserted_at: doc["inserted_at"],
      updated_at: doc["updated_at"]
    }
  end
end
