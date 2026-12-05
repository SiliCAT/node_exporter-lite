import std/[asynchttpserver, asyncdispatch, strutils]
import ./lifecycle

type MetricsProvider* = proc(): string {.closure, gcsafe.}

proc parseListenAddress*(value: string): (string, int) =
  var host, portText: string
  if value.startsWith("["):
    let closing = value.find("]:")
    if closing < 1:
      raise newException(ValueError, "Invalid listen address: " & value)
    host = value[1 ..< closing]
    portText = value[closing + 2 .. ^1]
  else:
    let colon = value.rfind(':')
    if colon < 0:
      raise newException(ValueError, "Invalid listen address: " & value)
    host = value[0 ..< colon]
    if host.len == 0: host = "0.0.0.0"
    portText = value[colon + 1 .. ^1]
  let port = parseInt(portText)
  if port < 1 or port > 65535:
    raise newException(ValueError, "Port out of range")
  (host, port)

proc serveMetrics*(address: string, port: int,
                   provider: MetricsProvider) {.async.} =
  let server = newAsyncHttpServer()
  let textHeaders = newHttpHeaders([("Content-Type", "text/plain; charset=utf-8"),
                                   ("X-Content-Type-Options", "nosniff")])
  let metricsHeaders = newHttpHeaders([("Content-Type", "text/plain; version=0.0.4; charset=utf-8"),
                                      ("X-Content-Type-Options", "nosniff")])
  let htmlHeaders = newHttpHeaders([("Content-Type", "text/html; charset=utf-8"),
                                   ("X-Content-Type-Options", "nosniff")])
  proc cb(req: Request) {.async, gcsafe.} =
    if req.reqMethod != HttpGet:
      await req.respond(Http405, "Method not allowed\n", textHeaders)
    else:
      case req.url.path
      of "/health":
        await req.respond(Http200, "OK\n", textHeaders)
      of "/metrics":
        var raw: string
        try:
          raw = provider()
        except CatchableError:
          await req.respond(Http500, "Collection failed\n", textHeaders)
          return
        await req.respond(Http200, raw, metricsHeaders)
      of "/":
        await req.respond(Http200,
          "<!doctype html><html><head><title>Node Exporter Lite</title></head><body><h1>Node Exporter Lite</h1><a href='/health'>Health</a> <a href='/metrics'>Metrics</a></body></html>\n",
          htmlHeaders)
      else:
        await req.respond(Http404, "Not found\n", textHeaders)

  installSignals()
  echo "Listening on ", address, ":", port
  await server.serve(Port(port), cb, address)
