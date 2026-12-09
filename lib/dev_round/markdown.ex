defmodule DevRound.Markdown do
  @moduledoc """
  Centralized markdown to HTML rendering.

  This module is the single source of truth for how markdown is rendered. It is
  used both by the public event pages (`DevRoundWeb.CoreComponents.markdown/1`)
  and by the admin markdown editor preview, so both are guaranteed to render
  identically.
  """

  @extensions [
    superscript: true,
    subscript: true,
    footnotes: true,
    table: true,
    strikethrough: true,
    autolink: true,
    tasklist: true,
    alerts: true
  ]

  @doc """
  Renders a markdown string to safe HTML.

  `nil` is treated as an empty string.

  ## Options

    * `:links` - when `false`, link tags are unwrapped and only their rendered
      text is kept. Defaults to `true`.
  """
  @spec to_html(String.t() | nil, keyword()) :: Phoenix.HTML.safe()
  def to_html(markdown, opts \\ []) do
    markdown
    |> to_string_safe()
    |> String.trim()
    |> render_html(opts)
    |> Phoenix.HTML.raw()
  end

  defp render_html(markdown, opts) do
    if Keyword.get(opts, :links, true) do
      MDEx.to_html!(markdown, extension: @extensions)
    else
      markdown
      |> MDEx.parse_document!(extension: @extensions)
      |> unwrap_links()
      |> MDEx.to_html!()
    end
  end

  defp unwrap_links(%MDEx.Document{nodes: nodes} = document) do
    %{document | nodes: Enum.flat_map(nodes, &unwrap_link_node/1)}
  end

  defp unwrap_link_node(%MDEx.Link{nodes: children}) do
    Enum.flat_map(children, &unwrap_link_node/1)
  end

  defp unwrap_link_node(%{nodes: nodes} = node) when is_list(nodes) do
    [%{node | nodes: Enum.flat_map(nodes, &unwrap_link_node/1)}]
  end

  defp unwrap_link_node(node), do: [node]

  defp to_string_safe(nil), do: ""
  defp to_string_safe(markdown), do: markdown
end
