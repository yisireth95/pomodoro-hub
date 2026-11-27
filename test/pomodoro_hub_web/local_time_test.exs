defmodule PomodoroHubWeb.LocalTimeTest do
  use ExUnit.Case, async: true

  alias PomodoroHubWeb.LocalTime

  doctest PomodoroHubWeb.LocalTime

  test "a medianoche en Madrid ya es el día siguiente aunque en UTC no" do
    assert LocalTime.to_local_date(~U[2026-11-27 23:30:00Z], -60) == ~D[2026-11-28]
    assert LocalTime.to_local_date(~U[2026-11-27 23:30:00Z], 0) == ~D[2026-11-27]
  end

  test "range_utc/3 cubre varios días locales" do
    assert LocalTime.range_utc(~D[2026-11-22], 7, -60) ==
             {~U[2026-11-21 23:00:00Z], ~U[2026-11-28 23:00:00Z]}
  end

  test "parse_offset/1 acepta enteros y texto razonables y descarta el resto" do
    assert LocalTime.parse_offset(-60) == -60
    assert LocalTime.parse_offset("120") == 120
    assert LocalTime.parse_offset("abc") == 0
    assert LocalTime.parse_offset(5000) == 0
    assert LocalTime.parse_offset(nil) == 0
  end
end
