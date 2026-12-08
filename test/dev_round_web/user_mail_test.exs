defmodule DevRoundWeb.UserMailTest do
  use DevRound.DataCase, async: false

  alias DevRoundWeb.UserMail
  alias DevRound.Formats

  import DevRound.EventsFixtures
  import DevRound.AccountsFixtures

  describe "attendance_changed_to_in_person/2" do
    test "builds an email to the affected user about the in-person change" do
      event = event_fixture() |> Repo.preload([:hosts, :credited_hosts])
      user = user_fixture(%{full_name: "Jane Doe", email: "jane@example.com"})

      email = UserMail.attendance_changed_to_in_person(user, event)

      assert [{"Jane Doe", "jane@example.com"}] = email.to

      assert email.subject ==
               "[DevRound] Your attendance for #{event.title} was changed to in-person"

      assert email.html_body =~ "in-person"
      assert email.html_body =~ event.title
    end

    test "shows the event times in the configured local time zone" do
      event = event_fixture() |> Repo.preload([:hosts, :credited_hosts])
      user = user_fixture(%{full_name: "Jane Doe", email: "jane@example.com"})

      email = UserMail.attendance_changed_to_in_person(user, event)

      tz = Formats.time_zone()

      local_range =
        Formats.format_datetime_range(
          DateTime.shift_zone!(event.begin, tz),
          DateTime.shift_zone!(event.end, tz)
        )

      utc_range = Formats.format_datetime_range(event.begin, event.end)

      assert local_range != utc_range
      assert email.html_body =~ local_range
      refute email.html_body =~ utc_range
    end
  end
end
