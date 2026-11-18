local MODE = MODE

MODE.name = "postal"
MODE.PrintName = "Чувак"
MODE.Description = "По мотивам Postal. Один Чувак должен убить всех ублюдков (гражданских), а ублюдки должны выжить. У ублюдков 30 секунд, чтобы разбежаться и спрятаться. Через 5 минут после выхода Чувака приезжает SWAT из половины убитых игроков."

-- ============================================================
--  Точки карты (ставятся инструментом point_editor)
--  Без них режим работает на случайных спавнах
-- ============================================================
zb = zb or {}
zb.Points = zb.Points or {}

zb.Points.POSTAL_DUDE = zb.Points.POSTAL_DUDE or {}
zb.Points.POSTAL_DUDE.Color = Color(190, 0, 0)
zb.Points.POSTAL_DUDE.Name = "POSTAL_DUDE"        -- где появляется Чувак

zb.Points.POSTAL_BASTARD = zb.Points.POSTAL_BASTARD or {}
zb.Points.POSTAL_BASTARD.Color = Color(0, 162, 255)
zb.Points.POSTAL_BASTARD.Name = "POSTAL_BASTARD"  -- где появляются ублюдки

zb.Points.POSTAL_SWAT = zb.Points.POSTAL_SWAT or {}
zb.Points.POSTAL_SWAT.Color = Color(0, 60, 220)
zb.Points.POSTAL_SWAT.Name = "POSTAL_SWAT"        -- откуда приезжает SWAT

-- ============================================================
--  Настройки
-- ============================================================
MODE.PrepTime      = 30     -- секунд на побег и прятки, пока Чувак в наблюдателях
MODE.SwatDelay     = 300    -- SWAT приезжает через 5 минут после выхода Чувака
MODE.SwatFraction  = 0.5    -- какая доля убитых игроков идёт в SWAT
MODE.MinPlayers    = 3

-- способности Чувака
MODE.DudeSpeedMul  = 1.05   -- скорость +5%
MODE.DudeMeleeMul  = 2.5    -- удары (кулаки, ножи, бензопила, сюрикены)
MODE.DudeKickMul   = 3      -- пинки (штатный параметр organism.legstrength)
MODE.DudeToughMul  = 0.9    -- "прочный, но не сильно": -10% к обычному урону
MODE.DudeBulletMul = 0.98   -- сопротивление пулям 2%
MODE.DudeFireMul   = 0.4    -- сопротивление огню: получает 40% урона

-- музыка "bloodBATH" при приближении Чувака: полная громкость ближе NearDist,
-- затухает до нуля на FarDist (1 метр около 52 единиц)
MODE.NearDist = 262         -- 5 метров
MODE.FarDist  = 525         -- 10 метров

-- ============================================================
--  Роли
-- ============================================================
MODE.Roles = {
	dude = {
		name = "Чувак", side = "dude", color = Color(200, 30, 30),
		objective = "Убей всех ублюдков. Через 30 секунд ты выйдешь на улицу. Через 5 минут приедет SWAT.",
	},
	bastard = {
		name = "Ублюдок", side = "bastard", color = Color(0, 162, 255),
		objective = "Чувак выйдет через 30 секунд. Разбегайтесь, прячьтесь и выживите.",
	},
	swat = {
		name = "SWAT", side = "swat", color = Color(60, 110, 255),
		objective = "Остановите Чувака.",
	},
}

-- ============================================================
--  Скорость Чувака +5% (общий хук движения, работает и на клиенте)
-- ============================================================
function MODE:HG_MovementCalc_2(mul, ply, cmd, mv)
	if not IsValid(ply) or not ply:GetNWBool("PostalIsDude", false) then return end
	if istable(mul) then mul[1] = mul[1] * self.DudeSpeedMul end
end

-- ============================================================
--  Класс игрока Чувака (по образцу класса Gordon): ставит модель Чувака
-- ============================================================
local CLASS = player.RegClass("postal_dude")

CLASS.NoFreeze = true
CLASS.NoGloves = true
CLASS.CanEmitRNDSound = false -- обычные случайные реплики не нужны, у Чувака свои

function CLASS.On(self, data)
	if CLIENT then return end

	ApplyAppearance(self, nil, nil, nil, true)

	local Appearance = self.CurAppearance or hg.Appearance.GetRandomAppearance()
	Appearance.AAttachments = ""
	Appearance.AColthes = ""

	self:SetNetVar("Accessories", "")
	self.CurAppearance = Appearance

	local mdl = POSTAL_DudeModel and POSTAL_DudeModel()
	if mdl then self:SetModel(mdl) end

	self:SetSubMaterial()
	self:SetNWString("PlayerName", "Чувак")
end

function CLASS.Off(self)
	if CLIENT then return end
	ApplyAppearance(self, nil, nil, nil, true)
end
