--[[---------------------------------------------------------------------------
Nordgrad RP: кастомное меню F4
Полностью своё окно вместо стандартного DarkRP F4: профессии с описанием
и зарплатой, предметы, оружие, боеприпасы, вкладка сервера (правила,
донат, игроки онлайн) и вкладка администратора.

Покупки выполняются теми же консольными командами, что и стандартное
меню DarkRP ("darkrp <job>", "DarkRP buydruglab", "DarkRP buyshipment",
"DarkRP buy ...", "DarkRP buyammo ..."), поэтому серверная логика,
проверки цен и прав остаются встроенными в DarkRP.

Стандартное меню не отключено: в подвале нашего меню есть кнопка
"Классическое меню", открывающая DarkRP.openF4Menu().
---------------------------------------------------------------------------]]

surface.CreateFont("NordgradTitle", {
    font = "Roboto", size = 26, weight = 800, antialias = true, extended = true,
})
surface.CreateFont("NordgradLabel", {
    font = "Roboto", size = 17, weight = 400, antialias = true, extended = true,
})
surface.CreateFont("NordgradLabelBold", {
    font = "Roboto", size = 17, weight = 700, antialias = true, extended = true,
})
surface.CreateFont("NordgradSmall", {
    font = "Roboto", size = 14, weight = 400, antialias = true, extended = true,
})
surface.CreateFont("NordgradSmallBold", {
    font = "Roboto", size = 14, weight = 700, antialias = true, extended = true,
})

local COLORS = {
    bg = Color(18, 23, 33, 245),
    panel = Color(27, 34, 48, 255),
    panelDark = Color(21, 27, 39, 255),
    border = Color(58, 74, 99, 255),
    text = Color(232, 238, 245, 255),
    textDim = Color(160, 175, 196, 255),
    accent = Color(84, 170, 255, 255),
    accentDark = Color(36, 84, 140, 255),
    money = Color(255, 196, 84, 255),
    good = Color(96, 210, 130, 255),
    bad = Color(240, 110, 110, 255),
}

NordgradF4 = NordgradF4 or {}

local frame = nil
local currentTab = "jobs"

--[][][][][][][][][][][][][][][][][][][][]
-- Общие помощники
--[][][][][][][][][][][][][][][][][][][][]

local function notify(text, kind)
    DarkRP.notify(LocalPlayer(), kind or 1, 4, text)
end

local function sortedCategories(kind)
    local cats = {}

    for _, cat in ipairs(DarkRP.getCategories()[kind] or {}) do
        if cat.members and #cat.members > 0 then
            if not cat.canSee or cat.canSee(LocalPlayer()) then
                table.insert(cats, cat)
            end
        end
    end

    table.sort(cats, function(a, b)
        return (a.sortOrder or 100) < (b.sortOrder or 100)
    end)

    return cats
end

local function addHeader(scroll, text, color)
    local panel = scroll:Add("DPanel")
    panel:Dock(TOP)
    panel:SetTall(32)
    panel:DockMargin(0, 10, 0, 4)
    panel.Paint = function(self, w, h)
        surface.SetDrawColor(color or COLORS.accentDark)
        surface.DrawRect(0, 0, w, h)
        draw.SimpleText(text, "NordgradLabelBold", 10, h / 2, COLORS.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    return panel
end

local function addTextBlock(scroll, title, body, titleColor)
    local panel = scroll:Add("DPanel")
    panel:Dock(TOP)
    panel:DockMargin(6, 6, 6, 0)
    panel:SetPaintBackground(false)

    local y = 0

    if title then
        local titleLabel = panel:Add("DLabel")
        titleLabel:SetPos(0, y)
        titleLabel:SetFont("NordgradLabelBold")
        titleLabel:SetTextColor(titleColor or COLORS.accent)
        titleLabel:SetText(title)
        titleLabel:SizeToContents()
        y = y + titleLabel:GetTall() + 4
    end

    local bodyLabel = panel:Add("DLabel")
    bodyLabel:SetPos(0, y)
    bodyLabel:SetWide(560)
    bodyLabel:SetFont("NordgradLabel")
    bodyLabel:SetTextColor(COLORS.text)
    bodyLabel:SetWrap(true)
    bodyLabel:SetText(body)
    bodyLabel:SizeToContentsY()
    y = y + bodyLabel:GetTall()

    panel:SetTall(y)
    return panel
end

local function styleButton(button, hoverColor)
    button:SetText("")
    button.Paint = function(self, w, h)
        local col = self:IsHovered() and (hoverColor or COLORS.accentDark) or COLORS.panel
        if self:GetDisabled() then col = COLORS.panelDark end
        draw.RoundedBox(6, 0, 0, w, h, col)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)
    end
    return button
