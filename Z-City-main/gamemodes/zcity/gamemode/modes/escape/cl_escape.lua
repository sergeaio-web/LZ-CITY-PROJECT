local MODE = MODE

local PINK     = Color(200, 142, 155)
local PINK_HOV = Color(222, 166, 179)
local BG       = Color(18, 14, 16, 235)

local endTexts = {
	runners = { "ВЫ СБЕЖАЛИ", "Выжившие продержались до конца" },
	locust  = { "SCP-096 ПОБЕДИЛ", "Никто не ушёл" },
	skip    = { "РАУНД ПРОПУЩЕН", "Голосование прошло" },
	error   = { "ОШИБКА РЕЖИМА", "Монстр не появился. Смотри консоль сервера" },
	none    = { "РАУНД ОКОНЧЕН", "" },
}

local bannerText, bannerUntil

net.Receive("escape_roundstart", function()
	net.ReadFloat()
	bannerText = { "ПОБЕГ", "Не дайте SCP-096 вас поймать · фонарик: F" }
	bannerUntil = CurTime() + 6
end)

net.Receive("escape_release", function()
	bannerText = { "SCP-096 В ЯРОСТИ", "Бегите" }
	bannerUntil = CurTime() + 4
	surface.PlaySound("ambient/creatures/town_child_scream1.wav")
end)

net.Receive("escape_roundend", function()
	bannerText = endTexts[net.ReadString()] or endTexts.none
	bannerUntil = CurTime() + 6
end)

-- ---------- HUD: таймер, баннер, подсказка павшим ----------
hook.Add("HUDPaint", "escape_hud", function()
	local lp = LocalPlayer()
	if not IsValid(lp) then return end

	local w, h = ScrW(), ScrH()

	if bannerText and bannerUntil and CurTime() < bannerUntil then
		local a = math.Clamp((bannerUntil - CurTime()) * 255, 0, 255)
		draw.SimpleText(bannerText[1], "ZB_InterfaceMediumLarge", w / 2, h * 0.18, ColorAlpha(PINK, a), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(bannerText[2], "ZB_InterfaceMedium", w / 2, h * 0.18 + ScreenScaleH(16), ColorAlpha(color_white, a), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	if not GetGlobalBool("EscapeActive", false) then return end

	local left = math.max(0, GetGlobalFloat("EscapeEnd", 0) - CurTime())
	draw.SimpleText(string.format("%02d:%02d", math.floor(left / 60), math.floor(left % 60)),
		"ZB_InterfaceMediumLarge", w / 2, ScreenScaleH(14), PINK, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local freezeLeft = GetGlobalFloat("EscapeFreezeEnd", 0) - CurTime()
	if freezeLeft > 0 then
		draw.SimpleText(string.format("SCP-096 стоит: %d сек. Бегите!", math.ceil(freezeLeft)),
			"ZB_InterfaceMedium", w / 2, ScreenScaleH(30), color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	if lp:GetNWBool("EscapeParticipant", false) and not lp:Alive() then
		draw.SimpleText("Вы пали. Ждите конца раунда или предложите пропуск в TAB",
			"ZB_InterfaceMedium", w / 2, h - ScreenScaleH(40), color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(string.format("За пропуск: %d / %d", GetGlobalInt("EscapeSkipVotes", 0), GetGlobalInt("EscapeSkipNeed", 1)),
			"ZB_InterfaceMedium", w / 2, h - ScreenScaleH(26), PINK, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end)

-- ---------- Кнопка «Пропустить» в TAB (только в этом режиме) ----------
-- Цепляется к глобальному scoreBoardMenu, поэтому работает в обоих табло (LZ-City и оригинальном Z-City)
hook.Add("Think", "escape_tab_skip_button", function()
	local sb = scoreBoardMenu
	if not IsValid(sb) then return end

	local lp = LocalPlayer()
	local want = GetGlobalBool("EscapeActive", false)
		and IsValid(lp) and lp:GetNWBool("EscapeParticipant", false) and not lp:Alive()

	local btn = sb.EscapeSkipBtn

	if not want then
		if IsValid(btn) then btn:Remove() end
		return
	end

	if IsValid(btn) then return end

	local bw, bh = math.max(ScrW() / 6, 260), math.max(ScrH() / 24, 34)

	btn = vgui.Create("DButton", sb)
	btn:SetSize(bw, bh)
	btn:SetPos(sb:GetWide() / 2 - bw / 2, sb:GetTall() - bh * 1.5)
	btn:SetText("")
	btn:SetCursor("hand")
	btn:MoveToFront()
	sb.EscapeSkipBtn = btn

	function btn:Paint(pw, ph)
		local voted = LocalPlayer():GetNWBool("EscapeVoted", false)
		local hov = self:IsHovered()

		draw.RoundedBox(0, 0, 0, pw, ph, voted and (hov and PINK_HOV or PINK) or BG)
		surface.SetDrawColor(PINK)
		surface.DrawOutlinedRect(0, 0, pw, ph, 2)

		local txt = voted and "ОТМЕНИТЬ ПРОПУСК" or "ПРОПУСТИТЬ"
		txt = string.format("%s  %d/%d", txt, GetGlobalInt("EscapeSkipVotes", 0), GetGlobalInt("EscapeSkipNeed", 1))
		draw.SimpleText(txt, "ZB_InterfaceMedium", pw / 2, ph / 2, voted and color_black or (hov and PINK_HOV or color_white), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	function btn:DoClick()
		surface.PlaySound("buttons/button14.wav")
		net.Start("escape_skipvote")
		net.SendToServer()
	end
end)
