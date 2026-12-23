--[[---------------------------------------------------------------------------
Nordgrad RP: повестки дня (agenda)
ВАЖНО (DarkRP): у одной профессии может быть только ОДНА повестка —
и как менеджера, и как слушателя. Поэтому полиция не включена
в повестку мэра: у неё своя повестка начальника полиции.
---------------------------------------------------------------------------]]

DarkRP.createAgenda("Повестка мэра", TEAM_MAYOR,
    {TEAM_DEPUTY, TEAM_SECRETARY, TEAM_DISPATCHER})

DarkRP.createAgenda("Повестка полиции", TEAM_CHIEF,
    {TEAM_POLICE, TEAM_DETECTIVE, TEAM_TRAFFIC})

DarkRP.createAgenda("Дела синдиката", TEAM_MOBBOSS,
    {TEAM_CRIMINAL, TEAM_ROBBER, TEAM_LOCKPICKER})
