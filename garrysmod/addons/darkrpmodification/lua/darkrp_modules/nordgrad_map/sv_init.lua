--[[---------------------------------------------------------------------------
Nordgrad RP: загрузка данных карты rp_nordgrad_summer
Данные (пропы, тюрьма, точки возрождения профессий, позиция пульта 112)
сгенерированы tools/mapgen/build.py в sv_mapdata.lua и лежат в глобальной
таблице NordgradMapData. Этот файл только применяет их в игре.
---------------------------------------------------------------------------]]

--[][][][][][][][][][][][][][][][][][][][]
-- Пропы интерьера и пульт диспетчера
--[][][][][][][][][][][][][][][][][][][][]

hook.Add("InitPostEntity", "NordgradMapProps", function()
    if not NordgradMapData then return end
    if game.GetMap() ~= NordgradMapData.map then return end

    for _, propData in ipairs(NordgradMapData.props or {}) do
        local ent = ents.Create("prop_physics")
        if not IsValid(ent) then ent = nil end

        if ent then
        ent:SetModel(propData[1])
        ent:SetPos(propData[2])
        ent:SetAngles(Angle(0, propData[3] or 0, 0))
        ent:Spawn()
        ent:Activate()

        -- Пропы интерьера — часть мира: физика выключена, группа
        -- коллизий WORLD, чтобы их нельзя было утащить физганом.
        ent:SetCollisionGroup(COLLISION_GROUP_WORLD)

        local phys = ent:GetPhysicsObject()
        if IsValid(phys) then
            phys:EnableMotion(false)
            phys:Sleep()
        end
        end
    end

    -- Пульт диспетчера 112 на столе в помещении службы
    if NordgradMapData.console then
        local console = ents.Create("nordgrad_dispatch_console")
        if IsValid(console) then
            console:SetPos(NordgradMapData.console.pos)
            console:SetAngles(NordgradMapData.console.ang)
            console:Spawn()
            console:Activate()
        end
    end
end)

--[][][][][][][][][][][][][][][][][][][][]
-- Тюрьма и точки возрождения профессий (база данных DarkRP)
--[][][][][][][][][][][][][][][][][][][][]

hook.Add("DarkRPDBInitialized", "NordgradMapPositions", function()
    if not NordgradMapData then return end
    if game.GetMap() ~= NordgradMapData.map then return end

    -- Соответствие групп точек из карты профессиям сервера.
    -- Одна группа карты может обслуживать несколько профессий.
    local spawnGroups = {
        police = {TEAM_POLICE, TEAM_DETECTIVE, TEAM_TRAFFIC, TEAM_CHIEF},
        mayor = {TEAM_MAYOR, TEAM_DEPUTY, TEAM_SECRETARY, TEAM_JUDGE, TEAM_LAWYER},
        medic = {TEAM_MEDIC, TEAM_SURGEON, TEAM_PARAMEDIC},
        rescue = {TEAM_RESCUE, TEAM_FIREFIGHTER},
        dispatcher = {TEAM_DISPATCHER},
        bank = {TEAM_BANKER, TEAM_SECURITY},
        gundealer = {TEAM_GUNDEALER},
        cafe = {TEAM_CAFE},
        shop = {TEAM_SHOPKEEPER, TEAM_WAREHOUSE},
        criminal = {TEAM_CRIMINAL, TEAM_ROBBER, TEAM_LOCKPICKER, TEAM_MOBBOSS},
        citizen = {TEAM_CITIZEN, TEAM_STUDENT, TEAM_BUILDER, TEAM_JOURNALIST},
        hobo = {TEAM_HOBO},
    }

    -- Позиции тюрьмы: добавляем только если в базе ещё нет ни одной
    if NordgradMapData.jail and DarkRP.jailPosCount() == 0 then
        for _, pos in ipairs(NordgradMapData.jail) do
            DarkRP.addJailPos(pos)
        end
    end

    -- Точки возрождения профессий: добавляем только если их ещё нет
    for group, teams in pairs(spawnGroups) do
        local positions = NordgradMapData.spawns and NordgradMapData.spawns[group]

        if positions then
            for _, team in ipairs(teams) do
                if team and team >= 1 then
                    local existing = DarkRP.retrieveTeamSpawnPos(team)
                    if not existing or #existing == 0 then
                        for _, pos in ipairs(positions) do
                            DarkRP.addTeamSpawnPos(team, pos)
                        end
                    end
                end
            end
        end
    end
end)
