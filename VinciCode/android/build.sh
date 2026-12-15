#!/usr/bin/env sh
# VinciCode — Android APK build (requires JDK + Android SDK/NDK).
#
# This script must be run on a machine WITH the Android toolchain.
# In this sandbox there is no Java/Android SDK and dl.google.com is
# unreachable, so the APK cannot be produced here.
#
# Usage:  ./build.sh
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "[VinciCode] Android APK build — requires ANDROID_HOME (Android SDK) and JDK"

if [ -z "${ANDROID_HOME:-}" ]; then
    echo "  ERROR: ANDROID_HOME is not set."
    echo "  Configure it, e.g.: export ANDROID_HOME=\$HOME/Android/Sdk"
    exit 1
fi

if ! command -v java >/dev/null 2>&1; then
    echo "  ERROR: java (JDK 17+) not found in PATH. Install JDK 17+ first."
    exit 1
fi

if ! command -v pyside6-android-deploy >/dev/null 2>&1; then
    echo "  ERROR: pyside6-android-deploy not found. Run: pip install PySide6"
    exit 1
fi

echo "[VinciCode] Checking your pyside6-android-deploy options…"
pyside6-android-deploy --help || true

echo
echo "[VinciCode] Build failed intentionally: the exact deploy command depends"
echo "on your PySide6 version. Fill it in here, e.g.:"
echo "  pyside6-android-deploy package --config <android-config>"
echo "Then run this script again. See README.md in this folder."
