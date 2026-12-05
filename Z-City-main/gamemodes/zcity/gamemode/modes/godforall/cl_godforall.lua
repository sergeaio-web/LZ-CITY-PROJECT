local MODE = MODE

local revealFrame
local revealModelPanel
local revealStarted = 0
local revealEnds = 0
local revealModelColor = Color(255, 255, 255)
local revealAccessories = {}
local roundState = 0
local roundEndTime = 0
local prepEndTime = 0
local finalEffectUntil = 0
local finalGod = NULL
local localGod = false
local godMusicStation
local MUSIC_PATH = "sound/lzcity/godforall_theme.mp3"

local function StopGodMusic()
    if IsValid(godMusicStation) then
        godMusicStation:Stop()
        godMusicStation = nil
    end
end

local function StartGodMusic()
    StopGodMusic()
    sound.PlayFile(MUSIC_PATH, "noblock noplay", function(station, errID, err)
        if not IsValid(station) then
            print("[GodForAll] Music load failed: " .. tostring(errID) .. " / " .. tostring(err))
            return
        end

        godMusicStation = station
        station:EnableLooping(true)
        station:SetVolume(0.32)
        station:Play()
    end)
end

local DARK = Color(8, 7, 10, 255)
local PINK = Color(200, 142, 155, 255)
local TEXT = Color(238, 231, 233, 255)

surface.CreateFont("GFA_Title", {
    font = "Roboto",
    size = 34,
    weight = 900,
    antialias = true
})

surface.CreateFont("GFA_Subtitle", {
    font = "Roboto",
    size = 18,
    weight = 600,
    antialias = true
})

surface.CreateFont("GFA_Timer", {
    font = "Roboto",
    size = 30,
    weight = 800,
    antialias = true
})

local function IsGodLocal()
    local ply = LocalPlayer()
    return localGod and IsValid(ply)
end

local function RemoveReveal()
    if IsValid(revealFrame) then
        revealFrame:Remove()
    end

    for _, entry in ipairs(revealAccessories) do
        local ent = istable(entry) and entry.entity or entry
        if IsValid(ent) then ent:Remove() end
    end

    revealAccessories = {}
    revealFrame = nil
    revealModelPanel = nil
end

local function CopyPlayerAppearance(source, target)
    if not IsValid(source) or not IsValid(target) then return end

    target:SetSkin(source:GetSkin() or 0)

    for i = 0, source:GetNumBodyGroups() - 1 do
        target:SetBodygroup(i, source:GetBodygroup(i))
    end

    target:SetColor(source:GetColor())
    target:SetMaterial(source:GetMaterial() or "")
    if target.SetPlayerColor then target:SetPlayerColor(source:GetPlayerColor()) end
    if target.SetWeaponColor then target:SetWeaponColor(source:GetWeaponColor()) end

    local materials = source:GetMaterials() or {}
    for i = 0, #materials - 1 do
        local sub = source:GetSubMaterial(i)
        if sub and sub ~= "" then
            target:SetSubMaterial(i, sub)
        end
    end

    target:SetRenderMode(RENDERMODE_TRANSCOLOR)
    local sourceColor = source:GetColor()
    target:SetColor(Color(sourceColor.r, sourceColor.g, sourceColor.b, 0))
end

