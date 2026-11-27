defmodule PomodoroHub.Projects do
  alias PomodoroHub.Projects.Project

  @collection "projects"

  def list_projects(user_id) do
    :mongo
    |> Mongo.find(@collection, %{"user_id" => user_id}, sort: %{"inserted_at" => -1})
    |> Enum.map(&to_project/1)
  end

  @doc "Mapa `id del proyecto => color` del usuario, para pintar bloques y gráficas."
  def project_colors(user_id) do
    user_id |> list_projects() |> Map.new(&{&1.id, &1.color})
  end

  def get_project(user_id, id) do
    case Mongo.find_one(:mongo, @collection, %{"_id" => BSON.ObjectId.decode!(id), "user_id" => user_id}) do
      nil -> nil
      doc -> to_project(doc)
    end
  rescue
    _ -> nil
  end

  def change_project(project \\ %Project{}, attrs \\ %{}) do
    Project.changeset(project, attrs)
  end

  def create_project(user_id, attrs) do
    changeset = Project.changeset(%Project{}, attrs)

    if changeset.valid? do
      project = Ecto.Changeset.apply_changes(changeset)
      now = DateTime.utc_now()

      doc = %{
        user_id: user_id,
        name: project.name,
        description: project.description,
        color: project.color,
        status: project.status,
        inserted_at: now,
        updated_at: now
      }

      {:ok, %{inserted_id: id}} = Mongo.insert_one(:mongo, @collection, doc)
      {:ok, get_project(user_id, BSON.ObjectId.encode!(id))}
    else
      {:error, %{changeset | action: :insert}}
    end
  end

  def update_project(%Project{} = current, attrs) do
    changeset = Project.changeset(current, attrs)

    if changeset.valid? do
      project = Ecto.Changeset.apply_changes(changeset)

      set = %{
        name: project.name,
        description: project.description,
        color: project.color,
        status: project.status,
        updated_at: DateTime.utc_now()
      }

      Mongo.update_one(
        :mongo,
        @collection,
        %{"_id" => BSON.ObjectId.decode!(current.id), "user_id" => current.user_id},
        %{"$set" => set},
        []
      )

      {:ok, get_project(current.user_id, current.id)}
    else
      {:error, %{changeset | action: :update}}
    end
  end

  def delete_project(%Project{} = project) do
    Mongo.delete_one(
      :mongo,
      @collection,
      %{"_id" => BSON.ObjectId.decode!(project.id), "user_id" => project.user_id},
      []
    )

    :ok
  end

  defp to_project(doc) do
    %Project{
      id: BSON.ObjectId.encode!(doc["_id"]),
      user_id: doc["user_id"],
      name: doc["name"],
      description: doc["description"],
      color: doc["color"] || "#E4572E",
      status: doc["status"] || "activo",
      inserted_at: doc["inserted_at"],
      updated_at: doc["updated_at"]
    }
  end
end
