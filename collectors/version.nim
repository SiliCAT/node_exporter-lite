import ../core/metrics

proc collectVersion*(m: var Metrics, version: string) =
  m.metricLine("node_exporter_build_info", "gauge",
    "A metric with a constant '1' value labeled by version and nimversion",
    "1", "version=\"" & version & "\",nimversion=\"" & NimVersion & "\"")
