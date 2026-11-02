-- LZ-city: экран «последних секунд»
-- Пока игрок в состоянии ply.suiciding: экран темнеет, красные слова появляются
-- в случайных местах, висят, трясутся и исчезают; между ними вспыхивают
-- снимки моментов, которые игрок реально видел в игре («жизнь перед глазами»).
-- Файл подхватывается автоматически (cl_ префикс, папка lua/homigrad).

if SERVER then return end

local enabled = CreateClientConVar("lz_regret_fx", "1", true, false, "Эффект последних секунд (1/0)")
local soundOn = CreateClientConVar("lz_regret_sound", "1", true, false, "Звук эффекта (1/0)")

-- ================= НАСТРОЙКИ =================
local PHRASES = {
	"ТЫ УВЕРЕН ЧТО ХОЧЕШЬ ЭТО СДЕЛАТЬ",
	"Я БЛЯТЬ НЕ УМРУ ЖЕ?",
	"СТОП",
	"ЭТО НЕ ИГРА?",
	"ПОДОЖДИ",
	"ЕЩЁ НЕ ПОЗДНО",
	"Я НЕ ХОЧУ",
	"ЧТО Я НАДЕЛАЛ",
	"ПОЖАЛУЙСТА НЕТ",
	"МОЖНО ВСЁ ВЕРНУТЬ?",
	"Я ЖЕ ТОЛЬКО НАЧАЛ ЖИТЬ",
	"ГДЕ ВСЕ?",
	"МНЕ СТРАШНО",
	"ПОЧЕМУ Я НЕ ПОГОВОРИЛ",
	"ХОЧУ НАЗАД",
	"ЭТО НАВСЕГДА",
	"КТО-НИБУДЬ",
	"Я ПЕРЕДУМАЛ",
	"ДАЙТЕ ШАНС",
	"НЕТ НЕТ НЕТ",
}

local CFG = {
	darkMax      = 235,  -- макс. затемнение (0-255)
	darkSpeed    = 80,   -- скорость затемнения, ед/сек
	wordsDelay   = 1.2,  -- через сколько сек после начала пойдут слова
	wordEvery    = {0.25, 0.5}, -- интервал между словами (мин, макс)
	maxWords     = 8,    -- макс. слов на экране одновременно
	wordEnter    = 0.45, -- время «влёта»
	wordStay     = {0.9, 1.8},  -- висит спокойно
	wordShake    = {1.2, 2.2},  -- трясётся
	wordFade     = 0.6,  -- плавное исчезновение
	shakePower   = {2, 5},      -- сила тряски, px
	fontScale    = 7,    -- размер слов (ScreenScale), меньше = мельче

	snapEvery    = 20,   -- как часто запоминать кадр жизни, сек
	snapCount    = 5,    -- сколько кадров хранить (каждый ~8 МБ видеопамяти)
	snapDelay    = 2.5,  -- когда начнут вспыхивать снимки
	snapInterval = 2.4,  -- интервал между снимками, сек
	snapMax      = 4,    -- сколько всего снимков за один эффект
	snapSize     = 0.3,  -- ширина снимка (доля ширины экрана)
	snapLife     = {1.8, 2.6},   -- общее время жизни снимка (вместе с выездом)
	snapSlide    = 0.55, -- сколько сек снимок «выкатывается»
	snapDevelop  = 0.9,  -- сколько сек фото проявляется из белого
	flashPower   = 90,   -- яркость вспышки при появлении снимка (0-255)
	flashTime    = 0.3,  -- длительность вспышки, сек

	-- звук (используются звуки самой игры и стандартные звуки HL2)
	heartVol     = 1.0,  -- громкость сердцебиения (0-1)
	heartEvery   = {0.95, 0.4}, -- интервал между ударами: в начале -> к концу (сек)
	heartRamp    = 10,   -- за сколько сек сердце разгоняется до конечного темпа
	tinnitusVol  = 0.5,  -- громкость звона в ушах (0-1)
	clickSound   = "npc/turret_floor/click1.wav",  -- щелчок «камеры» при снимке
	whooshSound  = "weapons/slam/throw.wav",       -- шорох, когда фото выкатывается
}
-- ==============================================

