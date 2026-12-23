--[[---------------------------------------------------------------------------
Nordgrad RP: серверная часть кастомного меню администратора
Принимает действия от клиентской панели (cl_ulxmenu.lua), проверяет
права администратора на сервере и выполняет только разрешённые действия.
Если установлен ULX, кик/бан/разбан идут через его команды, а также
регистрируется своя команда ULX "ulx nordadmin" (категория Nordgrad,
чат-команда !nordadmin) для открытия панели.
---------------------------------------------------------------------------]]

util.AddNetworkString("NordgradAdminAction")
util.AddNetworkString("NordgradOpenAdminMenu")

local function notifyAdmin(ply, text, kind)
    if IsValid(ply) then
        DarkRP.notify(ply, kind or 0, 4, text)
    end
end

local function adminLog(ply, target, text)
    local line = "[Admin] " .. ply:Nick() .. " " .. text
    if IsValid(target) then
        line = line .. " -> " .. target:Nick()
    end
    DarkRP.log(line, Color(255, 180, 84))
end

--[][][][][][][][][][][][][][][][][][][][]
-- Действия панели
--[][][][][][][][][][][][][][][][][][][][]

net.Receive("NordgradAdminAction", function(_, ply)
    if not IsValid(ply) or not ply:IsAdmin() then return end

    local action = net.ReadString()
    local targetUserID = net.ReadInt(32)
    local num = net.ReadFloat()
    local str = net.ReadString()

    -- Перезапуск карты: только суперадминистратор
    if action == "restartmap" then
        if not ply:IsSuperAdmin() then
            notifyAdmin(ply, "Перезапуск карты доступен только суперадминистратору.", 1)
            return
        end

        DarkRP.notifyAll(0, 5, "Администратор перезапускает карту...")
        adminLog(ply, nil, "restartmap")
        timer.Simple(3, function()
            RunConsoleCommand("changelevel", game.GetMap())
        end)
        return
    end

    -- Разбан: только через ULX (он хранит свою базу банов)
    if action == "unban" then
        if ulx then
            RunConsoleCommand("ulx", "unban", str)
            adminLog(ply, nil, "unban " .. str)
            notifyAdmin(ply, "Команда разбана отправлена в ULX: " .. str)
        else
            notifyAdmin(ply, "Разбан работает только с установленным ULX.", 1)
        end
        return
    end

    local target = player.GetByID(targetUserID)
    if not IsValid(target) then
        notifyAdmin(ply, "Игрок не найден (вышел с сервера?).", 1)
        return
    end

    if action == "goto" then
        ply:SetPos(target:GetPos() + Vector(0, 0, 16))
        local ang = target:EyeAngles()
        ply:SetEyeAngles(Angle(0, ang.y + 180, 0))
        adminLog(ply, target, "goto")
        notifyAdmin(ply, "Телепортация к " .. target:Nick() .. " выполнена.")

    elseif action == "bring" then
        target:Freeze(false)
        local pos = ply:GetPos() + ply:GetAimVector() * 90 + Vector(0, 0, 16)
        target:SetPos(pos)
        adminLog(ply, target, "bring")
        notifyAdmin(ply, target:Nick() .. " притянут к вам.")

    elseif action == "freeze" then
        local frozen = target:IsFlagSet(FL_FROZEN)
        target:Freeze(not frozen)
        adminLog(ply, target, frozen and "unfreeze" or "freeze")
        notifyAdmin(ply, target:Nick() .. (frozen and " разморожен." or " заморожен."))

    elseif action == "kick" then
        local reason = str ~= "" and str or "Нарушение правил"
        adminLog(ply, target, "kick (" .. reason .. ")")
        if ulx then
            RunConsoleCommand("ulx", "kick", target:SteamID(), reason)
        else
            target:Kick(reason)
        end

    elseif action == "ban" then
        local minutes = math.floor(num or 0)
        local reason = str ~= "" and str or "Нарушение правил"
        adminLog(ply, target, "ban " .. minutes .. " min (" .. reason .. ")")
        if ulx then
            RunConsoleCommand("ulx", "ban", target:SteamID(), tostring(minutes), reason)
        else
            target:Ban(minutes, true)
        end

    elseif action == "slap" then
        target:TakeDamage(math.max(num or 10, 0), ply, ply)
        adminLog(ply, target, "slap")
        notifyAdmin(ply, "Пощёчина игроку " .. target:Nick() .. ".")

    elseif action == "heal" then
        if target.NordgradIsDying and target:NordgradIsDying() then
            notifyAdmin(ply, target:Nick() .. " без сознания — используйте реанимацию.", 1)
            return
        end
        target:SetHealth(target:GetMaxHealth())
        adminLog(ply, target, "heal")
        notifyAdmin(ply, target:Nick() .. " полностью вылечен.")

    elseif action == "god" then
        if target:IsFlagSet(FL_GOD) then
            target:GodDisable()
            adminLog(ply, target, "godoff")
            notifyAdmin(ply, "Режим бога у " .. target:Nick() .. " выключен.")
        else
            target:GodEnable()
            adminLog(ply, target, "godon")
            notifyAdmin(ply, "Режим бога у " .. target:Nick() .. " включён.")
        end

    elseif action == "uncuff" then
        if target.NordgradSetCuffed then
            target:NordgradSetCuffed(false)
        end
        adminLog(ply, target, "uncuff")
        notifyAdmin(ply, "Наручники с " .. target:Nick() .. " сняты.")

    elseif action == "unarrest" then
        if target:isArrested() then
            target:unArrest(ply)
            adminLog(ply, target, "unarrest")
            notifyAdmin(ply, target:Nick() .. " освобождён из тюрьмы.")
        else
            notifyAdmin(ply, target:Nick() .. " не под арестом.", 1)
        end

    elseif action == "revive" then
        local revived = false
        if target.NordgradRevive then
            revived = target:NordgradRevive()
        end

        if revived then
            adminLog(ply, target, "revive")
            notifyAdmin(ply, target:Nick() .. " реанимирован.")
            DarkRP.notify(target, 0, 4, "Администратор вернул вас в сознание.")
        else
            notifyAdmin(ply, target:Nick() .. " не в состоянии без сознания.", 1)
        end
    end
end)

