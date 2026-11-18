-- ============================================================
--  Фразы Чувака: вкладка «Чувак» в Q-меню + отдельное окно.
--  Q-меню в Z-City открывается только у админов, а вкладка
--  появляется только если файл загрузился до создания меню
--  (если вкладки нет, выполни в консоли: spawnmenu_reload).
--  Запасной вариант без Q-меню: консольная команда  postal_menu
--  Или без окон:  postal_say <1-6>,  например  bind v "postal_say 4"
-- ============================================================
local PHRASES = {
	{ "Satisfaction",   1 },
	{ "Well done",      2 },
	{ "Damn, I'm good", 3 },
	{ "Die",            4 },
	{ "Bang",           5 },
	{ "Goodbye",        6 },
}

local function FillPanel(scroll)
	local title = scroll:Add("DLabel")
	title:Dock(TOP)
	title:DockMargin(4, 0, 4, 8)
	title:SetText("Фразы Чувака (слышат все рядом)")
	title:SetTextColor(color_white)
	title:SizeToContents()

	local function AddButton(text, arg)
		local b = scroll:Add("DButton")
		b:Dock(TOP)
		b:DockMargin(4, 4, 4, 0)
		b:SetTall(36)
		b:SetText(text)
		b.DoClick = function() RunConsoleCommand("postal_say", arg) end
	end

	AddButton("Случайная фраза", "")
	for _, p in ipairs(PHRASES) do AddButton(p[1], tostring(p[2])) end
end

spawnmenu.AddCreationTab("Чувак", function()
	local root = vgui.Create("DPanel")
	root.Paint = function() end

	local scroll = vgui.Create("DScrollPanel", root)
	scroll:Dock(FILL)
	scroll:DockMargin(8, 8, 8, 8)
	FillPanel(scroll)

	return root
end, "icon16/sound.png", 60)

-- запасное окно: работает и без Q-меню
concommand.Add("postal_menu", function()
	if IsValid(POSTAL_PHRASE_MENU) then POSTAL_PHRASE_MENU:Remove() end

	local frame = vgui.Create("DFrame")
	frame:SetTitle("Чувак: фразы")
	frame:SetSize(280, 360)
	frame:Center()
	frame:MakePopup()

	local scroll = vgui.Create("DScrollPanel", frame)
	scroll:Dock(FILL)
	FillPanel(scroll)

	POSTAL_PHRASE_MENU = frame
end)
