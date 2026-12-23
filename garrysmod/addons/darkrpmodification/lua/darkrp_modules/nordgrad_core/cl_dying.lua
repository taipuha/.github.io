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

    local delay = Nordgrad.DyingRespawnDelay or 7
    local remain = delay - (CurTime() - ply:GetNWFloat("NordgradDyingStart", CurTime()))

    if remain > 0 then
        draw.SimpleText("Возрождение доступно через " .. math.ceil(remain) ..
            " сек. (любая клавиша или клик мыши)", "DermaDefaultBold", w / 2, h * 0.515, Color(255, 220, 160), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    else
        local blink = math.floor(CurTime() * 2) % 2 == 0
        local col = blink and Color(255, 255, 255) or Color(255, 200, 120)
        draw.SimpleText("Нажмите любую клавишу или клик мыши — ВОЗРОДИТЬСЯ", "DermaLarge", w / 2, h * 0.53, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end)

-- Звуковое предупреждение медикам о новом игроке без сознания
net.Receive("NordgradDyingAlert", function()
    local name = net.ReadString()
    net.ReadVector()
    chat.AddText(Color(255, 90, 80), "[Медик] ", Color(255, 255, 255), name .. " без сознания! Нужна реанимация.")
    surface.PlaySound("buttons/button17.wav")
end)
