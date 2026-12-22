--[[---------------------------------------------------------------------------
Nordgrad RP: групповые чаты (/g)
Стандартные групповые чаты DarkRP отключены (см. disabled_defaults),
здесь созданы собственные для профессий сервера.
---------------------------------------------------------------------------]]

-- Силовики и координация: полиция, начальник, мэр и диспетчер 112
GAMEMODE:AddGroupChat(TEAM_POLICE, TEAM_DETECTIVE, TEAM_TRAFFIC, TEAM_CHIEF, TEAM_MAYOR, TEAM_DISPATCHER)

-- Медики
GAMEMODE:AddGroupChat(TEAM_MEDIC, TEAM_SURGEON, TEAM_PARAMEDIC)

-- Спасатели МЧС
GAMEMODE:AddGroupChat(TEAM_RESCUE, TEAM_FIREFIGHTER)

-- Преступный синдикат
GAMEMODE:AddGroupChat(TEAM_MOBBOSS, TEAM_CRIMINAL, TEAM_ROBBER, TEAM_LOCKPICKER)

-- Мэрия
GAMEMODE:AddGroupChat(TEAM_MAYOR, TEAM_DEPUTY, TEAM_SECRETARY)
