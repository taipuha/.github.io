--[[---------------------------------------------------------------------------
Nordgrad RP: кастомное меню администратора (в стиле ULX)
Открывается: /adminmenu, консоль nordgrad_adminmenu, вкладка "Админ" в F4,
команда ULX "!nordadmin" / "ulx nordadmin" (если установлен ULX).

Панель полностью клиентская: действия отправляются серверу сообщением
NordgradAdminAction, сервер проверяет права (IsAdmin/IsSuperAdmin)
и выполняет действие (см. sv_ulxmenu.lua). Работает и без ULX;
если ULX установлен, кик/бан выполняются его командами, а кнопка
"Стандартное меню ULX" открывает привычный XGUI.
---------------------------------------------------------------------------]]

surface.CreateFont("NordgradAdminTitle", {
    font = "Roboto", size = 24, weight = 800, antialias = true, extended = true,
})
surface.CreateFont("NordgradAdminLabel", {
    font = "Roboto", size = 16, weight = 400, antialias = true, extended = true,
})
surface.CreateFont("NordgradAdminBold", {
    font = "Roboto", size = 16, weight = 700, antialias = true, extended = true,
})

local COLORS = {
    bg = Color(18, 23, 33, 248),
    panel = Color(27, 34, 48, 255),
    panelDark = Color(21, 27, 39, 255),
    border = Color(58, 74, 99, 255),
    text = Color(232, 238, 245, 255),
    textDim = Color(160, 175, 196, 255),
    accent = Color(84, 170, 255, 255),
    accentDark = Color(36, 84, 140, 255),
    danger = Color(190, 60, 60, 255),
}

NordgradAdminUI = NordgradAdminUI or {}

local adminFrame = nil

local function adminNotify(text)
    chat.AddText(COLORS.accent, "[Админ] ", COLORS.text, text)
end

local function sendAction(action, targetUserID, num, str)
    net.Start("NordgradAdminAction")
    net.WriteString(action)
    net.WriteInt(targetUserID or 0, 32)
    net.WriteFloat(num or 0)
    net.WriteString(str or "")
    net.SendToServer()
end

