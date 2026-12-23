# Патч VBSP из Source SDK 2013 (Linux-сборка Nordgrad RP)
#
# MaterialStub в нашей сборке не отвечает на %compile* переменные
# материала, поэтому грани tools/toolsskybox не получали флаг
# SURF_SKY — и VRAD считал небо непрозрачным: солнце не пеклось.
# Патч проставляет %compile-эквиваленты по имени материала.
# Применение: python3 tools/sdk_patch_vbsp_textures.py
# (правит src/utils/vbsp/textures.cpp в дереве SDK, путь внутри скрипта).

import pathlib

p = pathlib.Path("/tmp/sdkbuild2/source-sdk-2013-master/src/utils/vbsp/textures.cpp")
s = p.read_text(encoding="utf-8", errors="replace")

helper = (
    "static bool MatNameIs( const char *a, const char *b )\n"
    "{\n"
    "\treturn Q_strcasecmp( a, b ) == 0;\n"
    "}\n"
    "\n"
    "int\tFindMiptex (const char *name)"
)
anchor = "int\tFindMiptex (const char *name)"
assert s.count(anchor) == 1 and "MatNameIs" not in s
s = s.replace(anchor, helper)

block = (
    "\t// Linux MaterialStub ne otdaet %compile* vars: fallback po imeni materiala.\n"
    "\tif ( MatNameIs( name, \"tools/toolsskybox\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].flags |= SURF_SKY | SURF_NOLIGHT;\n"
    "\t}\n"
    "\telse if ( MatNameIs( name, \"tools/toolsskybox2d\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].flags |= SURF_SKY | SURF_SKY2D | SURF_NOLIGHT;\n"
    "\t}\n"
    "\telse if ( MatNameIs( name, \"tools/toolshit\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].flags |= SURF_NODRAW | SURF_NOLIGHT | SURF_HINT;\n"
    "\t}\n"
    "\telse if ( MatNameIs( name, \"tools/toolsskip\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].flags |= SURF_NODRAW | SURF_NOLIGHT | SURF_SKIP;\n"
    "\t}\n"
    "\telse if ( MatNameIs( name, \"tools/toolsorigin\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].contents |= CONTENTS_ORIGIN | CONTENTS_DETAIL;\n"
    "\t\ttextureref[i].flags |= SURF_NODRAW | SURF_NOLIGHT;\n"
    "\t}\n"
    "\telse if ( MatNameIs( name, \"tools/toolsplayerclip\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].contents |= CONTENTS_PLAYERCLIP | CONTENTS_MONSTERCLIP;\n"
    "\t\ttextureref[i].flags |= SURF_NODRAW | SURF_NOLIGHT;\n"
    "\t}\n"
    "\telse if ( MatNameIs( name, \"tools/toolsnpcclip\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].contents |= CONTENTS_MONSTERCLIP;\n"
    "\t\ttextureref[i].flags |= SURF_NODRAW | SURF_NOLIGHT;\n"
    "\t}\n"
    "\telse if ( MatNameIs( name, \"tools/toolstrigger\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].flags |= ( SURF_NOLIGHT | SURF_TRIGGER );\n"
    "\t\tif ( g_NodrawTriggers )\n"
    "\t\t{\n"
    "\t\t\ttextureref[i].flags |= SURF_NODRAW;\n"
    "\t\t}\n"
    "\t}\n"
    "\telse if ( MatNameIs( name, \"tools/toolsnodraw\" ) )\n"
    "\t{\n"
    "\t\ttextureref[i].flags |= SURF_NODRAW | SURF_NOLIGHT;\n"
    "\t}\n"
    "\t// HANDLE ALL OF THE STUFF THAT ISN'T RENDERED WITH THE MATERIAL THAT IS ONE IT."
)
anchor2 = "\t// HANDLE ALL OF THE STUFF THAT ISN'T RENDERED WITH THE MATERIAL THAT IS ONE IT."
assert s.count(anchor2) == 1
s = s.replace(anchor2, block)

p.write_text(s, encoding="utf-8")
print("patched ok")