--[][][][][][][][][][][][][][][][][][][][]
-- Открытие панели: чат-команда /adminmenu
--[][][][][][][][][][][][][][][][][][][][]

DarkRP.defineChatCommand("adminmenu", function(ply)
    if not ply:IsAdmin() then
        DarkRP.notify(ply, 1, 4, "Доступ запрещён: нужны права администратора.")
        return ""
    end

    net.Start("NordgradOpenAdminMenu")
    net.Send(ply)
    return ""
end, 1)

--[][][][][][][][][][][][][][][][][][][][]
-- Регистрация команды в ULX (если он установлен)
--[][][][][][][][][][][][][][][][][][][][]

local ulxRegistered = false

local function tryRegisterUlxCommand()
    if ulxRegistered then return end
    if not ulx or not ULib then return end
    ulxRegistered = true

    local cmd = ulx.command("Nordgrad", "ulx nordadmin", function(callingPly)
        if IsValid(callingPly) and callingPly:IsPlayer() then
            net.Start("NordgradOpenAdminMenu")
            net.Send(callingPly)
        end
    end, "!nordadmin")

    if cmd then
        if cmd.defaultAccess then cmd:defaultAccess(ULib.ACCESS_ADMIN) end
        if cmd.help then cmd:help("Открыть кастомное меню администратора Nordgrad") end
    end
end

tryRegisterUlxCommand()
hook.Add("InitPostEntity", "NordgradUlxRegister", function()
    timer.Simple(1, tryRegisterUlxCommand)
end)
