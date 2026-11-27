defmodule PomodoroHubWeb.LocalTime do
  @moduledoc """
  Fecha y hora locales del usuario.

  El navegador envía su diferencia con UTC (`tz_offset`, en minutos, tal como la
  devuelve `Date.prototype.getTimezoneOffset/0`) al conectar el LiveView. Con eso
  calculamos "hoy" en la zona del usuario en lugar de en UTC, que a medianoche en
  España daba el día anterior.
  """

  import Phoenix.Component, only: [assign: 3]
  import Phoenix.LiveView, only: [connected?: 1, get_connect_params: 1]

  @doc "Hook `on_mount`: guarda el desfase horario del navegador en `@tz_offset`."
  def on_mount(:default, _params, _session, socket) do
    offset =
      if connected?(socket) do
        socket |> get_connect_params() |> Kernel.||(%{}) |> Map.get("tz_offset") |> parse_offset()
      else
        0
      end

    {:cont, assign(socket, :tz_offset, offset)}
  end

  @doc "Fecha de hoy en la zona horaria del usuario."
  def today(socket), do: socket |> now() |> NaiveDateTime.to_date()

  @doc "Fecha y hora actuales en la zona horaria del usuario."
  def now(socket), do: local_now(DateTime.utc_now(), offset(socket))

  @doc """
  Convierte un instante UTC a hora local dado el desfase del navegador.

      iex> PomodoroHubWeb.LocalTime.local_now(~U[2026-11-27 23:30:00Z], -60)
      ~N[2026-11-28 00:30:00]
  """
  def local_now(%DateTime{} = utc_now, offset_minutes) when is_integer(offset_minutes) do
    utc_now
    |> DateTime.add(-offset_minutes * 60, :second)
    |> DateTime.to_naive()
    |> NaiveDateTime.truncate(:second)
  end

  @doc """
  Instantes UTC de inicio y fin (excluido) de un día local.

      iex> PomodoroHubWeb.LocalTime.day_range_utc(~D[2026-11-28], -60)
      {~U[2026-11-27 23:00:00Z], ~U[2026-11-28 23:00:00Z]}
  """
  def day_range_utc(%Date{} = date, offset_minutes) do
    from = date |> DateTime.new!(~T[00:00:00], "Etc/UTC") |> DateTime.add(offset_minutes * 60, :second)
    {from, DateTime.add(from, 86_400, :second)}
  end

  @doc "Como `day_range_utc/2` pero para varios días seguidos (`days` días desde `date`)."
  def range_utc(%Date{} = date, days, offset_minutes) do
    {from, _} = day_range_utc(date, offset_minutes)
    {from, DateTime.add(from, days * 86_400, :second)}
  end

  @doc "Fecha local de un instante UTC."
  def to_local_date(%DateTime{} = utc, offset_minutes) do
    utc |> local_now(offset_minutes) |> NaiveDateTime.to_date()
  end

  @doc "Desfase guardado en el socket (0 si no se conoce)."
  def offset(%{assigns: assigns}), do: Map.get(assigns, :tz_offset, 0)

  @doc false
  def parse_offset(value) when is_integer(value) and value >= -840 and value <= 840, do: value

  def parse_offset(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} -> parse_offset(int)
      _ -> 0
    end
  end

  def parse_offset(_), do: 0
end
