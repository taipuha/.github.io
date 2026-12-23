#!/bin/bash
for i in $(seq 1 25); do
  if bash /tmp/sdkbuild/build_tools.sh > /tmp/sdkbuild/run.log 2>&1; then
    echo BUILD_OK
    tail -6 /tmp/sdkbuild/run.log
    exit 0
  fi
  err=$(grep -oE "fatal error: [^:]+: No such file" /tmp/sdkbuild/build.log | head -1 | sed "s/fatal error: //; s/: No such file//" | tr "\\" "/")
  if [ -z "$err" ]; then
    echo "NON-CASE FAILURE"
    tail -25 /tmp/sdkbuild/run.log
    exit 1
  fi
  base=$(basename "$err")
  found=$(find /tmp/sdk2013/src/public /tmp/sdk2013/src/tier1 /tmp/sdk2013/src/mathlib /tmp/sdk2013/src/fgdlib /tmp/sdk2013/src/common /tmp/sdk2013/src/utils /tmp/sdk2013/src/raytrace /tmp/sdk2013/src/thirdparty -iname "$base" -type f 2>/dev/null | head -1)
  if [ -z "$found" ]; then
    echo "NOT FOUND: $err"
    grep -B3 "fatal error: $err" /tmp/sdkbuild/build.log | head -6
    exit 2
  fi
  if [[ "$err" == ../* ]]; then
    found2=$(find /tmp/sdk2013/src -iname "${base}" -type f 2>/dev/null | head -1)
    [ -n "$found2" ] && found="$found2"
  fi
  dest="/tmp/sdkbuild/compat/$err"
  mkdir -p "$(dirname "$dest")"
  ln -sf "$found" "$dest"
  echo "linked $err -> $found"
done
echo "too many iterations"
exit 3
