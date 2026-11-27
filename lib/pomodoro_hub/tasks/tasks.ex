defmodule PomodoroHub.Tasks do
  alias PomodoroHub.Tasks.Task

  @collection "tasks"

  def list_tasks(user_id) do
    :mongo
    |> Mongo.find(@collection, %{"user_id" => user_id}, sort: %{"date" => 1, "inserted_at" => 1})
    |> Enum.map(&to_task/1)
  end

  def list_tasks_between(user_id, %Date{} = from_date, %Date{} = to_date_exclusive) do
  :mongo
  |> Mongo.find(
    @collection,
    %{
      "user_id" => user_id,
      "date" => %{"$gte" => date_to_bson(from_date), "$lt" => date_to_bson(to_date_exclusive)}
    },
    sort: %{"date" => 1}
  )
  |> Enum.map(&to_task/1)
end

  @doc """
  Filtra una lista de tareas en memoria. Claves admitidas (todas opcionales):

    * `"project_id"` – id del proyecto, o `"none"` para tareas sin proyecto
    * `"status"` – uno de los estados de `Task.statuses/0`
    * `"period"` – `"hoy"`, `"semana"` (próximos 7 días) o `"vencidas"`
    * `"q"` – texto a buscar en el título o en las etiquetas
  """
  def filter_tasks(tasks, filters, %Date{} = today) do
    Enum.filter(tasks, fn task ->
      matches_project?(task, filters["project_id"]) and
        matches_status?(task, filters["status"]) and
        matches_period?(task, filters["period"], today) and
        matches_query?(task, filters["q"])
    end)
  end

  defp matches_project?(_task, blank) when blank in [nil, ""], do: true
  defp matches_project?(task, "none"), do: is_nil(task.project_id)
  defp matches_project?(task, project_id), do: task.project_id == project_id

  defp matches_status?(_task, blank) when blank in [nil, ""], do: true
  defp matches_status?(task, status), do: task.status == status

  defp matches_period?(_task, blank, _today) when blank in [nil, "", "todas"], do: true
  defp matches_period?(%{date: nil}, _period, _today), do: false
  defp matches_period?(task, "hoy", today), do: task.date == today

  defp matches_period?(task, "semana", today) do
    Date.compare(task.date, today) != :lt and Date.diff(task.date, today) < 7
  end

  defp matches_period?(task, "vencidas", today) do
    Date.compare(task.date, today) == :lt and task.status not in ["completada", "cancelada"]
  end

  defp matches_period?(_task, _period, _today), do: true

  defp matches_query?(_task, blank) when blank in [nil, ""], do: true

  defp matches_query?(task, query) do
    query = query |> String.trim() |> String.downcase()

    String.contains?(String.downcase(task.title || ""), query) or
      Enum.any?(task.tags || [], &String.contains?(&1, query))
  end

  def get_task(user_id, id) do
    case Mongo.find_one(:mongo, @collection, %{"_id" => BSON.ObjectId.decode!(id), "user_id" => user_id}) do
      nil -> nil
      doc -> to_task(doc)
    end
  rescue
    _ -> nil
  end

  def change_task(task \\ %Task{}, attrs \\ %{}) do
    Task.changeset(task, attrs)
  end

  def create_task(user_id, attrs) do
    changeset = Task.changeset(%Task{}, attrs)

    if changeset.valid? do
      task = Ecto.Changeset.apply_changes(changeset)
      now = DateTime.utc_now()

      doc = %{
        user_id: user_id,
        project_id: blank_to_nil(task.project_id),
        title: task.title,
        description: task.description,
        date: date_to_bson(task.date),
        priority: task.priority,
        status: task.status,
        tags: task.tags || [],
        estimated_minutes: task.estimated_minutes,
        estimated_pomodoros: task.estimated_pomodoros,
        worked_minutes: 0,
        inserted_at: now,
        updated_at: now,
        completed_at: if(task.status == "completada", do: now, else: nil)
      }

      {:ok, %{inserted_id: id}} = Mongo.insert_one(:mongo, @collection, doc)
      {:ok, get_task(user_id, BSON.ObjectId.encode!(id))}
    else
      {:error, %{changeset | action: :insert}}
    end
  end

  def update_task(%Task{} = current, attrs) do
    changeset = Task.changeset(current, attrs)

    if changeset.valid? do
      task = Ecto.Changeset.apply_changes(changeset)

      set = %{
        project_id: blank_to_nil(task.project_id),
        title: task.title,
        description: task.description,
        date: date_to_bson(task.date),
        priority: task.priority,
        status: task.status,
        estimated_minutes: task.estimated_minutes,
        estimated_pomodoros: task.estimated_pomodoros,
        tags: task.tags || [],
        updated_at: DateTime.utc_now(),
        completed_at: completed_at_for(current, task)
      }

      Mongo.update_one(
        :mongo,
        @collection,
        %{"_id" => BSON.ObjectId.decode!(current.id), "user_id" => current.user_id},
        %{"$set" => set},
        []
      )

      {:ok, get_task(current.user_id, current.id)}
    else
      {:error, %{changeset | action: :update}}
    end
  end

  def update_status(%Task{} = current, new_status) do
    update_task(current, %{"status" => new_status})
  end

    def add_worked_minutes(user_id, task_id, minutes) when is_integer(minutes) and minutes > 0 do
    Mongo.update_one(
      :mongo,
      @collection,
      %{"_id" => BSON.ObjectId.decode!(task_id), "user_id" => user_id},
      %{"$inc" => %{worked_minutes: minutes}, "$set" => %{updated_at: DateTime.utc_now()}},
      []
    )

    get_task(user_id, task_id)
  end

  def delete_task(%Task{} = task) do
    Mongo.delete_one(
      :mongo,
      @collection,
      %{"_id" => BSON.ObjectId.decode!(task.id), "user_id" => task.user_id},
      []
    )

    :ok
  end

  # Si ya estaba completada y sigue completada, no le pisamos la fecha original.
  defp completed_at_for(%Task{status: "completada", completed_at: completed_at}, %Task{status: "completada"}) do
    completed_at
  end
  defp completed_at_for(_current, %Task{status: "completada"}), do: DateTime.utc_now()
  defp completed_at_for(_current, _task), do: nil

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value), do: value

  # BSON no tiene un tipo "solo fecha": lo guardamos como medianoche UTC
  # y lo reconvertimos a Date al leerlo (ver to_task/1 más abajo).
  defp date_to_bson(nil), do: nil
  defp date_to_bson(%Date{} = date), do: DateTime.new!(date, ~T[00:00:00], "Etc/UTC")

  defp to_task(doc) do
    %Task{
      id: BSON.ObjectId.encode!(doc["_id"]),
      user_id: doc["user_id"],
      project_id: doc["project_id"],
      title: doc["title"],
      description: doc["description"],
      date: bson_to_date(doc["date"]),
      priority: doc["priority"] || "media",
      status: doc["status"] || "pendiente",
      tags: doc["tags"] || [],
      estimated_minutes: doc["estimated_minutes"],
      estimated_pomodoros: doc["estimated_pomodoros"],
      worked_minutes: doc["worked_minutes"] || 0,
      inserted_at: doc["inserted_at"],
      updated_at: doc["updated_at"],
      completed_at: doc["completed_at"]
    }
  end

  defp bson_to_date(nil), do: nil
  defp bson_to_date(%DateTime{} = dt), do: DateTime.to_date(dt)
end
