#!/bin/bash
set -u
SRC=/tmp/sdk2013/src
cd "$SRC"
CXX=${CXX:-g++}
CXXFLAGS="-O2 -mcx16 -fPIC -fcommon -std=gnu++14 -fpermissive -w -DNDEBUG -include csignal -include stdarg.h -include /tmp/sdkbuild/compat/force.h -DLINUX -D_LINUX -DPOSIX -DCOMPILER_GCC -DGNUC -DNO_STRING_T -DNO_THREADING -DSTRTOOLS_STATIC"
INC="-I/tmp/sdkbuild/compat -Ipublic/mathlib -Ipublic/tier0 -Ipublic/tier1 -Ipublic/fgdlib -Ipublic -Icommon -Iutils/common -Ithirdparty/meshoptimizer/src -Iraytrace"
mkdir -p /tmp/sdkbuild/bin/bin/linux64
$CXX $CXXFLAGS $INC -shared -fPIC -o /tmp/sdkbuild/bin/bin/linux64/filesystem_stdio_DLL_EXT /tmp/sdkbuild/minfs.cpp -Wl,--start-group -l:tier2.a -l:vtf.a -l:bitmap.a -Wl,--end-group -ltier0 -lvstdlib -ldl -lpthread -lm -latomic -L$SRC/lib/public/linux64 -Wl,-rpath,$SRC/lib/public/linux64 2>&1 | head -60
echo "link exit=${PIPESTATUS[0]}"
ls -la /tmp/sdkbuild/bin/bin/linux64/ 2>/dev/null
