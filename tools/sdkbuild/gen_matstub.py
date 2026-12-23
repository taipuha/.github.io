import pathlib
import re

SRC = pathlib.Path("/tmp/sdk2013/src/public")


def strip_comments(text):
    out = []
    i = 0
    n = len(text)
    in_str = None
    while i < n:
        c = text[i]
        if in_str:
            out.append(c)
            if c == "\\" and i + 1 < n:
                out.append(text[i + 1])
                i += 2
                continue
            if c == in_str:
                in_str = None
            i += 1
            continue
        if c in "\"'":
            in_str = c
            out.append(c)
            i += 1
        elif c == "/" and i + 1 < n and text[i + 1] == "/":
            while i < n and text[i] != "\n":
                i += 1
        elif c == "/" and i + 1 < n and text[i + 1] == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                if text[i] == "\n":
                    out.append("\n")
                i += 1
            i += 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def class_body(text, classname):
    m = re.search(r"(?:abstract_class|class)\s+" + re.escape(classname) + r"\b[^{;]*\{", text)
    if not m:
        raise SystemExit("class not found: " + classname)
    start = m.end() - 1
    depth = 0
    i = start
    while i < len(text):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return text[start + 1:i]
        i += 1
    raise SystemExit("unbalanced: " + classname)


def split_top(s, sep=","):
    parts, depth_par, depth_brk, depth_ang, cur = [], 0, 0, 0, []
    prev = ""
    for ch in s:
        if ch == "(":
            depth_par += 1
        elif ch == ")":
            depth_par -= 1
        elif ch == "[":
            depth_brk += 1
        elif ch == "]":
            depth_brk -= 1
        elif ch == "<" and (prev.isalnum() or prev in "_>"):
            depth_ang += 1
        elif ch == ">" and depth_ang > 0:
            depth_ang -= 1
        if ch == sep and depth_par == 0 and depth_brk == 0 and depth_ang == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
        prev = ch
    parts.append("".join(cur))
    return parts


def strip_default(arg):
    depth_par = depth_brk = depth_ang = 0
    prev = ""
    for i, ch in enumerate(arg):
        if ch == "(":
            depth_par += 1
        elif ch == ")":
            depth_par -= 1
        elif ch == "[":
            depth_brk += 1
        elif ch == "]":
            depth_brk -= 1
        elif ch == "<" and (prev.isalnum() or prev in "_>"):
            depth_ang += 1
        elif ch == ">" and depth_ang > 0:
            depth_ang -= 1
        elif ch == "=" and depth_par == 0 and depth_brk == 0 and depth_ang == 0:
            return arg[:i].rstrip()
        prev = ch
    return arg.rstrip()


def param_name(arg):
    arg = strip_default(arg).strip()
    m = re.search(r"([A-Za-z_]\w*)\s*(\[\s*\])?\s*$", arg)
    if not m:
        return None
    name = m.group(1)
    if name in ("const", "unsigned", "signed", "struct", "enum", "class"):
        return None
    return name


def parse_methods(body):
    methods = []
    for m in re.finditer(r"virtual\s+(.+?)=\s*0\s*;", body, re.S):
        sig = m.group(1).strip()
        # find argument list: first '(' that starts params (skip template-ish in ret)
        idx = sig.find("(")
        if idx < 0:
            continue
        head = sig[:idx].rstrip()
        # method name: last identifier in head, allowing ~dtor
        nm = re.search(r"(~?[A-Za-z_]\w*)\s*$", head)
        if not nm:
            continue
        name = nm.group(1)
        ret = head[:nm.start(1)].rstrip()
        # matching close paren
        depth = 0
        j = idx
        while j < len(sig):
            if sig[j] == "(":
                depth += 1
            elif sig[j] == ")":
                depth -= 1
                if depth == 0:
                    break
            j += 1
        args_raw = sig[idx + 1:j]
        suffix = sig[j + 1:].strip()
        suffix_words = [w for w in re.findall(r"[A-Za-z_]\w*", suffix)
                        if w in ("const", "volatile", "noexcept")]
        if args_raw.strip() == "":
            args_clean = []
        else:
            args_clean = [strip_default(a).strip() for a in split_top(args_raw)]
        methods.append(dict(ret=ret, name=name, args=args_clean,
                            args_raw=args_raw, suffix=" ".join(suffix_words)))
    return methods


