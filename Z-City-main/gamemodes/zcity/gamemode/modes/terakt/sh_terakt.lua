local MODE = MODE

MODE.name = "terakt"
MODE.PrintName = "Теракт"
MODE.Description = "Террористы с ролями против гражданских. Через 5 минут приезжает SWAT из погибших игроков. Террористам нужно убить всех или вынести заказчика в точку эвакуации, гражданским - продержаться 10 минут."

-- ============================================================
--  Точки карты (ставятся инструментом point_editor)
-- ============================================================
zb = zb or {}
zb.Points = zb.Points or {}

zb.Points.TERAKT_T = zb.Points.TERAKT_T or {}
zb.Points.TERAKT_T.Color = Color(190, 0, 0)
zb.Points.TERAKT_T.Name = "TERAKT_T"           -- спавн террористов

zb.Points.TERAKT_CIV = zb.Points.TERAKT_CIV or {}
zb.Points.TERAKT_CIV.Color = Color(0, 170, 80)
zb.Points.TERAKT_CIV.Name = "TERAKT_CIV"       -- спавн гражданских

zb.Points.TERAKT_SWAT = zb.Points.TERAKT_SWAT or {}
zb.Points.TERAKT_SWAT.Color = Color(0, 60, 220)
zb.Points.TERAKT_SWAT.Name = "TERAKT_SWAT"     -- откуда приезжает SWAT

zb.Points.TERAKT_ZONE = zb.Points.TERAKT_ZONE or {}
zb.Points.TERAKT_ZONE.Color = Color(255, 200, 0)
zb.Points.TERAKT_ZONE.Name = "TERAKT_ZONE"     -- точки эвакуации заказчика

-- ============================================================
--  Настройки
-- ============================================================
MODE.MinPlayers       = 3
MODE.SwatDelay        = 300    -- SWAT через 5 минут
MODE.ZoneRadius       = 200    -- радиус точки эвакуации
MODE.PlayersPerTerror = 4      -- 1 террорист на каждые 4 игрока
MODE.MaxTerrors       = 5
MODE.StrongDamage     = 1.10   -- Силач: +10% к урону (ближний бой)
MODE.StrongSpeed      = 1.05   -- Силач: +5% к скорости

-- ============================================================
--  Роли (название, сторона, цвет, задача) - нужны и серверу, и клиенту
-- ============================================================
MODE.TerrorOrder = { "terror_leader", "terror_medic", "terror_assault", "terror_pyro", "terror_junkie" }

MODE.Roles = {
	terror_leader = {
		name = "Главный террор", side = "terror", color = Color(190, 0, 0),
		objective = "Ты лидер группы. Убей всех или вынеси заказчика в точку эвакуации.",
	},
	terror_medic = {
		name = "Врач террор", side = "terror", color = Color(190, 0, 0),
		objective = "Держи группу на ногах. Убей всех или вынеси заказчика в точку эвакуации.",
	},
	terror_assault = {
		name = "Штурмовик", side = "terror", color = Color(190, 0, 0),
		objective = "Ты основная огневая мощь. Убей всех или вынеси заказчика в точку эвакуации.",
	},
	terror_pyro = {
		name = "Пиро", side = "terror", color = Color(190, 0, 0),
		objective = "Жги и взрывай. Убей всех или вынеси заказчика в точку эвакуации.",
	},
	terror_junkie = {
		name = "Наркоман", side = "terror", color = Color(190, 0, 0),
		objective = "Тебе нечего терять. Убей всех или вынеси заказчика в точку эвакуации.",
	},
	customer = {
		name = "Заказчик", side = "civ", color = Color(220, 180, 0),
		objective = "Террористы пришли за тобой. Выживи. Убийства других игроков не снижают карму.",
	},
	human = {
		name = "Человек", side = "civ", color = Color(0, 150, 70),
		objective = "Продержись 10 минут. Через 5 минут приедет SWAT.",
	},
	armed = {
		name = "Вооружённый человек", side = "civ", color = Color(0, 150, 70),
		objective = "У тебя есть чем защищаться. Продержись 10 минут.",
	},
	strong = {
		name = "Силач", side = "civ", color = Color(0, 150, 70),
		objective = "Ты сильнее и быстрее остальных и выбиваешь двери с одного пинка. Продержись 10 минут.",
	},
	swat = {
		name = "SWAT", side = "swat", color = Color(30, 30, 100),
		objective = "Уничтожь террористов.",
	},
}

-- ============================================================
--  Силач: +5% скорости (общий хук движения, работает и на клиенте)
-- ============================================================
function MODE:HG_MovementCalc_2(mul, ply, cmd, mv)
	if not IsValid(ply) or ply:GetNWString("TeraktRole", "") ~= "strong" then return end
	if istable(mul) then mul[1] = mul[1] * self.StrongSpeed end
end
