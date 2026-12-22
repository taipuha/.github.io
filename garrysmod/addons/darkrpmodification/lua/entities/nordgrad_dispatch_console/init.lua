--[[---------------------------------------------------------------------------
Nordgrad RP: пульт диспетчера 112 (серверная часть)
Использование (клавиша E) диспетчером открывает интерфейс вызовов.
---------------------------------------------------------------------------]]

AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
include("shared.lua")

function ENT:Initialize()
    self:SetModel("models/props_lab/monitor01a.mdl")
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)

    local phys = self:GetPhysicsObject()
    if IsValid(phys) then
        phys:EnableMotion(false)
        phys:Sleep()
    end
end

function ENT:Use(activator, caller)
    if not IsValid(activator) or not activator:IsPlayer() then return end

    if not Nordgrad.IsDispatcher(activator) then
        DarkRP.notify(activator, 1, 4, "Пульт 112 доступен только диспетчеру 112.")
        return
    end

    net.Start("NordgradOpenConsole")
    net.Send(activator)

    net.Start("NordgradCallsSync")
    net.WriteTable(Nordgrad.CallsSyncTable and Nordgrad.CallsSyncTable() or {})
    net.Send(activator)
end
