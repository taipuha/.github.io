--[[---------------------------------------------------------------------------
Nordgrad RP: покупаемые сущности
Стандартные сущности DarkRP отключены в darkrp_config/disabled_defaults.lua,
здесь они добавлены заново с профессиями сервера и своими ценами.
Классы сущностей (money_printer, drug_lab, gunlab) встроены в DarkRP.
---------------------------------------------------------------------------]]

DarkRP.createEntity("Печатный станок денег", {
    ent = "money_printer",
    model = "models/props_c17/consolebox01a.mdl",
    price = 1000,
    max = 2,
    cmd = "buymoneyprinter",
    allowed = {TEAM_CRIMINAL, TEAM_ROBBER, TEAM_LOCKPICKER, TEAM_MOBBOSS},
    category = "Оборудование",
})

DarkRP.createEntity("Нарколаборатория", {
    ent = "drug_lab",
    model = "models/props_lab/crematorcase.mdl",
    price = 600,
    max = 2,
    cmd = "buydruglab",
    allowed = {TEAM_CRIMINAL, TEAM_ROBBER, TEAM_LOCKPICKER, TEAM_MOBBOSS},
    category = "Оборудование",
})

DarkRP.createEntity("Лаборатория оружия", {
    ent = "gunlab",
    model = "models/props_c17/TrapPropeller_Engine.mdl",
    price = 1200,
    max = 1,
    cmd = "buygunlab",
    allowed = {TEAM_GUNDEALER},
    category = "Оборудование",
})
