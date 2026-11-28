local MODE = MODE

util.AddNetworkString("escape_skipvote")
util.AddNetworkString("escape_roundstart")
util.AddNetworkString("escape_roundend")
util.AddNetworkString("escape_release")

local cv_time  = CreateConVar("zb_escape_time", "480", FCVAR_ARCHIVE, "Сколько секунд надо продержаться в режиме Побег")
local cv_ratio = CreateConVar("zb_escape_skip_ratio", "0.5", FCVAR_ARCHIVE, "Доля игроков раунда, нужная для пропуска (строго больше этой доли)")
local cv_class = CreateConVar("zb_escape_monster", "drg_scp096jimmy_rage", FCVAR_ARCHIVE, "Класс монстра в режиме Побег")

-- миграция: раньше по умолчанию был Локуст
if cv_class:GetString() == "ah_thelocust" then cv_class:SetString("drg_scp096jimmy_rage") end

local cv_head  = CreateConVar("zb_escape_head_start", "40", FCVAR_ARCHIVE, "Сколько секунд SCP-096 стоит в начале раунда")
local cv_cut   = CreateConVar("zb_escape_freeze_cut", "10", FCVAR_ARCHIVE, "На сколько секунд сокращается ожидание за каждого убитого, пока SCP-096 стоит")
local cv_wshop = CreateConVar("zb_escape_workshop", "", FCVAR_ARCHIVE, "Workshop ID аддона SCP-096 (через запятую), чтобы клиенты скачали модель и анимации")

local cv_ai     = CreateConVar("zb_escape_ai", "1", FCVAR_ARCHIVE, "1 = собственный ИИ SCP-096 (поиск пути, предсказание, двери), 0 = родной ИИ аддона")
local cv_stam   = CreateConVar("zb_escape_stamina_mul", "5", FCVAR_ARCHIVE, "Во сколько раз больше запас дыхалки у игроков")
local cv_mspeed = CreateConVar("zb_escape_monster_speed", "2.02", FCVAR_ARCHIVE, "Скорость SCP-096 относительно игроков (2.02 = вдвое быстрее прежних 1.01)")

local HANDS = "weapon_hands_sh"
local ATTACK_RANGE = 160 -- пока SCP-096 стоит, на таком расстоянии он замечает игрока и атакует
local MELEE_RANGE  = 110

-- клиенты должны скачать модель/анимации SCP-096, иначе он бегает в Т-позе
local function AddWorkshop()
	for id in string.gmatch(cv_wshop:GetString(), "%d+") do
		resource.AddWorkshop(id)
	end
end
AddWorkshop()
cvars.AddChangeCallback("zb_escape_workshop", AddWorkshop, "escape_workshop")

-- ============================================================
--  Утилиты
-- ============================================================
local function IsEscape()
	local cur = CurrentRound()
	return cur ~= nil and cur.name == "escape"
end

local function CharPos(ply)
	local char = hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply)
	return IsValid(char) and char:GetPos() or ply:GetPos()
end

