--[[---------------------------------------------------------------------------
Nordgrad RP: приветственное окно (клиент)
Показывается сервером при первом появлении игрока и командой /welcome.
---------------------------------------------------------------------------]]

local function openWelcome()
    if IsValid(NordgradWelcomePanel) then
        NordgradWelcomePanel:MakePopup()
        return
    end

    local frame = vgui.Create("DFrame")
    NordgradWelcomePanel = frame
    frame:SetSize(620, 440)
    frame:Center()
    frame:SetTitle("Nordgrad RP — добро пожаловать!")
    frame:SetDraggable(true)
    frame:MakePopup()

    local text = frame:Add("DLabel")
    text:Dock(TOP)
    text:SetTall(300)
    text:SetWrap(true)
    text:SetTextColor(Color(230, 230, 230))
    text:SetText([[
Добро пожаловать в Нордград — зимний город на севере!

С ЧЕГО НАЧАТЬ
1. Нажмите F4 и выберите профессию (или оставайтесь Жителем).
2. Свои дома, квартиры и гаражи можно купить, нажав ПКМ по двери
   (или клавишей F2 — купить дверь).
3. Помощь экстренных служб: в чате /112 — вызов диспетчеру.
4. Смертельно раненый игрок падает без сознания: врач или спасатель
   с дефибриллятором может его реанимировать.

ОСНОВНЫЕ ПРАВИЛА
• Не нападайте на граждан без причины.
• Не взламывайте чужие дома и не мешайте работе служб.
• Печатные станки денег и нарколаборатории запрещены законом.
• Оружие — только с лицензией, выдаваемой мэрией.

Приятной игры в Нордграде!
]])

    local playButton = frame:Add("DButton")
    playButton:Dock(BOTTOM)
    playButton:DockMargin(0, 0, 0, 8)
    playButton:SetTall(36)
    playButton:SetText("Играть")
    playButton.DoClick = function()
        frame:Close()
    end

    local jobsButton = frame:Add("DButton")
    jobsButton:Dock(BOTTOM)
    jobsButton:DockMargin(0, 0, 0, 8)
    jobsButton:SetTall(36)
    jobsButton:SetText("Закрыть и открыть профессии (F4)")
    jobsButton.DoClick = function()
        frame:Close()
        chat.AddText(Color(255, 255, 255), "Нажмите F4, чтобы выбрать профессию.")
    end
end

net.Receive("NordgradWelcome", openWelcome)
