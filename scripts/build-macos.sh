#!/bin/bash
# Local build on macOS (Xcode installed). Produces packages/*.deb and FAILS if any validation fails.
set -euo pipefail
[ "$(uname)" = "Darwin" ] || { echo "ERROR: needs macOS/Xcode ld64 (arm64e new ABI cannot be produced on Linux)"; exit 2; }
[ -d "$HOME/theos" ] || git clone --recursive https://github.com/roothide/theos.git "$HOME/theos"
[ -d "$HOME/theos/sdks/iPhoneOS16.5.sdk" ] || { git clone --depth 1 --filter=blob:none --sparse https://github.com/theos/sdks.git /tmp/sdks && (cd /tmp/sdks && git sparse-checkout set iPhoneOS16.5.sdk && mv iPhoneOS16.5.sdk "$HOME/theos/sdks/"); }
export THEOS="$HOME/theos"
cd "$(dirname "$0")/.."
python3 tools/gen_prefs.py
python3 scripts/check-config.py
gmake clean package FINALPACKAGE=1
python3 scripts/validate-package.py --deb packages/*.deb
echo "OK -> $(ls packages/*.deb)"
