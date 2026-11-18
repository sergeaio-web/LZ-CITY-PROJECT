-- ============================================================
--  LZ-CITY :: дополнения для ESC-меню в стиле ZCITY
--    * LZ.UTF8Upper        — верхний регистр с поддержкой кириллицы
--    * LZ.MenuMusic        — музыка меню (те же треки, что и в LZ-меню)
--    * LZ.Rules            — текст правил сервера
--    * LZ.DrawRulesMenuZC  — вкладка «Правила» в стиле ZCITY
--  Правила редактируются в таблице LZ.Rules ниже.
-- ============================================================
LZ = LZ or {}

-- ---------- верхний регистр (кириллица + латиница) ----------
function LZ.UTF8Upper(s)
    local ok, res = pcall(function()
        local out = {}
        for _, cp in utf8.codes(s) do
            if cp >= 0x430 and cp <= 0x44F then cp = cp - 32
            elseif cp == 0x451 then cp = 0x401
            elseif cp >= 97 and cp <= 122 then cp = cp - 32 end
            out[#out + 1] = utf8.char(cp)
        end
        return table.concat(out)
    end)
    return ok and res or string.upper(s)
end

-- ---------- музыка меню ----------
LZ.MenuMusic = LZ.MenuMusic or {}
local M = LZ.MenuMusic

local VOLUME = 0.5
local TRACKS = {
    { path = "sound/lmz/menu_music.mp3",        name = "Menu Theme" },
    { path = "sound/lmz/intro.mp3",             name = "Intro" },
    { path = "sound/lmz/field_of_memories.mp3", name = "Field of Memories" },
    { path = "sound/lmz/defense_waves.mp3",     name = "Defense Waves" },
}

local station
local loading, wanted, started = false, false, false
local pos, loadId, index = 0, 0, 0
local history = {}

-- тот же cookie, что и у LZ-меню: настройка «Музыка: ВКЛ/ВЫКЛ» общая
function M.IsEnabled() return cookie.GetString("lmz_menu_music", "1") == "1" end
function M.SetEnabled(on) cookie.Set("lmz_menu_music", on and "1" or "0") end

function M.TrackName()
    local t = TRACKS[index]
    return t and t.name or "—"
end

local function Load(startPos)
    local track = TRACKS[index]
    if not track then return end

    loadId = loadId + 1
    local myId = loadId

    if IsValid(station) then station:Stop() end
    station, started, loading = nil, false, true

    sound.PlayFile(track.path, "noblock noplay", function(st, errCode, errStr)
        if myId ~= loadId then
            if IsValid(st) then st:Stop() end
            return
        end
        loading = false
        if not IsValid(st) then
            print("[LZ] Не удалось запустить музыку меню:", track.path, errCode, errStr)
            return
        end
        st:SetVolume(VOLUME)
        if startPos and startPos > 0 then st:SetTime(startPos) end
        station = st
        if wanted then
            started = true
            st:Play()
        end
    end)
end

local function PickRandom()
    local n = #TRACKS
    if n == 0 then return 0 end
    if n == 1 then return 1 end
    local i
    repeat i = math.random(n) until i ~= index
    return i
end

function M.Pause()
    wanted = false
    if IsValid(station) then
        pos = station:GetTime()
        station:Pause()
    end
end

function M.Start()
    wanted = true
    if index == 0 then index = PickRandom() end
    if IsValid(station) then
        started = true
        station:Play()
        return
    end
    if loading then return end
    Load(pos)
end

function M.Next()
    if not M.IsEnabled() then M.SetEnabled(true) end
    if index > 0 then
        history[#history + 1] = index
        if #history > 20 then table.remove(history, 1) end
    end
    index, pos, wanted = PickRandom(), 0, true
    Load(0)
end

function M.Prev()
    if not M.IsEnabled() then M.SetEnabled(true) end
    local previous = table.remove(history)
    if previous then
        index = previous
    elseif index == 0 then
        index = PickRandom()
    end
    pos, wanted = 0, true
    Load(0)
end

function M.Toggle()
    if M.IsEnabled() then
        M.SetEnabled(false)
        M.Pause()
    else
        M.SetEnabled(true)
        M.Start()
    end
end

-- при каждом открытии меню — случайный трек (как в LZ-меню)
function M.OnMenuOpen()
    if M.IsEnabled() then M.Next() end
end

timer.Create("LZ_ZCMenuMusicAutoNext", 0.5, 0, function()
    if not wanted or loading or not started or not IsValid(station) then return end
    if station:GetState() == GMOD_CHANNEL_STOPPED then M.Next() end
end)

-- ---------- правила ----------
LZ.Rules = LZ.Rules or {
    {
        title = "1. Общие правила",
        text = [[
1.1. Уважайте других игроков и администрацию сервера.

1.2. Оскорбление родителей является наказанием

1.3. Запрещено использовать читы, дудос сервера

1.4. Запрещено намеренно использовать ошибки и баги сервера.

]]
    },
    {
        title = "2. Правила игрового процесса",
        text = [[
2.1. Соблюдайте правила выбранного игрового режима.

2.2. Убивать без причины нельзя (максимум можно 3 раза).

2.3. Не используйте информацию, полученную вне игры.

2.4. Запрещено намеренно портить раунд союзникам или другим игрокам.

2.5. Не злоупотребляйте голосовым и текстовым чатом.
]]
    },
    {
        title = "3. Запрещено",
        text = [[
3.1. RDM — убийство игрока без игровой причины.

3.2. Mass RDM — массовые убийства без причины.

3.3. Prop abuse — использование объектов карты для получения нечестного преимущества.

3.4. Намеренная задержка окончания раунда.
]]
    },
    {
        title = "4. Администрация",
        text = [[
4.1. Незнание правил не освобождает от ответственности.

4.2. Администрация может наказать игрока за нарушение правил.

4.3. Запрещено спорить с администрацией во время игрового процесса.

4.4. Если вы считаете наказание ошибочным, обратитесь к администрации после раунда
]]
    },
    {
        title = "5. Важно",
        text = [[
Играя на сервере, вы соглашаетесь с этими правилами.
]]
    },
}

local ZC_RED   = Color(192, 0, 0)
local ZC_WHITE = Color(225, 225, 225)
local ZC_GRAY  = Color(150, 150, 160)

local function AddLabel(parent, text, font, color, margin)
    local label = vgui.Create("DLabel", parent)
    label:Dock(TOP)
    label:DockMargin(margin or ScreenScale(12), ScreenScale(4), margin or ScreenScale(12), ScreenScale(4))
    label:SetFont(font or "ZCity_Tiny")
    label:SetTextColor(color or ZC_WHITE)
    label:SetText(text)
    label:SetWrap(true)
    label:SetAutoStretchVertical(true)
    label:SetContentAlignment(7)
    return label
end

-- Вкладка «Правила» в стиле ZCITY: тёмная панель, красные акценты
function LZ.DrawRulesMenuZC(parent)
    if not IsValid(parent) then return end

    parent:SetAlpha(0)
    parent.Paint = function(self, w, h)
        surface.SetDrawColor(10, 10, 19, 200)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(192, 0, 0, 150)
        surface.DrawRect(0, 0, math.max(2, ScreenScale(1.5)), h)
    end
    parent:AlphaTo(255, 0.25, 0)

    local title = vgui.Create("DLabel", parent)
    title:Dock(TOP)
    title:DockMargin(ScreenScale(35), ScreenScale(25), ScreenScale(35), ScreenScale(4))
    title:SetFont("ZCity_Small")
    title:SetText(LZ.UTF8Upper("Правила"))
    title:SetTextColor(ZC_RED)
    title:SetContentAlignment(4)
    title:SizeToContents()

    local subtitle = vgui.Create("DLabel", parent)
    subtitle:Dock(TOP)
    subtitle:DockMargin(ScreenScale(35), 0, ScreenScale(35), ScreenScale(14))
    subtitle:SetFont("ZCity_Tiny")
    subtitle:SetText("Пожалуйста, ознакомьтесь с правилами сервера")
    subtitle:SetTextColor(ZC_GRAY)
    subtitle:SetContentAlignment(4)
    subtitle:SizeToContents()

    local scroll = vgui.Create("DScrollPanel", parent)
    scroll:Dock(FILL)
    scroll:DockMargin(ScreenScale(35), 0, ScreenScale(35), ScreenScale(25))

    local bar = scroll:GetVBar()
    bar:SetWide(ScreenScale(5))
    bar:SetHideButtons(true)
    bar.Paint = function(self, w, h)
        surface.SetDrawColor(10, 10, 19, 190)
        surface.DrawRect(0, 0, w, h)
    end
    bar.btnGrip.Paint = function(self, w, h)
        surface.SetDrawColor(self:IsHovered() and 225 or 150, 0, 0, 255)
        surface.DrawRect(0, 0, w, h)
    end

    local content = scroll:GetCanvas()
    content:DockPadding(0, 0, 0, ScreenScale(20))

    for _, rule in ipairs(LZ.Rules) do
        AddLabel(content, rule.title, "ZCity_Small", ZC_RED, ScreenScale(8))
        AddLabel(content, rule.text, "ZCity_Tiny", ZC_WHITE, ScreenScale(12))
    end
end
