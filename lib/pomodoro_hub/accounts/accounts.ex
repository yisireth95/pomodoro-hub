defmodule PomodoroHub.Accounts do
  alias PomodoroHub.Accounts.User

  @collection "users"

  def change_user_registration(attrs \\ %{}) do
    User.registration_changeset(%User{}, attrs)
  end

  def register_user(attrs) do
    changeset = User.registration_changeset(%User{}, attrs)

    if changeset.valid? do
      user = Ecto.Changeset.apply_changes(changeset)
      now = DateTime.utc_now()

      doc = %{
        email: user.email,
        password_hash: user.password_hash,
        name: user.name,
        timezone: user.timezone,
        inserted_at: now,
        updated_at: now
      }

      case Mongo.insert_one(:mongo, @collection, doc) do
        {:ok, %{inserted_id: id}} ->
          {:ok, get_user(BSON.ObjectId.encode!(id))}

        {:error, %Mongo.WriteError{write_errors: [%{"code" => 11000} | _]}} ->
          {:error, Ecto.Changeset.add_error(changeset, :email, "ya está en uso")}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, %{changeset | action: :insert}}
    end
  end

  def get_user_by_email(email) do
    case Mongo.find_one(:mongo, @collection, %{"email" => email}) do
      nil -> nil
      doc -> to_user(doc)
    end
  end

  def authenticate_user(email, password) do
    user = get_user_by_email(email)

    cond do
      user && Pbkdf2.verify_pass(password, user.password_hash) ->
        {:ok, user}

      user ->
        {:error, :unauthorized}

      true ->
        # tarda lo mismo que un hash real, para no filtrar por timing si el email existe o no
        Pbkdf2.no_user_verify()
        {:error, :not_found}
    end
  end

  def get_user(id) do
    case Mongo.find_one(:mongo, @collection, %{"_id" => BSON.ObjectId.decode!(id)}) do
      nil -> nil
      doc -> to_user(doc)
    end
  rescue
    _ -> nil
  end

  defp to_user(doc) do
    %User{
      id: BSON.ObjectId.encode!(doc["_id"]),
      email: doc["email"],
      password_hash: doc["password_hash"],
      name: doc["name"],
      timezone: doc["timezone"] || "Europe/Madrid",
      inserted_at: doc["inserted_at"],
      updated_at: doc["updated_at"]
    }
  end
end