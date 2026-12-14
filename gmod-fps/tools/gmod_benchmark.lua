--[[----------------------------------------------------------------------------
  Garry's Mod — клиентский авто-бенчмарк (gmod_benchmark.lua)

  Куда кладётся:  GarrysMod\garrysmod\lua\autorun\client\zz_gmod_fps_benchmark.lua
  Кто кладёт:     gmod-test.ps1 (кнопка «Запустить тест»), сам же и убирает.

  Что делает (только штатные функции GMod, ничего не меняет в настройках,
  не требует sv_cheats, не трогает аддоны и не патчит движок):
    1) ждёт загрузки карты в одиночной игре;
    2) через WARMUP_SEC секунд после загрузки считает FPS по RealFrameTime()
       в течение WINDOW_SEC секунд;
    3) пишет отчёт в GarrysMod\garrysmod\data\gmod_fps_benchmark.txt
       (разрешённый путь для file.Write — только папка data, файл .txt).

  Отчёт потом читает gmod-test.ps1 и показывает в окне с кнопкой «Копировать».
--------------------------------------------------------------------------------]]

if not CLIENT then return end

local WINDOW_SEC = 15   -- длительность замера, сек
local WARMUP_SEC = 5    -- прогрев после загрузки карты, сек

local CVARS = {
    -- многопоточность / лимиты
    "gmod_mcore_test", "mat_queue_mode",
    "cl_threaded_bone_setup", "cl_threaded_client_leaf_system",
    "r_threaded_client_shadow_manager", "r_threaded_particles",
    "r_threaded_renderables", "r_queued_ropes", "studio_queue_mode",
    "fps_max", "mat_powersavingsmode", "engine_no_focus_sleep",
    -- качество картинки (то, что «высокие настройки = больше FPS»)
    "r_rootlod", "r_lod", "mat_picmip", "mat_reducefillrate",
    "r_shadows", "r_shadowrendertotexture", "r_flashlightdepthtexture",
    "r_WaterDrawReflection", "r_WaterDrawRefraction",
    "r_waterforceexpensive", "r_waterforcereflectentities",
    "mat_hdr_level", "mat_colorcorrection", "mat_specular", "mat_bumpmap",
    "mat_antialias", "mat_aaquality", "mat_forceaniso", "mat_trilinear",
    "mat_vsync", "mat_motion_blur_enabled",
    "r_drawdetailprops", "mat_reduceparticles", "r_drawflecks",
    "r_shadowmaxrendered", "r_maxdlights", "r_dynamic",
    "r_3dsky", "r_drawmodeldecals", "r_decalstaticprops",
    "mat_dxlevel",
}

local state = "waiting"       -- waiting -> warmup -> measure -> done
local startTime = 0
local warmupTime = 0
local samples = 0
local sumDt = 0
local minDt = math.huge
local maxDt = 0
local done = false
local checkCooldown = 0

local function safeConVar(name)
    local v = GetConVar(name)
    if not v then return nil end
    local ok, val = pcall(function() return v:GetString() end)
    if ok and val ~= nil then return tostring(val) end
    ok, val = pcall(function() return tostring(v:GetFloat()) end)
    if ok and val ~= nil then return val end
    return nil
end

local function getOS()
    local osName = "unknown"
    if system then
        if system.IsWindows then
            local ok, r = pcall(system.IsWindows)
            if ok and r then osName = "Windows" end
        end
        if osName == "unknown" and system.IsOSX then
            local ok, r = pcall(system.IsOSX)
            if ok and r then osName = "macOS" end
        end
        if osName == "unknown" and system.IsLinux then
            local ok, r = pcall(system.IsLinux)
            if ok and r then osName = "Linux" end
        end
    end
    return osName
end

local function getArch()
    local ok, a = pcall(function() return jit and jit.arch end)
    if ok and a then return tostring(a) end
    return "unknown"
end

local function safeGameMap()
    local ok, v = pcall(function() return game.GetMap() end)
    if ok and v then return tostring(v) end
    return "n/a"
end

local function safeGamemode()
    local ok, v = pcall(function() return engine.ActiveGamemode() end)
    if ok and v then return tostring(v) end
    return "n/a"
end

local function buildReport()
    local lines = {}
    local function add(k, v)
        if v == nil then v = "n/a" end
        lines[#lines + 1] = tostring(k) .. "=" .. tostring(v)
    end

    add("report", "gmod_fps_benchmark")
    add("timestamp", os.date("%Y-%m-%d %H:%M:%S"))
    add("os_lua", getOS())
    add("lua_arch", getArch())
    add("map", safeGameMap())
    add("gamemode", safeGamemode())
    add("singleplayer", tostring((game and game.SinglePlayer and game.SinglePlayer()) or false))
    add("screen", tostring(ScrW()) .. "x" .. tostring(ScrH()))
    local okDx, dx = pcall(function() return render.GetDXLevel() end)
    add("dxlevel", okDx and tostring(dx) or "n/a")
    add("fps_window_sec", WINDOW_SEC)
    add("fps_warmup_sec", WARMUP_SEC)

    for i = 1, #CVARS do
        add("cvar_" .. CVARS[i], safeConVar(CVARS[i]) or "unset")
    end

    if samples > 0 then
        local avgDt = sumDt / samples
        add("fps_samples", samples)
        add("fps_avg", string.format("%.2f", 1 / avgDt))
        add("fps_min", string.format("%.2f", 1 / maxDt))
        add("fps_max", string.format("%.2f", 1 / minDt))
        add("frametime_avg_ms", string.format("%.3f", avgDt * 1000))
        add("frametime_max_ms", string.format("%.3f", maxDt * 1000))
    else
        add("fps_samples", 0)
        add("fps_avg", "0")
        add("fps_min", "0")
        add("fps_max", "0")
    end
    add("status", "ok")
    return table.concat(lines, "\n") .. "\n"
end

local function writeReport()
    local ok, err = pcall(function()
        file.Write("gmod_fps_benchmark.txt", buildReport())
    end)
    if not ok then
        print("[gmod_fps_benchmark] write failed: " .. tostring(err))
    end
end

local function tryStartWarmup()
    if state ~= "waiting" then return end
    local ok, ply = pcall(LocalPlayer)
    if ok and IsValid(ply) and game.SinglePlayer() then
        state = "warmup"
        warmupTime = RealTime() + WARMUP_SEC
        print("[gmod_fps_benchmark] map loaded, warmup " .. WARMUP_SEC .. "s")
    end
end

hook.Add("InitPostEntity", "gmod_fps_benchmark_start", function()
    if done then return end
    tryStartWarmup()
end)

hook.Add("Think", "gmod_fps_benchmark_tick", function()
    if done then return end

    if state == "waiting" then
        if RealTime() >= checkCooldown then
            checkCooldown = RealTime() + 1
            tryStartWarmup()
        end
        return
    end

    if state == "warmup" then
        if RealTime() >= warmupTime then
            state = "measure"
            startTime = RealTime()
            samples = 0
            sumDt = 0
            minDt = math.huge
            maxDt = 0
            print("[gmod_fps_benchmark] measuring for " .. WINDOW_SEC .. "s")
        end
        return
    end

    if state == "measure" then
        local dt = RealFrameTime()
        if dt and dt > 0 and dt < 1 then
            samples = samples + 1
            sumDt = sumDt + dt
            if dt < minDt then minDt = dt end
            if dt > maxDt then maxDt = dt end
        end
        if RealTime() - startTime >= WINDOW_SEC then
            done = true
            state = "done"
            writeReport()
            print("[gmod_fps_benchmark] done, report written to data/gmod_fps_benchmark.txt")
        end
    end
end)
