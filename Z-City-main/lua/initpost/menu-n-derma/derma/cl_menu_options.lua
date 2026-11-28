hg.settings = hg.settings or {}
hg.settings.tbl = hg.settings.tbl or {}

function hg.settings:AddOpt(
    strCategory,
    strConVar,
    strTitle,
    bDecimals,
    bString,
    category
)
    self.tbl[strCategory] = self.tbl[strCategory] or {}

    self.tbl[strCategory][strConVar] = {
        strCategory,
        strConVar,
        strTitle,
        bDecimals or false,
        bString or false,
        category
    }
end

local hg_firstperson_death = CreateClientConVar(
    "hg_firstperson_death",
    "0",
    true,
    false,
    "Toggle first-person death camera view",
    0,
    1
)

local hg_font = CreateClientConVar(
    "hg_font",
    "Bahnschrift",
    true,
    false,
    "change every UI text font",
    0,
    1
)

local hg_attachment_draw_distance = CreateClientConVar(
    "hg_attachment_draw_distance",
    0,
    true,
    nil,
    "distance to draw attachments",
    0,
    4096
)

xbars = 17
ybars = 30

gradient_l = Material("vgui/gradient-l")

local blur = Material("pp/blurscreen")
local blur2 = Material("effects/shaders/zb_blur")

local sw, sh = ScrW(), ScrH()

local font = function()
    local usefont = "Bahnschrift"

    if hg_font:GetString() ~= "" then
        usefont = hg_font:GetString()
    end

    return usefont
end

surface.CreateFont("ZCity_setiings_tiny", {
    font = font(),
    size = ScreenScale(7),
    weight = 100
})

surface.CreateFont("ZCity_setiings_fine", {
    font = font(),
    size = ScreenScale(10),
    weight = 100
})

surface.CreateFont("ZCity_setiings_category", {
    font = font(),
    size = ScreenScale(15),
    weight = 100
})

hg.settings:AddOpt(
    "Геймплей",
    "hg_old_notificate",
    "Старые уведомления"
)

hg.settings:AddOpt(
    "Геймплей",
    "hg_cheats",
    "Включить читы"
)

hg.settings:AddOpt(
    "Геймплей",
    "hg_showthoughts",
    "Показывать мысли персонажа"
)

hg.settings:AddOpt(
    "Геймплей",
    "hg_hints",
    "Показывать подсказки"
)

hg.settings:AddOpt(
    "Геймплей",
    "hg_gary",
    "Оружие по центру в фейке"
)

hg.settings:AddOpt(
    "Геймплей",
    "hg_deathfadeout",
    "Затемнение при смерти"
)

if not game.IsDedicated() then
    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_toughnpcs",
        "Крепкие NPC"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_thirdperson",
        "Вид от третьего лица (в разработке)"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_legacycam",
        "Старая камера"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_ragdollcombat",
        "Режим боя в рэгдолле"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_movement_stamina_debuff",
        "Штраф выносливости при движении"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_furcity",
        "Furcity"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_appearance_access_for_all",
        "Полный доступ к внешности для всех",
        nil,
        nil,
        "bool"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_healanims",
        "Анимации лечения и еды"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_aimtoshoot",
        "Стрельба как в DarkRP: 0 — выкл; 1 — только от бедра; 2 — только с прицеливанием",
        nil,
        nil,
        "int"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_slings",
        "Система ремней"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_allow_gopro",
        "Разрешить камеру GoPro от первого лица"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_allow_gopro_pos",
        "Разрешить менять положение камеры GoPro"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_giveammomul",
        "Множитель патронов у оружия из спавнменю"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_ixanims",
        "Анимации Helix для моделей NPC у игроков (экспериментально)"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_coolhands",
        "Крутые руки вместо стандартных при появлении"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "hg_loadcontent",
        "Загрузка контента клиентам через resource.AddWorkshop (нужен перезапуск сервера)"
    )

    hg.settings:AddOpt(
        "Серверные настройки",
        "homicide_traitoramount",
        "Homicide: количество убийц",
        nil,
        nil,
        "int"
    )
end

hg.settings:AddOpt(
    "Отладка",
    "hg_show_hitposmuzzle",
    "Показывать точку попадания оружия"
)

hg.settings:AddOpt(
    "Отладка",
    "hg_setzoompos",
    "Настройка позиции прицела (результат в консоли)"
)

