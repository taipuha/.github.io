--[[---------------------------------------------------------------------------
Nordgrad RP: раздача файлов клиентам (FastDL)
Текстуры карты лежат в аддоне nordgrad_content (materials/nordgrad и
materials/skybox). Этот файл регистрирует их для загрузки клиентами
при подключении, если сервер настроен на FastDL/обычную раздачу файлов.
Если аддон опубликован в Steam Workshop, раздачу можно отключить.
---------------------------------------------------------------------------]]

local function addMaterialsIn(folder)
    local files = file.Find(folder .. "/*.*", "GAME")
    if not files then return end

    for _, fileName in ipairs(files) do
        resource.AddFile(folder .. "/" .. fileName)
    end
end

addMaterialsIn("materials/nordgrad")
addMaterialsIn("materials/skybox")