local RED = Color(255, 26, 43)

surface.CreateFont("LZ_RegretWord", {
	font = "Arial",
	size = ScreenScale(CFG.fontScale),
	weight = 900,
	extended = true, -- кириллица
})

-- общее состояние эффекта (объявлено заранее, его видит и захват кадров)
local active, startT, dark, testUntil = false, 0, 0, 0

-- ---------- кадры из жизни игрока ----------
-- Кольцевой буфер из маленьких текстур (1024 px по ширине, формат как у экрана).
local debugOn = CreateClientConVar("lz_regret_debug", "0", false, false, "Отладка эффекта (1/0)")

local snapRT, snapMat, snapWritten = {}, {}, {}
local snapKey, snapRTH = "", 0
local SNAP_RTW = 1024
local RT_TAG = tostring(math.floor(SysTime() * 1000)) -- уникальное имя при каждой загрузке файла

local function EnsureSnaps()
	local key = ScrW() .. "x" .. ScrH()
	if snapKey == key then return end
	snapKey = key
	snapWritten = {}
	snapRTH = math.max(64, math.floor(SNAP_RTW * ScrH() / ScrW() + 0.5)) -- тот же формат кадра, что у экрана
	for i = 1, CFG.snapCount do
		local name = "lz_regret_snap_" .. RT_TAG .. "_" .. key .. "_" .. i
		snapRT[i] = GetRenderTargetEx(name, SNAP_RTW, snapRTH, RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_SEPARATE, 0, 0, IMAGE_FORMAT_BGRA8888)
		snapMat[i] = CreateMaterial(name .. "_mat", "UnlitGeneric", {
			["$basetexture"] = snapRT[i]:GetName(),
			["$ignorez"] = 1,
			["$vertexcolor"] = 1,  -- без $vertexalpha: альфа-канал кадра игнорируется, фото всегда непрозрачное
		})
	end
end

local snapNext, snapWrite, forceSnap = CurTime() + 5, 1, false

-- Снимок делается только пока человек реально играет:
-- жив, не в меню/паузе, окно игры в фокусе, не наблюдатель и не в «последних секундах».
local function CanSnapshot(ply)
	if not IsValid(ply) or not ply:Alive() then return false end
	if ply.suiciding or active or dark > 0 then return false end
	if not enabled:GetBool() then return false end
	if gui.IsGameUIVisible() or (system.HasFocus and not system.HasFocus()) then return false end
	if ply:GetObserverMode() ~= OBS_MODE_NONE then return false end
	return true
end

-- Сцена рисуется заново прямо в маленькую текстуру (render.RenderView):
-- кадр получается целым, уменьшенным, без HUD, без затемнения и без слов.
local capturing = false
hook.Add("PostRender", "LZ_RegretCapture", function()
	if capturing then return end
	local ply = LocalPlayer()
	if not CanSnapshot(ply) then return end
	if not forceSnap and CurTime() < snapNext then return end
	forceSnap = false
	snapNext = CurTime() + CFG.snapEvery

	EnsureSnaps()
	local vs = render.GetViewSetup and render.GetViewSetup() or nil

	capturing = true
	render.PushRenderTarget(snapRT[snapWrite])
	render.Clear(0, 0, 0, 255, true, true)
	local ok, err = pcall(render.RenderView, {
		origin = vs and vs.origin or ply:EyePos(),
		angles = vs and vs.angles or ply:EyeAngles(),
		fov = vs and vs.fov or ply:GetFOV(),
		x = 0, y = 0, w = SNAP_RTW, h = snapRTH,
		aspectratio = SNAP_RTW / snapRTH,
		drawviewmodel = false, drawmonitors = false, drawhud = false, dopostprocess = false,
	})
	render.PopRenderTarget()
	capturing = false

	if not ok then
		print("[LZ regret] ошибка при записи кадра: " .. tostring(err))
		return
	end
	snapWritten[snapWrite] = true
	if debugOn:GetBool() then print("[LZ regret] кадр записан в ячейку " .. snapWrite) end
	snapWrite = snapWrite % CFG.snapCount + 1
end)

