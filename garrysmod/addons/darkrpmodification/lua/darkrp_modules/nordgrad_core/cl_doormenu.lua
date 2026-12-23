--[[---------------------------------------------------------------------------
Nordgrad RP: кастомное меню двери
1) Информационная плашка при взгляде на дверь (хук HUDDrawDoorData
   подавляет стандартную надпись DarkRP по центру экрана).
2) Окно двери по F2 вместо стандартного меню ключей DarkRP:
   DarkRP.openKeysMenu заменяется на наше (том же месте вызывается
   сервером при нажатии F2 у двери). Действия — те же консольные
   команды DarkRP: toggleown, ao, ro, title, toggleownable,
   togglegroupownable, toggleteamownable.
---------------------------------------------------------------------------]]

surface.CreateFont("NordgradDoorTitle", {
    font = "Roboto", size = 22, weight = 800, antialias = true, extended = true,
})
surface.CreateFont("NordgradDoorText", {
    font = "Roboto", size = 16, weight = 400, antialias = true, extended = true,
})
surface.CreateFont("NordgradDoorBold", {
    font = "Roboto", size = 16, weight = 700, antialias = true, extended = true,
})

local COLORS = {
    bg = Color(18, 23, 33, 235),
    panel = Color(27, 34, 48, 255),
    border = Color(58, 74, 99, 255),
    text = Color(232, 238, 245, 255),
    textDim = Color(160, 175, 196, 255),
    accent = Color(84, 170, 255, 255),
    accentDark = Color(36, 84, 140, 255),
    money = Color(255, 196, 84, 255),
    good = Color(96, 210, 130, 255),
    warn = Color(255, 180, 84, 255),
    bad = Color(240, 110, 110, 255),
}

local function doorTypeName(ent)
    return ent:IsVehicle() and "Транспорт" or "Дверь"
end

local function doorPrice(ent)
    if ent:IsVehicle() then
        return GAMEMODE.Config.vehiclecost or 40
    end
    return GAMEMODE.Config.doorcost or 30
end

local function canBuyDoor(ent, ply)
    local owned = ent:isKeysOwned()
    local blocked = ent:getKeysNonOwnable()
    local group = ent:getKeysDoorGroup()
    local teams = ent:getKeysDoorTeams()

    local freeBuy = not owned and not blocked and not group and not teams
    local allowedBuy = not ent:isKeysOwnedBy(ply) and ent:isKeysAllowedToOwn(ply)

    return freeBuy or allowedBuy
end

local function doorStatusText(ent, ply)
    local blocked = ent:getKeysNonOwnable()
    local group = ent:getKeysDoorGroup()
    local teams = ent:getKeysDoorTeams()

    if ent:isKeysOwned() then
        local owner = ent:getDoorOwner()
        local text = "Владелец: " .. (IsValid(owner) and owner:Nick() or "?")

        local coOwners = ent:getKeysCoOwners() or {}
        local coCount = table.Count(coOwners)
        if coCount > 0 then
            text = text .. "  •  совладельцев: " .. coCount
        end

        return text, ent:isKeysOwnedBy(ply) and COLORS.good or COLORS.text
    end

    if group then
        return "Доступ: группа «" .. group .. "»", COLORS.accent
    end

    if teams then
        local names = {}
        for teamId, allowed in pairs(teams) do
            if allowed and RPExtraTeams[teamId] then
                table.insert(names, RPExtraTeams[teamId].name)
            end
        end
        return "Доступ: " .. table.concat(names, ", "), COLORS.accent
    end

    if blocked then
        return "Покупка запрещена", COLORS.bad
    end

    return "Свободна", COLORS.warn
end

--[][][][][][][][][][][][][][][][][][][][]
-- Информационная плашка при взгляде на дверь
--[][][][][][][][][][][][][][][][][][][][]

