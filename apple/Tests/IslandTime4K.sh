#!/bin/bash
# Four Island Time races, 53 Explore starts, and their matched sightlines.
set -euo pipefail
exec "$(dirname "$0")/BlueRidge4K.sh" --island-time "$@"
