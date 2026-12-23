# Rebuilding the map tools (vbsp/vvis/vrad) on Linux

The committed BSP was compiled with Valve's Source SDK 2013 tools rebuilt
from source (the proxy in CI blocks downloading prebuilt binaries).

Contents of this directory (copied from the build sandbox):

- `build_tools.sh` — builds `vbsp`, `vvis`, `vrad` and a minimal custom
  `filesystem_stdio` module into `/tmp/sdkbuild/bin`.
- `minfs.cpp` — minimal IFileSystem implementation (Valve never released
  filesystem_stdio sources in SDK 2013). Implements the subset the tools
  use over plain directories; everything else is a stub.
- `compat/` — hand-written headers (`force.h`, `windows.h`, `direct.h`,
  `process.h`, `linux_support.h`, `wincon.h`, `toolshim.cpp`,
  `vradmain.cpp`). Case-fix symlinks for Windows-style includes are
  generated on the fly by `fixcase.sh`.
- `gen_matstub.py` — generates the fake MaterialSystem stub.
- `fixcase.sh` — automated build loop: fixes missing/case-mismatched
  includes until the build succeeds.
- `../sdk2013_linux_patches.diff` — all edits applied to the SDK sources.

Recipe to rebuild in a fresh sandbox:

    git clone --depth 1 --filter=blob:none --sparse https://github.com/ValveSoftware/source-sdk-2013 /tmp/sdk2013
    cd /tmp/sdk2013 && git sparse-checkout set src/utils src/public src/tier1 src/mathlib src/fgdlib src/raytrace src/common src/thirdparty/meshoptimizer src/lib src/vstdlib src/tier0 src/game src/engine src/materialsystem
    git -C /tmp/sdk2013 apply ../sdk2013_linux_patches.diff   (adjust path)
    python3 gen_matstub.py    (regenerates utils/common/utilmatlib.cpp stub)
    bash fixcase.sh           (builds everything, fixing includes iteratively)

Then compile the map with the resulting binaries, e.g.:

    /tmp/sdkbuild/bin/vbsp -game /tmp/game map.vmf
    /tmp/sdkbuild/bin/vvis -game /tmp/game map.bsp
    /tmp/sdkbuild/bin/vrad -game /tmp/game map.bsp
