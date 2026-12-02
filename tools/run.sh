#!/usr/bin/env bash
# Compile the real .pde sketch using Processing's own Java-mode compiler.
# The Processing editor's Run button remains the simplest way to launch it.
set -euo pipefail

EVO_TOOLS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
EVO_SKETCH_DIR="$(cd -- "$EVO_TOOLS_DIR/.." && pwd)"
EVO_MODE="--run"

case "${1:-}" in
  --help|-h)
    cat <<'HELP'
Usage: bash tools/run.sh [--build-only | --run] [-- sketch arguments]

Uses Processing's Java-mode compiler, including all .pde and .java tabs.
Build artifacts are kept in a new temporary directory and never in the sketch.
Set EVO_PROCESSING_APP if Processing.app is installed outside /Applications.
On macOS, launch runs PApplet directly after compiling (no debugger socket).
On other systems, install Processing's processing-java command or use the IDE.
HELP
    exit 0
    ;;
  --build-only) EVO_MODE="--build"; shift ;;
  --run) shift ;;
  --) shift ;;
  "") ;;
  *) echo "Unknown option: $1. Use --help for usage." >&2; exit 2 ;;
esac
if [[ "${1:-}" == "--" ]]; then shift; fi

if [[ ! -f "$EVO_SKETCH_DIR/EvoLab3D.pde" ]]; then
  echo "Missing EvoLab3D.pde in $EVO_SKETCH_DIR" >&2
  exit 1
fi

EVO_APP="${EVO_PROCESSING_APP:-/Applications/Processing.app}"
EVO_RESOURCES="$EVO_APP/Contents/app/resources"
EVO_DIRECT_LAUNCH=false
if [[ -x "$EVO_RESOURCES/jdk/bin/java" && -d "$EVO_APP/Contents/app" ]]; then
  EVO_COMPILER=("$EVO_RESOURCES/jdk/bin/java"
    "-Dcompose.application.resources.dir=$EVO_RESOURCES"
    "-Djava.awt.headless=true")
  EVO_COMPILER+=("-cp" "$EVO_APP/Contents/app/*" "processing.mode.java.Commander")
  EVO_DIRECT_LAUNCH=true
elif command -v processing-java >/dev/null 2>&1; then
  EVO_COMPILER=("$(command -v processing-java)")
else
  echo "Processing was not found. Open EvoLab3D.pde in Processing (Java mode)," >&2
  echo "or set EVO_PROCESSING_APP to the installed Processing.app location." >&2
  exit 1
fi

EVO_BUILD_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/evolab3d-build.XXXXXX")"
cd -- "$EVO_SKETCH_DIR"
if [[ "$EVO_DIRECT_LAUNCH" == true ]]; then
  # Commander --run starts a JDWP debug VM; direct PApplet execution does not
  # need a loopback debugging socket. Both paths use the genuine PDE compiler.
  "${EVO_COMPILER[@]}" "--sketch=$EVO_SKETCH_DIR" \
    "--output=$EVO_BUILD_ROOT/output" --build
  echo "Processing build: $EVO_BUILD_ROOT/output"
  if [[ "$EVO_MODE" == "--run" ]]; then
    # Processing's P2D/P3D launcher does not use -XstartOnFirstThread; that flag
    # is reserved by the installed Processing version for its WEBGPU renderer.
    exec "$EVO_RESOURCES/jdk/bin/java" \
      -Xdock:name="EVO LAB" \
      -cp "$EVO_BUILD_ROOT/output:$EVO_RESOURCES/core/library/*" \
      processing.core.PApplet "--sketch-path=$EVO_SKETCH_DIR" EvoLab3D "$@"
  fi
else
  "${EVO_COMPILER[@]}" "--sketch=$EVO_SKETCH_DIR" \
    "--output=$EVO_BUILD_ROOT/output" "$EVO_MODE" "$@"
  echo "Processing build: $EVO_BUILD_ROOT/output"
fi
