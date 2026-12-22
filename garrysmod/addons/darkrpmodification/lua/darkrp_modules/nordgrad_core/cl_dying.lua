--[[---------------------------------------------------------------------------
Nordgrad RP: экран игрока без сознания (клиент)
Красная вуаль поверх экрана, пока сервер держит флаг NordgradDying.
---------------------------------------------------------------------------]]

hook.Add("HUDPaint", "NordgradDyingOverlay", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    if not ply:GetNWBool("NordgradDying", false) then return end

    local w = ScrW()
    local h = ScrH()

    surface.SetDrawColor(120, 0, 0, 110)
    surface.DrawRect(0, 0, w, h)

    surface.SetDrawColor(0, 0, 0, 60)
    surface.DrawRect(0, 0, w, 90)
    surface.DrawRect(0, h - 90, w, 90)

    draw.SimpleText("ВЫ БЕЗ СОЗНАНИЯ", "DermaLarge", w / 2, h * 0.38, Color(255, 220, 220), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText("Врач или спасатель может реанимировать вас дефибриллятором", "DermaDefaultBold", w / 2, h * 0.45, Color(255, 255, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)

-- Звуковое предупреждение медикам о новом игроке без сознания
net.Receive("NordgradDyingAlert", function()
    local name = net.ReadString()
    net.ReadVector()
    chat.AddText(Color(255, 90, 80), "[Медик] ", Color(255, 255, 255), name .. " без сознания! Нужна реанимация.")
    surface.PlaySound("buttons/button17.wav")
end)
