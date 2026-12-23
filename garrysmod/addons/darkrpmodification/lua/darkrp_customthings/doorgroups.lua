--[[---------------------------------------------------------------------------
Nordgrad RP: группы дверей
Названия групп должны точно совпадать со свойством DarkRPDoorGroup
на дверях карты rp_nordgrad_summer (см. tools/mapgen/build.py).
---------------------------------------------------------------------------]]

DarkRP.createEntityGroup("Полиция",
    TEAM_POLICE, TEAM_DETECTIVE, TEAM_TRAFFIC, TEAM_CHIEF)

DarkRP.createEntityGroup("Мэрия",
    TEAM_MAYOR, TEAM_DEPUTY)

DarkRP.createEntityGroup("Больница",
    TEAM_MEDIC, TEAM_SURGEON, TEAM_PARAMEDIC)

DarkRP.createEntityGroup("МЧС",
    TEAM_RESCUE, TEAM_FIREFIGHTER)

DarkRP.createEntityGroup("Банк",
    TEAM_BANKER, TEAM_SECURITY)

DarkRP.createEntityGroup("Диспетчерская",
    TEAM_DISPATCHER)
