# 🍂 Podaily · Pomodoro Hub

Aplicación web de productividad personal que combina la **técnica Pomodoro** con la gestión de **proyectos, tareas, notas y planificación diaria y semanal**. Cada pomodoro completado suma automáticamente el tiempo trabajado a su tarea y queda registrado en un historial, así que el usuario ve en sus **estadísticas** cuánto tiempo real dedica a cada cosa frente a lo que había estimado.

Construida con **Elixir, Phoenix LiveView y MongoDB**: la interfaz se actualiza en tiempo real desde el servidor, y solo usa JavaScript propio (hooks de LiveView) para arrastrar bloques en el planificador y para los avisos del temporizador.

![Pantalla de inicio de Podaily](docs/screenshots/inicio.jpg)

| Pomodoro asociado a una tarea | Planificador diario |
| --- | --- |
| ![Pomodoro](docs/screenshots/pomodoro.jpg) | ![Planificador diario](docs/screenshots/planificador.jpg) |

![Estadísticas: minutos por día, racha y tiempo por proyecto](docs/screenshots/estadisticas.jpg)

![Gestión de tareas con prioridad, estado y proyecto](docs/screenshots/tareas.jpg)

---

## ✨ Funcionalidades

| Módulo | Qué permite hacer |
| --- | --- |
| **Pomodoro** | Sesiones de 25, 45 o 60 min, descansos cortos (5 min) y uno largo (15 min) cada 4 pomodoros. El temporizador **se guarda en el servidor**: sigue contando aunque recargues o cambies de sección. Muestra el tiempo en el título de la pestaña y **avisa con sonido y notificación** al terminar cada fase. |
| **Estadísticas** | Pomodoros y minutos de enfoque de hoy, racha de días seguidos, gráfico de minutos por día (7 o 30 días), tiempo por proyecto, estado de las tareas y **tiempo estimado frente al real** de cada tarea. |
| **Tareas** | Fecha, prioridad, estado, proyecto, estimación y **etiquetas**. Filtros por proyecto, estado y fecha (hoy, próximos 7 días, vencidas) y búsqueda por título o etiqueta. Desde cada tarea se puede lanzar un Pomodoro. |
| **Proyectos** | Agrupar tareas por proyecto, con color propio (que se usa en el planificador y las estadísticas) y estado activo o archivado. |
| **Planificador diario** | Organizar el día en bloques horarios: dibujarlos arrastrando sobre la rejilla, moverlos, cambiar su duración y ver las tareas del día aún sin franja. |
| **Planificador semanal** | Vista de la semana con los bloques de cada día, coloreados por proyecto. |
| **Calendario** | Vista mensual de las tareas, con navegación entre meses. |
| **Notas** | Notas rápidas con título, contenido y fecha. |
| **Cuentas de usuario** | Registro, inicio y cierre de sesión. Contraseñas cifradas con PBKDF2; cada usuario ve solo sus datos. |

Las fechas («hoy», la semana actual, las estadísticas por día) se calculan en la **zona horaria del navegador del usuario**, no en UTC.

## 🛠️ Tecnologías

- **Backend:** Elixir 1.17+, Phoenix 1.8, Phoenix LiveView 1.2
- **Base de datos:** MongoDB 7 (driver `mongodb_driver`), con esquemas embebidos de Ecto para validar los datos antes de guardarlos
- **Frontend:** HEEx, Tailwind CSS, daisyUI, Heroicons y hooks de JavaScript (arrastre en el planificador, notificaciones y sonido del temporizador)
- **Tests:** ExUnit (lógica pura y tests de integración con MongoDB)
- **Infraestructura:** Docker Compose para MongoDB en local; Dockerfile de producción y configuración para Fly.io

## 🧱 Arquitectura

```
lib/
├── pomodoro_hub/            # Lógica de negocio (contextos)
│   ├── accounts/            # Usuarios y autenticación
│   ├── projects/            # Proyectos
│   ├── tasks/               # Tareas, etiquetas, filtros y minutos trabajados
│   ├── calendar/            # Bloques del planificador
│   ├── notes/               # Notas
│   ├── pomodoro/            # Estado del temporizador e historial de sesiones
│   └── stats.ex             # Cálculo de estadísticas (funciones puras)
└── pomodoro_hub_web/        # Capa web
    ├── live/                # Vistas LiveView (pomodoro, tareas, planificador, estadísticas…)
    ├── controllers/         # Registro e inicio de sesión
    ├── local_time.ex        # Fecha y hora en la zona del usuario
    └── user_auth.ex         # Protección de rutas por usuario
```

La lógica de negocio está separada de la capa web siguiendo los **contextos de Phoenix**. Las reglas del temporizador (`Pomodoro.Timer`) y los cálculos de estadísticas (`Stats`) son **funciones puras**, fáciles de probar sin base de datos. El temporizador guarda la **hora de fin** en lugar de un contador, de modo que el tiempo restante siempre se calcula a partir del reloj.

## 🚀 Cómo ejecutarlo en local

**Requisitos:** Elixir 1.17 o superior, Erlang/OTP y Docker.

```bash
# 1. Levantar MongoDB (queda expuesto en el puerto 27018)
docker compose up -d

# 2. Instalar dependencias y compilar los assets
mix setup

# 3. (Opcional) Cargar datos de demostración: proyectos, tareas y dos semanas de pomodoros
mix run priv/repo/seeds.exs

# 4. Arrancar el servidor
mix phx.server
```

Abre [http://localhost:4000](http://localhost:4000). Con los datos de demo puedes entrar con `demo@podaily.test` / `podaily-demo`.

Por defecto la app usa `mongodb://localhost:27018/pomodoro_hub_dev`. Para usar otra base de datos, define la variable de entorno `MONGO_URL`.

## 🧪 Tests

```bash
mix test                  # todos (necesita MongoDB en marcha: usa la base pomodoro_hub_test)
mix test --exclude mongo  # solo la lógica pura, sin base de datos
```

Cubren las reglas del temporizador, las estadísticas (agrupación por día local, rachas, estimado frente a real), las etiquetas y filtros de tareas, el cálculo de fechas locales y la integración con MongoDB (tareas, bloques, sesiones y estado del temporizador).

## ☁️ Despliegue

El proyecto incluye un `Dockerfile` de producción (release de Elixir) y un `fly.toml` para [Fly.io](https://fly.io). Con una base de datos en [MongoDB Atlas](https://www.mongodb.com/atlas):

```bash
fly launch --no-deploy                      # crea la app (cambia el nombre en fly.toml)
fly secrets set SECRET_KEY_BASE=$(mix phx.gen.secret) MONGO_URL="mongodb+srv://..."
fly deploy
```

Variables necesarias en producción: `SECRET_KEY_BASE`, `MONGO_URL` y `PHX_HOST`.

## 🗺️ Próximos pasos

- [ ] Publicar una demo en Fly.io
- [ ] Avisos del temporizador también desde otras secciones de la app
- [ ] Exportar las estadísticas a CSV

## 👩‍💻 Autora

**Yisireth Murcia Ortiz** · Ingeniera de Sistemas y desarrolladora Full Stack
[LinkedIn](https://www.linkedin.com/in/yisireth-murcia) · [GitHub](https://github.com/yisireth95)