end

local function addActionButton(scroll, text, onClick, tall)
    local button = scroll:Add("DButton")
    button:Dock(TOP)
    button:DockMargin(6, 4, 6, 0)
    button:SetTall(tall or 40)
    styleButton(button)

    local label = button:Add("DLabel")
    label:SetText(text)
    label:SetFont("NordgradLabelBold")
    label:SetTextColor(COLORS.text)
    label:Dock(FILL)
    label:SetContentAlignment(5)
    label:SetMouseInputEnabled(false)

    button.DoClick = onClick
    return button
end

--[][][][][][][][][][][][][][][][][][][][]
-- Профессии
--[][][][][][][][][][][][][][][][][][][][]

local function jobAvailability(job)
    local ply = LocalPlayer()

    if ply:Team() == job.team then
        return false, "Это ваша текущая профессия"
    end

    if isnumber(job.NeedToChangeFrom) and ply:Team() ~= job.NeedToChangeFrom then
        local need = RPExtraTeams[job.NeedToChangeFrom]
        return false, "Сначала нужна профессия: " .. (need and need.name or "?")
    end

    if istable(job.NeedToChangeFrom) and not table.HasValue(job.NeedToChangeFrom, ply:Team()) then
        return false, "Недоступно с вашей текущей профессии"
    end

    if job.customCheck and not job.customCheck(ply) then
        local msg = isfunction(job.CustomCheckFailMsg) and job.CustomCheckFailMsg(ply, job) or
            job.CustomCheckFailMsg or "Недоступно"
        return false, msg
    end

    if job.admin == 1 and not ply:IsAdmin() then return false, "Только для администраторов" end
    if job.admin and job.admin > 1 and not ply:IsSuperAdmin() then return false, "Только для суперадминов" end

    local players = team.NumPlayers(job.team)
    if job.max and job.max ~= 0 then
        if job.max % 1 == 0 and players >= job.max then
            return false, "Все места заняты (" .. players .. "/" .. job.max .. ")"
        end
        if job.max % 1 ~= 0 and (players + 1) / math.max(player.GetCount(), 1) > job.max then
            return false, "Превышен лимит профессии"
        end
    end

    return true, ""
end

local function effectiveSalary(job)
    return math.floor((job.salary or 0) * Nordgrad.DonorMultiplier(LocalPlayer()))
end

local function chooseJob(job)
    local can, reason = jobAvailability(job)
    if not can then
        notify(reason)
        return
    end

    if (job.RequiresVote == nil and job.vote) or (job.RequiresVote and job.RequiresVote(LocalPlayer(), job.team)) then
        RunConsoleCommand("darkrp", "vote" .. job.command)
    else
        RunConsoleCommand("darkrp", job.command)
    end

    NordgradF4.Close()
end

