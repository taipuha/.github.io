#!/usr/bin/env bash
# Nordgrad RP: установка на сервер Garry's Mod (Linux)
#
# Использование:
#   ./install_server.sh /path/to/garrysmod
#
# Что делает:
#   1. Копирует аддоны darkrpmodification и nordgrad_content в <garrysmod>/addons/
#   2. Синхронизирует текстуры из map/materials/ в аддон nordgrad_content
#      (источник правды — map/materials, генерируется tools/mapgen/build.py)
#   3. Копирует карту rp_nordgrad_summer.bsp в <garrysmod>/maps/
#
# Необязательно: если рядом с репозиторием лежит свежескомпилированная
# карта без физики (map/rp_nordgrad_summer_lit.bsp), скрипт добавит к ней
# физику утилитой tools/physcollide.py (нужен python3) и установит результат.
#   ./install_server.sh /path/to/garrysmod --repatch
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
DEST="${1:-}"

if [ -z "$DEST" ]; then
    echo "Укажите папку garrysmod сервера, например:"
    echo "  ./install_server.sh /home/srcds/garrysmod"
    exit 1
fi

if [ ! -d "$DEST" ]; then
    echo "Ошибка: папка '$DEST' не найдена." >&2
    exit 1
fi

mkdir -p "$DEST/addons" "$DEST/maps"

echo "==> Аддон darkrpmodification"
rm -rf "$DEST/addons/darkrpmodification"
cp -r "$ROOT/garrysmod/addons/darkrpmodification" "$DEST/addons/"

echo "==> Аддон nordgrad_content (текстуры карты)"
rm -rf "$DEST/addons/nordgrad_content"
cp -r "$ROOT/garrysmod/addons/nordgrad_content" "$DEST/addons/"

echo "==> Синхронизация текстур из map/materials"
rm -rf "$DEST/addons/nordgrad_content/materials/nordgrad" \
       "$DEST/addons/nordgrad_content/materials/skybox"
cp -r "$ROOT/map/materials/nordgrad" "$DEST/addons/nordgrad_content/materials/"
cp -r "$ROOT/map/materials/skybox" "$DEST/addons/nordgrad_content/materials/"

BSP_SRC="$ROOT/map/rp_nordgrad_summer.bsp"

if [ "${2:-}" = "--repatch" ] && [ -f "$ROOT/map/rp_nordgrad_summer_lit.bsp" ]; then
    echo "==> Пересборка физики для свежескомпилированной карты"
    if ! command -v python3 >/dev/null 2>&1; then
        echo "Ошибка: нужен python3 для tools/physcollide.py" >&2
        exit 1
    fi
    python3 "$ROOT/tools/physcollide.py" "$ROOT/map/rp_nordgrad_summer_lit.bsp" \
        -m "$ROOT/map/materials" -o "$ROOT/map/rp_nordgrad_summer.bsp"
    BSP_SRC="$ROOT/map/rp_nordgrad_summer.bsp"
fi

echo "==> Карта rp_nordgrad_summer.bsp"
cp "$BSP_SRC" "$DEST/maps/rp_nordgrad_summer.bsp"

echo ""
echo "Готово. Запуск сервера, например:"
echo "  ./srcds_run -game garrysmod +map rp_nordgrad_summer +gamemode darkrp +hostport 27015"
echo "Не забудьте: контент CS:S для оружия DarkRP и строку  gmod_language \"ru\"  в server.cfg"
