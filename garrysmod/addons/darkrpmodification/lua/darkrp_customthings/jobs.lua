--[[---------------------------------------------------------------------------
Nordgrad RP: профессии (30)
Стандартные профессии DarkRP отключены в darkrp_config/disabled_defaults.lua.
Точки возрождения берутся из карты rp_nordgrad_summer (см. модуль nordgrad_map).
---------------------------------------------------------------------------]]

--[][][][][][][][][][][][][][][][][][][][]
-- Определение стартовой профессии и гражданских полицейских сил
--[][][][][][][][][][][][][][][][][][][][]

--[][][][][][][][][][][][][][][][][][][][]
-- ГРАЖДАНЕ
--[][][][][][][][][][][][][][][][][][][][]

TEAM_CITIZEN = DarkRP.createJob("Житель", {
    color = Color(50, 205, 50, 255),
    model = {
        "models/player/Group01/male_01.mdl",
        "models/player/Group01/male_02.mdl",
        "models/player/Group01/female_01.mdl",
        "models/player/Group01/female_06.mdl",
    },
    description = [[Обычный житель Нордграда. Устраивайтесь на работу,
покупайте дома и гаражи, открывайте бизнес.]],
    weapons = {},
    command = "citizen",
    max = 0,
    salary = GAMEMODE.Config.normalsalary,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Граждане",
})

TEAM_HOBO = DarkRP.createJob("Бомж", {
    color = Color(115, 80, 50, 255),
    model = {
        "models/player/monk.mdl",
        "models/player/odessa.mdl",
    },
    description = [[У вас нет дома и работы. Выживайте как можете:
попрошайничайте, ищите еду и тёплый угол.]],
    weapons = {},
    command = "hobo",
    max = 5,
    salary = 0,
    admin = 0,
    vote = false,
    hasLicense = false,
    hobo = true,
    category = "Граждане",
})

TEAM_STUDENT = DarkRP.createJob("Студент", {
    color = Color(80, 180, 220, 255),
    model = {
        "models/player/Group01/female_02.mdl",
        "models/player/Group01/male_03.mdl",
        "models/player/alyx.mdl",
    },
    description = [[Вы учитесь в городском колледже. Подрабатывайте,
чтобы оплачивать жильё в общежитии и покупки.]],
    weapons = {},
    command = "student",
    max = 0,
    salary = 20,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Граждане",
})

TEAM_BUILDER = DarkRP.createJob("Строитель", {
    color = Color(230, 160, 60, 255),
    model = {
        "models/player/Group01/male_04.mdl",
        "models/player/Group01/male_09.mdl",
    },
    description = [[Строитель городской инфраструктуры. Помогайте
гражданам ремонтировать и перестраивать здания.]],
    weapons = {},
    command = "builder",
    max = 4,
    salary = 55,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Граждане",
})

TEAM_JOURNALIST = DarkRP.createJob("Журналист", {
    color = Color(220, 220, 120, 255),
    model = {
        "models/player/alyx.mdl",
        "models/player/Group01/female_03.mdl",
        "models/player/Group01/male_06.mdl",
    },
    description = [[Корреспондент городской газеты. Освещайте события
в Нордграде и берите интервью у жителей и властей.]],
    weapons = {},
    command = "journalist",
    max = 2,
    salary = 50,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Граждане",
})

--[][][][][][][][][][][][][][][][][][][][]
-- МЭРИЯ И ГОРОДСКИЕ СЛУЖБЫ
--[][][][][][][][][][][][][][][][][][][][]

TEAM_MAYOR = DarkRP.createJob("Мэр", {
    color = Color(150, 20, 20, 255),
    model = "models/player/breen.mdl",
    description = [[Глава Нордграда. Издавайте законы, выдавайте
лицензии и ордера, объявляйте локдауны.]],
    weapons = {},
    command = "mayor",
    max = 1,
    salary = 150,
    admin = 0,
    vote = true,
    hasLicense = false,
    mayor = true,
    category = "Мэрия и службы",
})

TEAM_DEPUTY = DarkRP.createJob("Заместитель мэра", {
    color = Color(170, 60, 60, 255),
    model = "models/player/eli.mdl",
    description = [[Правая рука мэра. Помогает управлять городом
и замещает мэра в его отсутствие.]],
    weapons = {},
    command = "deputy",
    max = 1,
    salary = 110,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Мэрия и службы",
})

TEAM_SECRETARY = DarkRP.createJob("Секретарь администрации", {
    color = Color(200, 130, 130, 255),
    model = {
        "models/player/mossman.mdl",
        "models/player/Group01/female_04.mdl",
    },
    description = [[Принимает посетителей в администрации, ведёт
документы и помогает мэру с городскими делами.]],
    weapons = {},
    command = "secretary",
    max = 2,
    salary = 70,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Мэрия и службы",
})

