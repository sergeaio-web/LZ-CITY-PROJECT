local MODE = MODE

-- ============================================================
--  Шрифты: те же параметры, что у Homicide (extended = кириллица)
-- ============================================================
local hg_font = ConVarExists("hg_font") and GetConVar("hg_font") or CreateClientConVar("hg_font", "Bahnschrift", true, false, "Change UI text font")
local function font()
	local usefont = "Bahnschrift"
	if hg_font:GetString() != "" then usefont = hg_font:GetString() end
	return usefont
end

surface.CreateFont("ZB_PostalMedium", {
	font = font(), size = ScreenScale(15), weight = 400, antialias = true, extended = true
})

surface.CreateFont("ZB_PostalMediumLarge", {
	font = font(), size = ScreenScale(25), weight = 400, antialias = true, extended = true
})

MODE.FadeScreenTime = 1.5

-- ============================================================
--  Состояние
-- ============================================================
local SIDE_NAME = { dude = "Чувак", bastard = "Ублюдки", swat = "SWAT" }
local SIDE_COLOR = {
	dude    = Color(200, 30, 30),
	bastard = Color(0, 162, 255),
	swat    = Color(60, 110, 255),
}

local fade = 0
local notices = {}

local state = { prepEnd = 0, bastards = 0, huntAt = 0 }

local function RemoveEndMenu()
	if IsValid(MODE.EndMenu) then MODE.EndMenu:Remove() end
	MODE.EndMenu = nil
end

local function Clock(sec)
	sec = math.max(0, math.floor(sec))
	return string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
end

