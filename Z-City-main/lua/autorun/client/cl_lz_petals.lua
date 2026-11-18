-- ============================================================
--  LZ-city :: Лепестки роз в ESC-меню
--  Положи в:  lua/autorun/client/cl_lz_petals.lua
--
--  В Z-City уже подключено в ZMainMenu:Init (cl_menu_panel.lua) строкой LZPetals.Attach(self)
--
--  Тест без меню:  lz_petals_test   (повторно — закрыть)
--  Квары:          lz_petals_enabled 1/0,  lz_petals_count 10..150
--
--  Управление:
--    ЛКМ клик          — лепесток плавно улетает вниз
--    ЛКМ зажать+тянуть — таскаешь лепесток, он толкает другие
--    CTRL + ЛКМ        — торнадо из лепестков вокруг выбранного
--    CTRL + ЛКМ по нему же — остановить торнадо раньше
-- ============================================================
if SERVER then AddCSLuaFile() return end

LZPetals = LZPetals or {}

local cv_enabled = CreateClientConVar("lz_petals_enabled", "1", true, false, "Лепестки роз в ESC-меню")
local cv_count   = CreateClientConVar("lz_petals_count", "55", true, false, "Количество лепестков", 10, 150)

local CFG = {
    sizeMin     = 16,
    sizeMax     = 34,
    driftMin    = 40,    -- px/s
    driftMax    = 85,
    exitMargin  = 150,   -- за сколько px за экраном лепесток пересоздаётся
    fallMax     = 320,   -- макс. скорость падения после клика
    fallAccel   = 230,
    tornadoTime = 7,     -- сек
    tornadoH    = 300,   -- высота воронки, px
}

-- #C88E9B
local BASE_R, BASE_G, BASE_B = 200, 142, 155

