--[[---------------------------------------------------------------------------
Nordgrad RP: повестки дня (agenda)
Мэр редактирует повестку города, полиция видит свою; босс мафии ведёт
повестку преступного синдиката.
---------------------------------------------------------------------------]]

DarkRP.createAgenda("Повестка мэра", TEAM_MAYOR,
    {TEAM_DEPUTY, TEAM_SECRETARY, TEAM_POLICE, TEAM_DETECTIVE, TEAM_TRAFFIC, TEAM_CHIEF, TEAM_DISPATCHER})

DarkRP.createAgenda("Повестка полиции", TEAM_CHIEF,
    {TEAM_POLICE, TEAM_DETECTIVE, TEAM_TRAFFIC})

DarkRP.createAgenda("Дела синдиката", TEAM_MOBBOSS,
    {TEAM_CRIMINAL, TEAM_ROBBER, TEAM_LOCKPICKER})
