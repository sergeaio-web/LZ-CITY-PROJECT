-- ZCITY-версия файла lua/initpost/menu-n-derma/derma/cl_menu_options.lua, обёрнута в функцию.
-- Выполняется только при выборе «ZCITY» в настройках LZ-CITY (см. lz_hud_switch.lua).
LZ = LZ or {}
LZ.HUDZC = LZ.HUDZC or {}
LZ.HUDZC["options"] = function()
hg.settings = hg.settings or {}
hg.settings.tbl = hg.settings.tbl or {}

function hg.settings:AddOpt( strCategory, strConVar, strTitle, bDecimals, bString, category )
    self.tbl[strCategory] = self.tbl[strCategory] or {}
    self.tbl[strCategory][strConVar] = { strCategory, strConVar, strTitle, bDecimals or false, bString or false, category }
end
local hg_firstperson_death = CreateClientConVar("hg_firstperson_death", "0", true, false, "Toggle first-person death camera view", 0, 1)
local hg_font = CreateClientConVar("hg_font", "Bahnschrift", true, false, "change every text font to selected because ui customization is cool")
local hg_attachment_draw_distance = CreateClientConVar("hg_attachment_draw_distance", 0, true, nil, "distance to draw attachments", 0, 4096)

xbars = 17
ybars = 30

gradient_l = Material("vgui/gradient-l")

local blur = Material("pp/blurscreen")
local blur2 = Material("effects/shaders/zb_blur" )
local sw, sh = ScrW(), ScrH()

local font = function() -- hg_coolvetica:GetBool() and "Coolvetica" or "Bahnschrift"
    local usefont = "Bahnschrift"

    if hg_font:GetString() != "" then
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


hg.settings:AddOpt("Геймплей","hg_old_notificate", "Старые уведомления")
hg.settings:AddOpt("Геймплей","hg_cheats", "Включить читы")
hg.settings:AddOpt("Геймплей","hg_showthoughts", "Показывать мысли персонажа")
hg.settings:AddOpt("Геймплей","hg_hints", "Показывать подсказки")
hg.settings:AddOpt("Геймплей","hg_gary", "Оружие по центру в фейке")
hg.settings:AddOpt("Геймплей","hg_deathfadeout", "Затемнение при смерти")
--hg_gary
--hg_deathfadeout
if not game.IsDedicated() then
	hg.settings:AddOpt("Серверные настройки","hg_toughnpcs", "Крепкие NPC")
	hg.settings:AddOpt("Серверные настройки","hg_thirdperson", "Вид от третьего лица (в разработке)")
	hg.settings:AddOpt("Серверные настройки","hg_legacycam", "Старая камера")
	hg.settings:AddOpt("Серверные настройки","hg_ragdollcombat", "Режим боя в рэгдолле")
	hg.settings:AddOpt("Серверные настройки","hg_movement_stamina_debuff", "Штраф выносливости при движении")
	hg.settings:AddOpt("Серверные настройки","hg_furcity", "Furcity")
	hg.settings:AddOpt("Серверные настройки","hg_appearance_access_for_all", "Полный доступ к внешности для всех", nil, nil, "bool")
	hg.settings:AddOpt("Серверные настройки","hg_healanims", "Анимации лечения и еды")
	hg.settings:AddOpt("Серверные настройки","hg_aimtoshoot", "Стрельба как в DarkRP: 0 — выкл; 1 — только от бедра; 2 — только с прицеливанием", nil, nil, "int")
	hg.settings:AddOpt("Серверные настройки","hg_slings", "Система ремней")
	hg.settings:AddOpt("Серверные настройки","hg_allow_gopro", "Разрешить камеру GoPro от первого лица")
	hg.settings:AddOpt("Серверные настройки","hg_allow_gopro_pos", "Разрешить менять положение камеры GoPro")
	hg.settings:AddOpt("Серверные настройки","hg_giveammomul", "Множитель патронов у оружия из спавнменю")
	hg.settings:AddOpt("Серверные настройки","hg_ixanims", "Анимации Helix для моделей NPC у игроков (экспериментально)")
	hg.settings:AddOpt("Серверные настройки","hg_coolhands", "Крутые руки вместо стандартных при появлении")
	hg.settings:AddOpt("Серверные настройки","hg_loadcontent", "Загрузка контента клиентам через resource.AddWorkshop (нужен перезапуск сервера)")
    hg.settings:AddOpt("Серверные настройки","homicide_traitoramount", "Homicide: количество убийц", nil, nil, "int")
