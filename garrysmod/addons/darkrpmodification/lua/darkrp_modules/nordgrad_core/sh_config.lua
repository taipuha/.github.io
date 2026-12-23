--[[---------------------------------------------------------------------------
Nordgrad RP: общая конфигурация сервера
Этот файл выполняется на сервере и на клиентах. Меняйте значения здесь.
---------------------------------------------------------------------------]]

Nordgrad = Nordgrad or {}

-- SteamID64 владельца сервера. Владелец автоматически получает
-- максимальный донатный бонус к зарплате (см. Nordgrad.OwnerSalaryMultiplier).
-- Пример: Nordgrad.OwnerSteamID64 = "76561198000000000"
Nordgrad.OwnerSteamID64 = ""

-- Донатные группы (указываются user-группы из админ-модa, например ULX).
-- salaryMultiplier: во сколько раз увеличивается зарплата профессии.
Nordgrad.DonorGroups = {
    ["donator"] = {salaryMultiplier = 1.25, label = "Донатер"},
    ["vip"] = {salaryMultiplier = 1.15, label = "VIP"},
}

-- Множитель зарплаты владельца сервера.
Nordgrad.OwnerSalaryMultiplier = 1.5

-- Состояние "без сознания" после смертельного урона (см. sv_defib.lua):
-- сколько секунд есть у медика на реанимацию дефибриллятором.
Nordgrad.DyingTime = 120

-- Через сколько секунд после потери сознания игрок может сам
-- возродиться: любая клавиша или клик мыши (см. sv_defib.lua).
Nordgrad.DyingRespawnDelay = 7

-- Здоровье, с которым игрок встаёт после дефибриллятора.
Nordgrad.ReviveHealth = 50

-- Время непрерывного воздействия дефибриллятора (секунды).
Nordgrad.DefibTime = 3

-- Максимум одновременно активных вызовов 112.
Nordgrad.MaxCalls = 25

--[][][][][][][][][][][][][][][][][][][][]
-- Вспомогательные функции (общие для сервера и клиента)
--[][][][][][][][][][][][][][][][][][][][]

function Nordgrad.IsOwner(ply)
    if not IsValid(ply) then return false end
    if Nordgrad.OwnerSteamID64 == "" then return false end
    return ply:SteamID64() == Nordgrad.OwnerSteamID64
end

-- Возвращает множитель зарплаты игрока с учётом владельца и донат-групп.
function Nordgrad.DonorMultiplier(ply)
    if not IsValid(ply) then return 1 end

    local best = 1

    if Nordgrad.IsOwner(ply) then
        best = math.max(best, Nordgrad.OwnerSalaryMultiplier)
    end

    for group, data in pairs(Nordgrad.DonorGroups) do
        if ply:IsUserGroup(group) then
            best = math.max(best, data.salaryMultiplier or 1)
        end
    end

    return best
end

function Nordgrad.IsDonor(ply)
    return Nordgrad.DonorMultiplier(ply) > 1
end

-- Является ли игрок диспетчером службы 112.
-- Переменная TEAM_DISPATCHER появляется после загрузки профессий,
-- поэтому проверка выполняется в момент вызова, а не при загрузке файла.
function Nordgrad.IsDispatcher(ply)
    if not IsValid(ply) then return false end
    if not TEAM_DISPATCHER then return false end
    return ply:Team() == TEAM_DISPATCHER
end