TEAM_JUDGE = DarkRP.createJob("Судья", {
    color = Color(120, 120, 130, 255),
    model = "models/player/kleiner.mdl",
    description = [[Проводит судебные заседания и выносит решения
по спорным делам жителей города.]],
    weapons = {},
    command = "judge",
    max = 1,
    salary = 110,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Мэрия и службы",
})

TEAM_LAWYER = DarkRP.createJob("Юрист", {
    color = Color(140, 140, 180, 255),
    model = "models/player/barney.mdl",
    description = [[Защищает интересы граждан в суде и консультирует
жителей по правовым вопросам.]],
    weapons = {},
    command = "lawyer",
    max = 2,
    salary = 80,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Мэрия и службы",
})

TEAM_DISPATCHER = DarkRP.createJob("Диспетчер 112", {
    color = Color(60, 60, 60, 255),
    model = {
        "models/player/police_fem.mdl",
        "models/player/Group01/female_05.mdl",
    },
    description = [[Принимает экстренные вызовы по номеру 112 в службе
112 на севере города. Координирует полицию, медиков и МЧС.
Используйте пульт диспетчера в помещении службы.]],
    weapons = {},
    command = "dispatcher",
    max = 2,
    salary = 85,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Мэрия и службы",
})

--[][][][][][][][][][][][][][][][][][][][]
-- ПОЛИЦИЯ
--[][][][][][][][][][][][][][][][][][][][]

TEAM_POLICE = DarkRP.createJob("Патрульный полицейский", {
    color = Color(20, 20, 255, 255),
    model = {
        "models/player/police.mdl",
        "models/player/police_fem.mdl",
    },
    description = [[Следите за порядком в Нордграде. Арестовывайте
нарушителей дубинкой, надевайте наручники, проверяйте оружие
и оформляйте ордера обыска.]],
    weapons = {"arrest_stick", "unarrest_stick", "stunstick", "door_ram", "weaponchecker", "nordgrad_cuffs", "weapon_p2282"},
    command = "police",
    max = 5,
    salary = 70,
    admin = 0,
    vote = false,
    hasLicense = true,
    ammo = {
        ["pistol"] = 48,
    },
    category = "Полиция",
})

TEAM_DETECTIVE = DarkRP.createJob("Оперуполномоченный", {
    color = Color(40, 60, 160, 255),
    model = "models/player/barney.mdl",
    description = [[Расследуете преступления, ведёте розыск и сбор
доказательств. Можете арестовывать и обыскивать по ордеру.]],
    weapons = {"arrest_stick", "unarrest_stick", "stunstick", "weaponchecker", "nordgrad_cuffs", "weapon_p2282"},
    command = "detective",
    max = 2,
    salary = 85,
    admin = 0,
    vote = false,
    hasLicense = true,
    ammo = {
        ["pistol"] = 48,
    },
    category = "Полиция",
})

TEAM_TRAFFIC = DarkRP.createJob("Дорожный инспектор", {
    color = Color(60, 120, 255, 255),
    model = {
        "models/player/police_fem.mdl",
        "models/player/police.mdl",
    },
    description = [[Контролирует дорожное движение и парковку,
останавливает нарушителей и следит за порядком на улицах.]],
    weapons = {"arrest_stick", "unarrest_stick", "stunstick", "weaponchecker", "nordgrad_cuffs"},
    command = "traffic",
    max = 2,
    salary = 70,
    admin = 0,
    vote = false,
    hasLicense = true,
    category = "Полиция",
})

TEAM_CHIEF = DarkRP.createJob("Начальник полиции", {
    color = Color(10, 10, 180, 255),
    model = {
        "models/player/police.mdl",
        "models/player/combine_soldier_prisonguard.mdl",
    },
    description = [[Руководитель отдела полиции. Координирует
подразделение, выдаёт ордера и ставит преступников в розыск.]],
    weapons = {"arrest_stick", "unarrest_stick", "stunstick", "door_ram", "weaponchecker", "nordgrad_cuffs", "weapon_p2282"},
    command = "chief",
    max = 1,
    salary = 120,
    admin = 0,
    vote = false,
    hasLicense = true,
    chief = true,
    NeedToChangeFrom = TEAM_POLICE,
    ammo = {
        ["pistol"] = 72,
    },
    category = "Полиция",
})