end
--hg_appearance_access_for_all
--hg_furcity
--hg_legacycam
--hg_toughnpcs

hg.settings:AddOpt("Отладка","hg_show_hitposmuzzle", "Показывать точку попадания оружия")
hg.settings:AddOpt("Отладка","hg_setzoompos", "Настройка позиции прицела (результат в консоли)")
hg.settings:AddOpt("Отладка","hg_show_hitbox", "Показывать хитбоксы")

hg.settings:AddOpt("Оптимизация","hg_potatopc", "Режим слабого ПК")
hg.settings:AddOpt("Оптимизация","hg_anims_draw_distance", "Дистанция отрисовки анимаций", true, nil, "int")
hg.settings:AddOpt("Оптимизация","hg_anim_fps", "FPS анимаций", nil, nil, "int")
hg.settings:AddOpt("Оптимизация","hg_attachment_draw_distance", "Дистанция отрисовки обвесов", true, nil, "int")
hg.settings:AddOpt("Оптимизация","hg_maxsmoketrails", "Максимум дымовых следов", nil, nil, "int")
hg.settings:AddOpt("Оптимизация","hg_tpik_distance", "Дистанция отрисовки TPIK", true, nil, "int")

hg.settings:AddOpt("Кровь","hg_blood_draw_distance", "Дистанция отрисовки крови")
hg.settings:AddOpt("Кровь","hg_blood_fps", "FPS крови")
hg.settings:AddOpt("Кровь","hg_blood_sprites", "Спрайты крови (отключены для всех)")
hg.settings:AddOpt("Кровь","hg_old_blood", "Старая кровь")
hg.settings:AddOpt("Кровь","lz_realistic_blood", "Реалистичная кровь")

hg.settings:AddOpt("Интерфейс","hg_font", "Свой шрифт интерфейса", false, true)

hg.settings:AddOpt("Оружие","hg_weaponshotblur_enable", "Размытие при стрельбе")
hg.settings:AddOpt("Оружие","hg_dynamic_mags", "Динамический показ патронов")
hg.settings:AddOpt("Оружие","hg_zoomsensitivity", "Чувствительность в прицеле")
hg.settings:AddOpt("Оружие","hg_highpitchgunfire", "Высокие звуки выстрелов в помещениях")

hg.settings:AddOpt("Камера","hg_firstperson_death", "Смерть от первого лица")
hg.settings:AddOpt("Камера","hg_fov", "Угол обзора (FOV)")
hg.settings:AddOpt("Камера","hg_newspectate", "Плавная камера наблюдателя")
hg.settings:AddOpt("Камера","hg_cshs_fake", "Камера рэгдолла C'sHS")
hg.settings:AddOpt("Камера","hg_gun_cam", "Камера на оружии (в разработке, только для админов)")
hg.settings:AddOpt("Камера","hg_nofovzoom", "Зум FOV при прицеливании")
hg.settings:AddOpt("Камера","hg_realismcam", "Реалистичная камера")
hg.settings:AddOpt("Камера","hg_gopro", "Камера GoPro")
hg.settings:AddOpt("Камера","hg_newfakecam", "Новая камера фейка")
hg.settings:AddOpt("Камера","hg_leancam_mul", "Множитель наклона камеры", true, nil, "int")
hg.settings:AddOpt("Камера","hg_gun_cam", "Камера на оружии (в разработке, только для админов)")
--hg_hints
--hg_leancam_mul
  --hg_newfakecam
