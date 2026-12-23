--[[---------------------------------------------------------------------------
Nordgrad RP: состояние "без сознания" и реанимация дефибриллятором
Когда игрок получает смертельный урон, он не умирает сразу, а падает
без сознания на Nordgrad.DyingTime секунд: оружие отбирается, движение
заморожено, виден красный экран. Если за это время медик/спасатель не
реанимирует его оружием nordgrad_defib — игрок умирает по-настоящему.
Арестованные игроки умирают обычным образом (DarkRP респаунит их в тюрьме).
---------------------------------------------------------------------------]]

util.AddNetworkString("NordgradDyingAlert")

local plyMeta = FindMetaTable("Player")

function plyMeta:NordgradIsDying()
    return self.NordgradDying == true
end

local function clearDying(ply)
    if ply.NordgradDying then
        ply.NordgradDying = nil
        ply.NordgradDieTime = nil
        ply:SetNWBool("NordgradDying", false)
        ply:Freeze(false)
    end
end

local function enterDying(ply)
    if ply:InVehicle() then ply:ExitVehicle() end

    ply.NordgradDying = true
    ply.NordgradDieTime = CurTime() + Nordgrad.DyingTime
    ply:SetNWBool("NordgradDying", true)
    ply:SetHealth(1)
    ply:StripWeapons()
    ply:StripAmmo()
    ply:Freeze(true)

    DarkRP.notify(ply, 1, 5, "Вы без сознания! Медик может вас реанимировать дефибриллятором. Через " ..
        tostring(Nordgrad.DyingRespawnDelay or 7) .. " сек. можно возродиться самому: любая клавиша или клик мыши.")

    -- Сообщить медикам и спасателям
    net.Start("NordgradDyingAlert")
    net.WriteString(ply:Nick())
    net.WriteVector(ply:GetPos())
    for _, recipient in ipairs(player.GetAll()) do
        if recipient:isMedic() then
            net.Send(recipient)
        end
    end
end

-- Смертельный урон перехватывается и превращается в состояние без сознания
hook.Add("EntityTakeDamage", "NordgradDying", function(target, dmg)
    if not target:IsPlayer() then return end
    if target.NordgradDying then
        dmg:SetDamage(0)
        return
    end
    if not target:Alive() then return end
    if target:isArrested() then return end
    if target:Health() - dmg:GetDamage() > 0 then return end

    dmg:SetDamage(0)
    enterDying(target)
end)

-- Таймер истечения кровью
timer.Create("NordgradDyingThink", 1, 0, function()
    for _, ply in ipairs(player.GetAll()) do
        if ply.NordgradDying and CurTime() >= (ply.NordgradDieTime or 0) then
            clearDying(ply)
            ply:Kill()
        end
    end
end)

-- Добровольный выход из состояния без сознания: через
-- Nordgrad.DyingRespawnDelay секунд любая клавиша или клик мыши
-- (все бинды, включая +attack, приходят сюда) = настоящая смерть
-- и обычное возрождение в DarkRP. До истечения задержки нажатия
-- игнорируются, чтобы нельзя было мгновенно пропустить реанимацию.
hook.Add("PlayerBindPress", "NordgradDyingRespawn", function(ply, bind, pressed)
    if not pressed then return end
    if not ply.NordgradDying then return end

    local delay = Nordgrad.DyingRespawnDelay or 7
    local elapsed = CurTime() - (ply.NordgradDyingStart or 0)
    if elapsed < delay then return end

    clearDying(ply)
    ply:Kill()
end)

hook.Add("PlayerDeath", "NordgradDyingClear", function(ply)
    clearDying(ply)
end)

hook.Add("PlayerSpawn", "NordgradDyingClear", function(ply)
    clearDying(ply)
end)

function plyMeta:NordgradRevive()
    if not self.NordgradDying then return false end
    clearDying(self)
    self:SetHealth(Nordgrad.ReviveHealth)
    self:EmitSound("items/medcharge4.wav", 75, 100)
    return true
end

-- Пока игрок без сознания: ничего нельзя
hook.Add("canChangeJob", "NordgradDying", function(ply)
    if ply:NordgradIsDying() then
        return false, "Вы без сознания."
    end
end)

hook.Add("PlayerSwitchWeapon", "NordgradDying", function(ply)
    if ply:NordgradIsDying() then return true end
end)

hook.Add("canDropWeapon", "NordgradDying", function(ply)
    if ply:NordgradIsDying() then return false end
end)

hook.Add("CanPlayerSuicide", "NordgradDying", function(ply)
    if ply:NordgradIsDying() then return false end
end)

hook.Add("canChatCommand", "NordgradDying", function(ply)
    if ply:NordgradIsDying() then
        return false
    end
end)

-- Без сознания нельзя арестовать
hook.Add("canArrest", "NordgradDying", function(arrester, arrestee)
    if arrestee:NordgradIsDying() then
        return false, "Нельзя арестовать человека без сознания."
    end
end)
