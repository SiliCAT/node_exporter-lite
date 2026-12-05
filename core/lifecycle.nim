import std/posix

# Async-signal-safe exit; the OS releases process resources.
proc exitImmediately(status: cint) {.importc: "_exit", header: "<unistd.h>", noreturn.}

proc handleSignal(sig: cint) {.noconv.} =
  exitImmediately(0)

proc installSignals*() =
  discard signal(SIGINT, handleSignal)
  discard signal(SIGTERM, handleSignal)