hg.settings:AddOpt("Звук","hg_dmusic", "Динамическая музыка")
hg.settings:AddOpt("Звук","hg_quietshots", "Тихие звуки выстрелов")

-- LZ-CITY: всегда выводится последней категорией
hg.settings:AddOpt("LZ-CITY","lz_hud_style", "Стиль интерфейса: ZCITY / LZCITY", nil, nil, "switch")


function hg.CreateCategory(ctgName, ParentPanel, yPos)
    local pppanel = vgui.Create('DPanel', ParentPanel)
    pppanel:SetSize(ParentPanel:GetWide() / 1.05, ParentPanel:GetTall() * 0.07)
    pppanel:SetPos(ParentPanel:GetWide() / 2 -pppanel:GetWide() / 2, yPos)
    --pppanel:SetText(ctgName)
    pppanel.Paint = function(self,w,h)
        surface.SetDrawColor(60,60,60,145)
        surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(42, 42, 42, 184)
		surface.DrawRect(0, h-5, w, 5)
    
        draw.SimpleText(ctgName, 'ZCity_setiings_category', w / 2, h / 2, color3, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    
    return pppanel
end

function hg.GetConVarType(convar)
    local stringv = convar:GetString()
    local floatVal = convar:GetFloat()
    local intVal = convar:GetInt()
    local boolVal = convar:GetBool()

    if (stringv == '0' and not boolVal) or (stringv == '1' and boolVal) then
        return 'bool'
    end

    if tonumber(stringv) and math.floor(stringv) == floatVal then
        if intVal == floatVal then
            return "int"
        end
    end

    return "string"
end

local function SetConVarValue(convar, value)
    if not convar then
        return
    end

    local name = convar.GetName and convar:GetName()
    if not name or name == "" then
        return
    end

    if isbool(value) then
        RunConsoleCommand(name, value and "1" or "0")
        return
    end

    RunConsoleCommand(name, tostring(value))
end

local clr_1 = Color(255,255,255,104)
local clr_2 = Color(122,122,122,104)
local clr_3 = Color(28,28,28)
local clr_4 = Color(0, 0, 0, 30)
local clr_5 = Color(30, 29, 29, 30)
local clr_6 = Color(255, 255, 255, 100)
local clr_7 = Color(255, 255, 255, 200)
local clr_8 = Color(70, 130, 180)
function hg.CreateButton(buttonData, convarName, ParentPanel, yPos)
    local convar = GetConVar(convarName)

    if not convar then 
        return 
    end
    local pppanel = vgui.Create('DPanel', ParentPanel)
    pppanel:SetSize(ParentPanel:GetWide()/1.05, ParentPanel:GetTall()/15)
    pppanel:SetPos(ParentPanel:GetWide()/2-pppanel:GetWide()/2, yPos)
    
    surface.SetFont('ZCity_setiings_fine')
    local width2, height2 = surface.GetTextSize(buttonData[3])
    
    convarType = buttonData[6] or hg.GetConVarType(convar)
    pppanel.Paint = function(self,w,h)
        surface.SetDrawColor(43, 43, 43,145)
        surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(47, 47, 47,145)
		surface.DrawRect(0, h-3, w, 3)
        
        draw.SimpleText(buttonData[3], 'ZCity_setiings_fine', 30, h / 2 -height2/2.5, clr_1, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText((LZ and LZ.SettingHelp and LZ.SettingHelp(convar:GetName(), convar:GetHelpText()) or convar:GetHelpText()), 'ZCity_setiings_tiny', 30, h / 2+height2/2, clr_2, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    if convarType == 'bool' then
        local toggle = vgui.Create('DButton', pppanel)
        toggle:SetSize(pppanel:GetWide() / 18, pppanel:GetTall() / 2)

        
        toggle:SetPos(pppanel:GetWide() - toggle:GetWide()*1.4 - pppanel:GetWide() / 20, pppanel:GetTall() / 2 - toggle:GetTall() / 2)
        toggle:SetText('')
        
        local animProgress = convar:GetBool() and 1 or 0
        local targetProgress = animProgress
        
        function toggle:Paint(w, h)
            if animProgress ~= targetProgress then
                animProgress = Lerp(FrameTime() * 8, animProgress, targetProgress)
            end
            
            local bgColor = Color(
                Lerp(animProgress, 180, 80),  
                Lerp(animProgress, 30, 120),  
                Lerp(animProgress, 30, 50)   
            )
            
            local shadowColor = Color(0, 0, 0, Lerp(animProgress, 150, 40))
            surface.SetDrawColor(clr_3)
            draw.RoundedBox(0, 0, 0, w, h, clr_3)
            
            surface.SetDrawColor(clr_5)
            draw.RoundedBox(0, 2, 2, w - 4, h - 4, clr_4)
            
            local slsize = h - 12
            local slPos = Lerp(animProgress, 6, w - slsize - 6)
            surface.SetDrawColor(bgColor)
            draw.RoundedBox(0, slPos, 6, slsize, slsize, bgColor)
            surface.SetDrawColor(shadowColor)
            surface.DrawRect(slPos, slsize+4, slsize, 3)
    
            surface.SetDrawColor(clr_6)
        end
        
        function toggle:DoClick()
            if convar then
                local newValue = not convar:GetBool()
                SetConVarValue(convar, newValue)

                surface.PlaySound('glide/headlights_on.wav')
                targetProgress = newValue and 1 or 0
            end
        end
        
    elseif convarType == 'switch' then
        local labels = { [0] = "ZCITY", [1] = "LZCITY" }
        local bw, bh = pppanel:GetWide() / 9, pppanel:GetTall() / 2

        for i = 0, 1 do
            local btn = vgui.Create('DButton', pppanel)
            btn:SetSize(bw, bh)
            btn:SetPos(pppanel:GetWide() - bw * (2 - i) - pppanel:GetWide() / 20, pppanel:GetTall() / 2 - bh / 2)
            btn:SetText('')

            function btn:Paint(w, h)
                local active = convar:GetInt() == i
                draw.RoundedBox(0, 0, 0, w, h, clr_3)
                if active then
                    local c = (i == 1) and Color(200, 142, 155) or Color(192, 0, 0)
                    draw.RoundedBox(0, 2, 2, w - 4, h - 4, Color(c.r, c.g, c.b, 60))
                    surface.SetDrawColor(c)
                    surface.DrawRect(0, h - 3, w, 3)
                elseif self:IsHovered() then
                    draw.RoundedBox(0, 2, 2, w - 4, h - 4, clr_4)
                end
                draw.SimpleText(labels[i], 'ZCity_setiings_tiny', w / 2, h / 2,
                    active and color_white or clr_2, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            function btn:DoClick()
                SetConVarValue(convar, i)
                surface.PlaySound('glide/headlights_on.wav')
            end
        end

    elseif convarType == 'int' then
        local slider = vgui.Create('DNumSlider', pppanel)
        slider:SetSize(280, 30)
        slider:SetPos(pppanel:GetWide() - 300, pppanel:GetTall() / 2 - 15)
        slider:SetText('')
        
        local min = convar:GetMin() or 0
        local max = convar:GetMax() or 100
        local decimals = buttonData[4] and 2 or 0
        
        slider:SetMin(min)
        slider:SetMax(max)
        slider:SetDecimals(decimals)
        slider:SetValue(decimals > 0 and convar:GetFloat() or convar:GetInt())
        
        function slider:OnValueChanged(val)
            if convar then
                SetConVarValue(convar, decimals > 0 and math.Round(val, decimals) or math.Round(val))
            end
        end
        
        local valueLabel = vgui.Create('DLabel', pppanel)
        valueLabel:SetPos(pppanel:GetWide() - 350, pppanel:GetTall() / 2 - 8)
        valueLabel:SetSize(50, 20)
        valueLabel:SetText(convar:GetInt())
        valueLabel:SetTextColor(clr_7)
        valueLabel:SetFont('ZCity_setiings_tiny')
        
        slider.Think = function()
            if convar then
                valueLabel:SetText(convar:GetInt())
            end
        end
        
    elseif convarType == 'string' then
        local textEntry = vgui.Create('DTextEntry', pppanel)
        textEntry:SetSize(pppanel:GetWide()/8, pppanel:GetTall()/2)
        textEntry:SetPos(pppanel:GetWide()-pppanel:GetWide()/8-20, pppanel:GetTall()/2-textEntry:GetTall()/2)
        textEntry:SetText(convar:GetString())
        textEntry:SetUpdateOnType(true) 
        textEntry:SetFont('ZCity_Tiny')
        
    
        textEntry.Paint = function(self, w, h)
            surface.SetDrawColor(30, 30, 30, 255)
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(60, 60, 60, 255)
            surface.DrawOutlinedRect(0, 0, w, h)
            
            self:DrawTextEntryText(color_white, clr_8, color_white)
        end
        
        function textEntry:OnValueChange(val)
            if convar then
                SetConVarValue(convar, val)
            end
        end
    end
    
    return pppanel
end

function hg.DrawSettings(ParentPanel)
    ParentPanel:SetAlpha(0)
    ParentPanel.Paint = function(self,w,h)

        surface.SetDrawColor(28,28,28,255)
        surface.DrawRect(0, 0, w, h)

        surface.SetDrawColor(107, 107, 107,20)

        for i = 1, (ybars + 1) do
            surface.DrawRect((sw / ybars) * i - (CurTime() * 30 % (sw / ybars)), 0, ScreenScale(1), sh)
        end

        for i = 1, (xbars + 1) do
            surface.DrawRect(0, (sh / xbars) * (i - 1) + (CurTime() * 30 % (sh / xbars)), sw, ScreenScale(1))
        end

        local border_size = ScreenScale(2)

        surface.SetDrawColor(0, 0, 0)
        surface.SetMaterial(gradient_l)
        surface.DrawTexturedRect(0, 0, border_size, sh)
		surface.SetMaterial(blur)
        surface.SetDrawColor(28,28,28,208)
        surface.DrawRect(0, 0, w, h)
    end
    hg.DrawBlur(ParentPanel, 5)
    ParentPanel:AlphaTo(255,0.15,0)
    local pppanel3 = vgui.Create('DScrollPanel', ParentPanel)
    pppanel3:SetSize(ParentPanel:GetWide(), ParentPanel:GetTall())
    pppanel3:SetPos(0,0)
    --pppanel3:SetAlpha(0)
    pppanel3.Paint = function()end
    -- 🥴 <- лучший смайлик

    local yOffset = pppanel3:GetTall()/100

    local categoryNames = {}
    for categoryName in pairs(hg.settings.tbl) do
        if categoryName ~= "LZ-CITY" then categoryNames[#categoryNames + 1] = categoryName end
    end
    table.sort(categoryNames)
    if hg.settings.tbl["LZ-CITY"] then categoryNames[#categoryNames + 1] = "LZ-CITY" end

    for _, categoryName in ipairs(categoryNames) do
        local categoryTable = hg.settings.tbl[categoryName]
        local category = hg.CreateCategory(categoryName, pppanel3, yOffset)
        yOffset = yOffset + category:GetTall() + 12
        for convarName, settingData in pairs(categoryTable) do
            local vbv = hg.CreateButton(settingData,convarName,pppanel3,yOffset)
            if not vbv then continue end
            yOffset = yOffset + (vbv:GetTall()) + 12
        end
    end
    local pppanel23 = vgui.Create('DPanel', pppanel3)
    pppanel23:SetSize(0, 0)
    pppanel23:SetPos(0,yOffset+12)
end
end
