#!/bin/bash
# All four clocks, both seats, 68 arrivals and their paired photo angles.
set -euo pipefail
exec "$(dirname "$0")/BlueRidge4K.sh" --canyon-country "$@"