hg.settings:AddOpt(
    "Отладка",
    "hg_show_hitbox",
    "Показывать хитбоксы"
)

hg.settings:AddOpt(
    "Оптимизация",
    "hg_potatopc",
    "Режим слабого ПК"
)

hg.settings:AddOpt(
    "Оптимизация",
    "hg_anims_draw_distance",
    "Дистанция отрисовки анимаций",
    true,
    nil,
    "int"
)

hg.settings:AddOpt(
    "Оптимизация",
    "hg_anim_fps",
    "FPS анимаций",
    nil,
    nil,
    "int"
)

hg.settings:AddOpt(
    "Оптимизация",
    "hg_attachment_draw_distance",
    "Дистанция отрисовки обвесов",
    true,
    nil,
    "int"
)

hg.settings:AddOpt(
    "Оптимизация",
    "hg_maxsmoketrails",
    "Максимум дымовых следов",
    nil,
    nil,
    "int"
)

hg.settings:AddOpt(
    "Оптимизация",
    "hg_tpik_distance",
    "Дистанция отрисовки TPIK",
    true,
    nil,
    "int"
)

hg.settings:AddOpt(
    "Кровь",
    "hg_blood_draw_distance",
    "Дистанция отрисовки крови"
)

hg.settings:AddOpt(
    "Кровь",
    "hg_blood_fps",
    "FPS крови"
)

hg.settings:AddOpt(
    "Кровь",
    "hg_blood_sprites",
    "Спрайты крови (отключены для всех)"
)

hg.settings:AddOpt(
    "Кровь",
    "hg_old_blood",
    "Старая кровь"
)

hg.settings:AddOpt(
    "Кровь",
    "lz_realistic_blood",
    "Реалистичная кровь"
)

hg.settings:AddOpt(
    "Интерфейс",
    "hg_font",
    "Свой шрифт интерфейса",
    false,
    true
)

hg.settings:AddOpt(
    "Оружие",
    "hg_weaponshotblur_enable",
    "Размытие при стрельбе"
)

hg.settings:AddOpt(
    "Оружие",
    "hg_dynamic_mags",
    "Динамический показ патронов"
)

hg.settings:AddOpt(
    "Оружие",
    "hg_zoomsensitivity",
    "Чувствительность в прицеле"
)

hg.settings:AddOpt(
    "Оружие",
    "hg_highpitchgunfire",
    "Высокие звуки выстрелов в помещениях"
)

hg.settings:AddOpt(
    "Камера",
    "hg_firstperson_death",
    "Смерть от первого лица"
)

hg.settings:AddOpt(
    "Камера",
    "hg_fov",
    "Угол обзора (FOV)"
)

hg.settings:AddOpt(
    "Камера",
    "hg_newspectate",
    "Плавная камера наблюдателя"
)

hg.settings:AddOpt(
    "Камера",
    "hg_cshs_fake",
    "Камера рэгдолла C'sHS"
)

hg.settings:AddOpt(
    "Камера",
    "hg_gun_cam",
    "Камера на оружии (в разработке, только для админов)"
)

hg.settings:AddOpt(
    "Камера",
    "hg_nofovzoom",
    "Зум FOV при прицеливании"
)

hg.settings:AddOpt(
    "Камера",
    "hg_realismcam",
    "Реалистичная камера"
)

hg.settings:AddOpt(
    "Камера",
    "hg_gopro",
    "Камера GoPro"
)

hg.settings:AddOpt(
    "Камера",
    "hg_newfakecam",
    "Новая камера фейка"
)

hg.settings:AddOpt(
    "Камера",
    "hg_leancam_mul",
    "Множитель наклона камеры",
    true,
    nil,
    "int"
)

hg.settings:AddOpt(
    "Камера",
    "hg_gun_cam",
    "Камера на оружии (в разработке, только для админов)"
)

hg.settings:AddOpt(
    "Звук",
    "hg_dmusic",
    "Динамическая музыка"
)

hg.settings:AddOpt(
    "Звук",
    "hg_quietshots",
    "Тихие звуки выстрелов"
)

-- LZ-CITY: всегда выводится последней категорией
hg.settings:AddOpt(
    "LZ-CITY",
    "lz_hud_style",
    "Стиль интерфейса: ZCITY / LZCITY",
    nil,
    nil,
    "switch"
)

