local MODE = MODE

MODE.ROUND_TIME    = 720   -- 12 минут: 30 с на побег + 5 минут до SWAT + охота
MODE.start_time    = 4     -- короткий отсчёт, на нём показывается экран роли
MODE.end_time      = 10    -- время на экран итогов
MODE.Chance        = 0.05
MODE.ForBigMaps    = false
MODE.OverrideSpawn = true  -- команды и спавны раздаём сами

util.AddNetworkString("postal_clear")
util.AddNetworkString("postal_role")
util.AddNetworkString("postal_prep")
util.AddNetworkString("postal_hunt")
util.AddNetworkString("postal_swat")
util.AddNetworkString("postal_music")
util.AddNetworkString("postal_roundend")

-- ============================================================
--  Файлы для скачивания клиентами
-- ============================================================
local DOWNLOADS = {
	"sound/lmz/postal/blood_path.mp3",
	"sound/lmz/postal/bloodbath.mp3",
	"sound/lmz/postal/intro.mp3", -- необязательно: если файла нет, вступлением служит трек раунда
	"sound/lmz/postal/dude_satisfaction.wav",
	"sound/lmz/postal/dude_welldone.wav",
	"sound/lmz/postal/dude_damngood.wav",
	"sound/lmz/postal/dude_die.wav",
	"sound/lmz/postal/dude_bang.wav",
	"sound/lmz/postal/dude_goodbye.wav",
}
for _, path in ipairs(DOWNLOADS) do
	if file.Exists(path, "GAME") then resource.AddFile(path) end
end

-- фразы Чувака (пути без "sound/", как требует EmitSound)
local PHRASES = {
	"lmz/postal/dude_satisfaction.wav",
	"lmz/postal/dude_welldone.wav",
	"lmz/postal/dude_damngood.wav",
	"lmz/postal/dude_die.wav",
	"lmz/postal/dude_bang.wav",
	"lmz/postal/dude_goodbye.wav",
}

for _, path in ipairs(PHRASES) do util.PrecacheSound(path) end

-- отчёт при загрузке: какие звуки сервер реально видит
for _, path in ipairs(DOWNLOADS) do
	if file.Exists(path, "GAME") then
		MsgC(Color(120, 255, 120), "[Чувак] звук найден: ", path, "\n")
	else
		MsgC(Color(255, 80, 80), "[Чувак] ЗВУК НЕ НАЙДЕН: ", path, "\n")
	end
end

-- ============================================================
--  Снаряжение
--  "класс"  |  { "класс", mags = N }  |  { "класс", ammo = N }
-- ============================================================
local LOADOUT = {
	dude = {
		weapons = {
			"weapon_hg_coolhands",
			"weapon_slasher_chainsaw",
			"weapon_hg_shuriken",
			"weapon_bombvest",
			"weapon_medkit_sh",
			{ "weapon_glock17", mags = 10 },
			"weapon_hg_molotov_tpik",
			"weapon_traitor_ied",
			{ "weapon_remington870", mags = 30 },
		},
	},
	bastard = {
		weapons = { "weapon_hands_sh", "weapon_bigconsumable", "weapon_ducttape" },
	},
}

-- ============================================================
--  Модель Чувака (Workshop 3112603293)
--  Путь к .mdl на странице Workshop не указан, поэтому ищем автоматически.
--  Если нашёлся не тот файл, задай нужный путь командой:
--     postal_dude_model models/папка/файл.mdl
--  Список найденных кандидатов:  postal_findmodel
-- ============================================================
local cvModel = CreateConVar("postal_dude_model", "", FCVAR_ARCHIVE, "Путь к модели Чувака. Пусто = искать автоматически.")

local DUDE_FILE = "postal1_dude.mdl" -- имя файла модели из Workshop 3112603293

local BAD_NAMES = { "hands", "c_arms", "arms", "gib", "ragdoll", "anim", "viewmodel", "weapon", "v_" }

local function BadName(name)
	name = string.lower(name)
	for _, bad in ipairs(BAD_NAMES) do
		if string.find(name, bad, 1, true) then return true end
	end
	return false
end

local function Matches(name)
	name = string.lower(name)
	return string.find(name, "postal", 1, true) or string.find(name, "dude", 1, true)
end

