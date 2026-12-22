--[[---------------------------------------------------------------------------
Nordgrad RP: группы понижения (demote)
Если полицейского понижают, он временно лишается доступа ко всем
профессиям своей группы, равно как и преступник.
---------------------------------------------------------------------------]]

DarkRP.createDemoteGroup("Полиция",
    {TEAM_POLICE, TEAM_DETECTIVE, TEAM_TRAFFIC, TEAM_CHIEF})

DarkRP.createDemoteGroup("Криминал",
    {TEAM_CRIMINAL, TEAM_ROBBER, TEAM_LOCKPICKER, TEAM_MOBBOSS})