local settingsTheme = {
    -- Основной графитовый фон
    background = Color(41, 41, 41, 255),
    backgroundSoft = Color(48, 48, 48, 245),

    -- Текст
    white = Color(245, 242, 243, 255),
    softGrayPink = Color(209, 192, 196, 235),

    -- Пастельно-розовые акценты LZ-City
    pink = Color(200, 142, 155, 255),
    pinkSoft = Color(135, 91, 98, 180),
    pinkDark = Color(57, 40, 44, 235),

    -- Категории настроек
    category = Color(48, 45, 46, 245),
    categoryHover = Color(65, 51, 54, 250),

    -- Карточки настроек
    panel = Color(45, 43, 44, 245),
    panelHover = Color(60, 48, 51, 250),

    -- Рамки
    border = Color(112, 80, 86, 220),
    borderBright = Color(200, 142, 155, 255),

    -- Поля ввода и ползунки
    input = Color(32, 32, 32, 250),
    sliderBackground = Color(35, 35, 35, 245)
}

local function LerpColor(progress, first, second)
    return first:Lerp(
        second,
        math.Clamp(progress, 0, 1)
    )
end

local function GetAnimatedWave(seed, index, speed)
    local value = math.sin(
        RealTime() * speed
        + seed
        + index * 0.4
    ) * 0.5 + 0.5

    return value * value * (3 - 2 * value)
end