ARITH = {"void", "bool", "char", "short", "int", "long", "float", "double",
         "unsigned", "signed", "byte", "uint8", "uint16", "uint32", "uint64",
         "int8", "int16", "int32", "int64", "size_t", "FourCC"}


def default_body(ret, classname, name, args_raw):
    r = " ".join(ret.split())
    if (classname, name) == ("IMaterialSystem", "FindMaterial"):
        pn = param_name(split_top(args_raw)[0]) or "pMaterialName"
        return ("g_FakeMaterial.m_pName = %s;\n\t\treturn &g_FakeMaterial;" % pn)
    if (classname, name) == ("IMaterial", "FindProperty"):
        return "return &g_FakeVar;"
    if (classname, name) == ("IMaterial", "GetName"):
        return 'return m_pName ? m_pName : "";'
    if (classname, name) in (("IMaterialVar", "GetString"), ("IMaterialVar", "GetName")):
        if name == "GetString":
            return 'return m_pStringVal ? m_pStringVal : "";'
        return 'return "";'
    base = re.sub(r"^const\s+", "", r)
    base = re.sub(r"\s*(const|volatile)\s*$", "", base)
    if base == "void":
        return ""
    if "&" in r:
        if "*" in r:
            core = r.replace("&", "").replace("*", "").strip()
            core = re.sub(r"^const\s+", "", core)
            return "static %s *_dummy = NULL;\n\t\treturn _dummy;" % core
        return ("static unsigned char _buf[4096];\n\t\tmemset( _buf, 0, sizeof( _buf ) );\n"
                "\t\treturn reinterpret_cast<%s>( _buf );" % r)
    if "*" in r:
        return "return NULL;"
    if base == "bool":
        return "return false;"
    words = set(re.findall(r"[A-Za-z_]\w*", base))
    if words and words <= ARITH or base.rstrip("0123456789").replace(" ", "") in ARITH:
        return "return 0;"
    if base.split()[0] in ARITH if base.split() else False:
        return "return 0;"
    return "return %s();" % base


def emit_methods(methods, classname):
    lines = []
    for mm in methods:
        args = ", ".join(mm["args"])
        body = default_body(mm["ret"], classname, mm["name"], mm["args_raw"])
        body_lines = body.split("\n")
        body_txt = ("\n\t\t" + "\n\t\t".join(body_lines)).strip("\n\t") if body else ""
        lines.append("\tvirtual %s %s(%s) %s\n\t{\n%s\n\t}" % (
            mm["ret"], mm["name"], args, mm["suffix"],
            ("\t\t" + body_txt) if body_txt else ""))
    return "\n".join(lines)


def strip_x360(text):
    lines = text.splitlines(True)
    out = []
    skip_depth = 0
    for ln in lines:
        st = ln.strip()
        if skip_depth > 0:
            if st.startswith("#ifdef") or st.startswith("#ifndef") or st.startswith("#if "):
                skip_depth += 1
            elif st.startswith("#endif"):
                skip_depth -= 1
            continue
        if (st.startswith("#ifdef _X360") or st.startswith("#if defined(_X360)")
                or st.startswith("#if defined( _X360 )") or st == "#if _X360"):
            skip_depth = 1
            continue
        out.append(ln)
    return "".join(out)


def load(fname):
    return strip_x360(strip_comments((SRC / fname).read_text(encoding="utf-8", errors="replace")))


sys_txt = load("materialsystem/imaterialsystem.h")
mat_txt = load("materialsystem/imaterial.h")
var_txt = load("materialsystem/imaterialvar.h")

sys_methods = parse_methods(class_body(sys_txt, "IMaterialSystem"))
mat_methods = parse_methods(class_body(mat_txt, "IMaterial"))
var_methods = parse_methods(class_body(var_txt, "IMaterialVar"))
print("counts:", len(sys_methods), len(mat_methods), len(var_methods))

mat_no_name = [m for m in mat_methods if m["name"] == "GetName"]
assert mat_no_name, "IMaterial::GetName not parsed"

