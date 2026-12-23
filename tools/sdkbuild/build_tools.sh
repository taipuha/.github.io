#!/bin/bash
# Build vbsp/vvis/vrad (Linux) from Source SDK 2013 sources.
# Reconstructed after /tmp wipe (based on previous build_tools3.sh).
set -u
SRC=/tmp/sdk2013/src
OUT=/tmp/sdkbuild/bin
OBJ=/tmp/sdkbuild/obj
mkdir -p "$OUT" "$OBJ" "$OUT/bin/linux64"
cd "$SRC"
: > /tmp/sdkbuild/build.log

CXX=${CXX:-g++}
CXXFLAGS="-O2 -mcx16 -fPIC -fcommon -std=gnu++14 -fpermissive -w -DNDEBUG -include csignal -include stdarg.h -include /tmp/sdkbuild/compat/force.h -DLINUX -D_LINUX -DPOSIX -DCOMPILER_GCC -DGNUC -DNO_STRING_T -DNO_THREADING -DSTRTOOLS_STATIC"
INC="-I/tmp/sdkbuild/compat -Ipublic/mathlib -Ipublic/tier0 -Ipublic/tier1 -Ipublic/fgdlib -Ipublic -Icommon -Iutils/common -Ithirdparty/meshoptimizer/src -Iraytrace"

CF_OBJ=""
compile_file() { # path -> sets CF_OBJ, returns 1 on fail
  local f=$1
  local o=$(echo "$f" | sed 's|^\./||; s|[/.]|_|g').o
  CF_OBJ="$OBJ/$o"
  if [ ! -f "$CF_OBJ" ]; then
    if ! $CXX $CXXFLAGS $INC -c "$f" -o "$CF_OBJ" 2>>/tmp/sdkbuild/build.log; then
      echo "COMPILE FAIL: $f"
      tail -25 /tmp/sdkbuild/build.log
      exit 1
    fi
  fi
}

resolve() {
  local base=$(basename "$1")
  for d in utils/vbsp utils/vvis utils/vrad utils/common public tier1 mathlib fgdlib raytrace common; do
    if [ -f "$d/$base" ]; then echo "$d/$base"; return; fi
    local hit=$(find "$d" -maxdepth 2 -iname "$base" -type f 2>/dev/null | head -1)
    if [ -n "$hit" ]; then echo "$hit"; return; fi
  done
  find . -iname "$base" -type f 2>/dev/null | head -1
}

OBJS=""
add_files() { # basenames...
  for b in "$@"; do
    f=$(resolve "$b")
    [ -z "$f" ] && { echo "NOT FOUND: $b"; exit 1; }
    compile_file "$f"
    OBJS="$OBJS $CF_OBJ"
  done
}

