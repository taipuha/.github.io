--[[---------------------------------------------------------------------------
Nordgrad RP: дефибриллятор
Наведите на игрока без сознания (состояние NordgradDying) и удерживайте
ЛКМ Nordgrad.DefibTime секунд, не отпуская и не отводя прицел.
Работает только на сервере: клиент лишь показывает прогресс.
---------------------------------------------------------------------------]]

AddCSLuaFile()

if CLIENT then
    SWEP.Slot = 4
    SWEP.SlotPos = 1
end

SWEP.PrintName = "Дефибриллятор"
SWEP.Author = "Nordgrad RP"
SWEP.Instructions = "ЛКМ на игроке без сознания — реанимировать"
SWEP.Category = "Nordgrad RP"
SWEP.Spawnable = true
SWEP.AdminOnly = true

SWEP.ViewModel = "models/weapons/c_medkit.mdl"
SWEP.WorldModel = "models/items/healthkit.mdl"
SWEP.UseHands = true
SWEP.HoldType = "pistol"

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

function SWEP:SetupDataTables()
    self:NetworkVar("Float", 0, "ChannelEnd")
    self:NetworkVar("Entity", 0, "ChannelTarget")
end

local function getDyingTarget(ply)
    local trace = ply:GetEyeTrace()
    local target = trace.Entity

    if not IsValid(target) or not target:IsPlayer() then return nil end
    if trace.HitPos:DistToSqr(ply:GetShootPos()) > 14400 then return nil end

    return target
end

function SWEP:PrimaryAttack()
    self:SetNextPrimaryFire(CurTime() + 0.2)

    local owner = self:GetOwner()
    if not IsValid(owner) then return end

    local target = self:GetChannelTarget()
    if IsValid(target) and self:GetChannelEnd() > 0 then return end

    local found = getDyingTarget(owner)
    if not found then return end

    if SERVER then
        if not found:NordgradIsDying() then
            DarkRP.notify(owner, 1, 3, found:Nick() .. " в сознании, дефибриллятор не нужен.")
            return
        end

        self:SetChannelTarget(found)
        self:SetChannelEnd(CurTime() + Nordgrad.DefibTime)
        self:SetHoldType("pistol")
        owner:EmitSound("items/medcharge4.wav", 70, 90)
        found:EmitSound("items/medcharge4.wav", 70, 90)
    end
end

function SWEP:cancelChannel()
    self:SetChannelEnd(0)
    self:SetChannelTarget(nil)
    self:SetHoldType("normal")
end

function SWEP:Holster()
    self:cancelChannel()
    return true
end

function SWEP:Think()
    local endTime = self:GetChannelEnd()
    if endTime == 0 then return end

    local owner = self:GetOwner()
    if not IsValid(owner) then
        self:cancelChannel()
        return
    end

    local target = self:GetChannelTarget()
    if not IsValid(target) or target == owner then
        self:cancelChannel()
        return
    end

    if SERVER then
        if not target:NordgradIsDying() then
            self:cancelChannel()
            return
        end

        if owner:GetEyeTrace().Entity ~= target then
            self:cancelChannel()
            return
        end

        if owner:GetPos():DistToSqr(target:GetPos()) > 19600 then
            self:cancelChannel()
            return
        end

        if CurTime() >= endTime then
            self:cancelChannel()
            if target:NordgradRevive() then
                DarkRP.notify(owner, 0, 4, target:Nick() .. " реанимирован!")
                DarkRP.notify(target, 0, 4, "Вы пришли в себя благодаря дефибриллятору.")
            end
        end
    end
end

if CLIENT then
    function SWEP:DrawHUD()
        local endTime = self:GetChannelEnd()
        if endTime == 0 then return end

        local remain = endTime - CurTime()
        if remain <= 0 then return end

        local total = Nordgrad.DefibTime
        local progress = 1 - math.Clamp(remain / total, 0, 1)

        local w = ScrW()
        local h = ScrH()
        local width = w * 0.3
        local height = 18
        local x = w / 2 - width / 2
        local y = h * 0.62

        draw.RoundedBox(6, x, y, width, height, Color(10, 10, 10, 160))
        draw.RoundedBox(6, x + 3, y + 3, (width - 6) * progress, height - 6, Color(40, 200, 90, 230))
        draw.SimpleText("Реанимация...", "DermaDefaultBold", w / 2, y - 6, Color(255, 255, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
    end
end
