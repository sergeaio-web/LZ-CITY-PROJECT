local MODE = MODE

MODE.name = "escape"
MODE.PrintName = "Побег"
MODE.Description = "Розовый режим. Кулаки, без лута, за вами гонится SCP-096. Продержитесь до конца таймера."

MODE.Chance = 0            -- случайно не выпадает, только через F6
MODE.ForBigMaps = false
MODE.randomSpawns = false  -- спавн игроков берём из точек R-M
MODE.LootSpawn = false     -- лут не спавнится
MODE.Lootables = {}

MODE.start_time = 10
MODE.end_time = 8
MODE.ROUND_TIME = 480

-- ===== РОЗОВЫЙ РЕЖИМ: меняет карту, на ней проходит один раз =====
MODE.MapMode = { map = "gm_boreas" }

-- ===== Баланс =====
MODE.PlayerSpeedMul = 1.05   -- игроки +5%
MODE.MonsterSpeedMul = 2.02  -- (справочно) реальное значение берётся из zb_escape_monster_speed: вдвое быстрее прежних 1.01
MODE.MonsterClass = "drg_scp096jimmy_rage"

-- скорость игроков (общий хук движения, работает и на клиенте, чтобы не было рассинхрона)
function MODE:HG_MovementCalc_2(mul, ply, cmd, mv)
	if not IsValid(ply) or not istable(mul) then return end
	if not ply:GetNWBool("EscapeRunner", false) then return end
	mul[1] = mul[1] * self.PlayerSpeedMul
end