concommand.Add("lz_regret_snap", function()
	forceSnap = true
	timer.Simple(0.2, function()
		local n = 0
		for _ in pairs(snapWritten) do n = n + 1 end
		print("[LZ regret] сохранено кадров: " .. n .. " из " .. CFG.snapCount)
	end)
end)

-- ---------- состояние эффекта ----------
concommand.Add("lz_regret_test", function() testUntil = CurTime() + 12 end) -- прогнать эффект на 12 сек без суицида
local words, snaps = {}, {}
local bag = {}
local nextWord, nextSnap = 0, 0
local flashT = -10
local snapSpawned = 0
local nextBeat = 0
local regretStation, regretLoading

local function NextPhrase()
	if #bag == 0 then
		for i = 1, #PHRASES do bag[i] = PHRASES[i] end
		table.Shuffle(bag)
	end
	return table.remove(bag)
end

local function SpawnWord(now)
	local sw, sh = ScrW(), ScrH()
	words[#words + 1] = {
		text  = NextPhrase(),
		x     = math.Rand(0.15, 0.85) * sw,
		y     = math.Rand(0.1, 0.9) * sh,
		dx    = math.Rand(-sw * 0.2, sw * 0.2),
		dy    = math.Rand(-sh * 0.2, sh * 0.2),
		rot   = math.Rand(-12, 12),
		born  = now,
		stay  = math.Rand(CFG.wordStay[1], CFG.wordStay[2]),
		shake = math.Rand(CFG.wordShake[1], CFG.wordShake[2]),
		jit   = math.Rand(CFG.shakePower[1], CFG.shakePower[2]),
	}
end

