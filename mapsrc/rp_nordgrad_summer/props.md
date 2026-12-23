# Пропы карты rp_nordgrad_summer

Все декоративные пропы — **штатные модели Half-Life 2** (базовый контент
Garry's Mod), своих моделей нет. Пути проверены по фактическому списку
файлов генератора карты (`tools/mapgen/build.py` → `sv_mapdata.lua`):
модель выдумываться не может — несуществующий путь дал бы ошибку загрузки
модели на сервере.

## Как размещаются

Пропы **не зашиты в BSP**, а создаются серверным Lua
(`nordgrad_map`, данные — `sv_mapdata.lua`): каждый проп спавнится,
замораживается (`physenv` freeze) и получает `COLLISION_GROUP_WORLD`,
то есть ведёт себя как часть интерьера и не летает по карте.
Движущихся/анимированных пропов на карте нет — `prop_dynamic` и
физика пропам не нужны. Единственная интерактивная сущность интерьера —
пульт диспетчера 112 (`models/props_lab/monitor01a.mdl`, заморожен,
свой Lua-код).

## Список моделей

Полные пути (префикс `models/`, суффикс `.mdl`) и число экземпляров на карте:

| Модель | Кол-во | Где используется |
|---|---|---|
| `models/props_c17/furniturechair001a.mdl` | 27 | квартиры, кафе, частные дома |
| `models/props_c17/furniturebed001a.mdl` | 16 | квартиры, частные дома |
| `models/props_c17/furnituretable002a.mdl` | 15 | квартиры, кафе, книжный, склад |
| `models/props_c17/chair_office01a.mdl` | 15 | мэрия, полиция, больница, редакция, суд |
| `models/props_c17/furniturestove001a.mdl` | 12 | квартиры, частные дома |
| `models/props_c17/bench01a.mdl` | 11 | улица, парк, площадь |
| `models/props_c17/furniturecouch001a.mdl` | 10 | квартиры, склад (угол) |
| `models/props_borealis/bluebarrel001.mdl` | 10 | дворы, склад, коммунальный участок |
| `models/props_trainstation/bench_indoor001a.mdl` | 9 | приёмные и залы ожидания |
| `models/props_c17/furniturefridge001a.mdl` | 8 | квартиры, частные дома |
| `models/props_wasteland/prison_toilet01.mdl` | 4 | камеры полиции |
| `models/props_lab/filecabinet02.mdl` | 4 | полиция, мэрия, редакция |
| `models/props_junk/trashdumpster01a.mdl` | 4 | дворы, задние переулки |
| `models/props_interiors/furniture_cabinetdrawer01a.mdl` | 4 | больница, частные дома |
| `models/props_c17/lockers001a.mdl` | 4 | полиция, МЧС (зал оборудования) |
| `models/props_lab/monitor01a.mdl` | 3 | пульт 112, полиция, мэрия |
| `models/props_c17/furnituretable001a.mdl` | 3 | частные дома |
| `models/props_c17/chair_stool01a.mdl` | 3 | кафе, мастерские |
| `models/props_junk/wood_pallet001a.mdl` | 2 | склад, коммунальный участок |
| `models/props_junk/wood_crate001a.mdl` | 2 | склад (поверх браш-ящиков) |
| `models/props_junk/trashbin01a.mdl` | 2 | улица, дворы |
| `models/props_lab/citizenradio.mdl` | 1 | диспетчерская 112 |
| `models/props_junk/wood_crate002a.mdl` | 1 | склад |
| `models/props_junk/pushcart01a.mdl` | 1 | рынок |
| `models/props_interiors/vendingmachinesoda01a.mdl` | 1 | торговая улица |
| `models/props_c17/computer01_keyboard.mdl` | 1 | диспетчерская 112 |

Деревья, кусты, заборы, грядки, теплица и мебель из ящиков сделаны
брашами генератора (не моделями) — они видны в VMF как геометрия.

## Проверка

- `grep -o 'models/[^"]*\.mdl' sv_mapdata.lua | sort -u` — список выше
  совпадает с фактически генерируемым.
- В Hammer модели открываются через Model Browser по тем же путям
  (префикс в браузере без `models/`, напр. `props_c17/furniturechair001a`).
