--[[---------------------------------------------------------------------------
Nordgrad RP: боеприпасы
Стандартные типы боеприпасов DarkRP отключены в
darkrp_config/disabled_defaults.lua и пересоздаются здесь.
Имена типов ("pistol", "smg1", ...) должны совпадать с SWEP.Primary.Ammo
стандартных оружейных классов DarkRP.
---------------------------------------------------------------------------]]

DarkRP.createAmmoType("pistol", {
    name = "Пистолетные патроны",
    model = "models/Items/BoxSRounds.mdl",
    price = 30,
    amountGiven = 24,
    category = "Боеприпасы",
})

DarkRP.createAmmoType("buckshot", {
    name = "Дробь",
    model = "models/Items/BoxBuckshot.mdl",
    price = 50,
    amountGiven = 8,
    category = "Боеприпасы",
})

DarkRP.createAmmoType("smg1", {
    name = "Патроны для ПП и винтовок",
    model = "models/Items/BoxMRounds.mdl",
    price = 80,
    amountGiven = 30,
    category = "Боеприпасы",
})