out = []
out.append("// Auto-generated stub MaterialSystem for Linux SDK tools (Nordgrad build).")
out.append('#include "materialsystem/imaterialsystem.h"')
out.append('#include "materialsystem/imaterial.h"')
out.append('#include "materialsystem/imaterialvar.h"')
out.append('#include "utilmatlib.h"')
out.append('#include <string.h>')
out.append("")
out.append("IMaterialSystem *g_pMaterialSystem;")
out.append("")
out.append("class CFakeMaterialVar : public IMaterialVar")
out.append("{")
out.append("public:")
out.append("\tCFakeMaterialVar() { m_pStringVal = NULL; }")
out.append(emit_methods(var_methods, "IMaterialVar"))
out.append("};")
out.append("CFakeMaterialVar g_FakeVar;")
out.append("")
out.append("class CFakeMaterial : public IMaterial")
out.append("{")
out.append("public:")
out.append("\tCFakeMaterial() { m_pName = NULL; }")
out.append("\tconst char *m_pName;")
out.append(emit_methods(mat_methods, "IMaterial"))
out.append("};")
out.append("CFakeMaterial g_FakeMaterial;")
out.append("")
out.append("class CFakeMaterialSystem : public IMaterialSystem")
out.append("{")
out.append("public:")
out.append(emit_methods(sys_methods, "IMaterialSystem"))
out.append("};")
out.append("static CFakeMaterialSystem g_FakeMatSys;")
out.append("")
out.append("void LoadMaterialSystemInterface( CreateInterfaceFn fileSystemFactory )")
out.append("{")
out.append("\t(void)fileSystemFactory;")
out.append("\tg_pMaterialSystem = &g_FakeMatSys;")
out.append("}")
out.append("")
out.append("void InitMaterialSystem( const char *materialBaseDirPath, CreateInterfaceFn fileSystemFactory )")
out.append("{")
out.append("\t(void)materialBaseDirPath; (void)fileSystemFactory;")
out.append("\tg_pMaterialSystem = &g_FakeMatSys;")
out.append("}")
out.append("")
out.append("void ShutdownMaterialSystem()")
out.append("{")
out.append("\tg_pMaterialSystem = NULL;")
out.append("}")
out.append("")
out.append("MaterialSystemMaterial_t FindMaterial( const char *materialName, bool *pFound, bool bComplain )")
out.append("{")
out.append("\t(void)bComplain;")
out.append("\tg_FakeMaterial.m_pName = materialName;")
out.append("\tif ( pFound ) *pFound = true;")
out.append("\treturn &g_FakeMaterial;")
out.append("}")
out.append("")
out.append("void GetMaterialDimensions( MaterialSystemMaterial_t materialHandle, int *width, int *height )")
out.append("{")
out.append("\t(void)materialHandle;")
out.append("\tif ( width ) *width = 256;")
out.append("\tif ( height ) *height = 256;")
out.append("}")
out.append("")
out.append("int GetMaterialShaderPropertyBool( MaterialSystemMaterial_t materialHandle, int propID )")
out.append("{ (void)materialHandle; (void)propID; return 0; }")
out.append("")
out.append("int GetMaterialShaderPropertyInt( MaterialSystemMaterial_t materialHandle, int propID )")
out.append("{ (void)materialHandle; (void)propID; return 0; }")
out.append("")
out.append("const char *GetMaterialVar( MaterialSystemMaterial_t materialHandle, const char *propertyName )")
out.append("{ (void)materialHandle; (void)propertyName; return NULL; }")
out.append("")
out.append("void GetMaterialReflectivity( MaterialSystemMaterial_t materialHandle, float *reflectivityVect )")
out.append("{")
out.append("\t(void)materialHandle;")
out.append("\tif ( reflectivityVect ) { reflectivityVect[0] = reflectivityVect[1] = reflectivityVect[2] = 1.0f; }")
out.append("}")
out.append("")
out.append("const char *GetMaterialShaderName( MaterialSystemMaterial_t materialHandle )")
out.append("{ (void)materialHandle; return \"LightmappedGeneric\"; }")
out.append("")

dst = pathlib.Path("/tmp/sdk2013/src/utils/common/utilmatlib.cpp")
dst.write_text("\n".join(out), encoding="utf-8")
print("written", dst, "lines:", len(out))