local function DrawAnimatedText(
    text,
    textFont,
    x,
    y,
    alignX,
    alignY,
    seed
)
    text = tostring(text or "")

    surface.SetFont(textFont)

    local totalWidth = surface.GetTextSize(text)
    local startX = x

    if alignX == TEXT_ALIGN_CENTER then
        startX = x - totalWidth / 2
    elseif alignX == TEXT_ALIGN_RIGHT then
        startX = x - totalWidth
    end

    local cursorX = startX

    -- символы разбираем по UTF-8 (иначе русские буквы превращаются в «?»)
    local characters = {}

    local okUtf8 = pcall(function()
        for _, codepoint in utf8.codes(text) do
            characters[#characters + 1] = utf8.char(codepoint)
        end
    end)

    if not okUtf8 then
        characters = {}

        for byteIndex = 1, #text do
            characters[byteIndex] = text:sub(byteIndex, byteIndex)
        end
    end

    for index = 1, #characters do
        local character = characters[index]
        local characterWidth = surface.GetTextSize(character)

        local wave = GetAnimatedWave(
            seed,
            index,
            1.8
        )

        local textColor = LerpColor(
            wave,
            settingsTheme.white,
            settingsTheme.softGrayPink
        )

        local characterY =
            y
            + math.sin(
                RealTime() * 1.8
                + seed
                + index
            ) * ScreenScale(0.2)

        draw.SimpleText(
            character,
            textFont,
            cursorX,
            characterY,
            textColor,
            TEXT_ALIGN_LEFT,
            alignY
        )

        cursorX = cursorX + characterWidth
    end
end

local function DrawSettingsDigits(w, h)
    local characters = {
        "0", "1", "2", "3", "4",
        "5", "6", "7", "8", "9",
        "A", "B", "C", "D", "E",
        "F", "G", "X", "Z"
    }

    local columnWidth = ScreenScale(48)
    local rowHeight = ScreenScale(34)
    local speed = ScreenScale(42)
    local time = RealTime()

    surface.SetFont("ZCity_setiings_tiny")

    for column = 0, math.ceil(w / columnWidth) + 1 do
        local columnOffset = (column * 71) % 160

        local offsetY = (
            time * speed
            + columnOffset
        ) % (h + rowHeight * 3)

        for row = -3, math.ceil(h / rowHeight) + 3 do
            local characterIndex =
                ((column * 5 + row * 3) % #characters) + 1

            local character = characters[characterIndex]

            local wave = math.sin(
                time * 2
                + column * 0.45
                + row * 0.25
            ) * 0.5 + 0.5

            local color = settingsTheme.pink:Lerp(
                settingsTheme.white,
                wave * 0.25
            )

            draw.SimpleText(
                character,
                "ZCity_setiings_tiny",
                column * columnWidth,
                row * rowHeight + offsetY,
                Color(
                    color.r,
                    color.g,
                    color.b,
                    15 + wave * 30
                ),
                TEXT_ALIGN_CENTER,
                TEXT_ALIGN_CENTER
            )
        end
    end
end

local function DrawSettingsBackground(w, h)
    surface.SetDrawColor(
        settingsTheme.background.r,
        settingsTheme.background.g,
        settingsTheme.background.b,
        settingsTheme.background.a
    )

    surface.DrawRect(0, 0, w, h)

    DrawSettingsDigits(w, h)

    local lineSize = ScreenScale(58)
    local lineOffset = (
        RealTime() * ScreenScale(18)
    ) % lineSize

    surface.SetDrawColor(
        settingsTheme.pinkSoft.r,
        settingsTheme.pinkSoft.g,
        settingsTheme.pinkSoft.b,
        32
    )

    for y = -lineSize, h + lineSize, lineSize do
        surface.DrawRect(
            0,
            math.floor(y + lineOffset),
            w,
            ScreenScale(1)
        )
    end

    surface.SetDrawColor(
        settingsTheme.borderBright.r,
        settingsTheme.borderBright.g,
        settingsTheme.borderBright.b,
        95
    )

    surface.DrawRect(0, 0, ScreenScale(2), h)

    surface.DrawRect(
        w - ScreenScale(2),
        0,
        ScreenScale(2),
        h
    )
end

local function DrawSettingPanel(
    self,
    w,
    h,
    title,
    helpText,
    titleSeed
)
    local target = self:IsHovered() and 1 or 0

    self.SettingsHover = Lerp(
        FrameTime() * 8,
        self.SettingsHover or 0,
        target
    )

    local progress = self.SettingsHover

    local background = LerpColor(
        progress,
        settingsTheme.panel,
        settingsTheme.panelHover
    )

    surface.SetDrawColor(
        background.r,
        background.g,
        background.b,
        background.a
    )

    surface.DrawRect(0, 0, w, h)

    local border = LerpColor(
        progress,
        settingsTheme.border,
        settingsTheme.borderBright
    )

    surface.SetDrawColor(
        border.r,
        border.g,
        border.b,
        border.a
    )

    surface.DrawOutlinedRect(0, 0, w, h, 1)

    surface.SetDrawColor(
        settingsTheme.pink.r,
        settingsTheme.pink.g,
        settingsTheme.pink.b,
        75 + progress * 120
    )

    surface.DrawRect(
        0,
        h - ScreenScale(2),
        w,
        ScreenScale(2)
    )

    DrawAnimatedText(
        title,
        "ZCity_setiings_fine",
        ScreenScale(15),
        h / 2 - ScreenScale(4),
        TEXT_ALIGN_LEFT,
        TEXT_ALIGN_CENTER,
        titleSeed
    )

    DrawAnimatedText(
        helpText,
        "ZCity_setiings_tiny",
        ScreenScale(15),
        h / 2 + ScreenScale(6),
        TEXT_ALIGN_LEFT,
        TEXT_ALIGN_CENTER,
        titleSeed + 10
    )
end

local function SetConVarValue(convar, value)
    if not convar then return end

    local name = convar.GetName
        and convar:GetName()

    if not name or name == "" then
        return
    end

    if isbool(value) then
        RunConsoleCommand(
            name,
            value and "1" or "0"
        )

        return
    end

    RunConsoleCommand(
        name,
        tostring(value)
    )
end

function hg.CreateCategory(ctgName, ParentPanel, yPos)
    local panel = vgui.Create(
        "DPanel",
        ParentPanel
    )

    panel:SetSize(
        ParentPanel:GetWide() / 1.05,
        ParentPanel:GetTall() * 0.07
    )

    panel:SetPos(
        ParentPanel:GetWide() / 2
            - panel:GetWide() / 2,
        yPos
    )

    panel.CategorySeed = math.random(1, 10000)

    panel.Paint = function(self, w, h)
        local target = self:IsHovered() and 1 or 0

        self.CategoryHover = Lerp(
            FrameTime() * 6,
            self.CategoryHover or 0,
            target
        )

        local progress = self.CategoryHover

        local background = LerpColor(
            progress,
            settingsTheme.category,
            settingsTheme.categoryHover
        )

        surface.SetDrawColor(
            background.r,
            background.g,
            background.b,
            background.a
        )

        surface.DrawRect(0, 0, w, h)

        surface.SetDrawColor(
            settingsTheme.borderBright.r,
            settingsTheme.borderBright.g,
            settingsTheme.borderBright.b,
            80 + progress * 100
        )

        surface.DrawRect(
            0,
            h - ScreenScale(4),
            w,
            ScreenScale(4)
        )

        DrawAnimatedText(
            ctgName,
            "ZCity_setiings_category",
            w / 2,
            h / 2,
            TEXT_ALIGN_CENTER,
            TEXT_ALIGN_CENTER,
            self.CategorySeed
        )
    end

    return panel
end

function hg.GetConVarType(convar)
    local stringValue = convar:GetString()
    local floatValue = convar:GetFloat()
    local intValue = convar:GetInt()
    local boolValue = convar:GetBool()

    if (
        stringValue == "0"
        and not boolValue
    )
    or (
        stringValue == "1"
        and boolValue
    ) then
        return "bool"
    end

    if tonumber(stringValue)
    and math.floor(stringValue) == floatValue
    and intValue == floatValue then
        return "int"
    end

    return "string"
end

local function StyleToggle(
    toggle,
    convar,
    initialValue
)
    local animProgress = initialValue and 1 or 0
    local targetProgress = animProgress

    toggle.Paint = function(self, w, h)
        if convar then
            targetProgress = convar:GetBool()
                and 1
                or 0
        end

        animProgress = Lerp(
            FrameTime() * 8,
            animProgress,
            targetProgress
        )

        surface.SetDrawColor(
            settingsTheme.input.r,
            settingsTheme.input.g,
            settingsTheme.input.b,
            settingsTheme.input.a
        )

        draw.RoundedBox(
            0,
            0,
            0,
            w,
            h,
            settingsTheme.input
        )

       local toggleColor = Color(
    Lerp(
        animProgress,
        70,
        settingsTheme.pink.r
    ),
    Lerp(
        animProgress,
        70,
        settingsTheme.pink.g
    ),
    Lerp(
        animProgress,
        70,
        settingsTheme.pink.b
    ),
    255
)

        local knobSize = math.max(
            ScreenScale(5),
            h - ScreenScale(10)
        )

        local knobX = Lerp(
            animProgress,
            ScreenScale(5),
            w - knobSize - ScreenScale(5)
        )

        draw.RoundedBox(
            0,
            knobX,
            h / 2 - knobSize / 2,
            knobSize,
            knobSize,
            toggleColor
        )

        surface.SetDrawColor(
            settingsTheme.borderBright.r,
            settingsTheme.borderBright.g,
            settingsTheme.borderBright.b,
            85 + animProgress * 120
        )

        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end

    toggle.DoClick = function()
        if not convar then return end

        local newValue = not convar:GetBool()

        SetConVarValue(convar, newValue)

        surface.PlaySound(
            "glide/headlights_on.wav"
        )

        targetProgress = newValue and 1 or 0
    end
end

function hg.CreateButton(
    buttonData,
    convarName,
    ParentPanel,
    yPos
)
    local convar = GetConVar(convarName)

    if not convar then
        return
    end

    local panel = vgui.Create(
        "DPanel",
        ParentPanel
    )

    panel:SetSize(
        ParentPanel:GetWide() / 1.05,
        ParentPanel:GetTall() / 15
    )

    panel:SetPos(
        ParentPanel:GetWide() / 2
            - panel:GetWide() / 2,
        yPos
    )

    local title = buttonData[3]
    local helpText = (LZ and LZ.SettingHelp and LZ.SettingHelp(convar:GetName(), convar:GetHelpText()) or convar:GetHelpText()) or ""
    local textWidth, textHeight

    surface.SetFont(
        "ZCity_setiings_fine"
    )

    textWidth, textHeight =
        surface.GetTextSize(title)

    local convarType =
        buttonData[6]
        or hg.GetConVarType(convar)

    panel.SettingSeed = math.random(1, 10000)

    panel.Paint = function(self, w, h)
        DrawSettingPanel(
            self,
            w,
            h,
            title,
            helpText,
            self.SettingSeed
        )
    end

    if convarType == "bool" then
        local toggle = vgui.Create(
            "DButton",
            panel
        )

        toggle:SetSize(
            panel:GetWide() / 18,
            panel:GetTall() / 2
        )

        toggle:SetPos(
            panel:GetWide()
                - toggle:GetWide() * 1.4
                - panel:GetWide() / 20,
            panel:GetTall() / 2
                - toggle:GetTall() / 2
        )

        toggle:SetText("")

        StyleToggle(
            toggle,
            convar,
            convar:GetBool()
        )

    elseif convarType == "switch" then
        local labels = { [0] = "ZCITY", [1] = "LZCITY" }
        local bw, bh = panel:GetWide() / 8, panel:GetTall() / 2

        for i = 0, 1 do
            local btn = vgui.Create("DButton", panel)
            btn:SetSize(bw, bh)
            btn:SetPos(
                panel:GetWide() - bw * (2 - i) - panel:GetWide() / 20,
                panel:GetTall() / 2 - bh / 2
            )
            btn:SetText("")

            btn.Paint = function(self, w, h)
                local active = convar:GetInt() == i
                draw.RoundedBox(0, 0, 0, w, h, settingsTheme.input)

                if active then
                    draw.RoundedBox(0, 0, 0, w, h, settingsTheme.pinkSoft)
                    surface.SetDrawColor(settingsTheme.pink)
                    surface.DrawRect(0, h - 3, w, 3)
                elseif self:IsHovered() then
                    draw.RoundedBox(0, 0, 0, w, h, settingsTheme.panelHover)
                end

                surface.SetDrawColor(
                    active and settingsTheme.borderBright or settingsTheme.border
                )
                surface.DrawOutlinedRect(0, 0, w, h)

                draw.SimpleText(
                    labels[i],
                    "ZCity_setiings_tiny",
                    w / 2,
                    h / 2,
                    active and settingsTheme.white or settingsTheme.softGrayPink,
                    TEXT_ALIGN_CENTER,
                    TEXT_ALIGN_CENTER
                )
            end

            btn.DoClick = function()
                SetConVarValue(convar, i)
                surface.PlaySound("glide/headlights_on.wav")
            end
        end

    elseif convarType == "int" then
        local slider = vgui.Create(
            "DNumSlider",
            panel
        )

        slider:SetSize(280, 30)

        slider:SetPos(
            panel:GetWide() - 300,
            panel:GetTall() / 2 - 15
        )

        slider:SetText("")

        local minimum = convar:GetMin() or 0
        local maximum = convar:GetMax() or 100
        local decimals = buttonData[4]
            and 2
            or 0

        slider:SetMin(minimum)
        slider:SetMax(maximum)
        slider:SetDecimals(decimals)

        slider:SetValue(
            decimals > 0
                and convar:GetFloat()
                or convar:GetInt()
        )

        slider.Paint = function(self, w, h)
            local progress = self:IsHovered()
                and 1
                or 0

            surface.SetDrawColor(
                settingsTheme.sliderBackground.r,
                settingsTheme.sliderBackground.g,
                settingsTheme.sliderBackground.b,
                settingsTheme.sliderBackground.a
            )

            surface.DrawRect(
                0,
                h / 2 - ScreenScale(1),
                w,
                ScreenScale(2)
            )

            surface.SetDrawColor(
                settingsTheme.borderBright.r,
                settingsTheme.borderBright.g,
                settingsTheme.borderBright.b,
                110 + progress * 100
            )

            surface.DrawRect(
                0,
                h / 2 - ScreenScale(1),
                w,
                ScreenScale(2)
            )
        end

        function slider:OnValueChanged(value)
            if not convar then return end

            SetConVarValue(
                convar,
                decimals > 0
                    and math.Round(value, decimals)
                    or math.Round(value)
            )
        end

        local valueLabel = vgui.Create(
            "DLabel",
            panel
        )

        valueLabel:SetPos(
            panel:GetWide() - 350,
            panel:GetTall() / 2 - 8
        )

        valueLabel:SetSize(50, 20)
        valueLabel:SetFont(
            "ZCity_setiings_tiny"
        )

        valueLabel:SetTextColor(
            settingsTheme.softGrayPink
        )

        valueLabel:SetText(
            convar:GetInt()
        )

        valueLabel.Think = function(self)
            if not convar then return end

            self:SetText(
                decimals > 0
                    and convar:GetFloat()
                    or convar:GetInt()
            )
        end

        valueLabel.Paint = function(self, w, h)
            DrawAnimatedText(
                self:GetText(),
                "ZCity_setiings_tiny",
                0,
                h / 2,
                TEXT_ALIGN_LEFT,
                TEXT_ALIGN_CENTER,
                panel.SettingSeed + 25
            )
        end

    elseif convarType == "string" then
        local textEntry = vgui.Create(
            "DTextEntry",
            panel
        )

        textEntry:SetSize(
            panel:GetWide() / 8,
            panel:GetTall() / 2
        )

        textEntry:SetPos(
            panel:GetWide()
                - panel:GetWide() / 8
                - 20,
            panel:GetTall() / 2
                - textEntry:GetTall() / 2
        )

        textEntry:SetText(
            convar:GetString()
        )

        textEntry:SetUpdateOnType(true)
        textEntry:SetFont(
            "ZCity_Tiny"
        )

        textEntry.Paint = function(self, w, h)
            local progress = self:IsHovered()
                and 1
                or 0

            surface.SetDrawColor(
                settingsTheme.input.r,
                settingsTheme.input.g,
                settingsTheme.input.b,
                settingsTheme.input.a
            )

            surface.DrawRect(0, 0, w, h)

            local border = LerpColor(
                progress,
                settingsTheme.border,
                settingsTheme.borderBright
            )

            surface.SetDrawColor(
                border.r,
                border.g,
                border.b,
                border.a
            )

            surface.DrawOutlinedRect(0, 0, w, h, 1)

            self:DrawTextEntryText(
                settingsTheme.white,
                settingsTheme.pink,
                settingsTheme.white
            )
        end

        function textEntry:OnValueChange(value)
            if not convar then return end

            SetConVarValue(
                convar,
                value
            )
        end
    end

    return panel
end

function hg.DrawSettings(ParentPanel)
    if not IsValid(ParentPanel) then
        return
    end

    ParentPanel:SetAlpha(0)

    -- Меняется только фон содержимого вкладки «Настройки».
    ParentPanel.Paint = function(self, w, h)
        DrawSettingsBackground(w, h)
    end

    hg.DrawBlur(ParentPanel, 5)

    ParentPanel:AlphaTo(
        255,
        0.15,
        0
    )

    local settingsScroll = vgui.Create(
        "DScrollPanel",
        ParentPanel
    )

    settingsScroll:SetSize(
        ParentPanel:GetWide(),
        ParentPanel:GetTall()
    )

    settingsScroll:SetPos(0, 0)

    settingsScroll.Paint = function()
    end

    local settingsBar =
        settingsScroll:GetVBar()

    settingsBar:SetWide(
        ScreenScale(5)
    )

    settingsBar:SetHideButtons(true)

    settingsBar.Paint = function(self, w, h)
        surface.SetDrawColor(
            settingsTheme.backgroundSoft.r,
            settingsTheme.backgroundSoft.g,
            settingsTheme.backgroundSoft.b,
            220
        )

        surface.DrawRect(0, 0, w, h)
    end

    settingsBar.btnGrip.Paint = function(self, w, h)
        local progress = self:IsHovered()
            and 1
            or 0

        local color = LerpColor(
            progress,
            settingsTheme.border,
            settingsTheme.borderBright
        )

        draw.RoundedBox(
            0,
            0,
            0,
            w,
            h,
            color
        )
    end

    local yOffset =
        settingsScroll:GetTall() / 100

    local categoryNames = {}

    for categoryName in pairs(hg.settings.tbl) do
        if categoryName ~= "LZ-CITY" then
            categoryNames[#categoryNames + 1] = categoryName
        end
    end

    table.sort(categoryNames)

    if hg.settings.tbl["LZ-CITY"] then
        categoryNames[#categoryNames + 1] = "LZ-CITY"
    end

    for _, categoryName in ipairs(categoryNames) do
        local categoryTable = hg.settings.tbl[categoryName]

        local category = hg.CreateCategory(
            categoryName,
            settingsScroll,
            yOffset
        )

        yOffset =
            yOffset
            + category:GetTall()
            + 12

        for convarName, settingData in pairs(
            categoryTable
        ) do
            local settingPanel = hg.CreateButton(
                settingData,
                convarName,
                settingsScroll,
                yOffset
            )

            if not settingPanel then
                continue
            end

            yOffset =
                yOffset
                + settingPanel:GetTall()
                + 12
        end
    end

    local endPanel = vgui.Create(
        "DPanel",
        settingsScroll
    )

    endPanel:SetSize(0, 0)

    endPanel:SetPos(
        0,
        yOffset + 12
    )

    endPanel.Paint = function()
    end
end