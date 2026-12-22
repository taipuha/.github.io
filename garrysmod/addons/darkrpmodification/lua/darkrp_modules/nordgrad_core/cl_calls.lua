--[[---------------------------------------------------------------------------
Nordgrad RP: интерфейс пульта диспетчера 112 (клиент)
Открывается сервером при использовании пульта (/112 console) или командой /calls.
---------------------------------------------------------------------------]]

Nordgrad.Calls = Nordgrad.Calls or {}
local currentCalls = {}
local panel = nil
local listView = nil
local replyEntry = nil

local function refreshList()
    if not IsValid(listView) then return end

    listView:Clear()

    for _, call in ipairs(currentCalls) do
        local status = call.status == "taken" and ("Принят: " .. (call.responder or "")) or "Новый"
        local line = listView:AddLine(
            "#" .. call.id,
            call.text,
            call.caller,
            status,
            math.floor(call.age / 60) .. " мин"
        )

        line.callId = call.id
    end
end

local function selectedCallId()
    local line = listView:GetSelectedLine()
    if not line then return nil end
    return listView:GetLine(line).callId
end

local function openConsole()
    if IsValid(panel) then
        panel:MakePopup()
        return
    end

    panel = vgui.Create("DFrame")
    panel:SetSize(760, 480)
    panel:Center()
    panel:SetTitle("Пульт диспетчера 112 — активные вызовы")
    panel:SetDraggable(true)
    panel:MakePopup()

    listView = panel:Add("DListView")
    listView:Dock(TOP)
    listView:SetTall(300)
    listView:AddColumn("ID")
    listView:AddColumn("Вызов")
    listView:AddColumn("От кого")
    listView:AddColumn("Статус")
    listView:AddColumn("Возраст")

    local buttons = panel:Add("DPanel")
    buttons:Dock(TOP)
    buttons:DockMargin(0, 8, 0, 0)
    buttons:SetPaintBackground(false)

    local takeButton = buttons:Add("DButton")
    takeButton:Dock(LEFT)
    takeButton:SetText("Принять вызов")
    takeButton.DoClick = function()
        local id = selectedCallId()
        if not id then return end
        net.Start("NordgradCallTake")
        net.WriteInt(id, 32)
        net.SendToServer()
    end

    local closeButton = buttons:Add("DButton")
    closeButton:Dock(LEFT)
    closeButton:DockMargin(8, 0, 0, 0)
    closeButton:SetText("Закрыть вызов")
    closeButton.DoClick = function()
        local id = selectedCallId()
        if not id then return end
        net.Start("NordgradCallClose")
        net.WriteInt(id, 32)
        net.SendToServer()
    end

    local refreshButton = buttons:Add("DButton")
    refreshButton:Dock(LEFT)
    refreshButton:DockMargin(8, 0, 0, 0)
    refreshButton:SetText("Обновить")
    refreshButton.DoClick = function()
        net.Start("NordgradCallsRequest")
        net.SendToServer()
    end

    replyEntry = panel:Add("DTextEntry")
    replyEntry:Dock(TOP)
    replyEntry:DockMargin(0, 8, 0, 0)
    replyEntry:SetPlaceholderText("Сообщение заявителю...")

    local replyButton = panel:Add("DButton")
    replyButton:Dock(TOP)
    replyButton:DockMargin(0, 8, 0, 0)
    replyButton:SetText("Отправить сообщение выбранному заявителю")
    replyButton.DoClick = function()
        local id = selectedCallId()
        local text = replyEntry:GetValue()
        if not id or text == "" then return end

        net.Start("NordgradCallReply")
        net.WriteInt(id, 32)
        net.WriteString(text)
        net.SendToServer()
        replyEntry:SetText("")
    end

    local hint = panel:Add("DLabel")
    hint:Dock(TOP)
    hint:DockMargin(0, 8, 0, 0)
    hint:SetText("Вызовы приходят от игроков командой /112 <текст>. Полиция также получает уведомления.")

    refreshList()
end

net.Receive("NordgradOpenConsole", openConsole)

net.Receive("NordgradCallsSync", function()
    currentCalls = net.ReadTable() or {}
    Nordgrad.Calls = currentCalls
    refreshList()
end)

net.Receive("NordgradCallNotify", function()
    local message = net.ReadString()
    chat.AddText(Color(255, 90, 80), "[112] ", Color(255, 255, 255), message)
    surface.PlaySound("buttons/button14.wav")
end)