-- Профессии, относящиеся к гражданским силам правопорядка
-- (могут выписывать ордера, объявлять розыск и пользоваться /g)
GAMEMODE.CivilProtection = {
    [TEAM_POLICE] = true,
    [TEAM_DETECTIVE] = true,
    [TEAM_TRAFFIC] = true,
    [TEAM_CHIEF] = true,
    [TEAM_MAYOR] = true,
    [TEAM_DISPATCHER] = true,
}

--[][][][][][][][][][][][][][][][][][][][]
-- МЕДИКИ И СПАСАТЕЛИ
--[][][][][][][][][][][][][][][][][][][][]

TEAM_MEDIC = DarkRP.createJob("Врач", {
    color = Color(47, 179, 79, 255),
    model = {
        "models/player/Group03m/male_01.mdl",
        "models/player/Group03m/male_02.mdl",
        "models/player/mossman.mdl",
    },
    description = [[Лечите раненых аптечкой. Если игрок в тяжёлом
состоянии (без сознания), используйте дефибриллятор, чтобы
вернуть его к жизни до того, как он истечёт кровью.]],
    weapons = {"med_kit", "nordgrad_defib"},
    command = "medic",
    max = 3,
    salary = 75,
    admin = 0,
    vote = false,
    hasLicense = false,
    medic = true,
    category = "Медики и спасатели",
})

TEAM_SURGEON = DarkRP.createJob("Хирург", {
    color = Color(30, 160, 90, 255),
    model = {
        "models/player/Group03m/male_03.mdl",
        "models/player/mossman_arctic.mdl",
    },
    description = [[Старший врач больницы. Лечите тяжёлых пациентов
и проводите реанимацию дефибриллятором.]],
    weapons = {"med_kit", "nordgrad_defib"},
    command = "surgeon",
    max = 1,
    salary = 110,
    admin = 0,
    vote = false,
    hasLicense = false,
    medic = true,
    NeedToChangeFrom = TEAM_MEDIC,
    category = "Медики и спасатели",
})

TEAM_PARAMEDIC = DarkRP.createJob("Фельдшер", {
    color = Color(90, 200, 120, 255),
    model = {
        "models/player/Group03m/male_04.mdl",
        "models/player/Group03/female_01.mdl",
    },
    description = [[Выезжаете на вызовы скорой помощи, оказываете
первую помощь и реанимируете пострадавших дефибриллятором.]],
    weapons = {"med_kit", "nordgrad_defib"},
    command = "paramedic",
    max = 2,
    salary = 65,
    admin = 0,
    vote = false,
    hasLicense = false,
    medic = true,
    category = "Медики и спасатели",
})

TEAM_RESCUE = DarkRP.createJob("Спасатель МЧС", {
    color = Color(230, 110, 30, 255),
    model = {
        "models/player/Group01/male_07.mdl",
        "models/player/Group01/male_08.mdl",
    },
    description = [[Спасатель городской службы МЧС. Тушите пожары,
спасайте пострадавших и реанимируйте их дефибриллятором.]],
    weapons = {"nordgrad_defib"},
    command = "rescue",
    max = 3,
    salary = 80,
    admin = 0,
    vote = false,
    hasLicense = false,
    medic = true,
    category = "Медики и спасатели",
})

TEAM_FIREFIGHTER = DarkRP.createJob("Пожарный", {
    color = Color(220, 60, 30, 255),
    model = {
        "models/player/Group01/male_09.mdl",
        "models/player/combine_soldier.mdl",
    },
    description = [[Боретесь с пожарами в Нордграде и помогаете
спасателям эвакуировать людей из опасных зон.]],
    weapons = {"nordgrad_defib"},
    command = "firefighter",
    max = 3,
    salary = 70,
    admin = 0,
    vote = false,
    hasLicense = false,
    medic = true,
    category = "Медики и спасатели",
})

--[][][][][][][][][][][][][][][][][][][][]
-- КРИМИНАЛ
--[][][][][][][][][][][][][][][][][][][][]

TEAM_CRIMINAL = DarkRP.createJob("Преступник", {
    color = Color(100, 100, 100, 255),
    model = {
        "models/player/Group03/male_02.mdl",
        "models/player/Group03/male_05.mdl",
        "models/player/Group03/female_02.mdl",
    },
    description = [[Живёте вне закона. Зарабатывайте печатным станком
денег и нарколабораторией, но берегитесь полиции.]],
    weapons = {},
    command = "criminal",
    max = 6,
    salary = 0,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Криминал",
})

TEAM_ROBBER = DarkRP.createJob("Грабитель", {
    color = Color(80, 80, 80, 255),
    model = {
        "models/player/Group03/male_03.mdl",
        "models/player/Group03/male_08.mdl",
    },
    description = [[Специализируетесь на взломе дверей и ограблениях.
Отмычка поможет проникнуть в чужие дома.]],
    weapons = {"lockpick"},
    command = "robber",
    max = 3,
    salary = 0,
    admin = 0,
    vote = false,
    hasLicense = false,
    NeedToChangeFrom = TEAM_CRIMINAL,
    category = "Криминал",
})

