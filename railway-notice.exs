# Railway wrapper helper: serves a plain page on $PORT that says what is wrong,
# so a misconfigured deploy explains itself instead of crash-looping.
#
#   elixir railway-notice.exs park              serve the page until killed
#   elixir railway-notice.exs wait HOST PORT    serve "waiting for the database" until
#                                               HOST:PORT accepts a TCP connection, then exit 0
#
# The message comes from RAILWAY_NOTICE. Every path answers 200, so Railway's
# healthcheck passes and the page stays reachable at the service's domain.

defmodule RailwayNotice do
  def tcp_up?(host, port) do
    case :gen_tcp.connect(String.to_charlist(host), port, [:binary, active: false], 3000) do
      {:ok, s} ->
        :gen_tcp.close(s)
        true

      _ ->
        # Railway's private network is IPv6
        case :gen_tcp.connect(String.to_charlist(host), port, [:binary, :inet6, active: false], 3000) do
          {:ok, s} ->
            :gen_tcp.close(s)
            true

          _ ->
            false
        end
    end
  end

  def listen(port) do
    opts = [:binary, packet: :raw, active: false, reuseaddr: true]

    case :gen_tcp.listen(port, [:inet6, {:ipv6_v6only, false} | opts]) do
      {:ok, l} -> l
      _ -> elem(:gen_tcp.listen(port, opts), 1)
    end
  end

  def accept_loop(l, body) do
    case :gen_tcp.accept(l) do
      {:ok, s} ->
        spawn(fn -> reply(s, body) end)
        accept_loop(l, body)

      _ ->
        accept_loop(l, body)
    end
  end

  defp reply(s, body) do
    _ = :gen_tcp.recv(s, 0, 5000)

    head =
      "HTTP/1.1 200 OK\r\ncontent-type: text/html; charset=utf-8\r\ncache-control: no-store\r\n" <>
        "content-length: #{byte_size(body)}\r\nconnection: close\r\n\r\n"

    :gen_tcp.send(s, head <> body)
    :gen_tcp.close(s)
  end

  def page(msg) do
    esc =
      msg
      |> String.replace("&", "&amp;")
      |> String.replace("<", "&lt;")
      |> String.replace(">", "&gt;")

    """
    <!doctype html><html><head><meta charset="utf-8"><title>Keila on Railway</title>
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta http-equiv="refresh" content="20">
    <style>body{font:16px/1.5 system-ui,sans-serif;max-width:40rem;margin:4rem auto;padding:0 1rem;color:#222}
    pre{white-space:pre-wrap;background:#f4f4f4;padding:1rem;border-radius:6px}</style></head>
    <body><h1>Keila is not running yet</h1><pre>#{esc}</pre>
    <p>Fix it on Railway in the Keila service's <b>Variables</b> tab (memory: <b>Settings &gt; Resources</b>); the service redeploys on its own.
    This page refreshes every 20 seconds.</p></body></html>
    """
  end
end

port = String.to_integer(System.get_env("PORT", "4000"))
msg = System.get_env("RAILWAY_NOTICE", "Keila is starting.")

case System.argv() do
  ["wait", host, p] ->
    p = String.to_integer(p)

    unless RailwayNotice.tcp_up?(host, p) do
      l = RailwayNotice.listen(port)
      body = RailwayNotice.page(msg)
      spawn(fn -> RailwayNotice.accept_loop(l, body) end)

      Stream.repeatedly(fn -> :timer.sleep(3000) end)
      |> Enum.find(fn _ -> RailwayNotice.tcp_up?(host, p) end)

      :gen_tcp.close(l)
    end

  _ ->
    l = RailwayNotice.listen(port)
    RailwayNotice.accept_loop(l, RailwayNotice.page(msg))
end
