--[[---------------------------------------------------------------------------
Nordgrad RP: объявления чат-команд (общие для сервера и клиента)
Обработчики команд находятся в серверных файлах модуля.
Команды 112 и 911 переопределяют стандартные "полицейские" вызовы DarkRP
и создают вызов в службе 112 (см. sv_calls.lua).
---------------------------------------------------------------------------]]

DarkRP.declareChatCommand{
    command = "112",
    description = "Вызвать помощь в службу 112",
    delay = 1,
}

DarkRP.declareChatCommand{
    command = "911",
    description = "Вызвать помощь в службу 112",
    delay = 1,
}

DarkRP.declareChatCommand{
    command = "calls",
    description = "Открыть пульт диспетчера 112",
    delay = 0.5,
    condition = function(ply)
        return Nordgrad.IsDispatcher(ply)
    end,
}

DarkRP.declareChatCommand{
    command = "welcome",
    description = "Показать приветственное окно сервера",
    delay = 0.5,
}

DarkRP.declareChatCommand{
    command = "adminmenu",
    description = "Открыть меню администратора (только админы)",
    delay = 0.5,
    condition = function(ply)
        return IsValid(ply) and ply:IsAdmin()
    end,
}