hook.Add("HUDDrawDoorData", "NordgradDoorInfo", function(ent)
    local ply = LocalPlayer()
    if not IsValid(ply) or ply:InVehicle() and not ply:GetAllowWeaponsInVehicle() then return end

    -- Транспорт оставляем стандартному отображению DarkRP
    if ent:IsVehicle() then return end

    local trace = ply:GetEyeTrace()
    if trace.HitPos:DistToSqr(ply:EyePos()) > 62500 then
        -- Далеко: нашу плашку не рисуем, стандартную тоже подавляем
        return true
    end

    local title = ent:getKeysTitle() or doorTypeName(ent)
    local status, statusColor = doorStatusText(ent, ply)

    local hint = nil

    if ent:isKeysOwnedBy(ply) then
        hint = "F2 — меню двери (продать, совладельцы, название)"
    elseif canBuyDoor(ent, ply) then
        hint = "F2 — купить за " .. DarkRP.formatMoney(doorPrice(ent))
    elseif ent:getKeysDoorGroup() or ent:getKeysDoorTeams() then
        hint = "F2 — меню двери"
    end

    local lines = {
        {text = title, font = "NordgradDoorTitle", color = COLORS.text},
        {text = status, font = "NordgradDoorText", color = statusColor},
    }

    if hint then
        table.insert(lines, {text = hint, font = "NordgradDoorBold", color = COLORS.accent})
    end

    local maxWidth = 0
    for _, line in ipairs(lines) do
        surface.SetFont(line.font)
        maxWidth = math.max(maxWidth, surface.GetTextSize(line.text))
    end

    local padX, padY, lineGap = 16, 12, 6
    local boxW = maxWidth + padX * 2
    local boxH = padY * 2
    for _, line in ipairs(lines) do
        surface.SetFont(line.font)
        local _, textH = surface.GetTextSize(line.text)
        boxH = boxH + textH + lineGap
    end
    boxH = boxH - lineGap

    local x = ScrW() / 2 - boxW / 2
    local y = ScrH() * 0.66

    draw.RoundedBox(10, x, y, boxW, boxH, COLORS.bg)
    surface.SetDrawColor(COLORS.accent)
    surface.DrawRect(x, y + 10, 4, boxH - 20)
    surface.SetDrawColor(COLORS.border)
    surface.DrawOutlinedRect(x, y, boxW, boxH)

    local cy = y + padY
    for _, line in ipairs(lines) do
        draw.SimpleText(line.text, line.font, x + padX, cy, line.color)
        surface.SetFont(line.font)
        local _, textH = surface.GetTextSize(line.text)
        cy = cy + textH + lineGap
    end

    -- Подавить стандартную надпись DarkRP по центру экрана
    return true
end)

--[][][][][][][][][][][][][][][][][][][][]
-- Окно двери по F2 (заменяет стандартное меню ключей)
--[][][][][][][][][][][][][][][][][][][][]

local doorFrame = nil

local function closeDoorMenu()
    if IsValid(doorFrame) then
        doorFrame:Remove()
    end
    doorFrame = nil
end

