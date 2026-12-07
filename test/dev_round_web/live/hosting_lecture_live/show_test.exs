defmodule DevRoundWeb.HostingLectureLive.ShowTest do
  use DevRoundWeb.ConnCase
  import Phoenix.LiveViewTest
  import DevRound.EventsFixtures
  import DevRound.AccountsFixtures

  setup %{conn: conn} do
    user = user_fixture()
    event = event_fixture(%{live: false})

    # Add user as host
    Ecto.Changeset.change(event)
    |> Ecto.Changeset.put_assoc(:event_hosts, [%DevRound.Events.EventHost{user_id: user.id}])
    |> DevRound.Repo.update!()

    conn = log_in_user(conn, user)

    %{conn: conn, event: event, host: user}
  end

  describe "Hosting Lecture Show" do
    test "loads correctly", %{conn: conn, event: event} do
      assert {:ok, _view, html} = live(conn, ~p"/events/#{event}/hosting/lecture")
      assert html =~ "Hosting Lecture"
    end

    test "denies access to non-host users", %{conn: conn, event: event} do
      conn = log_in_user(conn, user_fixture())

      assert_raise DevRoundWeb.PermissionError, fn ->
        live(conn, ~p"/events/#{event}/hosting/lecture")
      end
    end

    test "can start and stop presentation", %{conn: conn, event: event} do
      {:ok, view, _html} = live(conn, ~p"/events/#{event}/hosting/lecture")

      # Start Presentation
      view |> element("button", "Start Presentation") |> render_click(%{live: true})
      assert render(view) =~ "Presentation started."
      assert view |> element("button", "Start Presentation") |> render() =~ "disabled"

      # Stop Presentation
      view |> element("button", "Stop Presentation") |> render_click(%{live: false})
      assert render(view) =~ "Presentation stopped."
    end

    test "shows a toast to another host when an attendee is checked in", %{
      event: event,
      host: host
    } do
      other_host = user_fixture(%{full_name: "Other Host"})

      DevRound.Repo.insert!(%DevRound.Events.EventHost{
        event_id: event.id,
        user_id: other_host.id
      })

      attendee_user = user_fixture(%{full_name: "Attendee"})

      attendee =
        %DevRound.Events.EventAttendee{}
        |> DevRound.Events.EventAttendee.changeset(%{
          event_id: event.id,
          user_id: attendee_user.id,
          is_remote: false
        })
        |> DevRound.Repo.insert!()
        |> DevRound.Repo.preload(:user)

      conn2 = log_in_user(build_conn(), other_host)
      {:ok, view, _html} = live(conn2, ~p"/events/#{event}/hosting/lecture")

      send(view.pid, %{
        topic: "registrations",
        event: "registration",
        payload: %{op: :checkin, event: event, attendee: attendee, acting_user: host}
      })

      assert render(view) =~ "checked in"
    end

    test "shows a toast to another host when the presentation is started", %{
      event: event,
      host: host
    } do
      other_host = user_fixture(%{full_name: "Other Host"})

      DevRound.Repo.insert!(%DevRound.Events.EventHost{
        event_id: event.id,
        user_id: other_host.id
      })

      conn2 = log_in_user(build_conn(), other_host)
      {:ok, view, _html} = live(conn2, ~p"/events/#{event}/hosting/lecture")

      send(view.pid, %{
        topic: "host_actions",
        event: "host_action",
        payload: %{action: :set_presentation, event_id: event.id, live?: true, acting_user: host}
      })

      assert render(view) =~ "has started the lecture presentation."
    end

    test "shows a toast to another host when the presentation is stopped", %{
      event: event,
      host: host
    } do
      other_host = user_fixture(%{full_name: "Other Host"})

      DevRound.Repo.insert!(%DevRound.Events.EventHost{
        event_id: event.id,
        user_id: other_host.id
      })

      conn2 = log_in_user(build_conn(), other_host)
      {:ok, view, _html} = live(conn2, ~p"/events/#{event}/hosting/lecture")

      send(view.pid, %{
        topic: "host_actions",
        event: "host_action",
        payload: %{action: :set_presentation, event_id: event.id, live?: false, acting_user: host}
      })

      assert render(view) =~ "has stopped the lecture presentation."
    end
  end

  describe "page turns" do
    test "persists the page turned by the host and renders it again", %{
      conn: conn,
      event: event
    } do
      event = put_slides(event)

      {:ok, view, _html} = live(conn, ~p"/events/#{event}/hosting/lecture")

      view
      |> element("#pdf-viewer")
      |> render_hook("pdf_page_turn", %{"slides_page_number" => 2})

      assert DevRound.Repo.get!(DevRound.Events.Event, event.id).slides_page_number == 2
      assert has_element?(view, ~s(#pdf-viewer[data-pdf-page-number="2"]))
      assert has_element?(view, "#current-page", "2")
    end

    test "live viewer follows the page turned by the host", %{event: event, host: host} do
      event = put_slides(event, %{live: true})

      {:ok, host_view, _html} = live(conn_for(host), ~p"/events/#{event}/hosting/lecture")
      {:ok, viewer, _html} = live(conn_for(user_fixture()), ~p"/events/#{event}/live")

      host_view
      |> element("#pdf-viewer")
      |> render_hook("pdf_page_turn", %{"slides_page_number" => 3})

      assert_push_event(viewer, "pdf_viewer_page_turn", %{pageNumber: 3})
      assert has_element?(viewer, ~s(#pdf-viewer[data-pdf-page-number="3"]))
    end

    test "a viewer opened later starts at the persisted page", %{event: event} do
      event = put_slides(event, %{live: true, slides_page_number: 4})

      {:ok, viewer, _html} = live(conn_for(user_fixture()), ~p"/events/#{event}/live")

      assert has_element?(viewer, ~s(#pdf-viewer[data-pdf-page-number="4"]))
    end
  end

  defp conn_for(user), do: log_in_user(build_conn(), user)

  defp put_slides(event, attrs \\ %{}) do
    event
    |> Ecto.Changeset.change(
      Map.merge(%{slides_filename: "slides.pdf", slides_page_number: 1}, attrs)
    )
    |> DevRound.Repo.update!()
  end
end
