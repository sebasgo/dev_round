defmodule DevRound.Formats do
  @moduledoc """
  Utility module for formatting dates, times, and user data for display.

  This module provides functions to format various datetime types and user information
  in a consistent way throughout the application. All datetime formatting uses the
  Calendar.strftime/2 function with custom format strings.

  ## Date and Time Formatting

  The module provides several formatting functions that follow these conventions:
  - Dates: "dd.mm.yyyy" format (e.g., "14.03.2025")
  - Times: "hh:mm" format (24-hour clock, e.g., "16:12")
  - Datetimes: "dd.mm.yyyy hh:mm" format (e.g., "14.03.2025 16:12")

  ## These Functions Never Convert Time Zones

  The formatting functions print the calendar fields of the value they receive.
  A `DateTime` in UTC is printed with its UTC wall time, even though the
  application displays local time. No function in this module shifts a value
  into another time zone.

  Dates and times entered by users are stored twice:

    * as UTC instants in the `utc_datetime` fields (`begin`, `end`,
      `registration_deadline`, `inserted_at`, ...)
    * as local wall times in the `naive_datetime` fields (`begin_local`,
      `end_local`, `registration_deadline_local`)

  Only local wall times belong on screen. Every caller must therefore either
  pass a `*_local` field or shift the UTC value explicitly:

      event.begin |> DateTime.shift_zone!(DevRound.Formats.time_zone())

  `time_zone/0` returns the configured display time zone (see the
  `:dev_round, :time_zone` application environment).

  The one intentional exception is the iCalendar payload in
  `DevRoundWeb.UserMail`, whose `DTSTART`/`DTEND` properties RFC 5545 requires
  to be in UTC.

  ## Comparing Dates and Times

  `DateTime.compare/2` and friends compare instants, so comparing a value in one
  zone with a value in another is safe. `Date.compare/2` only looks at the date
  part: it ignores the time of day and performs no zone conversion, so it must
  only be used with values that already represent the same wall-clock zone.
  `DateTime.compare/2` raises when passed a `NaiveDateTime`.

  ## Avatar Placeholder

  For users without an avatar image, the module generates initials from the user's
  full name by taking the first letter of the first name and the first letter of the
  last name.
  """

  @doc """
  Formats a datetime into a human-readable string.

  The value is printed exactly as given: this function does not convert time
  zones. Pass a local wall time (see the module documentation), for example:

      event.begin |> DateTime.shift_zone!(DevRound.Formats.time_zone())

  ## Examples

      iex> format_datetime(~U[2025-03-14 16:12:00Z])
      "14.03.2025 16:12"

  ## Parameters

  - `dt`: A datetime value (DateTime, NaiveDateTime, or similar)

  ## Returns

  A formatted string in "dd.mm.yyyy hh:mm" format.
  """
  def format_datetime(dt) do
    Calendar.strftime(dt, "%d.%m.%Y %H:%M")
  end

  @doc """
  Formats a date into a human-readable string.

  The date is printed exactly as given; no time zone conversion happens here.

  ## Examples

      iex> format_date(~D[2025-03-14])
      "14.03.2025"

  ## Parameters

  - `dt`: A date value (Date, NaiveDateTime, or similar)

  ## Returns

  A formatted string in "dd.mm.yyyy" format.
  """
  def format_date(dt) do
    Calendar.strftime(dt, "%d.%m.%Y")
  end

  @doc """
  Formats a time into a human-readable string.

  The time is printed exactly as given; no time zone conversion happens here.

  ## Examples

      iex> format_time(~T[16:12:00])
      "16:12"

  ## Parameters

  - `dt`: A time value (Time, NaiveDateTime, or similar)

  ## Returns

  A formatted string in "hh:mm" format (24-hour clock).
  """
  def format_time(dt) do
    Calendar.strftime(dt, "%H:%M")
  end

  @doc """
  Formats a datetime range into a human-readable string.

  The formatting adapts based on whether the dates are the same:
  - Same day: Shows date once with time range (e.g., "14.03.2025 16:00 – 18:00")
  - Different days: Shows full datetime for both (e.g., "14.03.2025 16:00 – 15.03.2025 18:00")

  Arguments are not converted: both values are printed as given, and the
  same-day check compares their dates without considering time zones. Pass
  local wall times (see the module documentation), otherwise the date shown is
  the UTC date while the times are UTC times, which misplaces events around
  midnight.

  ## Examples

      iex> format_datetime_range(~U[2025-03-14 16:00:00Z], ~U[2025-03-14 18:00:00Z])
      "14.03.2025 16:00 – 18:00"

      iex> format_datetime_range(~U[2025-03-14 16:00:00Z], ~U[2025-03-15 18:00:00Z])
      "14.03.2025 16:00 – 15.03.2025 18:00"

  ## Parameters

  - `dt1`: The start datetime
  - `dt2`: The end datetime

  ## Returns

  A formatted string representing the date/time range.
  """
  def format_datetime_range(dt1, dt2) do
    if Date.compare(dt1, dt2) == :eq do
      "#{format_date(dt1)} #{format_time(dt1)} – #{format_time(dt2)}"
    else
      "#{format_datetime(dt1)} – #{format_datetime(dt2)}"
    end
  end

  @doc """
  Formats a time range into a human-readable string.

  ## Examples

      iex> format_time_range(~T[16:00:00], ~T[18:00:00])
      "16:00 – 18:00"

  ## Parameters

  - `dt1`: The start time
  - `dt2`: The end time

  ## Returns

  A formatted string in "hh:mm – hh:mm" format.
  """
  def format_time_range(dt1, dt2) do
    "#{format_time(dt1)} – #{format_time(dt2)}"
  end

  @doc """
  Formats a datetime range into a compact string.

  The formatting adapts based on whether the dates are the same and match the current date:
  - Today and same day: Shows time range (e.g., "16:00 – 18:00")
  - Otherwise: Shows full datetime range (see `format_datetime_range/2`)

  Both arguments must be `DateTime` structs already shifted to the display time
  zone: they are not converted, and the "is it today?" check uses the zone
  carried by `dt1`. Passing UTC values would both print UTC times and compare
  against the UTC date, which is off by one day during the first hours of the
  local day.

  ## Examples

      iex> format_datetime_range_compact(~U[2026-03-24 16:00:00Z], ~U[2026-03-24 18:00:00Z])
      "16:00 – 18:00"

      iex> format_datetime_range_compact(~U[2025-03-14 16:00:00Z], ~U[2025-03-15 18:00:00Z])
      "14.03.2025 16:00 – 15.03.2025 18:00"

  ## Parameters

  - `dt1`: The start datetime, in the display time zone
  - `dt2`: The end datetime, in the display time zone

  ## Returns

  A formatted string representing the date/time range or just the time range.
  """
  def format_datetime_range_compact(dt1, dt2) do
    {:ok, now} = DateTime.now(dt1.time_zone)

    if Date.compare(now, dt1) == :eq and Date.compare(dt1, dt2) == :eq do
      format_time_range(dt1, dt2)
    else
      format_datetime_range(dt1, dt2)
    end
  end

  @doc """
  Generates an avatar placeholder from a user's full name.

  Creates initials by taking the first letter of the first name and the first
  letter of the last name. If the name has only one part, uses the first letter
  twice.

  ## Examples

      iex> user = %DevRound.Accounts.User{avatar: nil, full_name: "John Doe"}
      iex> format_avatar_placeholder(user)
      "JD"

      iex> user = %DevRound.Accounts.User{avatar: nil, full_name: "Alice"}
      iex> format_avatar_placeholder(user)
      "AA"

  ## Parameters

  - `user`: A User struct with `avatar` and `full_name` fields

  ## Returns

  A string containing the initials (two characters).

  ## Note

  This function expects the user to have `avatar: nil`. If the user has an avatar,
  this function will not be used.
  """
  def format_avatar_placeholder(%DevRound.Accounts.User{avatar: nil, full_name: full_name}) do
    parts = String.split(full_name, " ")
    non_empty_parts = Enum.filter(parts, &(&1 != ""))

    cond do
      length(non_empty_parts) >= 2 ->
        String.first(hd(non_empty_parts)) <> String.first(List.last(non_empty_parts))

      length(non_empty_parts) == 1 ->
        String.first(hd(non_empty_parts))

      true ->
        ""
    end
  end

  @doc """
  Retrieves the application's configured time zone.

  ## Examples

      iex> time_zone()
      "Europe/Berlin"

  ## Returns

  The time zone string configured in the application environment.
  """
  def time_zone, do: Application.get_env(:dev_round, :time_zone)
end
