--[[---------------------------------------------------------------------------
Nordgrad RP: русский язык интерфейса DarkRP (код "ru")
Включение: в конфиге сервера укажите  gmod_language ru
(например, в server.cfg:  gmod_language "ru")
Непереведённые фразы DarkRP подставит на английском автоматически.
---------------------------------------------------------------------------]]

local my_language = {
    youre_arrested = "Вы арестованы. Осталось сидеть: %d сек!",
    youre_arrested_by = "Вы арестованы %s.",
    hes_arrested = "%s арестован на %d секунд!",
    cant_afford = "Не хватает денег на %s.",
    incorrect_job = "Ваша профессия не позволяет: %s.",
    must_be_alive_to_do_x = "Вы должны быть живы, чтобы %s.",
    suspect_must_be_alive_to_do_x = "Цель должна быть жива, чтобы %s.",
    distance_too_big = "Слишком далеко.",
    picking_lock = "Взлом замка",
    money_printer_exploded = "Ваш печатный станок взорвался!",
    money_printer_overheating = "Печатный станок перегревается!",
    dead_in_jail = "Вы мертвы и останетесь мертвы до конца срока!",
    died_in_jail = "%s умер в тюрьме!",
    cant_arrest_spawning_players = "Нельзя арестовывать игроков при появлении.",
    invalid_x = "Неверный %s! %s",
    request = "(ОБРАЩЕНИЕ!)",
    warrant_request = "%s запрашивает ордер на обыск %s\nПричина: %s",
    warrant_request2 = "Запрос на ордер обыска отправлен мэру %s!",
    warrant_denied = "Мэр %s отклонил ордер обыска.",
    warrant_expired = "Ордер обыска истёк.",
    warrant_required = "Сначала нужен ордер обыска.",
    wanted = "Розыск полицией!\nПричина: %s",
    wanted_by_police = "%s в розыске!\nПричина: %s\nРаспорядился: %s",
    wanted_by_police_print = "%s объявил %s в розыск. Причина: %s",
    wanted_expired = "%s больше не в розыске.",
    wanted_revoked = "%s больше не в розыске.\nСнял: %s",
    must_be_wanted_for_arrest = "Арестовать можно только игрока в розыске.",
    already_wanted = "Этот игрок уже в розыске.",
    not_wanted = "Этот игрок не в розыске.",
    not_allowed_to_purchase = "Вам это нельзя купить.",
    no_jail_pos = "Позиция тюрьмы не задана.",
    locked = "Заперто.",
    unlocked = "Отперто.",
    demoted = "%s понижен в должности.",
    demoted_not = "%s не понижен в должности.",
    demote_vote_started = "%s запустил голосование за понижение %s.",
    cant_demote_self = "Нельзя понизить самого себя.",
    i_want_to_demote_you = "Я хочу вас понизить. Причина: %s",
    tried_to_avoid_demotion = "Вы пытались увернуться от понижения. Не вышло — вы понижены.",
    gunlicense_requested = "%s запросил лицензию на оружие для %s",
    gunlicense_granted = "%s выдал лицензию на оружие игроку %s",
    gunlicense_denied = "%s отклонил лицензию на оружие игроку %s",
    gunlicense_removed = "Лицензия игрока %s отозвана!",
    lockdown_started = "В городе объявлен локдаун!",
    lockdown_ended = "Локдаун завершён.",
    salary = "Зарплата",
}

DarkRP.addLanguage("ru", my_language)
