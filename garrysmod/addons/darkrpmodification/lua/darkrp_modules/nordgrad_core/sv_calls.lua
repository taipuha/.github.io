--[[---------------------------------------------------------------------------
Nordgrad RP: служба 112 — экстренные вызовы и пульт диспетчера
Игрок: /112 <текст вызова>. Диспетчер видит вызовы на пульте
(сущность nordgrad_dispatch_console в здании 112, а также командой /calls),
принимает их, отвечает заявителю и закрывает после отработки.
Полиция получает уведомления о новых вызовах.
---------------------------------------------------------------------------]]

util.AddNetworkString("NordgradCallsSync")
util.AddNetworkString("NordgradCallsRequest")
util.AddNetworkString("NordgradCallTake")
util.AddNetworkString("NordgradCallClose")
util.AddNetworkString("NordgradCallReply")
util.AddNetworkString("NordgradCallNotify")
util.AddNetworkString("NordgradOpenConsole")
util.AddNetworkString("NordgradWelcome")

Nordgrad.Calls = Nordgrad.Calls or {}
local calls = Nordgrad.Calls
local nextCallId = 1

--[][][][][][][][][][][][][][][][][][][][]
-- Внутренние функции
--[][][][][][][][][][][][][][][][][][][][]

local function serializableCalls()
    local out = {}

    for _, call in ipairs(calls) do
        table.insert(out, {
            id = call.id,
            text = call.text,
            status = call.status, -- "new" | "taken"
            caller = IsValid(call.caller) and call.caller:Nick() or "неизвестен",
            responder = call.responder and call.responder:Nick() or "",
            x = call.pos.x,
            y = call.pos.y,
            z = call.pos.z,
            age = math.floor(CurTime() - call.time),
        })
    end

    return out
end

-- Используется пультом диспетчера (сущность nordgrad_dispatch_console)
function Nordgrad.CallsSyncTable()
    return serializableCalls()
end

local function sendCalls(ply)
    net.Start("NordgradCallsSync")
    net.WriteTable(serializableCalls())
    net.Send(ply)
end

local function removeCall(index)
    table.remove(calls, index)
end

local function findCallIndex(id)
    for index, call in ipairs(calls) do
        if call.id == id then return index end
    end
end

local function notifyDispatchers(message, sound)
    for _, recipient in ipairs(player.GetAll()) do
        if Nordgrad.IsDispatcher(recipient) then
            DarkRP.notify(recipient, 0, 4, message)
            if sound then
                net.Start("NordgradCallNotify")
                net.WriteString(message)
                net.Send(recipient)
            end
        end
    end
end

function Nordgrad.CreateCall(ply, text)
    if not IsValid(ply) then return end

    -- У игрока может быть только один активный вызов
    for index = #calls, 1, -1 do
        if calls[index].caller == ply then
            removeCall(index)
        end
    end

    if #calls >= Nordgrad.MaxCalls then
        DarkRP.notify(ply, 1, 4, "Пульт 112 переполнен, попробуйте позже.")
        return
    end

    local call = {
        id = nextCallId,
        caller = ply,
        text = string.sub(text or "", 1, 120),
        pos = ply:GetPos(),
        time = CurTime(),
        status = "new",
        responder = nil,
    }

    nextCallId = nextCallId + 1
    table.insert(calls, call)

    DarkRP.notify(ply, 0, 4, "Вызов №" .. call.id .. " в службу 112 принят. Ожидайте помощи.")
    notifyDispatchers("Новый вызов №" .. call.id .. " от " .. ply:Nick() .. ": " .. call.text, true)

    -- Полицию тоже уведомляем о вызове
    for _, recipient in ipairs(player.GetAll()) do
        if recipient:isCP() and recipient ~= ply then
            DarkRP.notify(recipient, 0, 4, "Вызов 112 №" .. call.id .. " от " .. ply:Nick())
        end
    end

    DarkRP.log("112 call #" .. call.id .. " from " .. ply:Nick() .. ": " .. call.text, Color(255, 80, 80))
end

-- Закрыть все вызовы отключившегося игрока
hook.Add("PlayerDisconnected", "NordgradCalls", function(ply)
    for index = #calls, 1, -1 do
        if calls[index].caller == ply then
            removeCall(index)
        end
    end
end)

--[][][][][][][][][][][][][][][][][][][][]
-- Чат-команды
--[][][][][][][][][][][][][][][][][][][][]

local function callCommand(ply, args)
    local text = table.concat(args, " ")
    if text == "" then text = "Нужна помощь!" end
    Nordgrad.CreateCall(ply, text)
    return ""
end

DarkRP.defineChatCommand("112", callCommand, 1)
DarkRP.defineChatCommand("911", callCommand, 1)

DarkRP.defineChatCommand("calls", function(ply)
    if not Nordgrad.IsDispatcher(ply) then
        DarkRP.notify(ply, 1, 4, "Пульт 112 доступен только диспетчеру.")
        return ""
    end

    net.Start("NordgradOpenConsole")
    net.Send(ply)
    sendCalls(ply)
    return ""
end, 0.5)

DarkRP.defineChatCommand("welcome", function(ply)
    net.Start("NordgradWelcome")
    net.Send(ply)
    return ""
end, 0.5)

--[][][][][][][][][][][][][][][][][][][][]
-- Сетевые сообщения от пульта диспетчера
--[][][][][][][][][][][][][][][][][][][][]

net.Receive("NordgradCallsRequest", function(_, ply)
    if Nordgrad.IsDispatcher(ply) then
        sendCalls(ply)
    end
end)

net.Receive("NordgradCallTake", function(_, ply)
    if not Nordgrad.IsDispatcher(ply) then return end

    local id = net.ReadInt(32)
    local index = findCallIndex(id)
    if not index then return end

    local call = calls[index]
    call.status = "taken"
    call.responder = ply

    DarkRP.notify(ply, 0, 4, "Вы приняли вызов №" .. call.id .. ".")
    if IsValid(call.caller) then
        DarkRP.notify(call.caller, 0, 4, "Диспетчер " .. ply:Nick() .. " принял ваш вызов №" .. call.id .. ".")
    end

    sendCalls(ply)
end)

net.Receive("NordgradCallClose", function(_, ply)
    if not Nordgrad.IsDispatcher(ply) then return end

    local id = net.ReadInt(32)
    local index = findCallIndex(id)
    if not index then return end

    local call = calls[index]
    if IsValid(call.caller) then
        DarkRP.notify(call.caller, 0, 4, "Вызов №" .. call.id .. " закрыт диспетчером.")
    end

    removeCall(index)
    sendCalls(ply)
end)

net.Receive("NordgradCallReply", function(_, ply)
    if not Nordgrad.IsDispatcher(ply) then return end

    local id = net.ReadInt(32)
    local text = net.ReadString()
    local index = findCallIndex(id)
    if not index then return end

    local call = calls[index]
    if IsValid(call.caller) then
        DarkRP.notify(call.caller, 0, 5, "Диспетчер 112: " .. string.sub(text, 1, 200))
        DarkRP.log("112 reply to #" .. call.id .. ": " .. text, Color(255, 180, 80))
    end
end)

-- Открытие приветственного окна при первом появлении игрока
hook.Add("PlayerSpawn", "NordgradWelcome", function(ply)
    if ply.NordgradWelcomed then return end
    ply.NordgradWelcomed = true

    timer.Simple(2, function()
        if IsValid(ply) then
            net.Start("NordgradWelcome")
            net.Send(ply)
        end
    end)
end)
