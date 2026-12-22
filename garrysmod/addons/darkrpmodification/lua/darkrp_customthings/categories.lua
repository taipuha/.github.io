--[[---------------------------------------------------------------------------
Nordgrad RP: категории меню F4
Категории создаются здесь, а профессии/предметы указывают их по имени
в поле category. Все имена должны совпадать буква в букву.
---------------------------------------------------------------------------]]

-- Профессии ---------------------------------------------------------------

DarkRP.createCategory{
    name = "Граждане",
    categorises = "jobs",
    startExpanded = true,
    color = Color(70, 140, 70, 255),
    sortOrder = 10,
}

DarkRP.createCategory{
    name = "Мэрия и службы",
    categorises = "jobs",
    startExpanded = true,
    color = Color(90, 110, 160, 255),
    sortOrder = 20,
}

DarkRP.createCategory{
    name = "Полиция",
    categorises = "jobs",
    startExpanded = true,
    color = Color(40, 70, 200, 255),
    sortOrder = 30,
}

DarkRP.createCategory{
    name = "Медики и спасатели",
    categorises = "jobs",
    startExpanded = true,
    color = Color(180, 60, 60, 255),
    sortOrder = 40,
}

DarkRP.createCategory{
    name = "Бизнес",
    categorises = "jobs",
    startExpanded = true,
    color = Color(190, 150, 40, 255),
    sortOrder = 50,
}

DarkRP.createCategory{
    name = "Криминал",
    categorises = "jobs",
    startExpanded = false,
    color = Color(120, 40, 40, 255),
    sortOrder = 60,
}

-- Предметы (сущности, которые можно купить) ------------------------------

DarkRP.createCategory{
    name = "Оборудование",
    categorises = "entities",
    startExpanded = true,
    color = Color(90, 90, 90, 255),
    sortOrder = 100,
}

-- Оружие: ящики поставок --------------------------------------------------

DarkRP.createCategory{
    name = "Пистолеты",
    categorises = "shipments",
    startExpanded = true,
    color = Color(120, 120, 120, 255),
    sortOrder = 100,
}

DarkRP.createCategory{
    name = "Винтовки и ПП",
    categorises = "shipments",
    startExpanded = true,
    color = Color(120, 120, 120, 255),
    sortOrder = 110,
}

DarkRP.createCategory{
    name = "Дробовики",
    categorises = "shipments",
    startExpanded = true,
    color = Color(120, 120, 120, 255),
    sortOrder = 120,
}

DarkRP.createCategory{
    name = "Снайперские винтовки",
    categorises = "shipments",
    startExpanded = true,
    color = Color(120, 120, 120, 255),
    sortOrder = 130,
}

-- Оружие: покупка поштучно (те же имена, отдельный вид) ------------------

DarkRP.createCategory{
    name = "Пистолеты",
    categorises = "weapons",
    startExpanded = true,
    color = Color(120, 120, 120, 255),
    sortOrder = 100,
}

DarkRP.createCategory{
    name = "Винтовки и ПП",
    categorises = "weapons",
    startExpanded = true,
    color = Color(120, 120, 120, 255),
    sortOrder = 110,
}

DarkRP.createCategory{
    name = "Дробовики",
    categorises = "weapons",
    startExpanded = true,
    color = Color(120, 120, 120, 255),
    sortOrder = 120,
}

DarkRP.createCategory{
    name = "Снайперские винтовки",
    categorises = "weapons",
    startExpanded = true,
    color = Color(120, 120, 120, 255),
    sortOrder = 130,
}

-- Боеприпасы ---------------------------------------------------------------

DarkRP.createCategory{
    name = "Боеприпасы",
    categorises = "ammo",
    startExpanded = true,
    color = Color(140, 120, 80, 255),
    sortOrder = 100,
}