-- ---------- форма лепестка (капля) ----------
local SHAPE, GLOSS = {}, {}
do
    local steps = 22
    for i = 0, steps - 1 do
        local t = (i / steps) * math.pi * 2
        local x = math.sin(t) * math.sin(t / 2) * 0.75
        local y = -math.cos(t)
        SHAPE[#SHAPE + 1] = { x = x, y = y }
        GLOSS[#GLOSS + 1] = { x = x * 0.45 - 0.08, y = y * 0.65 + 0.05 }
    end
end

local mtx = Matrix()
local vec = Vector()
local ang = Angle()

-- ---------- лепесток ----------
local function RandDrift(p)
    local a = math.Rand(0, math.pi * 2)
    local sp = math.Rand(CFG.driftMin, CFG.driftMax)
    p.dvx, p.dvy = math.cos(a) * sp, math.sin(a) * sp
end

local function Respawn(p, w, h, delay)
    local side = math.random(4)
    local off = 40 + p.size
    if side == 1 then p.x, p.y = math.Rand(0, w), -off
    elseif side == 2 then p.x, p.y = w + off, math.Rand(0, h)
    elseif side == 3 then p.x, p.y = math.Rand(0, w), h + off
    else p.x, p.y = -off, math.Rand(0, h) end

    -- летим внутрь экрана
    local tx, ty = math.Rand(w * 0.15, w * 0.85), math.Rand(h * 0.15, h * 0.85)
    local dx, dy = tx - p.x, ty - p.y
    local len = math.sqrt(dx * dx + dy * dy) + 0.001
    local sp = math.Rand(CFG.driftMin, CFG.driftMax)
    p.dvx, p.dvy = dx / len * sp, dy / len * sp
    p.vx, p.vy = p.dvx, p.dvy

    p.state = delay and "wait" or "free"
    p.wait = delay or 0
    p.alpha = 0
    p.scale = 1
    p.depth = 1
end

local function NewPetal(w, h, initial)
    local p = {
        size      = math.Rand(CFG.sizeMin, CFG.sizeMax),
        shade     = math.Rand(0.82, 1.08),
        phase     = math.Rand(0, 6.283),
        swayFreq  = math.Rand(0.4, 1.1),
        flip      = math.Rand(0, 6.283),
        flipSpeed = math.Rand(0.6, 2.0),
        rot       = math.Rand(0, 360),
        rotBase   = math.Rand(-25, 25),
    }
    p.rotv = p.rotBase
    Respawn(p, w, h, initial and math.Rand(0, 1.5) or nil)
    return p
end

-- ---------- панель ----------
local PANEL = {}

function PANEL:Init()
    self:SetMouseInputEnabled(false)
    self:SetKeyboardInputEnabled(false)
    self.wasDown = input.IsMouseDown(MOUSE_LEFT)
    self.petals = {}
    self.last = SysTime()
    self.press = nil
    self.tornado = nil
end

function PANEL:EnsureCount(w, h)
    local want = cv_count:GetInt()
    local n = #self.petals
    if n < want then
        for i = n + 1, want do
            self.petals[i] = NewPetal(w, h, true)
        end
    elseif n > want then
        for i = n, want + 1, -1 do
            local p = self.petals[i]
            if (self.press and self.press.p == p) or (self.tornado and self.tornado.anchor == p) then break end
            table.remove(self.petals, i)
        end
    end
end

function PANEL:PickPetal(cx, cy)
    local best, bestD
    for _, p in ipairs(self.petals) do
        local st = p.state
        if (st == "free" or st == "falling" or st == "anchor") and p.alpha > 0.25 then
            local dx, dy = p.x - cx, p.y - cy
            local d = math.sqrt(dx * dx + dy * dy)
            local hit = math.max(16, p.size * 1.1 * p.scale)
            if d < hit and (not bestD or d < bestD) then
                best, bestD = p, d
            end
        end
    end
    return best
end

-- ----- торнадо -----
function PANEL:StartTornado(a)
    self:EndTornado()
    a.state = "anchor"
    a.vx, a.vy = 0, 0
    a.rotv = 40
    for _, p in ipairs(self.petals) do
        if p ~= a and p.state ~= "wait" and p.state ~= "held" then
            p.state = "orbit"
            p.oa = math.atan2(p.y - a.y, p.x - a.x)
            p.oh = math.Rand(0, 1)                          -- 0 = низ воронки, 1 = верх
            p.oR = (36 + p.oh * 230) * math.Rand(0.8, 1.2)  -- шире кверху
            p.ow = 2.2 + (1 - p.oh) * 3.6                   -- у основания быстрее
            p.ob = 0
        end
    end
    self.tornado = { anchor = a, t0 = SysTime() }
end

function PANEL:EndTornado()
    local t = self.tornado
    if not t then return end
    self.tornado = nil
    for _, p in ipairs(self.petals) do
        if p.state == "orbit" then
            -- разлетаются по касательной
            p.vx = math.Clamp(-math.sin(p.oa) * p.oR * p.ow * 0.5, -500, 500)
            p.vy = math.Clamp(math.cos(p.oa) * p.oR * 0.34 * p.ow * 0.5, -500, 500)
            p.state = "free"
            p.depth = 1
            p.rotv = p.rotBase
            RandDrift(p)
        end
    end
    if t.anchor.state == "anchor" then
        t.anchor.state = "free"
        t.anchor.rotv = t.anchor.rotBase
        RandDrift(t.anchor)
    end
end

-- ----- мышь -----
-- Клики ловим опросом: поверх лепестков лежат прозрачные панели меню (panelparrent и др.),
-- которые забирают мышь себе. Реагируем, только если курсор над «фоном» меню.
function PANEL:IsBackgroundHover()
    local h = vgui.GetHoveredPanel()
    if not IsValid(h) then return false end
    if h == self then return true end
    local par = self:GetParent()
    if not IsValid(par) then return false end
    return h == par or h == par.panelparrent or h == par.lDock
end

function PANEL:HandlePress(cx, cy)
    if not self:IsBackgroundHover() then return end
    local p = self:PickPetal(cx, cy)

    if input.IsControlDown() then
        if p then
            if self.tornado and self.tornado.anchor == p then
                self:EndTornado()
            else
                self:StartTornado(p)
            end
        end
        return
    end

    if p and p.state ~= "anchor" then
        p.state = "held"
        self.press = { p = p, x = cx, y = cy, t = SysTime(), moved = false }
    end
end

-- ----- симуляция -----
function PANEL:Simulate(dt, w, h, now)
    self:EnsureCount(w, h)
    local cx, cy = self:CursorPos()

    local down = input.IsMouseDown(MOUSE_LEFT)
    if down and not self.wasDown then self:HandlePress(cx, cy) end
    self.wasDown = down

    -- отпускание ЛКМ
    local pr = self.press
    if pr then
        if not pr.p or not table.HasValue(self.petals, pr.p) then
            self.press = nil
        else
            local dx, dy = cx - pr.x, cy - pr.y
            if dx * dx + dy * dy > 64 then pr.moved = true end
            if not input.IsMouseDown(MOUSE_LEFT) then
                local p = pr.p
                self.press = nil
                if p.state == "held" then
                    if not pr.moved and now - pr.t < 0.4 then
                        p.state = "falling"
                        p.vx = p.vx * 0.3
                        p.vy = 30
                    else
                        p.state = "free"
                        p.vx = math.Clamp(p.vx, -700, 700)
                        p.vy = math.Clamp(p.vy, -700, 700)
                        RandDrift(p)
                    end
                end
            end
        end
    end

    -- конец торнадо
    local tor = self.tornado
    if tor and (now - tor.t0 > CFG.tornadoTime or tor.anchor.state ~= "anchor") then
        self:EndTornado()
        tor = nil
    end

    local act = {}

    for _, p in ipairs(self.petals) do
        local st = p.state
        p.flip = p.flip + p.flipSpeed * dt

        if st == "wait" then
            p.wait = p.wait - dt
            if p.wait <= 0 then p.state = "free" end

        elseif st == "free" or st == "falling" then
            local sway = math.sin(now * p.swayFreq + p.phase)
            if st == "free" then
                local k = math.min(1, dt * 1.1)
                local tvx = p.dvx + sway * 14
                local tvy = p.dvy + math.cos(now * p.swayFreq * 0.8 + p.phase) * 10
                p.vx = p.vx + (tvx - p.vx) * k
                p.vy = p.vy + (tvy - p.vy) * k
                p.rotv = p.rotv + (p.rotBase - p.rotv) * math.min(1, dt * 0.8)
                p.alpha = math.min(1, p.alpha + dt * 3)
            else
                p.vy = math.min(CFG.fallMax, p.vy + CFG.fallAccel * dt)
                p.vx = p.vx * (1 - math.min(1, dt * 1.5)) + sway * 22 * dt
                p.rotv = p.rotv + (p.rotBase * 2.2 - p.rotv) * math.min(1, dt)
                if p.y > h - 90 then p.alpha = p.alpha - dt * 1.3 end
            end
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
            p.rot = p.rot + p.rotv * dt
            p.scale = p.scale + (1 - p.scale) * math.min(1, dt * 8)
            act[#act + 1] = p

            local m = CFG.exitMargin
            if p.x < -m or p.x > w + m or p.y < -m or p.y > h + m
               or (st == "falling" and (p.alpha <= 0 or p.y > h + 100)) then
                Respawn(p, w, h)
            end

        elseif st == "held" then
            local nx = p.x + (cx - p.x) * math.min(1, dt * 16)
            local ny = p.y + (cy - p.y) * math.min(1, dt * 16)
            local ivx, ivy = (nx - p.x) / math.max(dt, 0.001), (ny - p.y) / math.max(dt, 0.001)
            p.vx = p.vx + (ivx - p.vx) * 0.5
            p.vy = p.vy + (ivy - p.vy) * 0.5
            p.x, p.y = nx, ny
            p.rotv = math.Clamp(p.vx * 0.25, -240, 240)
            p.rot = p.rot + p.rotv * dt
            p.alpha = math.min(1, p.alpha + dt * 4)
            p.scale = p.scale + (1.15 - p.scale) * math.min(1, dt * 10)
            act[#act + 1] = p

        elseif st == "anchor" then
            p.alpha = math.min(1, p.alpha + dt * 4)
            p.rot = p.rot + p.rotv * dt
            p.scale = p.scale + (1.4 - p.scale) * math.min(1, dt * 4)

        elseif st == "orbit" then
            local a = tor and tor.anchor
            if a then
                p.oa = p.oa + p.ow * dt
                p.ob = math.min(1, p.ob + dt * 0.8)
                local tx = a.x + math.cos(p.oa) * p.oR
                local ty = a.y + math.sin(p.oa) * p.oR * 0.34 - (p.oh - 0.5) * CFG.tornadoH
                local k = math.min(1, dt * (2 + p.ob * 5))
                local ox, oy = p.x, p.y
                p.x = p.x + (tx - p.x) * k
                p.y = p.y + (ty - p.y) * k
                p.vx = (p.x - ox) / math.max(dt, 0.001)
                p.vy = (p.y - oy) / math.max(dt, 0.001)
                p.depth = 0.8 + 0.35 * (math.sin(p.oa) * 0.5 + 0.5)
                p.rot = p.rot + p.ow * 60 * dt
                p.alpha = math.min(1, p.alpha + dt * 3)
            else
                p.state = "free"
            end
        end
    end

    -- столкновения (только свободные / падающие / зажатый)
    for i = 1, #act - 1 do
        local a = act[i]
        for j = i + 1, #act do
            local b = act[j]
            local dx, dy = b.x - a.x, b.y - a.y
            local rr = (a.size * a.scale + b.size * b.scale) * 0.7
            local d2 = dx * dx + dy * dy
            if d2 < rr * rr and d2 > 0.01 then
                local d = math.sqrt(d2)
                local nx, ny = dx / d, dy / d
                local ov = rr - d
                local wa, wb = 0.5, 0.5
                local aHeld, bHeld = a.state == "held", b.state == "held"
                if aHeld then wa, wb = 0, 1 elseif bHeld then wa, wb = 1, 0 end
                local imp = (aHeld or bHeld) and 9 or 3

                a.x, a.y = a.x - nx * ov * wa, a.y - ny * ov * wa
                b.x, b.y = b.x + nx * ov * wb, b.y + ny * ov * wb
                a.vx, a.vy = a.vx - nx * ov * imp * wa, a.vy - ny * ov * imp * wa
                b.vx, b.vy = b.vx + nx * ov * imp * wb, b.vy + ny * ov * imp * wb

                -- зажатый лепесток «увлекает» соседей за собой
                if aHeld then
                    b.vx = b.vx + (a.vx - b.vx) * 0.25
                    b.vy = b.vy + (a.vy - b.vy) * 0.25
                elseif bHeld then
                    a.vx = a.vx + (b.vx - a.vx) * 0.25
                    a.vy = a.vy + (b.vy - a.vy) * 0.25
                end
            end
        end
    end
end

-- ----- отрисовка -----
local function DrawPetal(p)
    if p.alpha <= 0.01 or p.state == "wait" then return end

    local fx = 0.35 + 0.65 * math.abs(math.cos(p.flip))
    local s = p.size * p.depth * p.scale
    local alpha = p.alpha * 255

    mtx:Identity()
    vec:SetUnpacked(p.x, p.y, 0)
    mtx:Translate(vec)
    ang:SetUnpacked(0, p.rot, 0)
    mtx:Rotate(ang)
    vec:SetUnpacked(s * fx, s, 1)
    mtx:Scale(vec)

    cam.PushModelMatrix(mtx, true)
        draw.NoTexture()
        surface.SetDrawColor(
            math.min(255, BASE_R * p.shade),
            math.min(255, BASE_G * p.shade),
            math.min(255, BASE_B * p.shade),
            alpha)
        surface.DrawPoly(SHAPE)

        surface.SetDrawColor(255, 225, 232, alpha * 0.22)
        surface.DrawPoly(GLOSS)
    cam.PopModelMatrix()
end

function PANEL:Render()
    local list = self.petals

    if self.tornado then
        list = {}
        for i, p in ipairs(self.petals) do list[i] = p end
        table.sort(list, function(a, b) return (a.depth or 1) < (b.depth or 1) end)

        -- мягкое кольцо у основания торнадо
        local a = self.tornado.anchor
        local pulse = 0.5 + 0.5 * math.sin(SysTime() * 3)
        surface.DrawCircle(a.x, a.y, 22 + pulse * 10, BASE_R, BASE_G, BASE_B, 70)
    end

    for _, p in ipairs(list) do
        DrawPetal(p)
    end
end

function PANEL:Paint(w, h)
    if not cv_enabled:GetBool() then return end
    local now = SysTime()
    local dt = math.Clamp(now - self.last, 0, 0.05)
    self.last = now
    self:Simulate(dt, w, h, now)
    self:Render()
end

function PANEL:Think()
    local par = self:GetParent()
    if IsValid(par) then
        local pw, ph = par:GetSize()
        local w, h = self:GetSize()
        if pw ~= w or ph ~= h then self:SetSize(pw, ph) end
    end
end

vgui.Register("LZPetalField", PANEL, "Panel")

-- ---------- API ----------
-- Вешает лепестки на панель ESC-меню. Лепестки лежат ПОЗАДИ кнопок/вкладок/плеера.
function LZPetals.Attach(parent)
    if not IsValid(parent) then return end
    if IsValid(parent.LZPetalField) then return parent.LZPetalField end

    local f = vgui.Create("LZPetalField", parent)
    f:SetPos(0, 0)
    f:SetSize(parent:GetSize())
    f:MoveToBack()
    parent.LZPetalField = f
    return f
end

-- ---------- тест ----------
concommand.Add("lz_petals_test", function()
    if IsValid(LZPetals.Test) then LZPetals.Test:Remove() return end

    local pnl = vgui.Create("DPanel")
    pnl:SetSize(ScrW(), ScrH())
    pnl:MakePopup()
    pnl.Paint = function(_, w, h)
        surface.SetDrawColor(12, 8, 14, 240)
        surface.DrawRect(0, 0, w, h)
    end
    LZPetals.Test = pnl

    LZPetals.Attach(pnl)

    local btn = vgui.Create("DButton", pnl)
    btn:SetText("закрыть 🖤")
    btn:SetSize(120, 30)
    btn:SetPos(ScrW() - 140, 20)
    btn.DoClick = function() pnl:Remove() end
end)
