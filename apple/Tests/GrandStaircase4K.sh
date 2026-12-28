#!/bin/bash
# The Grand Staircase • one circuit, three stages, 68 arrivals, 72 views and a night at camp.
set -euo pipefail
exec "$(dirname "$0")/BlueRidge4K.sh" --grand-staircase "$@"