local function SpawnSnap(now)
	local have = {}
	for i = 1, CFG.snapCount do
		if snapWritten[i] then have[#have + 1] = i end
	end
	if #have == 0 or snapSpawned >= CFG.snapMax then return end
	snapSpawned = snapSpawned + 1
	local sw, sh = ScrW(), ScrH()
	local x = math.Rand(0.2, 0.8) * sw
	snaps[#snaps + 1] = {
		idx  = have[math.random(#have)],
		x    = x,
		y    = math.Rand(0.25, 0.65) * sh,
		x0   = x + math.Rand(-sw * 0.05, sw * 0.05), -- откуда выезжает (за нижним краем)
		y0   = sh * 1.25,
		rot  = math.Rand(-14, 14),
		born = now,
		life = math.Rand(CFG.snapLife[1], CFG.snapLife[2]),
		seed  = math.random(1, 2000000000),
		wear1 = math.random(10),                                  -- вид потрёпанности
		wear2 = (math.random() < 0.5) and math.random(10) or nil, -- иногда ещё один сверху
	}
	flashT = now -- вспышка
	if debugOn:GetBool() then
		print(string.format("[LZ regret] экран %dx%d, снимок: ширина %d px, вид %d", sw, sh, math.floor(sw * CFG.snapSize), snaps[#snaps].wear1))
	end
	if soundOn:GetBool() then
		surface.PlaySound(CFG.clickSound)
		timer.Simple(0.08, function() surface.PlaySound(CFG.whooshSound) end)
	end
end

local function DrawWord(w, now)
	local t = now - w.born
	local tEnter = CFG.wordEnter
	local tShakeStart = tEnter + w.stay
	local tFadeStart = tShakeStart + w.shake
	if t > tFadeStart + CFG.wordFade then return true end

	local alpha, ox, oy = 255, 0, 0
	if t < tEnter then
		local k = t / tEnter
		k = 1 - (1 - k) * (1 - k)
		alpha = 255 * k
		ox, oy = w.dx * (1 - k), w.dy * (1 - k)
	elseif t >= tShakeStart and t < tFadeStart then
		ox, oy = math.Rand(-w.jit, w.jit), math.Rand(-w.jit, w.jit)
	elseif t >= tFadeStart then
		alpha = 255 * (1 - (t - tFadeStart) / CFG.wordFade)
	end

	-- без cam.PushModelMatrix: повёрнутый текст в HUD обрезается
	local x, y = w.x + ox, w.y + oy
	draw.SimpleText(w.text, "LZ_RegretWord", x + 2, y + 2, Color(0, 0, 0, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	draw.SimpleText(w.text, "LZ_RegretWord", x, y, Color(RED.r, RED.g, RED.b, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	return false
end

-- ---------- рисование с поворотом без cam.PushModelMatrix ----------
-- Все точки поворачиваются и сдвигаются вручную (TF), поэтому размеры не зависят от матриц HUD.
local TF = {x = 0, y = 0, c = 1, s = 0}
local function TX(px, py)
	return TF.x + px * TF.c - py * TF.s, TF.y + px * TF.s + py * TF.c
end

local W = {}
function W.Rect(x, y, w, h)
	local x1, y1 = TX(x, y)
	local x2, y2 = TX(x + w, y)
	local x3, y3 = TX(x + w, y + h)
	local x4, y4 = TX(x, y + h)
	surface.DrawPoly({{x = x1, y = y1}, {x = x2, y = y2}, {x = x3, y = y3}, {x = x4, y = y4}})
end
function W.Line(x1, y1, x2, y2)
	local a, b = TX(x1, y1)
	local c, d = TX(x2, y2)
	surface.DrawLine(a, b, c, d)
end
function W.Poly(pts)
	local out = {}
	for i = 1, #pts do
		local x, y = TX(pts[i].x, pts[i].y)
		out[i] = {x = x, y = y}
	end
	surface.DrawPoly(out)
end
function W.Photo(x, y, w, h) -- прямоугольник с текстурой (материал уже выбран)
	local x1, y1 = TX(x, y)
	local x2, y2 = TX(x + w, y)
	local x3, y3 = TX(x + w, y + h)
	local x4, y4 = TX(x, y + h)
	surface.DrawPoly({
		{x = x1, y = y1, u = 0, v = 0}, {x = x2, y = y2, u = 1, v = 0},
		{x = x3, y = y3, u = 1, v = 1}, {x = x4, y = y4, u = 0, v = 1},
	})
end

-- ---------- потрёпанные фото: 10 видов ----------
-- 1 закопчённое (сажа)   2 мятое (заломы)      3 оторванный угол   4 кофейные пятна   5 пожелтевшее
-- 6 поцарапанное         7 после воды (разводы) 8 потёртые края     9 загнутый уголок  10 скотч и пыль
local function MakeRng(seed)
	local st = seed % 2147483646 + 1
	return function()
		st = (st * 48271) % 2147483647
		return st / 2147483647
	end
end

local function SC(r, g, b, al, G)
	surface.SetDrawColor(r, g, b, al * G.a / 255)
end

local function Circle(x, y, r, segs)
	local poly = {}
	for i = 0, segs - 1 do
		local ang = math.pi * 2 * i / segs
		poly[#poly + 1] = {x = x + math.cos(ang) * r, y = y + math.sin(ang) * r}
	end
	W.Poly(poly)
end

local function Ring(x, y, r, segs)
	for i = 0, segs - 1 do
		local a1, a2 = math.pi * 2 * i / segs, math.pi * 2 * (i + 1) / segs
		W.Line(x + math.cos(a1) * r, y + math.sin(a1) * r, x + math.cos(a2) * r, y + math.sin(a2) * r)
	end
end

-- треугольник у угла рамки (c: 0 лв-верх, 1 пр-верх, 2 пр-низ, 3 лв-низ); вершины по часовой стрелке
local function CornerTri(c, sz, G)
	local x, y, w, h = G.fx, G.fy, G.fw, G.fh
	if c == 0 then return {{x = x, y = y}, {x = x + sz, y = y}, {x = x, y = y + sz}}
	elseif c == 1 then return {{x = x + w, y = y}, {x = x + w, y = y + sz}, {x = x + w - sz, y = y}}
	elseif c == 2 then return {{x = x + w, y = y + h}, {x = x + w - sz, y = y + h}, {x = x + w, y = y + h - sz}}
	end
	return {{x = x, y = y + h}, {x = x, y = y + h - sz}, {x = x + sz, y = y + h}}
end

local WEAR = {}

WEAR[1] = function(R, G) -- закопчённое: сажа от краёв и чёрные пятна
	local t = G.pw * 0.012
	for i = 0, 9 do
		local d = i * t
		SC(15, 12, 10, 150 * (1 - i / 10), G)
		W.Rect(G.px, G.py + d, G.pw, t)
		W.Rect(G.px, G.py + G.ph - d - t, G.pw, t)
		W.Rect(G.px + d, G.py, t, G.ph)
		W.Rect(G.px + G.pw - d - t, G.py, t, G.ph)
	end
	for i = 1, 7 do
		SC(10, 8, 8, 40 + R() * 40, G)
		Circle(G.px + R() * G.pw, G.py + R() * G.ph, G.pw * (0.03 + R() * 0.06), 12)
	end
end

WEAR[2] = function(R, G) -- мятое: линии заломов, тёмная и светлая рядом
	for i = 1, 7 do
		local x1, y1, x2, y2 = G.px + R() * G.pw, G.py, G.px + R() * G.pw, G.py + G.ph
		if R() < 0.5 then x1, y1, x2, y2 = G.px, G.py + R() * G.ph, G.px + G.pw, G.py + R() * G.ph end
		SC(30, 30, 30, 110, G)
		W.Line(x1, y1, x2, y2)
		SC(255, 255, 255, 90, G)
		W.Line(x1 + 1.5, y1 + 1, x2 + 1.5, y2 + 1)
	end
end

WEAR[3] = function(R, G) -- оторванный угол
	local pts = CornerTri(math.floor(R() * 4), G.pw * (0.13 + R() * 0.1), G)
	surface.SetDrawColor(10, 10, 12, 245 * G.a / 255)
	W.Poly(pts)
	SC(245, 245, 245, 220, G)
	W.Line(pts[2].x, pts[2].y, pts[3].x, pts[3].y)
end

WEAR[4] = function(R, G) -- кофейные пятна с кольцами
	for i = 1, 3 do
		local x, y, r = G.px + R() * G.pw, G.py + R() * G.ph, G.pw * (0.06 + R() * 0.09)
		SC(120, 80, 40, 45, G)
		Circle(x, y, r, 20)
		SC(95, 60, 25, 120, G)
		Ring(x, y, r, 20)
		Ring(x, y, r * 0.96, 20)
	end
end

WEAR[5] = function(R, G) -- пожелтевшее, выцветшее
	SC(215, 185, 95, 85, G)
	W.Rect(G.fx, G.fy, G.fw, G.fh)
	SC(255, 255, 255, 30, G)
	W.Rect(G.px, G.py, G.pw, G.ph)
end

WEAR[6] = function(R, G) -- царапины
	for i = 1, 12 do
		local x, y = G.px + R() * G.pw, G.py + R() * G.ph * 0.6
		local len = G.ph * (0.3 + R() * 0.7)
		local ang = math.rad(90 + (R() - 0.5) * 30)
		local x2 = math.Clamp(x + math.cos(ang) * len, G.px, G.px + G.pw)
		local y2 = math.Clamp(y + math.sin(ang) * len, G.py, G.py + G.ph)
		if R() < 0.7 then SC(255, 255, 255, 120, G) else SC(20, 20, 20, 110, G) end
		W.Line(x, y, x2, y2)
	end
end

WEAR[7] = function(R, G) -- после воды: бледные разводы с тёмным краем
	for i = 1, 3 do
		local x, y, r = G.px + R() * G.pw, G.py + R() * G.ph, G.pw * (0.12 + R() * 0.12)
		SC(205, 220, 235, 40, G)
		Circle(x, y, r, 24)
		SC(120, 130, 140, 90, G)
		Ring(x, y, r, 24)
		Ring(x, y, r * 0.97, 24)
	end
end

WEAR[8] = function(R, G) -- потёртые края и стёртые уголки
	for i = 1, 90 do
		local side, t = math.floor(R() * 4), R()
		local px, py
		if side == 0 then px, py = G.fx + t * G.fw, G.fy
		elseif side == 1 then px, py = G.fx + G.fw, G.fy + t * G.fh
		elseif side == 2 then px, py = G.fx + t * G.fw, G.fy + G.fh
		else px, py = G.fx, G.fy + t * G.fh end
		local sz = 1 + R() * 3
		SC(70, 65, 60, 170, G)
		W.Rect(px - sz / 2 + (R() - 0.5) * 4, py - sz / 2 + (R() - 0.5) * 4, sz, sz)
	end
	for c = 0, 3 do
		surface.SetDrawColor(10, 10, 12, 235 * G.a / 255)
		W.Poly(CornerTri(c, G.pw * 0.035, G))
	end
end

WEAR[9] = function(R, G) -- загнутый уголок
	local t = CornerTri(math.floor(R() * 4), G.pw * (0.16 + R() * 0.08), G)
	local P, Q, S = t[1], t[2], t[3]
	local P2 = {x = Q.x + S.x - P.x, y = Q.y + S.y - P.y}
	surface.SetDrawColor(10, 10, 12, 245 * G.a / 255)
	W.Poly(t)
	SC(240, 238, 230, 255, G)
	W.Poly({P2, S, Q})
	SC(130, 125, 115, 200, G)
	W.Line(Q.x, Q.y, S.x, S.y)
end

WEAR[10] = function(R, G) -- кусок скотча сверху и пыль
	local cx, cy = G.px + G.pw * (0.25 + R() * 0.5), G.fy + G.pw * 0.01
	local hw, hh = G.pw * 0.15, G.pw * 0.045
	local ang = (R() - 0.5) * 0.6
	local ca, sa = math.cos(ang), math.sin(ang)
	local function P(x, y) return {x = cx + x * ca - y * sa, y = cy + x * sa + y * ca} end
	local p1, p2, p3, p4 = P(-hw, -hh), P(hw, -hh), P(hw, hh), P(-hw, hh)
	SC(225, 210, 140, 170, G)
	W.Poly({p1, p2, p3, p4})
	SC(150, 135, 70, 200, G)
	W.Line(p1.x, p1.y, p2.x, p2.y)
	W.Line(p4.x, p4.y, p3.x, p3.y)
	for i = 1, 110 do
		local v = (R() < 0.5) and 255 or 20
		SC(v, v, v, 70 + R() * 50, G)
		W.Rect(G.px + R() * G.pw, G.py + R() * G.ph, 1, 1)
	end
end

local function DrawSnap(s, now)
	local t = now - s.born
	if t > s.life then return true end

	-- выкатывается снизу (быстро, с замедлением к концу)
	local k = math.min(t / CFG.snapSlide, 1)
	k = 1 - (1 - k) * (1 - k) * (1 - k)
	local x = Lerp(k, s.x0, s.x)
	local y = Lerp(k, s.y0, s.y)
	local rot = Lerp(k, s.rot * 0.2, s.rot)

	-- проявление: из белого в обычный цвет
	local dev = math.Clamp((t - 0.15) / CFG.snapDevelop, 0, 1)

	-- исчезновение в конце, с рваным миганием
	local a = 255
	local tail = 0.35
	if t > s.life - tail then
		a = 255 * math.max(0, (s.life - t) / tail)
		if math.floor(t * 18) % 3 == 0 then a = a * 0.4 end
	end

	local w = ScrW() * CFG.snapSize
	local h = w * (ScrH() / ScrW())
	local pad = w * 0.04
	local rad = math.rad(rot)
	TF.x, TF.y, TF.c, TF.s = x, y, math.cos(rad), math.sin(rad)

	-- белая рамка
	draw.NoTexture()
	surface.SetDrawColor(225, 225, 225, a)
	W.Rect(-w / 2 - pad, -h / 2 - pad, w + pad * 2, h + pad * 4)

	-- само фото (непрозрачное; при затухании темнеет)
	local c = a / 255
	surface.SetMaterial(snapMat[s.idx])
	surface.SetDrawColor(200 * c, 185 * c, 170 * c, 255)
	W.Photo(-w / 2, -h / 2, w, h)

	draw.NoTexture()
	if dev < 1 then
		surface.SetDrawColor(235, 235, 235, a * (1 - dev))
		W.Rect(-w / 2, -h / 2, w, h)
	end

	-- потрёпанность
	if s.wear1 then
		local G = {px = -w / 2, py = -h / 2, pw = w, ph = h,
			fx = -w / 2 - pad, fy = -h / 2 - pad, fw = w + pad * 2, fh = h + pad * 4, a = a}
		WEAR[s.wear1](MakeRng(s.seed), G)
		if s.wear2 then WEAR[s.wear2](MakeRng(s.seed + 7), G) end
	end
	return false
end

hook.Add("HUDPaint", "LZ_RegretPaint", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end

	local now = CurTime()
	local want = enabled:GetBool() and ply:Alive() and (ply.suiciding or now < testUntil) and true or false

	if want and not active then
		active, startT = true, now
		words, snaps = {}, {}
		nextWord = now + CFG.wordsDelay
		nextSnap = now + CFG.snapDelay
		nextBeat = now + 0.3
		snapNext = now + CFG.snapEvery
		snapSpawned = 0
	elseif not want and active then
		active = false
		snapNext = now + CFG.snapEvery
	end

	dark = math.Approach(dark, active and CFG.darkMax or 0, FrameTime() * (active and CFG.darkSpeed or 400))

	-- звон в ушах: нарастает вместе с затемнением, гаснет вместе с ним
	if soundOn:GetBool() and (active or dark > 0) then
		if not IsValid(regretStation) and not regretLoading then
			regretLoading = true
			sound.PlayFile("sound/zcitysnd/real_sonar/tinnitus" .. math.random(3) .. ".mp3", "noblock noplay", function(station)
				regretLoading = false
				if IsValid(station) then
					station:SetVolume(0)
					station:EnableLooping(true)
					station:Play()
					regretStation = station
				end
			end)
		end
		if IsValid(regretStation) then
			regretStation:SetVolume(CFG.tinnitusVol * dark / CFG.darkMax)
		end
	elseif IsValid(regretStation) then
		regretStation:Stop()
		regretStation = nil
	end

	if dark > 0 then
		surface.SetDrawColor(0, 0, 0, dark)
		surface.DrawRect(0, 0, ScrW(), ScrH())
	end

	-- вспышка при появлении снимка
	local ft = now - flashT
	if ft >= 0 and ft < CFG.flashTime then
		local f = 1 - ft / CFG.flashTime
		surface.SetDrawColor(255, 255, 255, CFG.flashPower * f * f)
		surface.DrawRect(0, 0, ScrW(), ScrH())
	end

	if active then
		-- сердцебиение: с каждым ударом чаще и громче
		if soundOn:GetBool() and now >= nextBeat then
			local prog = math.Clamp((now - startT) / CFG.heartRamp, 0, 1)
			sound.Play("heartbeat/heartbeat_single.wav", ply:EyePos(), 75, Lerp(prog, 60, 85), CFG.heartVol * Lerp(prog, 0.5, 1))
			nextBeat = now + Lerp(prog, CFG.heartEvery[1], CFG.heartEvery[2])
		end
		if now >= nextWord and #words < CFG.maxWords then
			SpawnWord(now)
			nextWord = now + math.Rand(CFG.wordEvery[1], CFG.wordEvery[2])
		end
		if now >= nextSnap then
			SpawnSnap(now)
			nextSnap = now + CFG.snapInterval
		end
	end

	for i = #snaps, 1, -1 do
		if DrawSnap(snaps[i], now) then table.remove(snaps, i) end
	end
	for i = #words, 1, -1 do
		if DrawWord(words[i], now) then table.remove(words, i) end
	end
end)
