-- ============================================================
--  LZ-CITY :: собственный ИИ SCP-096 для режима «Побег»
--
--  Что умеет:
--    * выбирает цель с умом: ближе, на виду, одинокие и упавшие игроки в приоритете,
--      держится за цель (не дёргается между игроками)
--    * бежит на упреждение (предсказывает, куда побежит игрок)
--    * ходит по навмешу (PathFollower), а без навмеша обходит стены сам
--    * прыгает через невысокие препятствия
--    * выбивает двери и ломает мешающие предметы
--    * убивает при контакте сам, не завися от атаки аддона
--
--  Выключается:  zb_escape_ai 0  (тогда работает родной ИИ аддона)
-- ============================================================
local MODE = MODE

local AI = {}
MODE.AI = AI

local function U() return MODE.Util end

-- ---------- Подготовка при спавне ----------
function AI.Prepare(mon)
	mon.EscapeAI = {
		next_repath = 0,
		side = 0, side_until = 0,
		jump_cd = 0, obstacle_cd = 0,
		retarget = 0,
	}

	-- глушим родной ИИ, чтобы он не боролся с нашим за управление
	if mon.SetAIDisabled then pcall(mon.SetAIDisabled, mon, true) end
	if mon.BehaveThread then mon.BehaveThread = nil end
end

-- ---------- Восприятие ----------
local function EyePos(mon)
	local _, maxs = mon:GetCollisionBounds()
	return mon:GetPos() + Vector(0, 0, maxs.z * 0.85)
end

local function CanSee(mon, ply)
	local u = U()
	local char = hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply)
	local tr = util.TraceLine({
		start = EyePos(mon),
		endpos = u.CharPos(ply) + Vector(0, 0, 40),
		filter = { mon, ply, char },
		mask = MASK_SOLID_BRUSHONLY,
	})
	return not tr.Hit
end

-- ---------- Выбор цели ----------
local function PickTarget(mon, runners)
	local ai, u = mon.EscapeAI, U()

	-- держимся за цель, пока её не пора пересмотреть
	if IsValid(ai.target) and ai.target:Alive() and ai.target.EscapeParticipant and CurTime() < ai.retarget then
		return ai.target
	end
	ai.retarget = CurTime() + 0.6

	local mpos = mon:GetPos()
	local best, bestScore

	for _, ply in ipairs(runners) do
		local pos = u.CharPos(ply)
		local score = pos:Distance(mpos)

		if CanSee(mon, ply) then score = score * 0.7 end

		-- одинокого проще поймать
		local lonely = true
		for _, other in ipairs(runners) do
			if other ~= ply and u.CharPos(other):DistToSqr(pos) < 600 * 600 then lonely = false break end
		end
		if lonely then score = score * 0.8 end

		-- упавший / в рэгдолле
		if IsValid(ply.FakeRagdoll) then score = score * 0.6 end

		-- липкость к текущей цели
		if ply == ai.target then score = score * 0.75 end

		if not bestScore or score < bestScore then best, bestScore = ply, score end
	end

	ai.target = best
	return best
end

