#!/bin/bash
# Three regional districts, their twelve guides, the ferry and all
# four races including the original Hoh circuit at Olympic.
set -euo pipefail
exec "$(dirname "$0")/BlueRidge4K.sh" --pacific-passage "$@"