local function openDoorMenu(ent, doorSettingsAccess)
    local ply = LocalPlayer()
    if not IsValid(ent) then return end
    if IsValid(doorFrame) then return end

    doorFrame = vgui.Create("DFrame")
    local frame = doorFrame
    frame:SetTitle("")
    frame:SetDraggable(true)
    frame:SetDeleteOnClose(true)
    frame:ShowCloseButton(false)
    frame:MakePopup()
    frame:ParentToHUD()

    frame.Paint = function(self, w, h)
        draw.RoundedBox(10, 0, 0, w, h, COLORS.bg)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)
    end

    local width = 384
    frame:SetWide(width)
    frame:SetTall(120)

    frame.Think = function(self)
        local tr = ply:GetEyeTrace()
        local aimed = tr.Entity
        if not IsValid(aimed) or aimed ~= ent or
           tr.HitPos:DistToSqr(ply:EyePos()) > 40000 then
            closeDoorMenu()
        end
    end

    -- Шапка окна
    local header = frame:Add("DPanel")
    header:Dock(TOP)
    header:SetTall(76)
    header:SetPaintBackground(false)

    local titleText = ent:getKeysTitle() or doorTypeName(ent)
    local statusText, statusColor = doorStatusText(ent, ply)

    header.Paint = function(self, w, h)
        surface.SetDrawColor(COLORS.panel)
        draw.RoundedBoxEx(10, 0, 0, w, h, true, true, false, false)
        surface.SetDrawColor(COLORS.accent)
        surface.DrawRect(0, 0, 5, h)
        draw.SimpleText(titleText, "NordgradDoorTitle", 16, 10, COLORS.text)
        draw.SimpleText(statusText, "NordgradDoorText", 16, 40, statusColor)

        if canBuyDoor(ent, ply) then
            draw.SimpleText("Цена: " .. DarkRP.formatMoney(doorPrice(ent)), "NordgradDoorBold", w - 14, 12, COLORS.money, TEXT_ALIGN_RIGHT)
        end
    end

    local closeButton = frame:Add("DButton")
    closeButton:SetPos(width - 40, 14)
    closeButton:SetSize(28, 28)
    closeButton:SetText("X")
    closeButton:SetFont("NordgradDoorBold")
    closeButton:SetTextColor(COLORS.text)
    closeButton.Paint = function(self, w, h)
        draw.RoundedBox(6, 0, 0, w, h, self:IsHovered() and Color(190, 60, 60, 255) or COLORS.panel)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)
    end
    closeButton.DoClick = closeDoorMenu

    local yPos = 76
    local buttonCount = 0

    local function addButton(text, onClick, disabled, danger)
        buttonCount = buttonCount + 1

        local button = frame:Add("DButton")
        button:SetPos(12, yPos)
        button:SetSize(width - 24, 42)
        button:SetText("")
        button:SetDisabled(disabled or false)
        button.Paint = function(self, w, h)
            local bg = COLORS.panel
            if danger and self:IsHovered() then bg = Color(150, 52, 52, 255) end
            if not danger and self:IsHovered() then bg = COLORS.accentDark end
            if self:GetDisabled() then bg = Color(21, 27, 39, 255) end
            draw.RoundedBox(8, 0, 0, w, h, bg)
            surface.SetDrawColor(COLORS.border)
            surface.DrawOutlinedRect(0, 0, w, h)

            local color = self:GetDisabled() and COLORS.textDim or COLORS.text
            draw.SimpleText(self.ButtonText, "NordgradDoorBold", w / 2, h / 2, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        button.ButtonText = text
        button.DoClick = onClick

        yPos = yPos + 42 + 8
        return button
    end

    local function addSection(text)
        local label = frame:Add("DLabel")
        label:SetPos(14, yPos + 2)
        label:SetFont("NordgradDoorBold")
        label:SetTextColor(COLORS.accent)
        label:SetText(text)
        label:SizeToContents()
        yPos = yPos + 26
    end

    local iOwn = ent:isKeysOwnedBy(ply)

    if iOwn then
        addButton("Продать " .. string.lower(doorTypeName(ent)), function()
            RunConsoleCommand("darkrp", "toggleown")
            closeDoorMenu()
        end, false, true)

        addButton("Добавить совладельца", function()
            local menu = DermaMenu()
            menu.found = false

            for _, target in ipairs(player.GetAll()) do
                if not ent:isKeysOwnedBy(target) and not ent:isKeysAllowedToOwn(target) then
                    menu.found = true
                    local steamID = target:SteamID()
                    menu:AddOption(target:Nick(), function()
                        RunConsoleCommand("darkrp", "ao", steamID)
                    end)
                end
            end

            if not menu.found then
                menu:AddOption("Нет доступных игроков", function() end)
            end

            menu:Open()
        end)

        local removeDisabled = not ent:isMasterOwner(ply)

        addButton("Убрать совладельца", function()
            local menu = DermaMenu()
            menu.found = false

            for _, target in ipairs(player.GetAll()) do
                if (ent:isKeysOwnedBy(target) and not ent:isMasterOwner(target)) or ent:isKeysAllowedToOwn(target) then
                    menu.found = true
                    local steamID = target:SteamID()
                    menu:AddOption(target:Nick(), function()
                        RunConsoleCommand("darkrp", "ro", steamID)
                    end)
                end
            end

            if not menu.found then
                menu:AddOption("Нет доступных игроков", function() end)
            end

            menu:Open()
        end, removeDisabled)
    end

    if canBuyDoor(ent, ply) then
        addButton("Купить за " .. DarkRP.formatMoney(doorPrice(ent)), function()
            RunConsoleCommand("darkrp", "toggleown")
            closeDoorMenu()
        end)
    end

    if iOwn or doorSettingsAccess then
        addButton("Сменить название", function()
            Derma_StringRequest("Название двери",
                "Введите название (пусто — убрать)",
                ent:getKeysTitle() or "",
                function(text)
                    RunConsoleCommand("darkrp", "title", text)
                    closeDoorMenu()
                end,
                function() end,
                "OK", "Отмена")
        end)
    end

    if doorSettingsAccess then
        addSection("Настройки (админ)")

        local ownableText = ent:getKeysNonOwnable() and "Разрешить покупку" or "Запретить покупку"
        addButton(ownableText, function()
            RunConsoleCommand("darkrp", "toggleownable")
            closeDoorMenu()
        end)

        addButton("Группа двери...", function()
            local menu = DermaMenu()

            menu:AddOption("Без группы", function()
                RunConsoleCommand("darkrp", "togglegroupownable")
                closeDoorMenu()
            end)

            for groupName in pairs(RPExtraTeamDoors or {}) do
                local captured = groupName
                menu:AddOption(captured, function()
                    RunConsoleCommand("darkrp", "togglegroupownable", captured)
                    closeDoorMenu()
                end)
            end

            menu:Open()
        end)

        addButton("Профессии двери...", function()
            local menu = DermaMenu()
            local addMenu = menu:AddSubMenu("Добавить профессию")
            local removeMenu = menu:AddSubMenu("Убрать профессию")

            local doorTeams = ent:getKeysDoorTeams()

            for teamId, job in pairs(RPExtraTeams) do
                local captured = teamId
                if not doorTeams or not doorTeams[teamId] then
                    addMenu:AddOption(job.name, function()
                        RunConsoleCommand("darkrp", "toggleteamownable", captured)
                        closeDoorMenu()
                    end)
                else
                    removeMenu:AddOption(job.name, function()
                        RunConsoleCommand("darkrp", "toggleteamownable", captured)
                        closeDoorMenu()
                    end)
                end
            end

            menu:Open()
        end)
    end

    if buttonCount == 0 then
        local label = frame:Add("DLabel")
        label:SetPos(14, yPos + 4)
        label:SetWide(width - 28)
        label:SetFont("NordgradDoorText")
        label:SetTextColor(COLORS.textDim)
        label:SetWrap(true)
        label:SetText("Нет доступных действий для этой двери.")
        label:SizeToContentsY()
        yPos = yPos + label:GetTall() + 10
        buttonCount = 1
    end

    local hint = frame:Add("DLabel")
    hint:SetPos(14, yPos + 2)
    hint:SetWide(width - 28)
    hint:SetFont("NordgradDoorText")
    hint:SetTextColor(COLORS.textDim)
    hint:SetText("F2 — это меню  •  E — открыть/закрыть дверь")
    yPos = yPos + 24

    frame:SetTall(yPos + 10)
    frame:Center()

    hook.Call("onKeysMenuOpened", nil, ent, frame)
end

-- Замена стандартного открытия меню ключей (вызывается сервером по F2)
DarkRP.openKeysMenu = function()
    local ply = LocalPlayer()
    local trace = ply:GetEyeTrace()
    local ent = trace.Entity

    if not IsValid(ent) or not ent:isKeysOwnable() then return end
    if trace.HitPos:DistToSqr(ply:EyePos()) > 40000 then return end

    if CAMI and CAMI.PlayerHasAccess then
        CAMI.PlayerHasAccess(ply, "DarkRP_ChangeDoorSettings", function(hasAccess)
            openDoorMenu(ent, hasAccess)
        end)
    else
        openDoorMenu(ent, ply:IsAdmin())
    end
end

-- F3 (ShowTeam) в DarkRP тоже открывает это меню: перенаправляем и его
timer.Simple(0, function()
    local gamemodeTable = GAMEMODE or GM
    if gamemodeTable then
        gamemodeTable.ShowTeam = DarkRP.openKeysMenu
    end
end)
