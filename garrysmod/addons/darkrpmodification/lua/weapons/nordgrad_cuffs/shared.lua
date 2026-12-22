--[[---------------------------------------------------------------------------
Nordgrad RP: наручники
ЛКМ — надеть на игрока в пределах досягаемости.
ПКМ — снять с игрока в наручниках.
Наручники также можно сорвать отмычкой (см. sv_cuffs.lua).
---------------------------------------------------------------------------]]

AddCSLuaFile()

if CLIENT then
    SWEP.Slot = 1
    SWEP.SlotPos = 4
end

SWEP.PrintName = "Наручники"
SWEP.Author = "Nordgrad RP"
SWEP.Instructions = "ЛКМ — надеть наручники\nПКМ — снять наручники"
SWEP.Category = "Nordgrad RP"
SWEP.Spawnable = true
SWEP.AdminOnly = true

SWEP.ViewModel = "models/weapons/c_crowbar.mdl"
SWEP.WorldModel = "models/weapons/w_stunbaton.mdl"
SWEP.UseHands = true
SWEP.HoldType = "normal"

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

local function getTarget(ply)
    local trace = ply:GetEyeTrace()
    local target = trace.Entity

    if not IsValid(target) or not target:IsPlayer() then return nil end
    if target == ply then return nil end
    if not target:Alive() then return nil end
    if trace.HitPos:DistToSqr(ply:GetShootPos()) > 12100 then return nil end

    return target
end

function SWEP:PrimaryAttack()
    self:SetNextPrimaryFire(CurTime() + 0.7)
    if not SERVER then return end

    local owner = self:GetOwner()
    if not IsValid(owner) then return end

    local target = getTarget(owner)
    if not target then return end

    if target:NordgradIsDying() then
        DarkRP.notify(owner, 1, 4, "Нельзя надевать наручники на человека без сознания.")
        return
    end

    if target:isArrested() then
        DarkRP.notify(owner, 1, 4, target:Nick() .. " уже под арестом.")
        return
    end

    if target:NordgradIsCuffed() then
        DarkRP.notify(owner, 1, 4, target:Nick() .. " уже в наручниках. ПКМ — снять.")
        return
    end

    target:NordgradSetCuffed(true)
    target:EmitSound("physics/metal/metal_box_impact_hard3.wav", 60, 120)
    DarkRP.notify(target, 1, 4, "На вас надели наручники!")
    DarkRP.notify(owner, 0, 4, "Вы надели наручники на " .. target:Nick() .. ".")
end

function SWEP:SecondaryAttack()
    self:SetNextSecondaryFire(CurTime() + 0.7)
    if not SERVER then return end

    local owner = self:GetOwner()
    if not IsValid(owner) then return end

    local target = getTarget(owner)
    if not target then return end

    if not target:NordgradIsCuffed() then
        DarkRP.notify(owner, 1, 4, target:Nick() .. " не в наручниках.")
        return
    end

    target:NordgradSetCuffed(false)
    target:EmitSound("physics/metal/metal_box_impact_hard1.wav", 60, 140)
    DarkRP.notify(target, 0, 4, "С вас сняли наручники.")
    DarkRP.notify(owner, 0, 4, "Вы сняли наручники с " .. target:Nick() .. ".")
end