-- ---------- Упреждение ----------
local function AimPoint(mon, ply, speed)
	local pos = U().CharPos(ply)
	local vel = ply:GetVelocity()
	vel.z = 0

	local t = math.Clamp(pos:Distance(mon:GetPos()) / math.max(speed, 1), 0, 1.0)
	local aim = pos + vel * t

	-- если точка упреждения за стеной, берём реальную позицию
	local tr = util.TraceLine({
		start = pos + Vector(0, 0, 20),
		endpos = aim + Vector(0, 0, 20),
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return pos end
	return aim
end

-- ---------- Движение ----------
local function HasNav()
	return navmesh and navmesh.GetNavAreaCount() > 0
end

local function MoveWithPath(mon, goal)
	local ai = mon.EscapeAI
	ai.path = ai.path or Path("Follow")
	local path = ai.path

	if CurTime() >= ai.next_repath or not path:IsValid() then
		ai.next_repath = CurTime() + 0.35
		path:SetMinLookAheadDistance(250)
		path:SetGoalTolerance(24)
		path:Compute(mon, goal)
	end

	if path:IsValid() then
		path:Update(mon)
		return true
	end
	return false
end

local function ClearDir(mon, dir, dist)
	local mins, maxs = mon:GetCollisionBounds()
	local start = mon:GetPos() + Vector(0, 0, 20) -- ступеньки ниже 20 не считаем стеной
	local tr = util.TraceHull({
		start = start,
		endpos = start + dir * dist,
		mins = Vector(mins.x, mins.y, 0),
		maxs = Vector(maxs.x, maxs.y, math.min(maxs.z, 72)),
		mask = MASK_NPCSOLID,
		filter = mon,
	})
	return not tr.Hit, tr
end

local function ClearObstacle(mon, ent)
	local ai = mon.EscapeAI
	if CurTime() < ai.obstacle_cd then return end
	if not IsValid(ent) or ent:IsWorld() or ent:IsPlayer() or ent:IsNPC() then return end
	ai.obstacle_cd = CurTime() + 1

	local class = ent:GetClass()
	local d = DamageInfo()
	d:SetAttacker(mon)
	d:SetInflictor(mon)
	d:SetDamage(500)

	if (hgIsDoor and hgIsDoor(ent)) or class:find("door", 1, true) then
		ent.HP = 1 -- двери Homigrad ломаются от одного удара
		d:SetDamageType(DMG_CLUB)
		ent:TakeDamageInfo(d)
		pcall(ent.Fire, ent, "Unlock")
		pcall(ent.Fire, ent, "Open")
	elseif ent:GetMoveType() == MOVETYPE_VPHYSICS then
		d:SetDamageType(DMG_CLUB)
		ent:TakeDamageInfo(d)
	end
end

local function TryJump(mon, dir)
	local ai = mon.EscapeAI
	if CurTime() < ai.jump_cd or not mon.loco then return end

	local mins, maxs = mon:GetCollisionBounds()
	local pos = mon:GetPos()
	local hull = { mins = Vector(mins.x, mins.y, 0), maxs = Vector(maxs.x, maxs.y, 10), mask = MASK_NPCSOLID, filter = mon }

	hull.start, hull.endpos = pos + Vector(0, 0, 10), pos + Vector(0, 0, 10) + dir * 60
	if not util.TraceHull(hull).Hit then return end -- низ свободен, прыгать не нужно

	hull.start, hull.endpos = pos + Vector(0, 0, 70), pos + Vector(0, 0, 70) + dir * 60
	if util.TraceHull(hull).Hit then return end -- сверху тоже стена, не перепрыгнуть

	pcall(mon.loco.Jump, mon.loco)
	ai.jump_cd = CurTime() + 1.5
end

-- обход препятствий без навмеша
local function Steer(mon, goal)
	local ai = mon.EscapeAI
	local pos = mon:GetPos()
	local dir = goal - pos
	dir.z = 0
	if dir:LengthSqr() < 1 then return goal end
	dir:Normalize()

	local look = 110
	local free, tr = ClearDir(mon, dir, look)

	if free and CurTime() > ai.side_until then
		ai.side = 0
		return pos + dir * 200
	end

	if not free then
		ClearObstacle(mon, tr.Entity)
		TryJump(mon, dir)
	end

	-- сначала пробуем ту сторону, которой уже обходили, чтобы не метаться
	local angles = { 35, -35, 70, -70, 110, -110, 150, -150 }
	for pass = 1, 2 do
		for _, a in ipairs(angles) do
			local preferred = (ai.side == 0) or ((a > 0) == (ai.side > 0))
			if pass == 1 and not preferred then continue end
			local d = Vector(dir.x, dir.y, 0)
			d:Rotate(Angle(0, a, 0))
			if ClearDir(mon, d, look) then
				ai.side = (a > 0) and 1 or -1
				ai.side_until = CurTime() + 1.2
				return pos + d * 200
			end
		end
	end

	return pos + dir * 200 -- зажат со всех сторон, выручит антизастревание
end

-- ---------- Главный цикл ИИ ----------
-- возвращает true, если ИИ взял управление на себя
function AI.Think(self, mon, runners, speed)
	local u = U()
	if not u then return false end

	if not mon.EscapeAI then AI.Prepare(mon) end
	local ai = mon.EscapeAI

	local target = PickTarget(mon, runners)
	if not IsValid(target) then return false end

	-- родной ИИ (если он не заглушен) тоже знает цель: пригодится для атаки
	u.SetTarget(mon, target)

	-- не NextBot (обычный NPC): ходить за него будет родной ИИ
	if not mon.loco then return true end

	local tpos = u.CharPos(target)
	local dist = mon:GetPos():Distance(tpos)

	-- контактный убийца
	if dist <= u.MELEE_RANGE and (mon.EscapeMeleeCD or 0) < CurTime() then
		mon.EscapeMeleeCD = CurTime() + 0.8
		u.MeleeKill(mon, target)
	end

	local goal = AimPoint(mon, target, speed)

	if dist > 90 then
		if not (HasNav() and MoveWithPath(mon, goal)) then
			local wp = Steer(mon, goal)
			mon.loco:FaceTowards(wp)
			mon.loco:Approach(wp, 1)
		end
	else
		mon.loco:FaceTowards(tpos)
		mon.loco:Approach(tpos, 1)
	end

	return true
end