local function buildJobsTab(parent)
    local searchText = ""
    local rebuildList = nil

    local search = parent:Add("DTextEntry")
    search:Dock(TOP)
    search:DockMargin(0, 0, 0, 8)
    search:SetTall(34)
    search:SetPlaceholderText("Поиск профессии по названию...")
    search:SetFont("NordgradLabel")
    search.OnValueChange = function(self)
        searchText = string.lower(self:GetValue() or "")
        rebuildList()
    end

    -- Панель описания профессии (справа)
    local details = parent:Add("DPanel")
    details:Dock(RIGHT)
    details:SetWide(330)
    details.Paint = function(self, w, h)
        draw.RoundedBox(8, 0, 0, w, h, COLORS.panelDark)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)
    end

    local dTitle = details:Add("DLabel")
    dTitle:Dock(TOP)
    dTitle:DockMargin(12, 12, 12, 0)
    dTitle:SetFont("NordgradTitle")
    dTitle:SetTextColor(COLORS.text)
    dTitle:SetText("Выберите профессию")

    local dSub = details:Add("DLabel")
    dSub:Dock(TOP)
    dSub:DockMargin(12, 2, 12, 0)
    dSub:SetFont("NordgradLabel")
    dSub:SetTextColor(COLORS.money)

    local dDescScroll = details:Add("DScrollPanel")
    dDescScroll:Dock(TOP)
    dDescScroll:SetTall(180)
    dDescScroll:DockMargin(12, 8, 12, 0)

    local dDesc = dDescScroll:Add("DLabel")
    dDesc:Dock(TOP)
    dDesc:SetWide(300)
    dDesc:SetFont("NordgradLabel")
    dDesc:SetTextColor(COLORS.text)
    dDesc:SetWrap(true)
    dDesc:SetText("Нажмите на карточку профессии слева. Двойной клик — сразу выбрать.")

    local dWeapons = details:Add("DLabel")
    dWeapons:Dock(TOP)
    dWeapons:DockMargin(12, 8, 12, 0)
    dWeapons:SetWide(306)
    dWeapons:SetFont("NordgradSmall")
    dWeapons:SetTextColor(COLORS.textDim)
    dWeapons:SetWrap(true)

    local dStatus = details:Add("DLabel")
    dStatus:Dock(TOP)
    dStatus:DockMargin(12, 8, 12, 0)
    dStatus:SetFont("NordgradLabelBold")
    dStatus:SetWrap(true)
    dStatus:SetWide(306)

    local takeButton = details:Add("DButton")
    takeButton:Dock(BOTTOM)
    takeButton:DockMargin(12, 0, 12, 12)
    takeButton:SetTall(46)
    styleButton(takeButton, COLORS.accentDark)
    takeButton:SetEnabled(false)

    local takeLabel = takeButton:Add("DLabel")
    takeLabel:Dock(FILL)
    takeLabel:SetContentAlignment(5)
    takeLabel:SetFont("NordgradLabelBold")
    takeLabel:SetTextColor(COLORS.text)
    takeLabel:SetText("Выбрать профессию")
    takeLabel:SetMouseInputEnabled(false)

    local selectedJob = nil
    local cards = {}

    local function refreshDetails(job)
        selectedJob = job

        for _, card in ipairs(cards) do
            card.SelectedJob = (card.Job == job)
        end

        if not job then
            takeButton:SetEnabled(false)
            return
        end

        dTitle:SetText(job.name or "")
        dSub:SetText("Зарплата: " .. DarkRP.formatMoney(effectiveSalary(job)) .. " / выплата")

        dDesc:SetText(job.description or "")
        dDesc:SizeToContentsY()

        local weaponsText = "Оружие: нет"
        if job.weapons and #job.weapons > 0 then
            weaponsText = "Оружие: " .. table.concat(job.weapons, ", ")
        end
        dWeapons:SetText(weaponsText)
        dWeapons:SizeToContentsY()

        local can, reason = jobAvailability(job)
        if can then
            dStatus:SetTextColor(COLORS.good)
            dStatus:SetText("Доступно")
        else
            dStatus:SetTextColor(COLORS.bad)
            dStatus:SetText(reason)
        end
        dStatus:SizeToContentsY()

        takeButton:SetEnabled(true)
        takeButton.DoClick = function()
            chooseJob(job)
        end
    end

    local listScroll = parent:Add("DScrollPanel")
    listScroll:Dock(FILL)
    listScroll:DockMargin(0, 0, 10, 0)

    local rebuildList
    function rebuildList()
        listScroll:Clear()
        cards = {}

        for _, cat in ipairs(sortedCategories("jobs")) do
            local catHasVisible = false
            local catPanel = nil

            for _, job in ipairs(cat.members) do
                local nameLower = string.lower(job.name or "")
                if searchText == "" or string.find(nameLower, searchText, 1, true) then
                    if not catHasVisible then
                        catHasVisible = true
                        catPanel = addHeader(listScroll, cat.name, cat.color or COLORS.accentDark)
                    end

                    local can = jobAvailability(job)

                    local card = listScroll:Add("DButton")
                    card:Dock(TOP)
                    card:DockMargin(0, 0, 0, 6)
                    card:SetTall(84)
                    card:SetText("")
                    card.Job = job
                    card.SelectedJob = false
                    card:SetDisabled(not can)

                    local model = istable(job.model) and job.model[1] or job.model
                    local icon = card:Add("SpawnIcon")
                    icon:SetPos(10, 10)
                    icon:SetSize(64, 64)
                    if model then icon:SetModel(model) end
                    icon:SetMouseInputEnabled(false)

                    card.Paint = function(self, w, h)
                        local bg = COLORS.panel
                        if self:IsHovered() then bg = Color(38, 50, 70, 255) end
                        if self.SelectedJob then bg = Color(32, 62, 96, 255) end
                        draw.RoundedBox(8, 0, 0, w, h, bg)

                        surface.SetDrawColor(self.Job.color or COLORS.accent)
                        surface.DrawRect(0, 0, 6, h)

                        if self.SelectedJob then
                            surface.SetDrawColor(COLORS.accent)
                            surface.DrawOutlinedRect(0, 0, w, h)
                        end

                        local dim = self:GetDisabled()
                        local nameColor = dim and COLORS.textDim or COLORS.text
                        draw.SimpleText(self.Job.name or "", "NordgradLabelBold", 86, 8, nameColor)

                        local players = team.NumPlayers(self.Job.team)
                        local maxText = "∞"
                        if self.Job.max and self.Job.max ~= 0 then
                            if self.Job.max % 1 == 0 then
                                maxText = tostring(self.Job.max)
                            else
                                maxText = math.floor(self.Job.max * 100) .. "%"
                            end
                        end

                        draw.SimpleText(DarkRP.formatMoney(effectiveSalary(self.Job)) .. "  •  занято " ..
                            players .. "/" .. maxText, "NordgradSmall", 86, 34, COLORS.money)

                        draw.SimpleText(self.Job.category or "", "NordgradSmall", 86, 54, COLORS.textDim)

                        if LocalPlayer():Team() == self.Job.team then
                            draw.SimpleText("ВАША ПРОФЕССИЯ", "NordgradSmallBold", w - 10, 8, COLORS.good, TEXT_ALIGN_RIGHT)
                        end
                    end

                    card.DoClick = function()
                        refreshDetails(job)
                    end

                    card.DoDoubleClick = function()
                        chooseJob(job)
                    end

                    table.insert(cards, card)
                end
            end
        end

        if selectedJob then
            refreshDetails(selectedJob)
        end
    end

    rebuildList()