echo "=== mathlib + fgdlib ==="
true
OBJS=""
for f in mathlib/*.cpp fgdlib/*.cpp; do case "$f" in mathlib/vector.cpp) continue;; esac; compile_file "$f"; OBJS="$OBJS $CF_OBJ"; done
compile_file "/tmp/sdkbuild/compat/toolshim.cpp"; OBJS="$OBJS $CF_OBJ"
compile_file "/tmp/sdkbuild/compat/vradmain.cpp"; VRADMAIN_OBJ="$CF_OBJ"
true # no filesystem/ sources in source-sdk-2013
for f in tier1/strtools.cpp tier1/characterset.cpp tier1/checksum_crc.cpp tier1/checksum_md5.cpp tier1/byteswap.cpp tier1/utlbuffer.cpp tier1/utlstring.cpp tier1/strtools_unicode.cpp tier1/lzmaDecoder.cpp tier1/tokenreader.cpp tier1/KeyValues.cpp tier1/convar.cpp tier1/generichash.cpp tier1/stringpool.cpp public/kevvaluescompiler.cpp tier1/interface.cpp tier1/tier1.cpp tier1/utlsymbol.cpp tier1/mempool.cpp tier1/qsort_s.cpp public/loadcmdline.cpp public/lumpfiles.cpp public/collisionutils.cpp public/filesystem_helpers.cpp public/bsptreedata.cpp public/dispcoll.cpp public/dispcoll_common.cpp public/chunkfile.cpp public/filesystem_init.cpp public/builddisp.cpp public/disp_common.cpp public/disp_powerinfo.cpp public/zip_utils.cpp utils/lzma/lzma.cpp; do compile_file "$f"; OBJS="$OBJS $CF_OBJ"; done
for f in utils/lzma/C/*.c; do
  o=$(echo "$f" | sed 's|[/.]|_|g').o; CF_OBJ="$OBJ/$o"
  if [ ! -f "$CF_OBJ" ]; then gcc -O2 -fPIC -std=gnu99 -include /tmp/sdkbuild/compat/windows.h -I/tmp/sdkbuild/compat -Iutils/lzma/C -Ipublic -c "$f" -o "$CF_OBJ" 2>>/tmp/sdkbuild/build.log || { echo "COMPILE FAIL: $f"; tail -20 /tmp/sdkbuild/build.log; exit 1; }; fi
  OBJS="$OBJS $CF_OBJ"
done
# weaken duplicate CDispCollTree symbols in dispcoll_common.o (dispcoll.o wins)
DC_OBJ="$OBJ/public_dispcoll_common_cpp.o"
if [ -f "$DC_OBJ" ]; then
  for sym in _ZN12CDispCollTri4InitEv _ZN13CDispCollTree6CreateEP13CCoreDispInfo _ZN13CDispCollTreeC1Ev _ZN13CDispCollTreeC2Ev _ZN13CDispCollTreeD1Ev _ZN13CDispCollTreeD2Ev; do
    objcopy --weaken-symbol="$sym" "$DC_OBJ" 2>/dev/null || true
  done
fi
LIBOBJS="$OBJS"

echo "=== meshoptimizer ==="
MESHOBJS=""
for f in thirdparty/meshoptimizer/src/*.cpp; do compile_file "$f"; MESHOBJS="$MESHOBJS $CF_OBJ"; done

echo "=== raytrace ==="
RAYOBJS=""
for f in raytrace/*.cpp; do compile_file "$f"; RAYOBJS="$RAYOBJS $CF_OBJ"; done

COMMON="bsplib.cpp cmdlib.cpp scriplib.cpp polylib.cpp threads.cpp filesystem_tools.cpp pacifier.cpp map_shared.cpp utilmatlib.cpp physdll.cpp"
COMMON_VVIS="bsplib.cpp cmdlib.cpp scriplib.cpp threads.cpp filesystem_tools.cpp pacifier.cpp physdll.cpp"

LIBPUB="-L$SRC/lib/public/linux64"
RPATH="-Wl,-rpath,$SRC/lib/public/linux64"
ALL_LIBS="-Wl,--start-group -l:tier2.a -l:vtf.a -l:bitmap.a -Wl,--end-group -ltier0 -lvstdlib -ldl -lpthread -lm -latomic"

build_exe() { # name libs extra-objs commonlist basenames...
  local name=$1; shift
  local libs=$1; shift
  local extra=$1; shift
  local common=$1; shift
  echo "=== $name ==="
  OBJS=""
  add_files "$@"
  local COBJS=""
  local save=$OBJS
  OBJS=""
  add_files $common
  COBJS=$OBJS
  OBJS=$save
  $CXX -O2 -o "$OUT/$name" $OBJS $COBJS $LIBOBJS $MESHOBJS $extra $LIBPUB $libs $RPATH 2>>/tmp/sdkbuild/build.log \
    || { echo "LINK FAIL $name"; tail -40 /tmp/sdkbuild/build.log; exit 1; }
  echo "$name built"
}

build_exe vbsp "$ALL_LIBS" "" "$COMMON" \
  boundbox.cpp brushbsp.cpp csg.cpp cubemap.cpp detail.cpp detailobjects.cpp disp_ivp.cpp \
  disp_vbsp.cpp faces.cpp glfile.cpp ivp.cpp leakfile.cpp map.cpp manifest.cpp materialpatch.cpp \
  materialsub.cpp nodraw.cpp normals.cpp overlay.cpp portals.cpp prtfile.cpp StaticProp.cpp \
  textures.cpp tree.cpp vbsp.cpp worldvertextransitionfixup.cpp writebsp.cpp

build_exe vvis "-Wl,--start-group -l:tier2.a -Wl,--end-group -ltier0 -lvstdlib -ldl -lpthread -lm -latomic" "" "$COMMON_VVIS" \
  flow.cpp vvis.cpp WaterDist.cpp

build_exe vrad "$ALL_LIBS" "$RAYOBJS $VRADMAIN_OBJ" "$COMMON" \
  disp_vrad.cpp imagepacker.cpp incremental.cpp leaf_ambient_lighting.cpp lightmap.cpp \
  macro_texture.cpp radial.cpp SampleHash.cpp trace.cpp vismat.cpp vrad.cpp \
  VRAD_DispColl.cpp VradDetailProps.cpp VRadDisps.cpp vraddll.cpp VRadStaticProps.cpp

echo "=== filesystem_stdio.so (minimal custom) ==="
mkdir -p "$OUT/bin/linux64"
$CXX $CXXFLAGS $INC -shared -fPIC -o "$OUT/bin/linux64/filesystem_stdio_DLL_EXT" /tmp/sdkbuild/minfs.cpp $OBJ/tier1_utlbuffer_cpp.o $OBJ/tier1_strtools_cpp.o $OBJ/tier1_strtools_unicode_cpp.o $OBJ/tier1_characterset_cpp.o $OBJ/tier1_utlstring_cpp.o $OBJ/tier1_checksum_crc_cpp.o $OBJ/tier1_stringpool_cpp.o $OBJ/tier1_tokenreader_cpp.o $OBJ/tier1_checksum_md5_cpp.o $OBJ/tier1_byteswap_cpp.o $OBJ/tier1_mempool_cpp.o $OBJ/tier1_generichash_cpp.o $OBJ/tier1_qsort_s_cpp.o $LIBPUB $ALL_LIBS $RPATH 2>>/tmp/sdkbuild/build.log \
  || { echo "LINK FAIL filesystem_stdio"; tail -30 /tmp/sdkbuild/build.log; exit 1; }
ln -sf filesystem_stdio_DLL_EXT "$OUT/bin/linux64/filesystem_stdio_DLL_EXT._DLL_EXT"
echo "filesystem_stdio built (minimal custom)"

echo ALL DONE
ls -la "$OUT"
