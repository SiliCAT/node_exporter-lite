import std/sets

type Metrics* = object
  body*: string
  seen: HashSet[string]

proc initMetrics*(): Metrics =
  result.body = newStringOfCap(4096)
  result.seen = initHashSet[string]()

proc metricLine*(m: var Metrics, name, kind, help, value: string,
                 labels = "") =
  if name notin m.seen:
    m.body.add("# HELP " & name & " " & help & "\n")
    m.body.add("# TYPE " & name & " " & kind & "\n")
    m.seen.incl(name)
  m.body.add(name)
  if labels.len > 0:
    m.body.add("{" & labels & "}")
  m.body.add(" " & value & "\n")