end

--[][][][][][][][][][][][][][][][][][][][]
-- Предметы, оружие и боеприпасы
--[][][][][][][][][][][][][][][][][][][][]

local function makeRow(scroll, item, iconModel, priceText, subText, canBuy, onBuy)
    local row = scroll:Add("DButton")
    row:Dock(TOP)
    row:DockMargin(0, 0, 0, 6)
    row:SetTall(60)
    row:SetText("")
    row:SetDisabled(not canBuy)

    if iconModel then
        local icon = row:Add("SpawnIcon")
        icon:SetPos(8, 8)
        icon:SetSize(44, 44)
        icon:SetModel(iconModel)
        icon:SetMouseInputEnabled(false)
    end

    row.Paint = function(self, w, h)
        local bg = COLORS.panel
        if self:IsHovered() then bg = Color(38, 50, 70, 255) end
        draw.RoundedBox(8, 0, 0, w, h, bg)

        local dim = self:GetDisabled()
        draw.SimpleText(item.name or "", "NordgradLabelBold", 62, 8, dim and COLORS.textDim or COLORS.text)
        if subText and subText ~= "" then
            draw.SimpleText(subText, "NordgradSmall", 62, 32, COLORS.textDim)
        end
        draw.SimpleText(priceText, "NordgradLabelBold", w - 12, h / 2, COLORS.money, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    row.DoClick = function()
        if onBuy then onBuy() end
    end

    return row
end

local function canBuyEntity(item)
    local ply = LocalPlayer()

    if istable(item.allowed) and not table.HasValue(item.allowed, ply:Team()) then return false end
    if item.customCheck and not item.customCheck(ply) then return false end

    local canbuy, _, _, price = hook.Call("canBuyCustomEntity", nil, ply, item)
    local cost = price or (item.getPrice and item.getPrice(ply, item.price) or item.price)
    if not ply:canAfford(cost) then return false end
    if canbuy == false then return false end

    return true, cost
end

local function canBuyShipment(item, separate)
    local ply = LocalPlayer()

    if not separate and not table.HasValue(item.allowed or {}, ply:Team()) then return false end
    if separate and GAMEMODE.Config.restrictbuypistol and not table.HasValue(item.allowed or {}, ply:Team()) then return false end
    if item.customCheck and not item.customCheck(ply) then return false end

    local hookName = separate and "canBuyPistol" or "canBuyShipment"
    local basePrice = separate and item.pricesep or item.price
    local canbuy, _, _, price = hook.Call(hookName, nil, ply, item)
    local cost = price or (item.getPrice and item.getPrice(ply, basePrice) or basePrice)
    if not ply:canAfford(cost or 0) then return false, cost end
    if canbuy == false then return false, cost end

    return true, cost
end

local function canBuyAmmo(item)
    local ply = LocalPlayer()

    if item.customCheck and not item.customCheck(ply) then return false end

    local canbuy, _, _, price = hook.Call("canBuyAmmo", nil, ply, item)
    local cost = price or (item.getPrice and item.getPrice(ply, item.price) or item.price)
    if not ply:canAfford(cost) then return false, cost end
    if canbuy == false then return false, cost end

    return true, cost
end

local function allowedJobsText(item)
    if not istable(item.allowed) or #item.allowed == 0 then return "" end

    local names = {}
    for _, teamId in ipairs(item.allowed) do
        local job = RPExtraTeams[teamId]
        if job then table.insert(names, job.name) end
    end
    return table.concat(names, ", ")
end

local function buildEntitiesTab(parent)
    local scroll = parent:Add("DScrollPanel")
    scroll:Dock(FILL)

    for _, cat in ipairs(sortedCategories("entities")) do
        if #cat.members > 0 then
            addHeader(scroll, cat.name, cat.color or COLORS.accentDark)

            for _, item in ipairs(cat.members) do
                local can, cost = canBuyEntity(item)
                makeRow(scroll, item, item.model, DarkRP.formatMoney(cost or item.price), allowedJobsText(item), can, function()
                    RunConsoleCommand("DarkRP", item.cmd)
                    NordgradF4.Close()
                end)
            end
        end
    end
end

local function buildWeaponsTab(parent)
    local scroll = parent:Add("DScrollPanel")
    scroll:Dock(FILL)

    addHeader(scroll, "Оружие поштучно", COLORS.accentDark)
    local anyGun = false

    for _, cat in ipairs(sortedCategories("weapons")) do
        for _, item in ipairs(cat.members) do
            if item.separate then
                anyGun = true
                local can, cost = canBuyShipment(item, true)
                makeRow(scroll, item, item.model, DarkRP.formatMoney(cost or item.pricesep or 0),
                    "Наличные • без ящика", can, function()
                        RunConsoleCommand("DarkRP", "buy", item.name)
                        NordgradF4.Close()
                    end)
            end
        end
    end

    if not anyGun then
        addTextBlock(scroll, nil, "Оружия поштучной продажи пока нет.")
    end

    addHeader(scroll, "Ящики поставок (для оружейного торговца)", COLORS.accentDark)

    for _, cat in ipairs(sortedCategories("shipments")) do
        for _, item in ipairs(cat.members) do
            if not item.noship then
                local can, cost = canBuyShipment(item, false)
                local amountText = "ящик: " .. tostring(item.amount or "?") .. " шт."
                makeRow(scroll, item, item.shipmodel or item.model, DarkRP.formatMoney(cost or item.price or 0),
                    amountText .. " • " .. allowedJobsText(item), can, function()
                        RunConsoleCommand("DarkRP", "buyshipment", item.name)
                        NordgradF4.Close()
                    end)
            end
        end
    end
end

local function buildAmmoTab(parent)
    local scroll = parent:Add("DScrollPanel")
    scroll:Dock(FILL)

    for _, cat in ipairs(sortedCategories("ammo")) do
        if #cat.members > 0 then
            addHeader(scroll, cat.name, cat.color or COLORS.accentDark)

            for _, item in ipairs(cat.members) do
                local can, cost = canBuyAmmo(item)
                local sub = tostring(item.amountGiven or "?") .. " патронов"
                makeRow(scroll, item, item.model, DarkRP.formatMoney(cost or item.price), sub, can, function()
                    RunConsoleCommand("DarkRP", "buyammo", item.id)
                end)
            end
        end
    end
end

--[][][][][][][][][][][][][][][][][][][][]
-- Вкладка «Сервер» (кастомная; используется и в стандартном меню F4)
--[][][][][][][][][][][][][][][][][][][][]

local function buildServerInfoPanel()
    local scroll = vgui.Create("DScrollPanel")

    addTextBlock(scroll, "О сервере Nordgrad RP",
        "Зимний город rp_nordgrad_summer: мэрия, полиция с тюрьмой, больница, МЧС, банк и служба 112. " ..
        "30 профессий, свои дома и гаражи, наручники полиции и дефибриллятор медиков. " ..
        "Карта: rp_nordgrad_summer. Режим: DarkRP.")

    local laws = GAMEMODE.Config.DefaultLaws or {}
    local lawsText = ""
    for i, law in ipairs(laws) do
        lawsText = lawsText .. i .. ". " .. law .. "\n"
    end
    addTextBlock(scroll, "Законы города", lawsText)

    addTextBlock(scroll, "Основные команды",
        "/112 <текст> — вызвать помощь в службу 112 (доступно всем)\n" ..
        "/calls — пульт диспетчера (только диспетчер 112)\n" ..
        "/welcome — приветственное окно\n" ..
        "/adminmenu — меню администратора (только админы)\n" ..
        "F4 — это меню • F2 у двери — купить/продать и меню двери\n" ..
        "E — открыть дверь/использовать • ключи (слот с ключами): ЛКМ запереть, ПКМ отпереть")

    addTextBlock(scroll, "Донат и привилегии",
        "Владелец сервера получает повышенную зарплату автоматически.\n" ..
        "Донатные группы настраиваются в sh_config.lua (Nordgrad.DonorGroups).")

    -- Донатные группы из конфига
    local groupLines = {}
    local groupKeys = {}
    for groupName, data in pairs(Nordgrad.DonorGroups or {}) do
        table.insert(groupKeys, {name = groupName, data = data})
    end
    table.sort(groupKeys, function(a, b)
        return (a.data.salaryMultiplier or 1) > (b.data.salaryMultiplier or 1)
    end)

    for _, entry in ipairs(groupKeys) do
        local mult = entry.data.salaryMultiplier or 1
        table.insert(groupLines, (entry.data.label or entry.name) .. " — зарплата x" .. tostring(mult))
    end

    if Nordgrad.OwnerSteamID64 and Nordgrad.OwnerSteamID64 ~= "" then
        table.insert(groupLines, "Владелец сервера — зарплата x" .. tostring(Nordgrad.OwnerSalaryMultiplier or 1.5))
    else
        table.insert(groupLines, "Владелец: SteamID64 не указан (sh_config.lua)")
    end

    addTextBlock(scroll, "Группы сервера", table.concat(groupLines, "\n"))

    addTextBlock(scroll, "Как играть новичку",
        "1. Нажмите F4 и выберите профессию (или оставайтесь Жителем).\n" ..
        "2. Дома, квартиры и гаражи покупаются клавишей F2 у двери.\n" ..
        "3. Смертельно раненый игрок падает без сознания: врач или спасатель " ..
        "с дефибриллятором может его реанимировать.\n" ..
        "4. Полиция может надевать наручники; сорвать их можно отмычкой.")

    -- Игроки онлайн
    addHeader(scroll, "Игроки онлайн", COLORS.accentDark)

    local list = scroll:Add("DListView")
    list:Dock(TOP)
    list:SetTall(220)
    list:DockMargin(6, 0, 6, 6)
    list:AddColumn("Игрок")
    list:AddColumn("Профессия")
    list:AddColumn("Группа")
    list:AddColumn("Пинг")

    local function refreshPlayers()
        list:Clear()

        for _, ply in ipairs(player.GetAll()) do
            local job = RPExtraTeams[ply:Team()]
            list:AddLine(ply:Nick(), job and job.name or "—", ply:GetUserGroup(), tostring(ply:Ping()))
        end
    end

    refreshPlayers()

    addActionButton(scroll, "Обновить список игроков", function()
        refreshPlayers()
    end)

    return scroll
end

local function buildServerTab(parent)
    local panel = buildServerInfoPanel()
    panel:SetParent(parent)
    panel:Dock(FILL)
end

--[][][][][][][][][][][][][][][][][][][][]
-- Вкладка «Админ» (видна только администрации)
--[][][][][][][][][][][][][][][][][][][][]

local function buildAdminPanel()
    local scroll = vgui.Create("DScrollPanel")

    addTextBlock(scroll, "Меню администратора",
        "Кастомная админ-панель Nordgrad (в стиле ULX): игроки, телепорты, кик/бан, " ..
        "лечение, заморозка и серверные действия. Работает и без ULX; если ULX установлен, " ..
        "доступно также стандартное меню ULX (ulx menu).")

    addActionButton(scroll, "Открыть меню администратора Nordgrad", function()
        if NordgradAdminUI and NordgradAdminUI.Open then
            NordgradF4.Close()
            NordgradAdminUI.Open()
        else
            notify("Панель администратора недоступна")
        end
    end, 48)

    addActionButton(scroll, "Стандартное меню ULX (!menu)", function()
        if ulx then
            NordgradF4.Close()
            RunConsoleCommand("ulx", "menu")
        else
            notify("ULX не установлен на сервере")
        end
    end, 48)

    addActionButton(scroll, "Открыть пульт диспетчера 112", function()
        if Nordgrad.IsDispatcher(LocalPlayer()) then
            NordgradF4.Close()
            net.Start("NordgradCallsRequest")
            net.SendToServer()
            timer.Simple(0.2, function()
                -- Открыть окно вызовов повторным запросом через консоль пульта
                RunConsoleCommand("nordgrad_open_calls")
            end)
        else
            notify("Пульт доступен только диспетчеру 112")
        end
    end, 48)

    addTextBlock(scroll, "Подсказки",
        "Быстрый вызов админки: команда чата /adminmenu или консоль: nordgrad_adminmenu\n" ..
        "Рекомендуемый бинд: bind F6 \"nordgrad_adminmenu\" (введите в консоли GMod).")

    return scroll
end

local function buildAdminTab(parent)
    local panel = buildAdminPanel()
    panel:SetParent(parent)
    panel:Dock(FILL)
end

--[][][][][][][][][][][][][][][][][][][][]
-- Окно меню
--[][][][][][][][][][][][][][][][][][][][]

local TABS = {
    {id = "jobs", title = "Профессии", build = buildJobsTab},
    {id = "entities", title = "Предметы", build = buildEntitiesTab},
    {id = "weapons", title = "Оружие", build = buildWeaponsTab},
    {id = "ammo", title = "Боеприпасы", build = buildAmmoTab},
    {id = "server", title = "Сервер", build = buildServerTab},
    {id = "admin", title = "Админ", build = buildAdminTab, adminOnly = true},
}

local function buildContent(parent)
    parent:Clear()

    for _, tab in ipairs(TABS) do
        if tab.id == currentTab then
            tab.build(parent)
            return
        end
    end

    buildJobsTab(parent)
    currentTab = "jobs"
end

function NordgradF4.Close()
    if IsValid(frame) then
        frame:Remove()
    end
    frame = nil
end

function NordgradF4.Open()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    -- Если открыто стандартное меню, закрываем его
    if DarkRP.getF4MenuPanel and IsValid(DarkRP.getF4MenuPanel()) then
        DarkRP.closeF4Menu()
    end

    if IsValid(frame) then
        frame:SetVisible(true)
        frame:MakePopup()
        return
    end

    frame = vgui.Create("DFrame")
    frame:SetTitle("")
    frame:SetDraggable(true)
    frame:SetDeleteOnClose(true)
    frame:ShowCloseButton(false)

    local width = math.min(ScrW() * 0.94, 1180)
    local height = math.min(ScrH() * 0.9, 680)
    frame:SetSize(width, height)
    frame:Center()
    frame:MakePopup()
    frame:ParentToHUD()

    frame.Paint = function(self, w, h)
        draw.RoundedBox(10, 0, 0, w, h, COLORS.bg)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)

        -- Шапка
        surface.SetDrawColor(COLORS.panelDark)
        surface.DrawRect(0, 0, w, 58)
        surface.SetDrawColor(COLORS.border)
        surface.DrawRect(0, 58, w, 1)

        draw.SimpleText("NORDGRAD RP", "NordgradTitle", 18, 29, COLORS.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText("меню сервера  •  F4 — закрыть", "NordgradSmall", 248, 29, COLORS.textDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    -- Информация об игроке в шапке
    local infoLabel = frame:Add("DLabel")
    infoLabel:SetPos(360, 8)
    infoLabel:SetSize(520, 42)
    infoLabel:SetFont("NordgradLabelBold")
    infoLabel:SetTextColor(COLORS.text)
    infoLabel:SetText("")

    local function refreshInfo()
        local job = RPExtraTeams[ply:Team()]
        local money = ply:getDarkRPVar("money") or 0
        local salary = job and effectiveSalary(job) or 0
        infoLabel:SetText(ply:Nick() .. "  •  " .. (job and job.name or "—") ..
            "  •  " .. DarkRP.formatMoney(money) .. "  •  зарплата " .. DarkRP.formatMoney(salary))
    end
    refreshInfo()

    -- Кнопка закрытия
    local closeButton = frame:Add("DButton")
    closeButton:SetPos(width - 52, 10)
    closeButton:SetSize(38, 38)
    closeButton:SetText("X")
    closeButton:SetFont("NordgradLabelBold")
    closeButton:SetTextColor(COLORS.text)
    closeButton.Paint = function(self, w, h)
        draw.RoundedBox(6, 0, 0, w, h, self:IsHovered() and Color(190, 60, 60, 255) or COLORS.panel)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)
    end
    closeButton.DoClick = function()
        NordgradF4.Close()
    end

    -- Боковые вкладки
    local tabsPanel = frame:Add("DPanel")
    tabsPanel:Dock(LEFT)
    tabsPanel:DockMargin(10, 68, 0, 10)
    tabsPanel:SetWide(180)
    tabsPanel:SetPaintBackground(false)

    local content = frame:Add("DPanel")
    content:Dock(FILL)
    content:DockMargin(12, 68, 12, 10)
    content:SetPaintBackground(false)

    local footer = frame:Add("DPanel")
    footer:Dock(BOTTOM)
    footer:DockMargin(12, 0, 12, 8)
    footer:SetTall(30)
    footer:SetPaintBackground(false)

    local footerLabel = footer:Add("DLabel")
    footerLabel:Dock(LEFT)
    footerLabel:SetWide(620)
    footerLabel:SetFont("NordgradSmall")
    footerLabel:SetTextColor(COLORS.textDim)
    footerLabel:SetText("Двойной клик по профессии — быстрый выбор  •  F2 у двери — меню двери")

    local classicButton = footer:Add("DButton")
    classicButton:Dock(RIGHT)
    classicButton:SetWide(230)
    classicButton:SetText("")
    classicButton.Paint = function(self, w, h)
        draw.RoundedBox(6, 0, 0, w, h, self:IsHovered() and COLORS.accentDark or COLORS.panel)
        surface.SetDrawColor(COLORS.border)
        surface.DrawOutlinedRect(0, 0, w, h)
        draw.SimpleText("Классическое меню DarkRP", "NordgradSmallBold", w / 2, h / 2, COLORS.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    classicButton.DoClick = function()
        NordgradF4.Close()
        if DarkRP.openF4Menu then DarkRP.openF4Menu() end
    end

    local tabButtons = {}

    local function selectTab(id)
        currentTab = id
        for _, btn in ipairs(tabButtons) do
            btn.SelectedTab = (btn.TabId == id)
        end
        buildContent(content)
    end

    for _, tab in ipairs(TABS) do
        local visible = true
        if tab.adminOnly and not ply:IsAdmin() then visible = false end

        if visible then
            local btn = tabsPanel:Add("DButton")
            btn:Dock(TOP)
            btn:DockMargin(0, 0, 0, 6)
            btn:SetTall(46)
            btn:SetText("")
            btn.TabId = tab.id
            btn.SelectedTab = (tab.id == currentTab)

            btn.Paint = function(self, w, h)
                local bg = COLORS.panel
                if self.SelectedTab then bg = COLORS.accentDark end
                if self:IsHovered() and not self.SelectedTab then bg = Color(38, 50, 70, 255) end
                draw.RoundedBox(8, 0, 0, w, h, bg)
                if self.SelectedTab then
                    surface.SetDrawColor(COLORS.accent)
                    surface.DrawRect(0, 0, 5, h)
                end
                draw.SimpleText(self.TabTitle, "NordgradLabelBold", 14, h / 2, COLORS.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
            btn.TabTitle = tab.title
            btn.DoClick = function()
                selectTab(tab.id)
            end

            table.insert(tabButtons, btn)
        end
    end

    if currentTab == "admin" and not ply:IsAdmin() then
        currentTab = "jobs"
    end

    selectTab(currentTab)

    local lastInfoUpdate = 0
    frame.Think = function()
        if CurTime() - lastInfoUpdate > 0.5 then
            lastInfoUpdate = CurTime()
            refreshInfo()
        end
    end
end

function NordgradF4.Toggle()
    if IsValid(frame) and frame:IsVisible() then
        NordgradF4.Close()
    else
        NordgradF4.Open()
    end
end

-- Открытие по F4: переопределяем ShowSpare2 (стандартная точка DarkRP)
timer.Simple(0, function()
    local gamemodeTable = GAMEMODE or GM
    if not gamemodeTable then return end

    gamemodeTable.ShowSpare2 = function()
        local ply = LocalPlayer()
        if not IsValid(ply) then return end

        local jobTable = ply:getJobTable()
        if jobTable and jobTable.ShowSpare2 then
            return jobTable.ShowSpare2(ply)
        end

        NordgradF4.Toggle()
    end
end)

-- Кастомные вкладки также добавляем в стандартное меню DarkRP
-- (пригодится, если игрок открыл его кнопкой "Классическое меню")
hook.Add("F4MenuTabs", "NordgradF4CustomTabs", function()
    DarkRP.addF4MenuTab("Nordgrad — Сервер", buildServerInfoPanel())

    if LocalPlayer():IsAdmin() then
        DarkRP.addF4MenuTab("Nordgrad — Админ", buildAdminPanel())
    end
end)