local function Runners()
	local out = {}
	for _, ply in player.Iterator() do
		if ply.EscapeParticipant and ply:Alive() then out[#out + 1] = ply end
	end
	return out
end

local function Participants()
	local out = {}
	for _, ply in player.Iterator() do
		if ply.EscapeParticipant then out[#out + 1] = ply end
	end
	return out
end

local function RMPoints(key)
	return zb.TranslatePointsToVectors(zb.GetMapPoints(key))
end

-- ============================================================
--  Голосование за пропуск
-- ============================================================
function MODE:UpdateVotes()
	local total, votes = 0, 0
	for _, ply in ipairs(Participants()) do
		total = total + 1
		if not ply:Alive() and ply.EscapeVote then votes = votes + 1 end
	end

	local need = math.floor(total * cv_ratio:GetFloat()) + 1

	SetGlobalInt("EscapeSkipVotes", votes)
	SetGlobalInt("EscapeSkipNeed", need)

	if total > 0 and votes >= need and zb.ROUND_STATE == 1 and not self.SkipPassed then
		self.SkipPassed = true
		PrintMessage(HUD_PRINTTALK, "[Побег] Голосование за пропуск прошло.")
	end
end

net.Receive("escape_skipvote", function(_, ply)
	if not IsEscape() or zb.ROUND_STATE ~= 1 then return end
	if not ply.EscapeParticipant or ply:Alive() then return end -- голосуют только павшие

	if (ply.EscapeVoteCD or 0) > CurTime() then return end
	ply.EscapeVoteCD = CurTime() + 0.5

	ply.EscapeVote = not ply.EscapeVote
	ply:SetNWBool("EscapeVoted", ply.EscapeVote)

	local mode = CurrentRound()
	mode:UpdateVotes()

	PrintMessage(HUD_PRINTTALK, string.format("[Побег] %s %s пропуск (%d/%d)",
		ply:Nick(), ply.EscapeVote and "за" or "снял голос за",
		GetGlobalInt("EscapeSkipVotes"), GetGlobalInt("EscapeSkipNeed")))
end)

-- ============================================================
--  Монстр
-- ============================================================
local function PickMonsterSpawn()
	local pts = RMPoints(zb.MapModePoints.monster)
	if #pts > 0 then
		local runners = Runners()
		-- берём точку, самую дальнюю от игроков
		local best, bestd = nil, -1
		for _, p in ipairs(pts) do
			local pos = isvector(p) and p or p.pos
			local d = math.huge
			for _, ply in ipairs(runners) do d = math.min(d, pos:DistToSqr(ply:GetPos())) end
			if d > bestd then best, bestd = pos, d end
		end
		if best then return best end
	end

	-- запасной вариант: самый дальний обычный спавн
	local spawns = ents.FindByClass("info_player_start")
	local best, bestd = nil, -1
	for _, sp in ipairs(spawns) do
		local d = math.huge
		for _, ply in ipairs(Runners()) do d = math.min(d, sp:GetPos():DistToSqr(ply:GetPos())) end
		if d > bestd then best, bestd = sp:GetPos(), d end
	end
	return best
end

local function SpawnMonster(self)
	if IsValid(self.Monster) then self.Monster:Remove() end

	local class = cv_class:GetString()
	local pos = PickMonsterSpawn()
	if not pos then
		PrintMessage(HUD_PRINTTALK, "[Побег] Нет точек R-M 1 и обычных спавнов: монстру негде появиться.")
		self.SpawnFailed = true
		return
	end

	local mon = ents.Create(class)
	if not IsValid(mon) then
		PrintMessage(HUD_PRINTTALK, "[Побег] Не найден класс '" .. class .. "' (аддон SCP-096 или DrGBase не установлен на сервере?).")
		self.SpawnFailed = true
		return
	end

	mon:SetPos(pos + Vector(0, 0, 8))
	mon:SetAngles(Angle(0, math.random(360), 0))
	mon:Spawn()
	mon:Activate()
	mon.EscapeMonster = true

	-- чтобы анимации шли, даже если аддон сам не двигает кадры
	pcall(mon.SetAutomaticFrameAdvance, mon, true)
	pcall(mon.SetPlaybackRate, mon, 1)
	self.FreezePos = mon:GetPos()

	if cv_ai:GetBool() and self.AI then self.AI.Prepare(mon) end

	-- для отладки Т-позы: список секвенций модели в консоль сервера
	local okSeq, seqs = pcall(mon.GetSequenceList, mon)
	MsgC(Color(255, 150, 180), "[Побег] Модель монстра: ", tostring(mon:GetModel()), "\n")
	if okSeq and istable(seqs) then
		MsgC(Color(255, 150, 180), "[Побег] Секвенций: ", #seqs, " -> ", table.concat(seqs, ", ", 1, math.min(#seqs, 60)), "\n")
	end

	self.Monster = mon
end

-- ---- управление монстром: всегда знает, где игроки ----
local function SetTarget(mon, ply)
	if mon.SetEnemy then pcall(mon.SetEnemy, mon, ply) end

	if mon:IsNPC() then
		pcall(function()
			mon:AddEntityRelationship(ply, D_HT, 99)
			mon:UpdateEnemyMemory(ply, ply:GetPos())
			if (mon.EscapeSchedCD or 0) < CurTime() then
				mon.EscapeSchedCD = CurTime() + 1
				mon:SetLastPosition(ply:GetPos())
				mon:SetSchedule(SCHED_FORCED_GO_RUN)
			end
		end)
	elseif mon.loco and not mon.SetEnemy then
		-- простой NextBot без своего ИИ-API: гоним вручную
		mon.loco:FaceTowards(ply:GetPos())
		mon.loco:Approach(ply:GetPos(), 1)
	end
end

-- скорость монстра = скорость бега игроков * 1.05 * zb_escape_monster_speed
local function SetMonSpeed(mon, spd)
	if mon.loco then pcall(mon.loco.SetDesiredSpeed, mon.loco, spd) end
	if mon.SetSpeed then pcall(mon.SetSpeed, mon, spd) end
	mon.RunSpeed, mon.WalkSpeed = spd, spd
end

local function ChaseSpeed(self, runners)
	local ref, n = 0, 0
	for _, ply in ipairs(runners) do ref = ref + ply:GetRunSpeed(); n = n + 1 end
	ref = (n > 0) and (ref / n) or 300
	return ref * self.PlayerSpeedMul * cv_mspeed:GetFloat()
end

-- ---- анимации: лечим Т-позу (модель без активной секвенции) ----
local IDLE_NAMES = { "idle", "idle01", "idle_all", "idle_all_01", "stand", "idle_subtle" }
local RUN_NAMES  = { "run", "run_all", "run_all_01", "sprint", "walk", "walk_all", "walk_all_01" }

local function FindSeq(mon, names, act)
	for _, n in ipairs(names) do
		local sq = mon:LookupSequence(n)
		if sq and sq > 0 then return sq end
	end
	local sq = mon:SelectWeightedSequence(act)
	if sq and sq > 0 then return sq end
end

local function SeqBroken(mon)
	local sq = mon:GetSequence()
	local name = (mon:GetSequenceName(sq) or ""):lower()
	return sq == 0 or name == "" or name == "ref" or name:find("reference", 1, true) or name:find("tpose", 1, true) or name:find("t_pose", 1, true)
end

local function UpdateAnim(mon, moving)
	if mon:GetPlaybackRate() == 0 then mon:SetPlaybackRate(1) end

	local want = moving and FindSeq(mon, RUN_NAMES, ACT_RUN) or FindSeq(mon, IDLE_NAMES, ACT_IDLE)
	if not want then return end

	-- переключаем только если сейчас Т-поза, либо мы сами уже ведём анимацию
	if SeqBroken(mon) or mon.EscapeAnimDriven then
		mon.EscapeAnimDriven = true
		if mon:GetSequence() ~= want then
			mon:ResetSequence(want)
			mon:SetPlaybackRate(1)
		end
	end
end

local function MeleeKill(mon, ply)
	local d = DamageInfo()
	d:SetAttacker(mon)
	d:SetInflictor(mon)
	d:SetDamage(500)
	d:SetDamageType(DMG_SLASH)
	d:SetDamagePosition(CharPos(ply) + Vector(0, 0, 40))
	ply:TakeDamageInfo(d)
end

-- ---- застрял -> телепорт туда, где не застрянет ----
local function HullFree(mon, pos)
	local mins, maxs = mon:GetCollisionBounds()
	local tr = util.TraceHull({
		start = pos, endpos = pos, mins = mins, maxs = maxs,
		mask = MASK_NPCSOLID, filter = mon,
	})
	return not tr.StartSolid and not tr.Hit
end

local function FindUnstickPos(mon, target)
	local mpos, tpos = mon:GetPos(), CharPos(target)
	local cands = {}

	-- 1) навмеш, если он есть на карте
	if navmesh and navmesh.GetNavAreaCount() > 0 then
		for _, area in ipairs(navmesh.Find(mpos, 900, 200, 200)) do
			local c = area:GetCenter()
			if c:DistToSqr(mpos) > 120 * 120 then cands[#cands + 1] = c + Vector(0, 0, 8) end
		end
		table.sort(cands, function(a, b) return a:DistToSqr(tpos) < b:DistToSqr(tpos) end)
	end

	-- 2) без навмеша: кольцо вокруг монстра в сторону цели
	if #cands == 0 then
		local dir = tpos - mpos
		dir.z = 0
		if dir:LengthSqr() < 1 then dir = Vector(1, 0, 0) end
		dir:Normalize()
		for _, r in ipairs({ 150, 250, 400, 600 }) do
			for a = -90, 90, 30 do
				local d = Vector(dir.x, dir.y, 0)
				d:Rotate(Angle(0, a, 0))
				local p = mpos + d * r + Vector(0, 0, 24)
				local tr = util.TraceLine({ start = p, endpos = p - Vector(0, 0, 400), mask = MASK_SOLID_BRUSHONLY })
				if tr.Hit then cands[#cands + 1] = tr.HitPos + Vector(0, 0, 8) end
			end
		end
	end

	for _, p in ipairs(cands) do
		if HullFree(mon, p) then return p end
	end

	-- 3) крайний случай: любая точка R-M 1
	for _, p in ipairs(RMPoints(zb.MapModePoints.monster)) do
		local pos = isvector(p) and p or p.pos
		if HullFree(mon, pos) then return pos end
	end
end

local function CheckStuck(self, mon, target, dist)
	local st = self.StuckState
	if not st then st = { pos = mon:GetPos(), count = 0, next = CurTime() + 1 }; self.StuckState = st end
	if CurTime() < st.next then return end
	st.next = CurTime() + 1

	local moved = mon:GetPos():Distance(st.pos)
	st.pos = mon:GetPos()

	if moved < 24 and dist > 200 then
		st.count = st.count + 1
	else
		st.count = 0
	end

	if st.count >= 3 then
		st.count = 0
		local p = FindUnstickPos(mon, target)
		if p then
			mon:SetPos(p)
			if mon.loco then pcall(mon.loco.ClearStuck, mon.loco) end
			st.pos = p
		end
	end
end

local function Frozen(self)
	return self.FreezeEnds ~= nil and CurTime() < self.FreezeEnds
end

local function Drive(self)
	if not IsEscape() or zb.ROUND_STATE ~= 1 then return end

	local mon = self.Monster
	if not IsValid(mon) then
		if not self.SpawnFailed and (self.MonsterLostAt or 0) < CurTime() then
			self.MonsterLostAt = CurTime() + 3
			SpawnMonster(self)
		end
		return
	end

	local runners = Runners()
	if #runners == 0 then return end

	local mpos = mon:GetPos()
	local best, bestd
	for _, ply in ipairs(runners) do
		local d = CharPos(ply):DistToSqr(mpos)
		if not bestd or d < bestd then best, bestd = ply, d end
	end
	local dist = math.sqrt(bestd)

	-- ===== SCP-096 ещё "спит": стоит на месте, но убивает подошедших =====
	if Frozen(self) then
		SetMonSpeed(mon, 0)

		-- возвращаем на место, если его уволокло
		if self.FreezePos and mon:GetPos():Distance(self.FreezePos) > 120 then
			mon:SetPos(self.FreezePos)
			if mon.loco then pcall(mon.loco.ClearStuck, mon.loco) end
		end

		if dist <= ATTACK_RANGE then
			SetTarget(mon, best) -- пусть бьёт своими анимациями/атакой
			if dist <= MELEE_RANGE and (mon.EscapeMeleeCD or 0) < CurTime() then
				mon.EscapeMeleeCD = CurTime() + 0.8
				MeleeKill(mon, best)
			end
		elseif mon.SetEnemy then
			pcall(mon.SetEnemy, mon, NULL)
		end

		UpdateAnim(mon, false)
		return
	end

	-- ===== SCP-096 выпущен =====
	if not self.Released then
		self.Released = true
		SetGlobalFloat("EscapeFreezeEnd", 0)
		net.Start("escape_release")
		net.Broadcast()
	end

	local speed = ChaseSpeed(self, runners)
	SetMonSpeed(mon, speed)

	local handled = false
	if cv_ai:GetBool() and self.AI then
		handled = self.AI.Think(self, mon, runners, speed)
	end
	if not handled then SetTarget(mon, best) end

	CheckStuck(self, mon, best, dist)
	UpdateAnim(mon, mon:GetVelocity():Length() > 20)
end

local function RemoveMonster(self)
	if IsValid(self.Monster) then self.Monster:Remove() end
	self.Monster = nil
	for _, ent in ents.Iterator() do
		if ent.EscapeMonster then ent:Remove() end
	end
end

-- ============================================================
--  Лут: ничего нет
-- ============================================================
local function WipeLoot()
	for _, ent in ents.Iterator() do
		if not IsValid(ent) then continue end
		local class = ent:GetClass()
		if (ent:IsWeapon() and not IsValid(ent:GetOwner())) or class:sub(1, 5) == "item_" then
			ent:Remove()
		end
	end
end

-- ============================================================
--  Игроки
-- ============================================================
local function GiveFists(self, ply)
	self.Giving = true
	ply:StripWeapons()
	ply:StripAmmo()
	ply:Give(HANDS)
	self.Giving = false
	local wep = ply:GetWeapon(HANDS)
	if IsValid(wep) then ply:SelectWeapon(HANDS) end
end

local function BoostStamina(ply)
	local org = ply.organism
	if not (org and org.stamina) then return end
	local st = org.stamina
	st.EscapeBase = st.EscapeBase or st.range
	st.range = st.EscapeBase * cv_stam:GetFloat()
	st.max = st.range
	st[1] = st.range
end

local function RestoreStamina(ply)
	local org = ply.organism
	if not (org and org.stamina and org.stamina.EscapeBase) then return end
	local st = org.stamina
	st.range = st.EscapeBase
	st.max = math.min(st.max or st.range, st.range)
	st[1] = math.min(st[1] or st.range, st.range)
	st.EscapeBase = nil
end

local function GiveFlashlight(ply)
	local inv = ply:GetNetVar("Inventory") or ply.inventory or {}
	inv.Weapons = inv.Weapons or {}
	inv.Weapons["hg_flashlight"] = true
	ply.inventory = inv
	ply:SetNetVar("Inventory", inv)
end

local function ClearPlayer(ply)
	RestoreStamina(ply)
	ply.EscapeParticipant = nil
	ply.EscapeVote = nil
	ply.EscapeVoteCD = nil
	ply:SetNWBool("EscapeRunner", false)
	ply:SetNWBool("EscapeParticipant", false)
	ply:SetNWBool("EscapeVoted", false)
end

-- ============================================================
--  Основные хуки режима
-- ============================================================
function MODE:CanLaunch()
	return true -- карта проверяется при смене карты (sv_mapmodes)
end

function MODE:GetTeamSpawn()
	local pts = RMPoints(zb.MapModePoints.players)
	return pts, pts
end

function MODE:Intermission()
	game.CleanUpMap()
	RemoveMonster(self)
	WipeLoot()

	for _, ply in player.Iterator() do ClearPlayer(ply) end

	self.Winner, self.SkipPassed, self.SpawnFailed, self.StuckState = nil, false, false, nil
	SetGlobalBool("EscapeActive", false)
	SetGlobalFloat("EscapeFreezeEnd", 0)
	self.FreezeEnds, self.Released = nil, false

	for _, ply in player.Iterator() do
		if ply:Team() == TEAM_SPECTATOR then continue end
		ply:SetupTeam(0)
	end
end

function MODE:GiveEquipment() end
function MODE:CanSpawn() end

function MODE:CheckAlivePlayers()
	return Runners()
end

function MODE:RoundStart()
	WipeLoot()
	RemoveMonster(self)

	self.Winner, self.SkipPassed, self.SpawnFailed, self.StuckState = nil, false, false, nil
	self.RoundEndsAt = CurTime() + cv_time:GetFloat()
	self.FreezeEnds = CurTime() + cv_head:GetFloat()
	self.Released = false
	SetGlobalFloat("EscapeFreezeEnd", self.FreezeEnds)

	for _, ply in player.Iterator() do
		ClearPlayer(ply)
		if ply:Team() == TEAM_SPECTATOR or not ply:Alive() then continue end

		ply.EscapeParticipant = true
		ply:SetNWBool("EscapeParticipant", true)
		ply:SetNWBool("EscapeRunner", true)

		ply:SetupTeam(0) -- заодно ставит на точки R-M
		GiveFists(self, ply)
		GiveFlashlight(ply)
		BoostStamina(ply)
		timer.Simple(0.3, function()
			if IsValid(ply) and ply:Alive() and IsEscape() then
				GiveFists(self, ply)
				GiveFlashlight(ply)
				BoostStamina(ply)
			end
		end)
	end

	SetGlobalBool("EscapeActive", true)
	SetGlobalFloat("EscapeEnd", self.RoundEndsAt)
	self:UpdateVotes()

	SpawnMonster(self)

	timer.Create("escape_driver", 0.2, 0, function()
		local mode = CurrentRound()
		if not mode or mode.name ~= "escape" then timer.Remove("escape_driver") return end
		Drive(mode)
	end)

	net.Start("escape_roundstart")
		net.WriteFloat(self.RoundEndsAt)
	net.Broadcast()
end

function MODE:ShouldRoundEnd()
	if zb.ROUND_STATE ~= 1 then return false end

	if self.SpawnFailed then self.Winner = "error" return true end
	if self.SkipPassed then self.Winner = "skip" return true end
	if #Runners() == 0 then self.Winner = "locust" return true end
	if self.RoundEndsAt and CurTime() >= self.RoundEndsAt then self.Winner = "runners" return true end

	return false -- время ведём сами
end

function MODE:EndRound()
	local winner = self.Winner or "none"

	timer.Remove("escape_driver")
	SetGlobalBool("EscapeActive", false)
	SetGlobalFloat("EscapeFreezeEnd", 0)
	self.FreezeEnds = nil

	if winner == "runners" then
		for _, ply in ipairs(Runners()) do ply:GiveExp(math.random(15, 30)) end
	end

	RemoveMonster(self)

	net.Start("escape_roundend")
		net.WriteString(winner)
	net.Broadcast()

	for _, ply in player.Iterator() do ClearPlayer(ply) end
end

function MODE:PlayerDeath(ply, inflictor, attacker)
	if not IsValid(ply) or not ply.EscapeParticipant then return end
	ply:SetNWBool("EscapeRunner", false)

	-- SCP-096 убил, пока стоял -> ожидание сокращается
	local mon = self.Monster
	if Frozen(self) and IsValid(mon) and (attacker == mon or inflictor == mon or CharPos(ply):DistToSqr(mon:GetPos()) < 300 * 300) then
		local cut = cv_cut:GetFloat()
		self.FreezeEnds = self.FreezeEnds - cut
		SetGlobalFloat("EscapeFreezeEnd", self.FreezeEnds)
		PrintMessage(HUD_PRINTTALK, string.format("[Побег] %s подошёл к SCP-096 слишком близко. Ожидание сокращено на %d сек.", ply:Nick(), cut))
	end

	self:UpdateVotes()
end

function MODE:PlayerDisconnected()
	timer.Simple(0, function() local m = CurrentRound(); if m and m.name == "escape" then m:UpdateVotes() end end)
end

-- ============================================================
--  Лута нет, поднимать и выбрасывать нельзя (кроме выдачи кулаков)
-- ============================================================
function MODE:PlayerCanPickupWeapon(ply, wep)
	if self.Giving then return end
	if zb.ROUND_STATE == 1 then return false end
end

function MODE:PlayerCanPickupItem()
	if zb.ROUND_STATE == 1 then return false end
end

function MODE:PlayerCanDropWeapon()
	if zb.ROUND_STATE == 1 then return false end
end

-- для собственного ИИ (sv_escape_ai.lua)
MODE.Util = {
	CharPos = CharPos,
	SetTarget = SetTarget,
	MeleeKill = MeleeKill,
	MELEE_RANGE = MELEE_RANGE,
}
