--[[---------------------------------------------------------------------------
Nordgrad RP: поставки оружия оружейного торговца
Стандартные поставки DarkRP отключены в darkrp_config/disabled_defaults.lua.
Оружие использует стандартные классы DarkRP (weapon_*2) и потому требует
контент CS:S на сервере и у игроков (см. README).
---------------------------------------------------------------------------]]

DarkRP.createShipment("Пистолет P228", {
    model = "models/weapons/w_pist_p228.mdl",
    entity = "weapon_p2282",
    price = 1850,
    amount = 10,
    separate = true,
    pricesep = 185,
    noship = true,
    allowed = {TEAM_GUNDEALER},
    category = "Пистолеты",
})

DarkRP.createShipment("Пистолет Glock", {
    model = "models/weapons/w_pist_glock18.mdl",
    entity = "weapon_glock2",
    price = 1600,
    amount = 10,
    separate = true,
    pricesep = 160,
    noship = true,
    allowed = {TEAM_GUNDEALER},
    category = "Пистолеты",
})

DarkRP.createShipment("Пистолет Fiveseven", {
    model = "models/weapons/w_pist_fiveseven.mdl",
    entity = "weapon_fiveseven2",
    price = 2050,
    amount = 10,
    separate = true,
    pricesep = 205,
    noship = true,
    allowed = {TEAM_GUNDEALER},
    category = "Пистолеты",
})

DarkRP.createShipment("Пистолет Desert Eagle", {
    model = "models/weapons/w_pist_deagle.mdl",
    entity = "weapon_deagle2",
    price = 2150,
    amount = 10,
    separate = true,
    pricesep = 215,
    noship = true,
    allowed = {TEAM_GUNDEALER},
    category = "Пистолеты",
})

DarkRP.createShipment("Пистолет-пулемёт MP5", {
    model = "models/weapons/w_smg_mp5.mdl",
    entity = "weapon_mp52",
    price = 2200,
    amount = 10,
    separate = false,
    pricesep = nil,
    noship = false,
    allowed = {TEAM_GUNDEALER},
    category = "Винтовки и ПП",
})

DarkRP.createShipment("Пистолет-пулемёт MAC-10", {
    model = "models/weapons/w_smg_mac10.mdl",
    entity = "weapon_mac102",
    price = 2150,
    amount = 10,
    separate = false,
    pricesep = nil,
    noship = false,
    allowed = {TEAM_GUNDEALER},
    category = "Винтовки и ПП",
})

DarkRP.createShipment("Автомат AK47", {
    model = "models/weapons/w_rif_ak47.mdl",
    entity = "weapon_ak472",
    price = 2450,
    amount = 10,
    separate = false,
    pricesep = nil,
    noship = false,
    allowed = {TEAM_GUNDEALER},
    category = "Винтовки и ПП",
})

DarkRP.createShipment("Винтовка M4", {
    model = "models/weapons/w_rif_m4a1.mdl",
    entity = "weapon_m42",
    price = 2450,
    amount = 10,
    separate = false,
    pricesep = nil,
    noship = false,
    allowed = {TEAM_GUNDEALER},
    category = "Винтовки и ПП",
})

DarkRP.createShipment("Помповый дробовик", {
    model = "models/weapons/w_shot_m3super90.mdl",
    entity = "weapon_pumpshotgun2",
    price = 1750,
    amount = 10,
    separate = false,
    pricesep = nil,
    noship = false,
    allowed = {TEAM_GUNDEALER},
    category = "Дробовики",
})

DarkRP.createShipment("Снайперская винтовка", {
    model = "models/weapons/w_snip_g3sg1.mdl",
    entity = "ls_sniper",
    price = 3750,
    amount = 10,
    separate = false,
    pricesep = nil,
    noship = false,
    allowed = {TEAM_GUNDEALER},
    category = "Снайперские винтовки",
})