local function BuildAccessoryModels(source, target)
    if not hg or not istable(hg.Accessories) then return end
    if not IsValid(source) or not IsValid(target) then return end

    local accessories = source:GetNetVar("Accessories", {})
    if isstring(accessories) then
        if accessories == "" or accessories == "none" then return end
        accessories = {accessories}
    end
    if not istable(accessories) then return end

    local isFemale = string.find(string.lower(target:GetModel() or ""), "/f/", 1, true) ~= nil
        or string.find(string.lower(target:GetModel() or ""), "female", 1, true) ~= nil

    for _, id in ipairs(accessories) do
        local data = hg.Accessories[id]
        if not istable(data) then continue end
        local accessoryModel = (isFemale and data.femmodel) or data.model
        if not isstring(accessoryModel) then continue end

        local offsets = data[isFemale and "fempos" or "malepos"]
        if not istable(offsets) or not isvector(offsets[1]) or not isangle(offsets[2]) then continue end
        if not util.IsValidModel(accessoryModel) then continue end

        local accessory = ClientsideModel(accessoryModel, RENDERGROUP_OPAQUE)
        if not IsValid(accessory) then continue end

        accessory:SetNoDraw(true)
        accessory:SetModelScale(tonumber(offsets[3]) or 1)
        local accessorySkin = isfunction(data.skin) and data.skin(source) or data.skin
        accessory:SetSkin(tonumber(accessorySkin) or 0)
        if data.bodygroups then
            accessory:SetBodyGroups(data.bodygroups)
        end

        revealAccessories[#revealAccessories + 1] = {
            entity = accessory,
            bone = data.bone,
            offset = offsets[1],
            angle = offsets[2],
            bonemerge = data.bonemerge == true
        }
    end
end

local function DrawRevealAccessories(base)
    if not IsValid(base) then return end

    for _, entry in ipairs(revealAccessories) do
        local accessory = entry.entity
        if not IsValid(accessory) then continue end

        if entry.bonemerge then
            accessory:SetParent(base)
            accessory:AddEffects(EF_BONEMERGE)
        else
            local bone = base:LookupBone(entry.bone or "")
            if not bone then continue end

            local matrix = base:GetBoneMatrix(bone)
            if not matrix then continue end

            local bonePos, boneAng = matrix:GetTranslation(), matrix:GetAngles()
            local pos, ang = LocalToWorld(entry.offset, entry.angle, bonePos, boneAng)
            accessory:SetRenderOrigin(pos)
            accessory:SetRenderAngles(ang)
        end

        accessory:DrawModel()
    end
end

local function DrawHalo(base)
    if not IsValid(base) then return end

    local bone = base:LookupBone("ValveBiped.Bip01_Head1")
    if not bone then return end

    local matrix = base:GetBoneMatrix(bone)
    if not matrix then return end

    local headPos, headAng = matrix:GetTranslation(), matrix:GetAngles()
    local spin = CurTime() * 0.45
    local radius = 17
    local segments = 48
    local previous

    render.SetMaterial(Material("cable/redlaser"))
    for i = 0, segments do
        local angle = spin + math.pi * 2 * i / segments
        local localPos = Vector(-7, math.cos(angle) * radius, math.sin(angle) * radius)
        local worldPos = LocalToWorld(localPos, angle_zero, headPos, headAng)

        if previous then
            render.DrawBeam(previous, worldPos, 1.8, 0, 1, PINK)
        end
        previous = worldPos
    end

    -- Short radial crown rays behind the head.
    for i = 0, 11 do
        local angle = spin + math.pi * 2 * i / 12
        local inner = LocalToWorld(Vector(-7, math.cos(angle) * radius, math.sin(angle) * radius), angle_zero, headPos, headAng)
        local outer = LocalToWorld(Vector(-7, math.cos(angle) * (radius + 5), math.sin(angle) * (radius + 5)), angle_zero, headPos, headAng)
        render.DrawBeam(inner, outer, 1.4, 0, 1, Color(225, 190, 205, 220))
    end
end

