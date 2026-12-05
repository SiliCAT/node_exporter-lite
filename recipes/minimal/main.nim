import std/[asyncdispatch, parseopt]
import ../../core/[metrics, server]
import ../../collectors/[version, textfile]

const exporterVersion = "0.1.0-dev"

proc usage() =
  echo """Node Exporter Lite — minimal
Usage: node_exporter [options]
  --web.listen-address=<address>:<port>  (default: 0.0.0.0:9100)
  --collector.textfile.directory=<path>  (default: disabled)
  --help"""

proc main() =
  var address = "0.0.0.0"
  var port = 9100
  var textfileDir = ""
  var p = initOptParser()
  for kind, key, value in p.getopt():
    if kind == cmdEnd: break
    if kind != cmdLongOption:
      usage()
      quit(1)
    case key
    of "help":
      usage()
      quit(0)
    of "web.listen-address":
      try:
        (address, port) = parseListenAddress(value)
      except ValueError:
        stderr.writeLine("Invalid listen address: " & value)
        quit(1)
    of "collector.textfile.directory":
      if value.len == 0:
        stderr.writeLine("Textfile directory requires a value")
        quit(1)
      textfileDir = value
    else:
      stderr.writeLine("Unknown option: " & key)
      quit(1)

  proc provideMetrics(): string {.gcsafe.} =
    var m = initMetrics()
    collectVersion(m, exporterVersion)
    collectTextfiles(m, textfileDir)
    return m.body

  waitFor serveMetrics(address, port, provideMetrics)

main()
