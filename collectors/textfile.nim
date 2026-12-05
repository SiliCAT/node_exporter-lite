import std/[algorithm, os, strutils]
import ../core/metrics

proc collectTextfiles*(m: var Metrics, dir: string) =
  if dir.len == 0: return
  var files: seq[string]
  for kind, path in walkDir(dir, checkDir = true):
    if kind == pcFile and path.endsWith(".prom"):
      files.add(path)
  files.sort()
  for path in files:
    # Report I/O failures to the caller rather than emit fabricated data.
    let content = readFile(path)
    if content.len > 0:
      m.body.add(content)
      if content[^1] != '\n': m.body.add('\n')
