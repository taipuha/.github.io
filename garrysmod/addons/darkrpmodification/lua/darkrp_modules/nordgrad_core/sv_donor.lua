--[[---------------------------------------------------------------------------
Nordgrad RP: донатные привилегии
Бонус к зарплате для владельца сервера и донатных групп
(настраивается в sh_config.lua). Реализовано обёрткой над
DarkRP.retrieveSalary: DarkRP выплачивает зарплату через эту функцию
и показывает её значение игрокам, поэтому бонус применяется везде.
---------------------------------------------------------------------------]]

local originalRetrieveSalary = DarkRP.retrieveSalary

function DarkRP.retrieveSalary(ply, callback)
    local multiplier = Nordgrad.DonorMultiplier(ply)

    if multiplier == 1 then
        return originalRetrieveSalary(ply, callback)
    end

    if callback then
        return originalRetrieveSalary(ply, function(amount)
            callback(math.floor((amount or 0) * multiplier))
        end)
    end

    local amount = originalRetrieveSalary(ply)
    return math.floor((amount or 0) * multiplier)
end