local function StartReveal(endTime)
    RemoveReveal()

    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    revealStarted = CurTime()
    revealEnds = endTime or (CurTime() + 10)

    revealFrame = vgui.Create("DFrame")
    revealFrame:SetSize(ScrW(), ScrH())
    revealFrame:SetPos(0, 0)
    revealFrame:SetTitle("")
    revealFrame:ShowCloseButton(false)
    revealFrame:SetDraggable(false)
    revealFrame:SetSizable(false)
    revealFrame:SetMouseInputEnabled(false)
    revealFrame:SetKeyboardInputEnabled(false)
    revealFrame:MakePopup()
    revealFrame.Paint = function(self, w, h)
        surface.SetDrawColor(DARK)
        surface.DrawRect(0, 0, w, h)

        local elapsed = math.Clamp((CurTime() - revealStarted) / math.max(revealEnds - revealStarted, 0.1), 0, 1)
        local barW = math.min(w * 0.32, 420)
        local barX = (w - barW) * 0.5
        local barY = h * 0.88

        draw.SimpleText("ВОЗВЫШЕНИЕ", "GFA_Title", w * 0.5, h * 0.10, TEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("СИНХРОНИЗАЦИЯ БОЖЕСТВЕННОЙ ФОРМЫ", "GFA_Subtitle", w * 0.5, h * 0.15, Color(185, 178, 182), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        surface.SetDrawColor(65, 61, 64, 220)
        surface.DrawRect(barX, barY, barW, 3)
        surface.SetDrawColor(PINK)
        surface.DrawRect(barX, barY, barW * elapsed, 3)

        draw.SimpleText("ПОДГОТОВКА: " .. math.max(0, math.ceil(revealEnds - CurTime())), "GFA_Subtitle", w * 0.5, barY + 28, Color(190, 185, 188), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    revealModelPanel = vgui.Create("DModelPanel", revealFrame)
    revealModelPanel:SetSize(ScrW() * 0.46, ScrH() * 0.82)
    revealModelPanel:SetPos((ScrW() - revealModelPanel:GetWide()) * 0.5, ScrH() * 0.08)
    revealModelPanel:SetFOV(34)
    revealModelPanel:SetCamPos(Vector(105, 0, 58))
    revealModelPanel:SetLookAt(Vector(0, 0, 40))
    revealModelPanel:SetAmbientLight(Color(110, 105, 110))
    revealModelPanel:SetDirectionalLight(BOX_TOP, Color(185, 170, 180))
    revealModelPanel:SetDirectionalLight(BOX_FRONT, Color(200, 142, 155))
    revealModelPanel:SetModel(ply:GetModel())

    local entity = revealModelPanel.Entity
    if IsValid(entity) then
        CopyPlayerAppearance(ply, entity)
        entity:SetAngles(Angle(0, 180, 0))
        local idleSequence = entity:LookupSequence("idle_all_01")
        if idleSequence < 0 then idleSequence = entity:LookupSequence("idle_subtle") end
        if idleSequence >= 0 then entity:ResetSequence(idleSequence) end

        local head = entity:LookupBone("ValveBiped.Bip01_Head1")
        if head then entity:ManipulateBoneAngles(head, Angle(17, 0, 0)) end

        local leftEye = entity:LookupBone("ValveBiped.Bip01_L_Eye")
        local rightEye = entity:LookupBone("ValveBiped.Bip01_R_Eye")
        if leftEye then entity:ManipulateBoneAngles(leftEye, Angle(-8, 0, 0)) end
        if rightEye then entity:ManipulateBoneAngles(rightEye, Angle(-8, 0, 0)) end

        BuildAccessoryModels(ply, entity)
    end

    revealModelPanel.LayoutEntity = function(self, ent)
        if not IsValid(ent) then return end
        ent:SetAngles(Angle(0, 180, 0))
        ent:FrameAdvance(FrameTime())
    end

    revealModelPanel.PreDrawModel = function(self, ent)
        DrawHalo(ent)
    end

    revealModelPanel.PostDrawModel = function(self, ent)
        DrawRevealAccessories(ent)
    end

    revealModelPanel.Think = function(self)
        if not IsValid(self.Entity) then return end
        local alpha = math.Clamp((CurTime() - revealStarted - 1.2) / 4.5, 0, 1) * 255
        self.Entity:SetColor(Color(revealModelColor.r, revealModelColor.g, revealModelColor.b, alpha))
    end

    revealFrame.OnRemove = function()
        for _, entry in ipairs(revealAccessories) do
            if IsValid(entry.entity) then entry.entity:Remove() end
        end
        revealAccessories = {}
        revealModelPanel = nil
        revealFrame = nil
    end
end

net.Receive("gfa_reveal_start", function()
    local endTime = net.ReadFloat()
    -- The server sends this message only to the selected God.
    localGod = true
    StartReveal(endTime)
end)

net.Receive("gfa_reveal_end", function()
    RemoveReveal()
end)

net.Receive("gfa_final", function()
    finalGod = net.ReadEntity()
    finalEffectUntil = CurTime() + 2.4
end)

net.Receive("gfa_round_state", function()
    roundState = net.ReadUInt(2)
    local endTime = net.ReadFloat()

    if roundState == 1 then
        prepEndTime = endTime
        roundEndTime = 0
    elseif roundState == 2 then
        prepEndTime = 0
        roundEndTime = endTime
    else
        prepEndTime = 0
        roundEndTime = 0
        RemoveReveal()
        StopGodMusic()
        localGod = false
    end
end)

hook.Add("RenderScreenspaceEffects", "GodForAll_GrayscaleReveal", function()
    if not IsValid(revealFrame) then return end

    DrawColorModify({
        ["$pp_colour_addr"] = 0,
        ["$pp_colour_addg"] = 0,
        ["$pp_colour_addb"] = 0,
        ["$pp_colour_brightness"] = -0.04,
        ["$pp_colour_contrast"] = 1.08,
        ["$pp_colour_colour"] = 0,
        ["$pp_colour_mulr"] = 0,
        ["$pp_colour_mulg"] = 0,
        ["$pp_colour_mulb"] = 0
    })
end)

hook.Add("HUDPaint", "GodForAll_HUD", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    if finalEffectUntil > CurTime() then
        local progress = 1 - math.Clamp((finalEffectUntil - CurTime()) / 2.4, 0, 1)
        local alpha = math.floor((1 - progress) * 235)
        surface.SetDrawColor(225, 210, 220, alpha)
        surface.DrawRect(0, 0, ScrW(), ScrH())
        local cx, cy = ScrW() * 0.5, ScrH() * 0.5
        local radius = Lerp(progress, 20, math.max(ScrW(), ScrH()) * 0.72)
        surface.SetDrawColor(200, 142, 155, math.floor((1 - progress) * 210))
        for i = 0, 23 do
            local a = math.pi * 2 * i / 24
            local x1, y1 = cx + math.cos(a) * radius * 0.15, cy + math.sin(a) * radius * 0.15
            local x2, y2 = cx + math.cos(a) * radius, cy + math.sin(a) * radius
            surface.DrawLine(x1, y1, x2, y2)
        end
        draw.SimpleText("БОЖЕСТВЕННАЯ ФОРМА РАЗРУШЕНА", "GFA_Subtitle", cx, ScrH() * 0.82, Color(245, 235, 240, math.floor((1 - progress) * 255)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        return
    end

    if GetGlobalString("gfa_mode", "") ~= "godforall" then return end
    if IsValid(revealFrame) then return end

    local now = CurTime()
    local remaining = 0
    local title = ""

    if roundState == 1 then
        remaining = math.max(0, prepEndTime - now)
        title = IsGodLocal() and "БОГ ПРОБУЖДАЕТСЯ" or "У ВАС ЕСТЬ ВРЕМЯ СПРЯТАТЬСЯ"
    elseif roundState == 2 then
        remaining = math.max(0, roundEndTime - now)
        title = IsGodLocal() and "БОГ ПРОТИВ ВСЕХ" or "БОГ УЖЕ В ИГРЕ"
    else
        return
    end

    local x, y = ScrW() * 0.5, ScreenScale(24)
    draw.SimpleText(title, "GFA_Subtitle", x, y, TEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(string.FormattedTime(remaining, "%02i:%02i"), "GFA_Timer", x, y + 34, PINK, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)

hook.Add("OnScreenSizeChanged", "GodForAll_ResizeReveal", function()
    if not IsValid(revealFrame) then return end
    RemoveReveal()
    if IsGodLocal() and roundState == 1 then
        StartReveal(prepEndTime)
    end
end)

hook.Add("ShutDown", "GodForAll_Cleanup", function()
    RemoveReveal()
    StopGodMusic()
end)

print("[GodForAll] Client module loaded")