function NordgradAdminUI.Open()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    if not ply:IsAdmin() then
        adminNotify("Доступ запрещён: нужны права администратора.")
        return
    end

    if IsValid(adminFrame) then
        adminFrame:SetVisible(true)
        adminFrame:MakePopup()
        return
    end

    local selectedUserID = nil
    local selectedNick = nil

    adminFrame = vgui.Create("DFrame")
    local frame = adminFrame
    frame:SetTitle("")
    frame:SetDraggable(true)
    frame:SetDeleteOnClose(true)
    frame:ShowCloseButton(false)

    local width = math.min(ScrW() * 0.94, 1040)
    local height = math.min(ScrH() * 0.9, 600)
    frame:SetSize(width, height)
    frame:Center()
    frame:MakePopup()
    frame:ParentToHUD()

    frame.Paint = function(self, w, h)
        draw.RoundedBox(10, 0, 0, w, h, COLORS.bg)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)

        surface.SetDrawColor(COLORS.panelDark)
        surface.DrawRect(0, 0, w, 56)
        surface.SetDrawColor(COLORS.border)
        surface.DrawRect(0, 56, w, 1)

        draw.SimpleText("NORDGRAD — МЕНЮ АДМИНИСТРАТОРА", "NordgradAdminTitle", 18, 28, COLORS.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText("права: " .. ply:GetUserGroup(), "NordgradAdminLabel", 470, 28, COLORS.textDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    local closeButton = frame:Add("DButton")
    closeButton:SetPos(width - 52, 9)
    closeButton:SetSize(38, 38)
    closeButton:SetText("X")
    closeButton:SetFont("NordgradAdminBold")
    closeButton:SetTextColor(COLORS.text)
    closeButton.Paint = function(self, w, h)
        draw.RoundedBox(6, 0, 0, w, h, self:IsHovered() and COLORS.danger or COLORS.panel)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)
    end
    closeButton.DoClick = function()
        frame:Remove()
        adminFrame = nil
    end

    -- Левая часть: поиск и список игроков ----------------------------------

    local leftPanel = frame:Add("DPanel")
    leftPanel:Dock(LEFT)
    leftPanel:DockMargin(12, 66, 0, 12)
    leftPanel:SetWide(440)
    leftPanel:SetPaintBackground(false)

    local search = leftPanel:Add("DTextEntry")
    search:Dock(TOP)
    search:SetTall(34)
    search:DockMargin(0, 0, 0, 8)
    search:SetPlaceholderText("Поиск игрока по нику или SteamID...")
    search:SetFont("NordgradAdminLabel")

    local playerList = leftPanel:Add("DListView")
    playerList:Dock(FILL)
    playerList:AddColumn("Игрок")
    playerList:AddColumn("Группа")
    playerList:AddColumn("Профессия")
    playerList:AddColumn("Пинг")

    playerList.OnRowSelected = function(self, lineIndex)
        local line = self:GetLine(lineIndex)
        if line then
            selectedUserID = line.NordUserID
            selectedNick = line.NordNick
        end
    end

    local function refreshPlayers()
        local filter = string.lower(search:GetValue() or "")
        playerList:Clear()

        for _, target in ipairs(player.GetAll()) do
            local nickLower = string.lower(target:Nick())
            local steamLower = string.lower(target:SteamID())

            if filter == "" or string.find(nickLower, filter, 1, true) or string.find(steamLower, filter, 1, true) then
                local job = RPExtraTeams[target:Team()]
                local line = playerList:AddLine(
                    target:Nick(),
                    target:GetUserGroup(),
                    job and job.name or "—",
                    tostring(target:Ping())
                )
                line.NordUserID = target:UserID()
                line.NordNick = target:Nick()
            end
        end
    end

    search.OnValueChange = refreshPlayers
    refreshPlayers()

    local refreshButton = leftPanel:Add("DButton")
    refreshButton:Dock(BOTTOM)
    refreshButton:DockMargin(0, 8, 0, 0)
    refreshButton:SetTall(36)
    refreshButton:SetText("")
    refreshButton.Paint = function(self, w, h)
        draw.RoundedBox(6, 0, 0, w, h, self:IsHovered() and COLORS.accentDark or COLORS.panel)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)
        draw.SimpleText("Обновить список", "NordgradAdminBold", w / 2, h / 2, COLORS.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    refreshButton.DoClick = refreshPlayers

    -- Правая часть: действия ------------------------------------------------

    local actionsPanel = frame:Add("DPanel")
    actionsPanel:Dock(FILL)
    actionsPanel:DockMargin(14, 66, 12, 12)
    actionsPanel:SetPaintBackground(false)

    local selectedLabel = actionsPanel:Add("DLabel")
    selectedLabel:Dock(TOP)
    selectedLabel:SetTall(26)
    selectedLabel:SetFont("NordgradAdminBold")
    selectedLabel:SetTextColor(COLORS.accent)
    selectedLabel:SetText("Выберите игрока слева")

    frame.Think = function()
        if selectedNick then
            selectedLabel:SetText("Выбран: " .. selectedNick)
        end
    end

    local function needTarget()
        if not selectedUserID then
            adminNotify("Сначала выберите игрока в списке.")
            return false
        end
        if not player.GetByID(selectedUserID) then
            adminNotify("Выбранный игрок вышел с сервера.")
            return false
        end
        return true
    end

    local function addActionButton(text, onClick, danger, disabled)
        local button = actionsPanel:Add("DButton")
        button:Dock(TOP)
        button:DockMargin(0, 0, 0, 6)
        button:SetTall(40)
        button:SetText("")
        button:SetDisabled(disabled or false)
        button.Paint = function(self, w, h)
            local bg = COLORS.panel
            if danger and self:IsHovered() then bg = COLORS.danger end
            if not danger and self:IsHovered() then bg = COLORS.accentDark end
            if self:GetDisabled() then bg = COLORS.panelDark end
            draw.RoundedBox(8, 0, 0, w, h, bg)
            surface.SetDrawColor(COLORS.border)
            surface.DrawOutlinedRect(0, 0, w, h)

            local color = self:GetDisabled() and COLORS.textDim or COLORS.text
            draw.SimpleText(self.ButtonText, "NordgradAdminBold", 14, h / 2, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        button.ButtonText = text
        button.DoClick = onClick
        return button
    end

    local function addSection(text)
        local label = actionsPanel:Add("DLabel")
        label:Dock(TOP)
        label:DockMargin(0, 8, 0, 4)
        label:SetTall(22)
        label:SetFont("NordgradAdminBold")
        label:SetTextColor(COLORS.accent)
        label:SetText(text)
    end

    addSection("Игрок")

    addActionButton("Перейти к игроку", function()
        if needTarget() then sendAction("goto", selectedUserID) end
    end)

    addActionButton("Притащить к себе", function()
        if needTarget() then sendAction("bring", selectedUserID) end
    end)

    addActionButton("Заморозить / Разморозить", function()
        if needTarget() then sendAction("freeze", selectedUserID) end
    end)

    addSection("Наказания и помощь")

    addActionButton("Кикнуть игрока", function()
        if not needTarget() then return end

        Derma_StringRequest("Кик игрока", "Причина кика:", "Нарушение правил", function(reason)
            sendAction("kick", selectedUserID, 0, reason)
        end, function() end, "Кикнуть", "Отмена")
    end, true)

    addActionButton("Забанить игрока", function()
        if not needTarget() then return end

        Derma_StringRequest("Бан: длительность", "Минут (0 = навсегда):", "60", function(minutesText)
            local minutes = tonumber(minutesText)
            if not minutes then
                adminNotify("Длительность должна быть числом.")
                return
            end

            Derma_StringRequest("Бан: причина", "Причина бана:", "Нарушение правил", function(reason)
                sendAction("ban", selectedUserID, minutes, reason)
            end, function() end, "Забанить", "Отмена")
        end, function() end, "Далее", "Отмена")
    end, true)

    addActionButton("Разбанить по SteamID", function()
        Derma_StringRequest("Разбан", "SteamID игрока (STEAM_0:...):", "", function(steamID)
            if steamID == "" then return end
            sendAction("unban", 0, 0, steamID)
        end, function() end, "Разбанить", "Отмена")
    end)

    addActionButton("Пощёчина (10 урона)", function()
        if needTarget() then sendAction("slap", selectedUserID, 10) end
    end)

    addSection("Состояние игрока")

    addActionButton("Лечить полностью", function()
        if needTarget() then sendAction("heal", selectedUserID) end
    end)

    addActionButton("Режим бога (вкл/выкл)", function()
        if needTarget() then sendAction("god", selectedUserID) end
    end)

    addActionButton("Снять наручники", function()
        if needTarget() then sendAction("uncuff", selectedUserID) end
    end)

    addActionButton("Освободить из тюрьмы", function()
        if needTarget() then sendAction("unarrest", selectedUserID) end
    end)

    addActionButton("Реанимировать дефибриллятором", function()
        if needTarget() then sendAction("revive", selectedUserID) end
    end)

    addSection("Сервер")

    addActionButton("Стандартное меню ULX (!menu)", function()
        if ulx then
            RunConsoleCommand("ulx", "menu")
        else
            adminNotify("ULX не установлен на сервере.")
        end
    end)

    local isSuper = ply:IsSuperAdmin()
    addActionButton("Перезапустить карту", function()
        Derma_Query("Перезапустить карту rp_nordgrad_summer? Все игроки будут переподключены.",
            "Подтверждение",
            "Перезапустить", function()
                sendAction("restartmap", 0)
            end,
            "Отмена", function() end)
    end, true, not isSuper)

    if not isSuper then
        local note = actionsPanel:Add("DLabel")
        note:Dock(TOP)
        note:SetTall(20)
        note:SetFont("NordgradAdminLabel")
        note:SetTextColor(COLORS.textDim)
        note:SetText("Перезапуск карты доступен только суперадминистратору.")
    end
end

concommand.Add("nordgrad_adminmenu", function()
    NordgradAdminUI.Open()
end)

net.Receive("NordgradOpenAdminMenu", function()
    NordgradAdminUI.Open()
end)