local function Wrap(text, fnt, maxW)
	surface.SetFont(fnt)
	local lines, line = {}, ""
	for word in string.gmatch(text, "%S+") do
		local test = (line == "") and word or (line .. " " .. word)
		if surface.GetTextSize(test) > maxW and line ~= "" then
			lines[#lines + 1] = line
			line = word
		else
			line = test
		end
	end
	if line ~= "" then lines[#lines + 1] = line end
	return lines
end

local function AddNotice(text, col, dur)
	table.insert(notices, { text = text, col = col, born = CurTime(), dur = dur or 5 })
	while #notices > 3 do table.remove(notices, 1) end
end

-- ============================================================
--  Сообщения от сервера
-- ============================================================
net.Receive("postal_clear", function()
	RemoveEndMenu()
	notices = {}
	MODE.Role, MODE.StartTime = nil, nil
	MODE.DynamicFadeScreenEndTime = 0
	state.prepEnd, state.bastards, state.huntAt = 0, 0, 0
end)

-- роль приходит в начале отсчёта, ещё до старта раунда
net.Receive("postal_role", function()
	local id       = net.ReadString()
	local startsAt = net.ReadFloat()

	MODE.Role = { id = id }
	MODE.StartTime = CurTime()
	MODE.DynamicFadeScreenEndTime = startsAt + MODE.FadeScreenTime
	fade = 0
end)

-- раунд начался: ублюдки бегут прятаться, Чувак ждёт на чёрном экране с отчётом
net.Receive("postal_prep", function()
	state.prepEnd  = net.ReadFloat()
	state.bastards = net.ReadUInt(7)
	state.huntAt   = 0

	if not LocalPlayer():GetNWBool("PostalIsDude", false) then
		AddNotice("Чувак выйдет через 30 секунд. Разбегайтесь и прячьтесь", SIDE_COLOR.bastard, 8)
	end
end)

-- Чувак вышел на охоту
net.Receive("postal_hunt", function()
	net.ReadEntity()
	state.huntAt = CurTime()

	if not LocalPlayer():GetNWBool("PostalIsDude", false) then
		AddNotice("Чувак вышел на охоту", SIDE_COLOR.dude, 6)
	end
end)

net.Receive("postal_swat", function()
	local count = net.ReadUInt(8)
	AddNotice("Приехал SWAT (" .. count .. ")", SIDE_COLOR.swat, 6)
end)

-- ============================================================
--  Затемнение на время отсчёта (как в Homicide)
-- ============================================================
function MODE:RenderScreenspaceEffects()
	local time_diff = (MODE.DynamicFadeScreenEndTime or 0) - CurTime()

	if time_diff > 0 then
		if zb.RemoveFade then zb.RemoveFade() end

		local f = math.min(time_diff / MODE.FadeScreenTime, 1)

		surface.SetDrawColor(0, 0, 0, 255 * f)
		surface.DrawRect(-1, -1, ScrW() + 1, ScrH() + 1)
	end
end

-- ============================================================
--  Экран роли (как в Homicide)
-- ============================================================
local function DrawRoleIntro()
	local role = MODE.Role
	local lply = LocalPlayer()

	if not role or not MODE.StartTime then return end
	if lply:Team() == TEAM_SPECTATOR then return end
	if MODE.StartTime + 12 < CurTime() then return end

	local info = MODE.Roles and MODE.Roles[role.id]
	if not info then return end

	local sw, sh = ScrW(), ScrH()

	fade = Lerp(FrameTime() * 1, fade, math.Clamp(MODE.StartTime + 5 - CurTime(), -2, 2))
	local alpha = 255 * fade

	local colTitle = Color(200, 30, 30, alpha)
	local colRole  = Color(info.color.r, info.color.g, info.color.b, alpha)
	local colSide  = SIDE_COLOR[info.side] or color_white
	colSide = Color(colSide.r, colSide.g, colSide.b, alpha)

	draw.SimpleText("Чувак", "ZB_PostalMediumLarge", sw * 0.5, sh * 0.1, colTitle, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	draw.SimpleText("Вы: " .. info.name, "ZB_PostalMediumLarge", sw * 0.5, sh * 0.5, colRole, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	draw.SimpleText(SIDE_NAME[info.side] or "", "ZB_PostalMedium", sw * 0.5, sh * 0.5 + ScreenScale(20), colSide, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local lines = Wrap(info.objective, "ZB_PostalMedium", sw * 0.9)
	local lineH = ScreenScale(15)
	local y = sh * 0.9 - (#lines - 1) * lineH / 2
	local colObj = Color(255, 255, 255, alpha)

	for _, line in ipairs(lines) do
		draw.SimpleText(line, "ZB_PostalMedium", sw * 0.5, y, colObj, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		y = y + lineH
	end
end

-- ============================================================
--  Чёрный экран с отчётом для Чувака, пока он в наблюдателях
-- ============================================================
local function DrawReport()
	local lply = LocalPlayer()
	if state.prepEnd <= 0 or not lply:GetNWBool("PostalIsDude", false) then return end

	local now = CurTime()
	local a = 1

	if state.huntAt > 0 then
		a = 1 - math.Clamp((now - state.huntAt) / 0.8, 0, 1)
		if a <= 0 then state.prepEnd = 0 return end
	elseif lply:Alive() then
		return -- Чувак ещё на этапе отсчёта до старта раунда
	end

	local sw, sh = ScrW(), ScrH()
	local x = sw * 0.12

	surface.SetDrawColor(0, 0, 0, 255 * a)
	surface.DrawRect(0, 0, sw, sh)

	local white = Color(255, 255, 255, 255 * a)
	local grey  = Color(160, 160, 160, 255 * a)
	local red   = Color(200, 30, 30, 255 * a)

	draw.SimpleText("Отчёт", "ZB_PostalMediumLarge", x, sh * 0.14, red, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	draw.SimpleText("Чувак, вот твой список дел на сегодня.", "ZB_PostalMedium", x, sh * 0.14 + ScreenScale(24), grey, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	local y = sh * 0.38
	local step = ScreenScale(24)

	draw.SimpleText("Ублюдков в городе: " .. state.bastards, "ZB_PostalMedium", x, y, white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	y = y + step

	draw.SimpleText("Они разбегаются и прячутся. Ты выйдешь через " .. Clock(state.prepEnd - now), "ZB_PostalMedium", x, y, grey, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	y = y + step * 1.6

	local box = ScreenScale(10)
	local tasks = {
		"Убить всех ублюдков",
		"Не сдохнуть, когда приедет SWAT (через 5 минут после выхода)",
	}

	for _, task in ipairs(tasks) do
		surface.SetDrawColor(255, 255, 255, 255 * a)
		surface.DrawOutlinedRect(x, y - box / 2, box, box, 2)
		draw.SimpleText(task, "ZB_PostalMedium", x + box * 1.8, y, white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		y = y + step
	end

	-- полоса времени до выхода
	local total = MODE.PrepTime or 30
	local k = math.Clamp((state.prepEnd - now) / total, 0, 1)
	local bw, bh = sw * 0.76, ScreenScale(3)
	surface.SetDrawColor(60, 60, 60, 255 * a)
	surface.DrawRect(x, sh * 0.88, bw, bh)
	surface.SetDrawColor(200, 30, 30, 255 * a)
	surface.DrawRect(x, sh * 0.88, bw * (1 - k), bh)
end

function MODE:DrawOverlay()
	DrawReport()
end

-- ============================================================
--  HUD: таймер подготовки для ублюдков и уведомления
-- ============================================================
local function DrawPrepTimer()
	local lply = LocalPlayer()
	if state.prepEnd <= CurTime() or lply:GetNWBool("PostalIsDude", false) then return end
	if state.huntAt > 0 then return end

	draw.SimpleText("Чувак выйдет через: " .. Clock(state.prepEnd - CurTime()), "ZB_InterfaceMedium",
		ScrW() / 2, ScrH() * 0.06, Color(200, 30, 30), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

local function DrawNotices()
	local now = CurTime()
	local y = ScrH() * 0.14

	for i = #notices, 1, -1 do
		local n = notices[i]
		local t = now - n.born

		if t > n.dur then
			table.remove(notices, i)
		else
			local a = math.min(math.Clamp(t / 0.3, 0, 1), math.Clamp((n.dur - t) / 0.6, 0, 1))
			draw.SimpleText(n.text, "ZB_InterfaceMedium", ScrW() / 2, y,
				Color(n.col.r, n.col.g, n.col.b, 255 * a), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			y = y + ScreenScale(14)
		end
	end
end

function MODE:HUDPaint()
	DrawRoleIntro()
	DrawPrepTimer()
	DrawNotices()
end

-- ============================================================
--  Итоги раунда: панель справа, как в Homicide
-- ============================================================
local colGray    = Color(85, 85, 85)
local colRed     = Color(130, 10, 10)
local colRedUp   = Color(160, 30, 30)
local colBlue    = Color(10, 10, 160)
local colBlueUp  = Color(40, 40, 160)
local colTeal    = Color(10, 80, 90)
local colTealUp  = Color(30, 110, 120)
local colSpect1  = Color(75, 75, 75, 255)
local colSpect2  = Color(255, 255, 255)
local colWhite   = Color(255, 255, 255, 255)

local WIN = {
	dude    = "Чувак победил",
	bastard = "Ублюдки выжили",
	none    = "Раунд завершён",
}

local function CreateEndMenu(s)
	RemoveEndMenu()

	local menu = vgui.Create("ZFrame")
	if not IsValid(menu) then return end
	MODE.EndMenu = menu

	local total = { dude = 0, bastard = 0, swat = 0 }
	local alive = { dude = 0, bastard = 0, swat = 0 }
	for _, row in ipairs(s.rows) do
		local info = MODE.Roles[row.role]
		local side = info and info.side or "bastard"
		total[side] = total[side] + 1
		if row.alive then alive[side] = alive[side] + 1 end
	end

	-- Чувак сверху, затем ублюдки и SWAT; живые выше погибших
	local order = { dude = 1, bastard = 2, swat = 3 }
	table.sort(s.rows, function(a, b)
		local sa = MODE.Roles[a.role] and order[MODE.Roles[a.role].side] or 9
		local sb = MODE.Roles[b.role] and order[MODE.Roles[b.role].side] or 9
		if sa ~= sb then return sa < sb end
		if a.alive ~= b.alive then return a.alive end
		return a.nick < b.nick
	end)

	surface.PlaySound("ambient/alarms/warningbell1.wav")

	local sizeX, sizeY = ScrW() / 2.5, ScrH() / 1.2
	local posX, posY = ScrW() / 1.3 - sizeX / 2, ScrH() / 2 - sizeY / 2

	menu:SetPos(posX, posY)
	menu:SetSize(sizeX, sizeY)
	menu:MakePopup()
	menu:SetKeyboardInputEnabled(false)
	menu:ShowCloseButton(false)

	local closebutton = vgui.Create("DButton", menu)
	closebutton:SetPos(5, 5)
	closebutton:SetSize(ScrW() / 20, ScrH() / 30)
	closebutton:SetText("")

	closebutton.DoClick = function() RemoveEndMenu() end

	closebutton.Paint = function(self, w, h)
		surface.SetDrawColor(122, 122, 122, 255)
		surface.DrawOutlinedRect(0, 0, w, h, 2.5)
		surface.SetFont("ZB_InterfaceMedium")
		surface.SetTextColor(colWhite.r, colWhite.g, colWhite.b, colWhite.a)
		local lengthX, lengthY = surface.GetTextSize("Закрыть")
		surface.SetTextPos(w / 2 - lengthX / 2, h / 2 - lengthY / 2)
		surface.DrawText("Закрыть")
	end

	local stats = "Длительность " .. Clock(s.duration)
		.. "  |  Ублюдков живо " .. alive.bastard .. "/" .. total.bastard
	if s.swat > 0 then stats = stats .. "  |  SWAT " .. s.swat end

	menu.PaintOver = function(self, w, h)
		draw.SimpleText(WIN[s.winner] or WIN.none, "ZB_InterfaceMediumLarge", w / 2, 20, colWhite, TEXT_ALIGN_CENTER)
		draw.SimpleText(s.reason, "ZB_InterfaceMedium", w / 2, 62, colWhite, TEXT_ALIGN_CENTER)
		draw.SimpleText(stats, "ZB_InterfaceSmall", w / 2, 92, Color(190, 190, 190), TEXT_ALIGN_CENTER)
	end

	local scroll = vgui.Create("DScrollPanel", menu)
	scroll:SetPos(10, 120)
	scroll:SetSize(sizeX - 20, sizeY - 130)

	for _, row in ipairs(s.rows) do
		local info = MODE.Roles[row.role]
		local side = info and info.side or "bastard"

		local but = vgui.Create("DButton", scroll)
		but:SetSize(100, 50)
		but:Dock(TOP)
		but:DockMargin(8, 6, 8, -1)
		but:SetText("")

		but.Paint = function(self, w, h)
			local col1, col2
			if side == "dude" then
				col1 = row.alive and colRed or colGray
				col2 = row.alive and colRedUp or colSpect1
			elseif side == "swat" then
				col1 = row.alive and colTeal or colGray
				col2 = row.alive and colTealUp or colSpect1
			else
				col1 = row.alive and colBlue or colGray
				col2 = (row.alive and not row.incap) and colBlueUp or colSpect1
			end

			surface.SetDrawColor(col1.r, col1.g, col1.b, 255)
			surface.DrawRect(0, 0, w, h)
			surface.SetDrawColor(col2.r, col2.g, col2.b, 255)
			surface.DrawRect(0, h / 2, w, h / 2)

			local plyValid = IsValid(row.ply)
			local charName = plyValid and row.ply:GetPlayerName() or row.nick
			local plyColor = plyValid and row.ply:GetPlayerColor():ToColor() or colWhite

			surface.SetFont("ZB_InterfaceMediumLarge")
			local lx, ly = surface.GetTextSize(row.nick)
			surface.SetTextColor(0, 0, 0, 255)
			surface.SetTextPos(w / 2 + 1, h / 2 - ly / 2 + 1)
			surface.DrawText(row.nick)
			surface.SetTextColor(plyColor.r, plyColor.g, plyColor.b, 255)
			surface.SetTextPos(w / 2, h / 2 - ly / 2)
			surface.DrawText(row.nick)

			local status = (not row.alive and " - погиб") or (row.incap and " - без сознания") or ""
			surface.SetTextColor(colSpect2.r, colSpect2.g, colSpect2.b, 255)
			lx, ly = surface.GetTextSize(charName)
			surface.SetTextPos(15, h / 2 - ly / 2)
			surface.DrawText(charName .. status)

			local roleName = info and info.name or row.role
			local rc = info and info.color or colWhite
			surface.SetFont("ZB_InterfaceMedium")
			lx, ly = surface.GetTextSize(roleName)
			surface.SetTextColor(rc.r, rc.g, rc.b, 255)
			surface.SetTextPos(w - lx - 15, h / 2 - ly / 2)
			surface.DrawText(roleName)
		end

		function but:DoClick()
			if not IsValid(row.ply) or row.ply:IsBot() then return end
			gui.OpenURL("https://steamcommunity.com/profiles/" .. row.ply:SteamID64())
		end

		scroll:AddItem(but)
	end
end

net.Receive("postal_roundend", function()
	local s = {
		winner   = net.ReadString(),
		reason   = net.ReadString(),
		duration = net.ReadUInt(16),
		swat     = net.ReadUInt(8),
		rows     = {},
	}

	for i = 1, net.ReadUInt(7) do
		s.rows[i] = {
			ply   = net.ReadEntity(),
			nick  = net.ReadString(),
			role  = net.ReadString(),
			alive = net.ReadBool(),
			incap = net.ReadBool(),
		}
	end

	notices = {}
	MODE.Role = nil
	state.prepEnd, state.huntAt = 0, 0

	CreateEndMenu(s)
end)