-- ищет файл с точным именем в папке и глубже
local function FindFile(dir, depth, wanted, out)
	local files, dirs = file.Find(dir .. "*", "GAME")

	for _, f in ipairs(files or {}) do
		if string.lower(f) == wanted then out[#out + 1] = dir .. f end
	end

	if depth <= 0 then return end
	for _, d in ipairs(dirs or {}) do FindFile(dir .. d .. "/", depth - 1, wanted, out) end
end

-- запасной поиск по словам postal/dude в названии
local function ScanDir(dir, depth, out)
	local files, dirs = file.Find(dir .. "*", "GAME")

	for _, f in ipairs(files or {}) do
		if string.sub(f, -4) == ".mdl" and not BadName(f) then out[#out + 1] = dir .. f end
	end

	if depth <= 0 then return end
	for _, d in ipairs(dirs or {}) do ScanDir(dir .. d .. "/", depth - 1, out) end
end

local function FindDudeModels()
	local out = {}
	local wanted = string.lower(DUDE_FILE)

	-- 1) самое вероятное место: models/player/... (в любых вложенных папках)
	FindFile("models/player/", 4, wanted, out)

	-- 2) остальные папки models/
	if #out == 0 then
		local _, dirs = file.Find("models/*", "GAME")
		for _, d in ipairs(dirs or {}) do
			if d ~= "player" then FindFile("models/" .. d .. "/", 3, wanted, out) end
		end
	end

	-- 3) запасной вариант: любые .mdl с postal/dude в названии папки или файла
	if #out == 0 then
		local _, topDirs = file.Find("models/*", "GAME")
		for _, d in ipairs(topDirs or {}) do
			if Matches(d) then ScanDir("models/" .. d .. "/", 3, out) end
		end

		local files, playerDirs = file.Find("models/player/*", "GAME")
		for _, d in ipairs(playerDirs or {}) do
			if Matches(d) then ScanDir("models/player/" .. d .. "/", 3, out) end
		end
		for _, f in ipairs(files or {}) do
			if string.sub(f, -4) == ".mdl" and Matches(f) and not BadName(f) then out[#out + 1] = "models/player/" .. f end
		end
	end

	return out
end

local cachedModel, warned

function POSTAL_DudeModel()
	local forced = cvModel:GetString()
	if forced ~= "" then
		if util.IsValidModel(forced) then return forced end
		if not warned then warned = true; MsgC(Color(255, 80, 80), "[Чувак] модель из postal_dude_model не найдена: ", forced, "\n") end
	end

	if cachedModel == nil then
		local list = FindDudeModels()
		cachedModel = list[1] or false

		if cachedModel then
			util.PrecacheModel(cachedModel)
			MsgC(Color(120, 220, 120), "[Чувак] модель найдена автоматически: ", cachedModel, "\n")
		else
			MsgC(Color(255, 80, 80), "[Чувак] модель Postal Dude не найдена. Укажи путь: postal_dude_model models/.../файл.mdl\n")
		end
	end

	return cachedModel or nil
end

hook.Add("InitPostEntity", "Postal_FindDudeModel", function()
	timer.Simple(5, function() POSTAL_DudeModel() end)
end)

concommand.Add("postal_findmodel", function(ply)
	if IsValid(ply) and not ply:IsSuperAdmin() then return end

	cachedModel = nil -- искать заново
	local list = FindDudeModels()
	print("[Чувак] найдено моделей: " .. #list)
	for i, path in ipairs(list) do
		if i > 30 then print("... и ещё " .. (#list - 30)) break end
		print("  " .. path)
	end
	print("[Чувак] сейчас используется: " .. tostring(POSTAL_DudeModel()))
end)

-- ============================================================
--  Утилиты
-- ============================================================
local function shuffle(tbl)
	for i = #tbl, 2, -1 do
		local j = math.random(i)
		tbl[i], tbl[j] = tbl[j], tbl[i]
	end
	return tbl
end

local function CharPos(ply)
	local char = hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply)
	return IsValid(char) and char:GetPos() or ply:GetPos()
end

local function GiveEntry(ply, entry)
	local class = istable(entry) and entry[1] or entry
	local wep = ply:Give(class)
	if not IsValid(wep) then wep = ply:GetWeapon(class) end
	if not IsValid(wep) then
		MsgC(Color(255, 80, 80), "[Чувак] не удалось выдать: ", class, "\n")
		return
	end

	if istable(entry) and wep.GetPrimaryAmmoType then
		local atype = wep:GetPrimaryAmmoType()
		if atype and atype >= 0 then
			local amount = entry.ammo
			if not amount and entry.mags then amount = wep:GetMaxClip1() * entry.mags end
			if amount and amount > 0 then ply:GiveAmmo(amount, atype, true) end
		end
	end
end

local function Side(ply) return ply.PostalSide end

local function AliveOf(side)
	local out = {}
	for _, ply in player.Iterator() do
		if Side(ply) == side and ply:Alive() then out[#out + 1] = ply end
	end
	return out
end

local function ClearPlayer(ply)
	ply.PostalRole, ply.PostalSide = nil, nil
	ply.PostalKickUntil = nil
	ply.PostalLastAttacker, ply.PostalLastAttackTime = nil, nil
	ply.StaminaExhaustMul = nil
	ply:SetNWString("PostalRole", "")

	local org = ply.organism
	if org then org.legstrength = 1 end
end

local function SendMusic(phase, ply)
	MsgC(Color(150, 200, 255), "[Чувак] музыка: фаза ", phase, "\n")

	net.Start("postal_music")
		net.WriteUInt(phase, 2) -- 0 стоп, 1 вступление (объявление раунда), 2 охота (раунд идёт)
	if ply then net.Send(ply) else net.Broadcast() end
end

local function SendRole(ply, roleId, startsAt)
	net.Start("postal_role")
		net.WriteString(roleId)
		net.WriteFloat(startsAt)
	net.Send(ply)
end

-- ============================================================
--  Способности Чувака
-- ============================================================
-- Параметры органов сбрасываются при респавне и со временем расходуются,
-- поэтому подтверждаем их раз в секунду
local function ApplyDudeStats(ply)
	if not (IsValid(ply) and ply:Alive()) then return end

	ply.StaminaExhaustMul = 0                  -- стамина не тратится

	local org = ply.organism
	if not org then return end

	if org.stamina then org.stamina[1] = org.stamina.max or org.stamina[1] end
	org.legstrength = MODE.DudeKickMul         -- сильные пинки
	org.analgesia = math.max(org.analgesia or 0, 1.1) -- порог боли выше в разы: почти не вырубить
end

-- игрок, от имени которого нанесён урон (у гранат, огня и снарядов атакующий - сущность)
local function AsPlayer(ent)
	if not IsValid(ent) then return nil end
	if ent:IsPlayer() then return ent end

	local owner = ent.owner
	if IsValid(owner) and owner:IsPlayer() then return owner end

	owner = ent:GetOwner()
	if IsValid(owner) and owner:IsPlayer() then return owner end
end

local function ResolveAttacker(dmgInfo)
	return AsPlayer(dmgInfo:GetAttacker()) or AsPlayer(dmgInfo:GetInflictor())
end

-- урон по Чуваку и урон от Чувака (тот же хук, что у Executioner в Homicide)
function MODE:PreHomigradDamage(victim, dmgInfo)
	-- запоминаем, кто последним бил игрока: Z-City убивает через ply:Kill(),
	-- и тогда движок называет убийцей самого погибшего
	if IsValid(victim) and victim:IsPlayer() then
		local att = ResolveAttacker(dmgInfo)
		if att and att ~= victim then
			victim.PostalLastAttacker, victim.PostalLastAttackTime = att, CurTime()
		end
	end

	local dude = self.Dude
	if not (IsValid(dude) and self.DudeSpawned) then return end

	if victim == dude then
		local scale = self.DudeToughMul
		if dmgInfo:IsDamageType(DMG_BURN) then
			scale = self.DudeFireMul
		elseif dmgInfo:IsDamageType(DMG_BULLET + DMG_BUCKSHOT) then
			scale = self.DudeBulletMul
		end
		dmgInfo:ScaleDamage(scale)
	end

	local attacker = ResolveAttacker(dmgInfo)
	if attacker == dude and victim ~= dude then
		local kicking = (dude.PostalKickUntil or 0) > CurTime() -- у пинков свой множитель (legstrength)
		local melee = dmgInfo:IsDamageType(DMG_CLUB + DMG_SLASH)
			and not dmgInfo:IsDamageType(DMG_BULLET + DMG_BUCKSHOT + DMG_BLAST + DMG_BURN)

		if melee and not kicking then dmgInfo:ScaleDamage(self.DudeMeleeMul) end
	end
end

-- пинок: ставим метку и одним ударом выбиваем дверь
function MODE:PlayerCanLegAttack(ply)
	if not (IsValid(ply) and ply == self.Dude) then return end

	ply.PostalKickUntil = CurTime() + 0.9

	local tr = util.TraceLine({
		start = ply:EyePos(),
		endpos = ply:EyePos() + ply:GetAimVector() * 110,
		filter = ply,
	})
	if IsValid(tr.Entity) and hgIsDoor(tr.Entity) then tr.Entity.HP = 1 end
end

-- ============================================================
--  Фразы Чувака после убийства и из Q-меню
-- ============================================================
local function DudeSay(ply, index)
	if not IsValid(ply) then return end

	local now = CurTime()
	if (ply.PostalNextSay or 0) > now then return end
	ply.PostalNextSay = now + 2.5

	local snd = (index and PHRASES[index]) or PHRASES[math.random(#PHRASES)]
	local char = hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply)
	local source = IsValid(char) and char or ply

	MsgC(Color(150, 200, 255), "[Чувак] фраза: ", snd, " (", ply:Nick(), ")\n")
	source:EmitSound(snd, 80, 100, 1, CHAN_VOICE)
end

-- запоминаем, кто последним бил игрока (убийство может засчитаться со смещением)
function MODE:EntityTakeDamage(ent, dmgInfo)
	if not (IsValid(ent) and ent:IsPlayer()) then return end

	local attacker = ResolveAttacker(dmgInfo)
	if attacker and attacker ~= ent then
		ent.PostalLastAttacker = attacker
		ent.PostalLastAttackTime = CurTime()
	end
end

local function DudeKillSay(victim, inflictor, attacker)
	if zb.ROUND_STATE ~= 1 then return end

	local dude = MODE.Dude
	if not (IsValid(dude) and MODE.DudeSpawned) or victim == dude then return end

	-- при ply:Kill() attacker это сам погибший, поэтому берём последнего атаковавшего
	local killer = AsPlayer(attacker)
	if not killer or killer == victim then
		if IsValid(victim.PostalLastAttacker) and (victim.PostalLastAttackTime or 0) + 90 > CurTime() then
			killer = victim.PostalLastAttacker
		end
	end

	if killer == dude and dude:Alive() then
		timer.Simple(0.4, function() DudeSay(dude) end)
	end
end

-- вызываем и как метод режима, и как обычный хук: какой бы ни сработал,
-- повторная фраза блокируется паузой в DudeSay
function MODE:PlayerDeath(victim, inflictor, attacker)
	DudeKillSay(victim, inflictor, attacker)
end

hook.Add("PlayerDeath", "Postal_DudeKillSay", function(victim, inflictor, attacker)
	DudeKillSay(victim, inflictor, attacker)
end)

concommand.Add("postal_say", function(ply, cmd, args)
	if not IsValid(ply) then return end

	local isDude = ply == MODE.Dude and MODE.DudeSpawned
	if not (isDude or ply:IsAdmin()) then
		ply:PrintMessage(HUD_PRINTCONSOLE, "[Чувак] фразы могут говорить только Чувак и админы\n")
		return
	end

	if (ply.PostalNextSay or 0) > CurTime() then
		ply:PrintMessage(HUD_PRINTCONSOLE, "[Чувак] подожди пару секунд между фразами\n")
		return
	end

	DudeSay(ply, tonumber(args[1]))
end)

-- ============================================================
--  Основные хуки режима
-- ============================================================
function MODE:CanLaunch()
	return #zb:CheckPlaying() >= self.MinPlayers
end

function MODE:GetTeamSpawn()
	return zb.TranslatePointsToVectors(zb.GetMapPoints("POSTAL_DUDE")),
		zb.TranslatePointsToVectors(zb.GetMapPoints("POSTAL_BASTARD"))
end

-- Чувак убивает без потери кармы. Между командами (Чувак 0, остальные 1)
-- штатная система кармы и так не штрафует.
function MODE.GuiltCheck(Attacker, Victim, add, harm, amt)
	if IsValid(Attacker) and Attacker.PostalRole == "dude" then return 0, false end
	return 1, true
end

function MODE:GiveEquipment() end
function MODE:CanSpawn() end

function MODE:CheckAlivePlayers()
	return { [0] = AliveOf("dude"), [1] = AliveOf("bastard") }
end

function MODE:PlayerInitialSpawn(ply)
	timer.Simple(8, function()
		if IsValid(ply) and zb.ROUND_STATE == 1 then SendMusic(self.DudeSpawned and 2 or 1, ply) end
	end)
end

-- ------------------------------------------------------------
--  Роли заранее, на объявлении раунда
-- ------------------------------------------------------------
function MODE:Intermission()
	game.CleanUpMap()

	for _, ply in player.Iterator() do
		ClearPlayer(ply)
		ply:SetNWBool("PostalIsDude", false)
	end

	self.Dude = nil
	self.DudeSpawned, self.SwatCalled = false, false
	self.Winner, self.EndReason, self.SwatCount = nil, nil, 0
	SetGlobalEntity("PostalDude", NULL)
	SetGlobalBool("PostalHunt", false)

	net.Start("postal_clear")
	net.Broadcast()

	self:AssignRoles()

	SendMusic(1) -- играет вступление
	self.MusicPhase = 1
end

function MODE:AssignRoles()
	self.Assigned, self.Dude, self.RolesReady = {}, nil, false

	local players = {}
	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR then players[#players + 1] = ply end
	end
	shuffle(players)

	local startsAt = CurTime() + self.start_time + 0.5

	for i, ply in ipairs(players) do
		local roleId = (i == 1) and "dude" or "bastard"
		self.Assigned[ply] = roleId
		ply:SetNWBool("PostalIsDude", roleId == "dude")
		if roleId == "dude" then self.Dude = ply end
		SendRole(ply, roleId, startsAt)
	end

	self.RolesReady = true
end

local function AssignmentValid(self)
	if not self.RolesReady or not self.Assigned or not IsValid(self.Dude) then return false end
	if self.Dude:Team() == TEAM_SPECTATOR then return false end

	for ply, roleId in pairs(self.Assigned) do
		if roleId == "bastard" and IsValid(ply) and ply:Team() ~= TEAM_SPECTATOR then return true end
	end
	return false
end

-- ------------------------------------------------------------
--  Выдача роли
-- ------------------------------------------------------------
local function SetupRole(ply, roleId)
	local role = MODE.Roles[roleId]
	local loadout = LOADOUT[roleId]
	local isDude = roleId == "dude"
	local teamId = isDude and 0 or 1

	ply.PostalRole = roleId
	ply.PostalSide = role.side
	ply:SetNWString("PostalRole", roleId)

	ApplyAppearance(ply, nil, nil, nil, true)
	ply:SetTeam(teamId)
	ply:Spawn()
	ply:Freeze(false)
	ply:SetupTeam(teamId)
	if isDude then ply:SetPlayerClass("postal_dude") end

	if loadout then
		ply:SetSuppressPickupNotices(true)
		ply.noSound = true

		for _, entry in ipairs(loadout.weapons) do GiveEntry(ply, entry) end

		local hands = ply:GetWeapon(isDude and "weapon_hg_coolhands" or "weapon_hands_sh")
		if IsValid(hands) then ply:SetActiveWeapon(hands) end

		timer.Simple(0.5, function()
			if not IsValid(ply) then return end
			ply.noSound = false
			ply:SetSuppressPickupNotices(false)
		end)
	end

	if isDude then timer.Simple(0.4, function() ApplyDudeStats(ply) end) end

	zb.GiveRole(ply, role.name, role.color)
end

-- ------------------------------------------------------------
--  Старт раунда: ублюдки спавнятся, Чувак ждёт в наблюдателях
-- ------------------------------------------------------------
function MODE:RoundStart()
	self.DudeSpawned, self.SwatCalled = false, false
	self.Winner, self.EndReason, self.SwatCount = nil, nil, 0
	self.SwatAt = nil

	if not AssignmentValid(self) then self:AssignRoles() end

	-- кто зашёл после раздачи ролей - ублюдок
	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR and not self.Assigned[ply] then
			self.Assigned[ply] = "bastard"
			SendRole(ply, "bastard", CurTime())
		end
	end

	local bastards = 0
	for ply, roleId in pairs(self.Assigned) do
		if not IsValid(ply) or ply:Team() == TEAM_SPECTATOR then continue end

		if roleId == "dude" then
			ply:SetTeam(0)
			ply:KillSilent() -- Чувак в наблюдателях, пока ублюдки прячутся
		else
			SetupRole(ply, roleId)
			bastards = bastards + 1
		end
	end

	-- Intermission вызывается только после прошлого раунда, а в первом раунде
	-- или после смены режима его нет: тогда запускаем вступление здесь
	if self.MusicPhase ~= 1 then
		SendMusic(1)
		self.MusicPhase = 1
	end

	self.PrepEndsAt = CurTime() + self.PrepTime

	net.Start("postal_prep")
		net.WriteFloat(self.PrepEndsAt)
		net.WriteUInt(bastards, 7)
	net.Broadcast()
end

-- ------------------------------------------------------------
--  Чувак выходит на охоту
-- ------------------------------------------------------------
local function BastardsCenter()
	local list = AliveOf("bastard")
	local sum = Vector(0, 0, 0)
	for _, ply in ipairs(list) do sum = sum + CharPos(ply) end
	return (#list > 0) and (sum / #list) or vector_origin
end

local function FarSpawn(from)
	local spawns = zb.TranslatePointsToVectors(zb.GetMapPoints("RandomSpawns"))
	if not spawns or #spawns == 0 then return nil end

	local best, bestDist = nil, -1
	for _, pos in ipairs(spawns) do
		local d = pos:DistToSqr(from)
		if d > bestDist then best, bestDist = pos, d end
	end
	return best
end

function MODE:SpawnDude()
	local dude = self.Dude
	if not (IsValid(dude) and dude:Team() ~= TEAM_SPECTATOR) then return end

	self.DudeSpawned = true
	SetupRole(dude, "dude")

	-- без точки POSTAL_DUDE встаём как можно дальше от ублюдков
	local pts = zb.TranslatePointsToVectors(zb.GetMapPoints("POSTAL_DUDE"))
	if not pts or #pts == 0 then
		local pos = FarSpawn(BastardsCenter())
		if pos then dude:SetPos(pos) end
	end

	self.SwatAt = CurTime() + self.SwatDelay

	SetGlobalEntity("PostalDude", dude)
	SetGlobalBool("PostalHunt", true)

	net.Start("postal_hunt")
		net.WriteEntity(dude)
	net.Broadcast()

	SendMusic(2)
	self.MusicPhase = 2
end

-- ------------------------------------------------------------
--  SWAT: половина убитых игроков
-- ------------------------------------------------------------
local function EquipSwat(ply, index)
	local hmcd = zb.modes and zb.modes["hmcd"]
	if hmcd and hmcd.EquipSWAT then
		hmcd:EquipSWAT(ply, index) -- штатный набор SWAT из Homicide
		return
	end

	ply:SetPlayerClass("swat")
	local gun = ply:Give("weapon_m4a1")
	if IsValid(gun) then ply:GiveAmmo(gun:GetMaxClip1() * 4, gun:GetPrimaryAmmoType(), true) end
	local pistol = ply:Give("weapon_glock17")
	if IsValid(pistol) then ply:GiveAmmo(pistol:GetMaxClip1() * 3, pistol:GetPrimaryAmmoType(), true) end
	ply:Give("weapon_handcuffs")
	ply:Give("weapon_hands_sh")
	hg.AddArmor(ply, { "helmet6", "vest8" })
	zb.GiveRole(ply, "SWAT Operative", Color(30, 30, 100))
end

function MODE:CallSwat()
	if self.SwatCalled then return end
	self.SwatCalled = true

	local pool = {}
	for _, ply in player.Iterator() do
		if ply:Alive() or ply:Team() == TEAM_SPECTATOR or ply == self.Dude then continue end
		if (ply.afkTime2 or 0) > 60 then continue end
		pool[#pool + 1] = ply
	end
	shuffle(pool)

	local count = math.Clamp(math.ceil(#pool * self.SwatFraction), 0, #pool)
	self.SwatCount = count

	local pts = zb.TranslatePointsToVectors(zb.GetMapPoints("POSTAL_SWAT"))
	local basepos = (pts and #pts > 0) and table.Random(pts) or zb:GetRandomSpawn()

	for i = 1, count do
		local ply = pool[i]
		ply.PostalRole, ply.PostalSide = "swat", "swat"
		ply:SetNWString("PostalRole", "swat")

		ply:SetTeam(1)
		ply:Spawn()
		ply:Freeze(false)
		ply:SetupTeam(1)

		if basepos then
			if i == 1 then ply:SetPos(basepos) else hg.tpPlayer(basepos, ply, i) end
		end

		EquipSwat(ply, i)
	end

	EmitSound("snd_jack_hmcd_heli2.mp3", vector_origin, 0, CHAN_AUTO, 1, 125, 0, 100)

	net.Start("postal_swat")
		net.WriteUInt(count, 8)
	net.Broadcast()
end

-- ------------------------------------------------------------
--  Игровой цикл (раз в секунду)
-- ------------------------------------------------------------
function MODE:RoundThink()
	if zb.ROUND_STATE ~= 1 then return end

	local now = CurTime()

	if not self.DudeSpawned then
		if self.PrepEndsAt and now >= self.PrepEndsAt then self:SpawnDude() end
		return
	end

	if not self.SwatCalled and self.SwatAt and now >= self.SwatAt then self:CallSwat() end

	ApplyDudeStats(self.Dude)
end

function MODE:ShouldRoundEnd()
	if zb.ROUND_STATE ~= 1 then return false end

	local dude = self.Dude
	if not IsValid(dude) then
		self.Winner, self.EndReason = "bastard", "Чувак вышел из игры"
		return true
	end

	-- пока Чувак в наблюдателях, раунд закончиться не может
	if not self.DudeSpawned then return nil end

	if not dude:Alive() then
		self.Winner = "bastard"
		self.EndReason = self.SwatCalled and "Чувака остановили" or "Чувака убили"
		return true
	end

	if #AliveOf("bastard") == 0 and #AliveOf("swat") == 0 then
		self.Winner, self.EndReason = "dude", "Все ублюдки убиты"
		return true
	end

	-- nil (не false): позволяет системе раундов закончить его по таймеру
	return nil
end

-- ------------------------------------------------------------
--  Конец раунда
-- ------------------------------------------------------------
function MODE:EndRound()
	SendMusic(0)
	self.MusicPhase = nil

	local winner, reason = self.Winner, self.EndReason

	if not winner and zb.ROUND_BEGIN and (zb.ROUND_BEGIN + self.ROUND_TIME) <= CurTime() + 1 then
		winner, reason = "bastard", "Чувак не успел: время вышло"
	end
	reason = reason or "Раунд остановлен"

	local rows = {}
	for _, ply in player.Iterator() do
		if ply.PostalRole and #rows < 120 then
			rows[#rows + 1] = {
				ply = ply, nick = ply:Nick(), role = ply.PostalRole,
				alive = ply:Alive(),
				incap = ply.organism and ply.organism.incapacitated and true or false,
			}
		end
	end

	net.Start("postal_roundend")
		net.WriteString(winner or "none")
		net.WriteString(reason)
		net.WriteUInt(math.Clamp(math.floor(CurTime() - (zb.ROUND_BEGIN or CurTime())), 0, 65535), 16)
		net.WriteUInt(self.SwatCount or 0, 8)
		net.WriteUInt(#rows, 7)
		for _, r in ipairs(rows) do
			net.WriteEntity(r.ply)
			net.WriteString(r.nick)
			net.WriteString(r.role)
			net.WriteBool(r.alive)
			net.WriteBool(r.incap)
		end
	net.Broadcast()

	for _, ply in player.Iterator() do
		if ply:Team() == TEAM_SPECTATOR then continue end

		local won = (winner == "dude" and ply.PostalRole == "dude")
			or (winner == "bastard" and (ply.PostalRole == "bastard" or ply.PostalRole == "swat"))

		if won then ply:GiveExp(math.random(15, 30)) end

		ClearPlayer(ply)
		ply:SetNWBool("PostalIsDude", false)
	end

	SetGlobalEntity("PostalDude", NULL)
	SetGlobalBool("PostalHunt", false)

	self.Dude, self.Assigned, self.RolesReady = nil, nil, false
	self.DudeSpawned, self.SwatCalled = false, false
end

-- ============================================================
--  Команды для проверки (superadmin)
-- ============================================================
local function IsAdmin(ply) return not IsValid(ply) or ply:IsSuperAdmin() end

concommand.Add("postal_skipprep", function(ply)
	if IsAdmin(ply) and MODE.PrepEndsAt then MODE.PrepEndsAt = CurTime() end
end)

concommand.Add("postal_swat", function(ply)
	if IsAdmin(ply) and MODE.DudeSpawned then MODE:CallSwat() end
end)