TEAM_LOCKPICKER = DarkRP.createJob("Взломщик", {
    color = Color(90, 90, 70, 255),
    model = {
        "models/player/Group03/male_06.mdl",
        "models/player/Group03/female_04.mdl",
    },
    description = [[Профессиональный взломщик. Берегитесь камер
и патрулей: полиция вправе вас арестовать.]],
    weapons = {"lockpick"},
    command = "lockpicker",
    max = 2,
    salary = 0,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Криминал",
})

TEAM_MOBBOSS = DarkRP.createJob("Босс мафии", {
    color = Color(30, 30, 30, 255),
    model = "models/player/odessa.mdl",
    description = [[Глава преступного синдиката Нордграда. Руководите
бандой, держите печатные станки и лаборатории под контролем.]],
    weapons = {"lockpick", "weapon_deagle2"},
    command = "mobboss",
    max = 1,
    salary = 40,
    admin = 0,
    vote = true,
    hasLicense = false,
    ammo = {
        ["pistol"] = 36,
    },
    category = "Криминал",
})

--[][][][][][][][][][][][][][][][][][][][]
-- БИЗНЕС
--[][][][][][][][][][][][][][][][][][][][]

TEAM_CAFE = DarkRP.createJob("Владелец кафе", {
    color = Color(210, 140, 90, 255),
    model = {
        "models/player/Group01/female_06.mdl",
        "models/player/Group01/male_05.mdl",
    },
    description = [[Владелец кафе «Полярная ночь». Кормите жителей
города и зарабатывайте на продажах.]],
    weapons = {},
    command = "cafe",
    max = 2,
    salary = 60,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Бизнес",
})

TEAM_SHOPKEEPER = DarkRP.createJob("Продавец магазина", {
    color = Color(180, 190, 80, 255),
    model = {
        "models/player/Group01/female_01.mdl",
        "models/player/Group01/male_01.mdl",
    },
    description = [[Работаете в магазине «Продукты». Обслуживайте
покупателей и следите за прилавками.]],
    weapons = {},
    command = "shopkeeper",
    max = 2,
    salary = 55,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Бизнес",
})

TEAM_GUNDEALER = DarkRP.createJob("Оружейный торговец", {
    color = Color(200, 170, 30, 255),
    model = "models/player/odessa.mdl",
    description = [[Продаёте оружие и боеприпасы в оружейном магазине.
Заказывайте поставки через F4 и продавайте их клиентам.]],
    weapons = {"weapon_p2282"},
    command = "gundealer",
    max = 2,
    salary = 60,
    admin = 0,
    vote = false,
    hasLicense = true,
    ammo = {
        ["pistol"] = 24,
    },
    category = "Бизнес",
})

TEAM_BANKER = DarkRP.createJob("Банкир", {
    color = Color(120, 180, 140, 255),
    model = {
        "models/player/mossman.mdl",
        "models/player/Group01/female_03.mdl",
    },
    description = [[Сотрудник банка «Север». Помогайте клиентам
с вкладами и проверяйте законность их оружия.]],
    weapons = {"weaponchecker"},
    command = "banker",
    max = 2,
    salary = 85,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Бизнес",
})

TEAM_SECURITY = DarkRP.createJob("Охранник", {
    color = Color(150, 150, 160, 255),
    model = {
        "models/player/Group01/male_08.mdl",
        "models/player/Group01/female_02.mdl",
    },
    description = [[Охраняйте банк и общественные здания. Следите
за порядком и пресекайте нарушения дубинкой.]],
    weapons = {"stunstick"},
    command = "security",
    max = 2,
    salary = 60,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Бизнес",
})

TEAM_WAREHOUSE = DarkRP.createJob("Владелец склада", {
    color = Color(160, 130, 90, 255),
    model = {
        "models/player/Group01/male_06.mdl",
        "models/player/Group01/female_04.mdl",
    },
    description = [[Хозяин городского склада. Организуйте хранение
товаров и следите за порядком на складе.]],
    weapons = {},
    command = "warehouse",
    max = 1,
    salary = 70,
    admin = 0,
    vote = false,
    hasLicense = false,
    category = "Бизнес",
})

--[][][][][][][][][][][][][][][][][][][][]
-- Стартовая профессия для новых игроков (переменная уже определена выше)
--[][][][][][][][][][][][][][][][][][][][]

GAMEMODE.DefaultTeam = TEAM_CITIZEN
