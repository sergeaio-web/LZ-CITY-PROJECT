-- ============================================================
--  LZ-CITY :: переключатель HUD  (HUD ZCITY  <->  HUD LZCITY)
--
--  HUD LZCITY — файлы вашего проекта (грузятся как обычно).
--  HUD ZCITY  — оригинальные файлы Z-City, лежат в lua/homigrad/lz_hud_zcity/
--               (их отправляет клиентам обычный загрузчик проекта, при загрузке они
--               только регистрируют функции в LZ.HUDZC и ничего не меняют).
--  Переключение — из настроек (категория LZ-CITY), без перезахода: выбранная версия
--  файлов выполняется заново поверх (те же id хуков, ничего не дублируется).
--
--  Квар:     lz_hud_style   0 = HUD ZCITY, 1 = HUD LZCITY (по умолчанию)
--  Команда:  lz_hud_status  — что выбрано и что реально загружено
--
--  Файл работает из lua/autorun/client/ (или lua/autorun/).
--  Что переключается:
--    HUD (cl_hud: радиальное Q-меню, подсказки), оружейный селектор, ачивки,
--    ESC-меню (панель ZMainMenu) со вкладками «Настройки», «Одежда», «Правила»,
--    «Музыка», а также TAB (скорборд).
--    Переключатель стиля есть в настройках ОБЕИХ версий, так что вернуться
--    обратно можно из любого режима.
--  Какие файлы входят в «HUD» — таблица FILES ниже (можно дополнять).
-- ============================================================
if SERVER then return end

LZ = LZ or {}
LZ.HUDZC = LZ.HUDZC or {}

local FILES = {
    { lz = "homigrad/cl_hud.lua",                      zc = "hud" },
    { lz = "homigrad/hud/cl_weapon_selector.lua",      zc = "weapon_selector" },
    { lz = "homigrad/achievements/cl_achievement.lua", zc = "achievement" },
    { lz = "initpost/menu-n-derma/derma/cl_menu_panel.lua", zc = "menu_panel" },  -- ESC-меню
    -- вкладка «Настройки»: перед загрузкой очищаем список настроек, чтобы пункты не дублировались
    { lz = "initpost/menu-n-derma/derma/cl_menu_options.lua", zc = "options", resetSettings = true },
    -- вкладка «Одежда» (редактор внешности)
    { lz = "homigrad/new_appearance/derma/cl_appearance_editor.lua", zc = "appearance_editor" },
}

local cv_style = CreateClientConVar("lz_hud_style", "1", true, false,
    "ZCITY — оригинальный HUD Z-City, LZCITY — наш HUD. Применяется сразу", 0, 1)

local STYLE_NAME = { [0] = "HUD ZCITY", [1] = "HUD LZCITY" }

-- Что сейчас реально загружено. При старте грузится LZ-версия (обычные файлы проекта).
local applied = 1
local lastError

-- ---------- TAB (скорборд) ----------
-- Оригинальные (LZ) GM:ScoreboardShow/Hide запоминаем один раз и ставим диспетчер,
-- который по выбранному стилю вызывает LZ- или ZC-версию.
local tabShown -- какая версия сейчас открыта (чтобы закрыть именно её)

local function InstallTab()
    if not GAMEMODE then return end
    if not LZ.TabLZ then
        LZ.TabLZ = { Show = GAMEMODE.ScoreboardShow, Hide = GAMEMODE.ScoreboardHide }
    end

    GAMEMODE.ScoreboardShow = function(self, ...)
        local impl = (applied == 0 and LZ.TabZC) or LZ.TabLZ
        tabShown = impl
        if impl and impl.Show then return impl.Show(self, ...) end
    end

    GAMEMODE.ScoreboardHide = function(self, ...)
        local impl = tabShown or LZ.TabLZ
        tabShown = nil
        if impl and impl.Hide then return impl.Hide(self, ...) end
    end
end

local function RunSet(set)
    if set == "zc" then
        local build = LZ.HUDZC["scoreboard"]
        if not build then
            return false, "нет файла TAB ZCITY «scoreboard» (проверьте lua/homigrad/lz_hud_zcity/)"
        end
        local okTab, tab = pcall(build)
        if not okTab then return false, "scoreboard: " .. tostring(tab) end
        LZ.TabZC = { Show = tab.ScoreboardShow, Hide = tab.ScoreboardHide }
    end

    for _, f in ipairs(FILES) do
        local ok, err
        if f.resetSettings and hg and hg.settings then hg.settings.tbl = {} end
        if set == "zc" then
            local fn = LZ.HUDZC[f.zc]
            if not fn then
                return false, "нет файла HUD ZCITY «" .. f.zc .. "» (проверьте lua/homigrad/lz_hud_zcity/)"
            end
            ok, err = pcall(fn)
        else
            -- обёртка-функция нужна, чтобы include искал файл относительно корня lua/
            ok, err = pcall(function() include(f.lz) end)
        end
        if not ok then
            return false, f.zc .. ": " .. tostring(err)
        end
    end
    return true
end

local function Say(text)
    chat.AddText(Color(200, 142, 155), "[LZ-CITY] ", Color(235, 222, 226), text)
end

local function Apply(style, announce)
    InstallTab()
    if style == applied then return end

    local ok, err = RunSet(style == 0 and "zc" or "lz")
    if ok then
        applied = style
        lastError = nil
        if announce then Say("Включён " .. STYLE_NAME[style]) end
        return
    end

    -- не вышло: возвращаем LZ-версию и сбрасываем настройку
    lastError = err
    ErrorNoHalt("[LZ-HUD] Не удалось включить " .. STYLE_NAME[style] .. ": " .. err .. "\n")
    RunSet("lz")
    applied = 1
    RunConsoleCommand("lz_hud_style", "1")
    if announce then Say(STYLE_NAME[style] .. " не загрузился, оставлен HUD LZCITY (подробности в консоли)") end
end

function LZ.GetHUDStyle() return applied end

cvars.AddChangeCallback("lz_hud_style", function(_, _, new)
    local style = tonumber(new) == 0 and 0 or 1
    timer.Simple(0, function() Apply(style, true) end)
end, "LZ_HUD_Style")

-- после загрузки всех файлов проекта применяем сохранённый выбор
hook.Add("InitPostEntity", "LZ_HUD_Style", function()
    timer.Simple(2, function()
        Apply(cv_style:GetInt() == 0 and 0 or 1, false)
    end)
end)

concommand.Add("lz_hud_status", function()
    local n = 0
    for _ in pairs(LZ.HUDZC) do n = n + 1 end
    print(string.format("[LZ-HUD] выбрано: %s | загружено: %s | файлов HUD ZCITY найдено: %d из %d%s",
        STYLE_NAME[cv_style:GetInt() == 0 and 0 or 1], STYLE_NAME[applied], n, #FILES + 1,
        lastError and (" | последняя ошибка: " .. lastError) or ""))
end)
