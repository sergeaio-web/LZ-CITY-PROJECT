local MODE = MODE

surface.CreateFont("Terakt_Title", { font = "Arial", size = 18, weight = 800 })
surface.CreateFont("Terakt_Small", { font = "Arial", size = 15, weight = 600 })
surface.CreateFont("Terakt_Big",   { font = "Arial", size = 46, weight = 900 })

local panel
local state = {
	swatAt = 0, endAt = 0, swatCalled = false,
	zonePos = nil, banner = nil, bannerUntil = 0,
}

local function RemovePanel()
	if IsValid(panel) then panel:Remove() end
	panel = nil
end

local function Reset()
	RemovePanel()
	state.swatAt, state.endAt, state.swatCalled = 0, 0, false
	state.zonePos, state.banner, state.bannerUntil = nil, nil, 0
end

-- ============================================================
--  Карточка заказчика (справа по середине, только у террористов)
-- ============================================================
local function BuildCustomerPanel(name, mdl)
	RemovePanel()

	panel = vgui.Create("DPanel")
	panel:SetSize(170, 230)
	panel:SetPos(ScrW() - 190, ScrH() / 2 - 115)
	panel.Paint = function(_, w, h)
		draw.RoundedBox(6, 0, 0, w, h, Color(10, 10, 10, 215))
		surface.SetDrawColor(130, 0, 0, 255)
		surface.DrawOutlinedRect(0, 0, w, h, 2)
		draw.SimpleText("ЗАКАЗЧИК", "Terakt_Title", w / 2, 8, Color(200, 30, 30), TEXT_ALIGN_CENTER)
		draw.SimpleText(name, "Terakt_Small", w / 2, h - 24, color_white, TEXT_ALIGN_CENTER)
	end

	local m = vgui.Create("DModelPanel", panel)
	m:SetPos(10, 30)
	m:SetSize(150, 170)
	m:SetModel(mdl)
	m.LayoutEntity = function() end -- модель не вращается

	local ent = m.Entity
	if IsValid(ent) then
		local bone = ent:LookupBone("ValveBiped.Bip01_Head1")
		local head = bone and ent:GetBonePosition(bone) or (ent:GetPos() + Vector(0, 0, 64))
		m:SetFOV(22)
		m:SetCamPos(head + Vector(40, 0, 2))
		m:SetLookAt(head)
	end
end

-- ============================================================
--  Сообщения от сервера
-- ============================================================
net.Receive("terakt_start", function()
	Reset()
	state.swatAt = net.ReadFloat()
	state.endAt  = net.ReadFloat()
end)

net.Receive("terakt_clear", Reset)

net.Receive("terakt_customer", function()
	local name = net.ReadString()
	local mdl  = net.ReadString()
	BuildCustomerPanel(name, mdl)
end)

net.Receive("terakt_swat", function()
	state.swatCalled = true
end)

net.Receive("terakt_zone", function()
	if net.ReadBool() then
		state.zonePos = net.ReadVector()
	else
		state.zonePos = nil
	end
end)

local WinText = {
	terror = { "ТЕРРОРИСТЫ ПОБЕДИЛИ", Color(190, 0, 0) },
	civ    = { "ГРАЖДАНСКИЕ ВЫЖИЛИ", Color(0, 170, 80) },
	swat   = { "SWAT ЗАЧИСТИЛ ТЕРРОРИСТОВ", Color(60, 90, 230) },
	none   = { "РАУНД ЗАВЕРШЁН", color_white },
}

net.Receive("terakt_roundend", function()
	local winner = net.ReadString()
	RemovePanel()
	state.zonePos = nil
	state.banner = WinText[winner] or WinText.none
	state.bannerUntil = CurTime() + 8
end)

-- ============================================================
--  HUD
-- ============================================================
local function Clock(sec)
	sec = math.max(0, math.floor(sec))
	return string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
end

function MODE:HUDPaint()
	local cx = ScrW() / 2

	if state.banner and state.bannerUntil > CurTime() then
		draw.SimpleTextOutlined(state.banner[1], "Terakt_Big", cx, ScrH() * 0.25,
			state.banner[2], TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, color_black)
	end

	if zb.ROUND_STATE ~= 1 or state.endAt <= 0 then return end

	draw.SimpleText("До конца: " .. Clock(state.endAt - CurTime()), "Terakt_Title",
		cx, 10, color_white, TEXT_ALIGN_CENTER)

	if not state.swatCalled then
		draw.SimpleText("SWAT приедет через: " .. Clock(state.swatAt - CurTime()), "Terakt_Small",
			cx, 32, Color(120, 160, 255), TEXT_ALIGN_CENTER)
	end

	-- маркер точки эвакуации (сервер шлёт позицию только террористам)
	if state.zonePos then
		local scr = state.zonePos:ToScreen()
		if scr.visible then
			local meters = math.floor(LocalPlayer():GetPos():Distance(state.zonePos) / 52)
			draw.SimpleTextOutlined("ТОЧКА ЭВАКУАЦИИ", "Terakt_Title", scr.x, scr.y - 12,
				Color(255, 60, 60), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
			draw.SimpleTextOutlined(meters .. " м", "Terakt_Small", scr.x, scr.y + 8,
				color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
		end
	end
end
