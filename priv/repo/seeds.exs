# Datos de demostración para probar Podaily en local.
#
#     mix run priv/repo/seeds.exs
#
# Crea (o reutiliza) el usuario demo@podaily.test con contraseña "podaily-demo",
# tres proyectos, varias tareas y dos semanas de pomodoros para que las
# estadísticas tengan contenido. Solo para desarrollo: no lo ejecutes en producción.

alias PomodoroHub.{Accounts, Projects, Tasks}
alias PomodoroHub.Pomodoro.Sessions

email = "demo@podaily.test"

user =
  Accounts.get_user_by_email(email) ||
    case Accounts.register_user(%{"email" => email, "password" => "podaily-demo", "name" => "Demo"}) do
      {:ok, user} -> user
      {:error, reason} -> raise "No se pudo crear el usuario demo: #{inspect(reason)}"
    end

existing = Projects.list_projects(user.id)

project = fn name, description, color ->
  Enum.find(existing, &(&1.name == name)) ||
    elem(Projects.create_project(user.id, %{"name" => name, "description" => description, "color" => color}), 1)
end

web = project.("Portafolio web", "Rediseño del portafolio personal", "#E4572E")
elixir = project.("Aprendizaje Elixir", "Curso y prácticas de Elixir y Phoenix", "#4F6D7A")
empleo = project.("Búsqueda de empleo", "CV, LinkedIn y entrevistas", "#6A994E")

today = Date.utc_today()

tasks =
  [
    {"Módulo de autenticación con Phoenix", elixir, 0, "alta", "en_progreso", 100, ["phoenix", "auth"]},
    {"Consultas de agregación en MongoDB", elixir, 0, "media", "pendiente", 50, ["mongodb"]},
    {"Actualizar el perfil de LinkedIn", empleo, 0, "alta", "completada", 50, ["linkedin"]},
    {"Escribir el README del proyecto", web, 0, "media", "en_progreso", 25, ["docs"]},
    {"Diseñar la página de proyectos", web, 2, "media", "pendiente", 75, ["diseño", "tailwind"]},
    {"Practicar ejercicios de Exercism", elixir, 3, "baja", "pendiente", 50, ["elixir"]},
    {"Preparar entrevista técnica", empleo, 4, "urgente", "pendiente", 100, ["otp", "entrevista"]},
    {"Desplegar demo con Docker", web, 6, "alta", "pendiente", 75, ["docker"]}
  ]
  |> Enum.map(fn {title, project, in_days, priority, status, estimated, tags} ->
    current = Enum.find(Tasks.list_tasks(user.id), &(&1.title == title))

    current ||
      elem(
        Tasks.create_task(user.id, %{
          "title" => title,
          "project_id" => project.id,
          "date" => Date.add(today, in_days),
          "priority" => priority,
          "status" => status,
          "estimated_minutes" => estimated,
          "estimated_pomodoros" => div(estimated, 25),
          "tags" => Enum.join(tags, ", ")
        }),
        1
      )
  end)

# Dos semanas de pomodoros con un patrón fijo (más trabajo entre semana).
pattern = [3, 4, 2, 5, 4, 1, 0, 2, 4, 3, 5, 3, 1, 2]

if Sessions.list_between(user.id, ~U[2000-01-01 00:00:00Z], DateTime.utc_now()) == [] do
  pattern
  |> Enum.with_index()
  |> Enum.each(fn {count, index} ->
    day = Date.add(today, -(length(pattern) - 1 - index))

    for n <- 1..count//1 do
      # Repartimos los pomodoros entre todas las tareas para que el tiempo real
      # quede cerca del estimado (como pasaría usando la app de verdad).
      task = Enum.at(tasks, rem(index * 3 + n, length(tasks)))
      completed_at = DateTime.new!(day, Time.new!(9 + n, 25, 0), "Etc/UTC")
      Sessions.record(user.id, %{task_id: task.id, project_id: task.project_id, minutes: 25, completed_at: completed_at})
      Tasks.add_worked_minutes(user.id, task.id, 25)
    end
  end)
end

IO.puts("Datos de demo listos. Entra con #{email} / podaily-demo")
