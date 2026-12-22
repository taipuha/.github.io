--[[---------------------------------------------------------------------------
Nordgrad RP: наручники
Оружие nordgrad_cuffs надевает/снимает наручники (или отмычкой можно
сорвать наручники с игрока). Игрок в наручниках не может менять
профессию, переключать оружие, пользоваться чат-командами (кроме 112)
и быстро двигаться.
---------------------------------------------------------------------------]]

local plyMeta = FindMetaTable("Player")

function plyMeta:NordgradIsCuffed()
    return self:getDarkRPVar("NordgradCuffed") == true
end

function plyMeta:NordgradSetCuffed(cuffed)
    if cuffed then
        self:setDarkRPVar("NordgradCuffed", true)
        self.NordgradPrevWalkSpeed = self:GetWalkSpeed()
        self.NordgradPrevRunSpeed = self:GetRunSpeed()
        self:SetWalkSpeed(100)
        self:SetRunSpeed(140)
    else
        self:setDarkRPVar("NordgradCuffed", nil)
        self:SetWalkSpeed(self.NordgradPrevWalkSpeed or GAMEMODE.Config.walkspeed or 160)
        self:SetRunSpeed(self.NordgradPrevRunSpeed or GAMEMODE.Config.runspeed or 240)
        self.NordgradPrevWalkSpeed = nil
        self.NordgradPrevRunSpeed = nil
    end
end

-- Восстановление нормального состояния после смерти/спавна
local function clearCuffs(ply)
    if ply:NordgradIsCuffed() then
        ply:NordgradSetCuffed(false)
    end
end

hook.Add("PlayerDeath", "NordgradCuffsClear", clearCuffs)
hook.Add("PlayerSpawn", "NordgradCuffsClear", clearCuffs)

-- Запреты для игрока в наручниках
hook.Add("canChangeJob", "NordgradCuffs", function(ply)
    if ply:NordgradIsCuffed() then
        return false, "Вы в наручниках и не можете сменить профессию."
    end
end)

hook.Add("PlayerSwitchWeapon", "NordgradCuffs", function(ply)
    if ply:NordgradIsCuffed() then return true end
end)

hook.Add("canDropWeapon", "NordgradCuffs", function(ply)
    if ply:NordgradIsCuffed() then return false end
end)

hook.Add("CanPlayerSuicide", "NordgradCuffs", function(ply)
    if ply:NordgradIsCuffed() then return false end
end)

hook.Add("canChatCommand", "NordgradCuffs", function(ply, command)
    if ply:NordgradIsCuffed() and command ~= "112" and command ~= "911" then
        DarkRP.notify(ply, 1, 4, "Вы в наручниках и не можете пользоваться командами.")
        return false
    end
end)

-- Отмычкой можно сорвать наручники со схваченного игрока:
-- canLockpick=true разрешает целюсь в игрока, onLockpickCompleted снимает их.
hook.Add("canLockpick", "NordgradCuffs", function(ply, ent)
    if ent:IsPlayer() and ent:NordgradIsCuffed() then
        return true
    end
end)

hook.Add("onLockpickCompleted", "NordgradCuffs", function(ply, success, ent)
    if not success then return end
    if ent:IsPlayer() and ent:NordgradIsCuffed() then
        ent:NordgradSetCuffed(false)
        DarkRP.notify(ent, 0, 4, "Наручники сорваны отмычкой!")
        DarkRP.notify(ply, 0, 4, "Вы сорвали наручники с " .. ent:Nick() .. ".")
        return true
    end
end)
