local MODE = MODE

MODE.ROUND_TIME  = 600   -- 10 минут: гражданским нужно выжить
MODE.start_time  = 10
MODE.end_time    = 8
MODE.Chance      = 0.05
MODE.ForBigMaps  = false
MODE.OverrideSpawn = true -- команды и спавны раздаём сами

util.AddNetworkString("terakt_start")
util.AddNetworkString("terakt_clear")
util.AddNetworkString("terakt_customer")
util.AddNetworkString("terakt_swat")
util.AddNetworkString("terakt_zone")
util.AddNetworkString("terakt_roundend")

-- ============================================================
--  Снаряжение ролей
--  "класс"  |  { "класс", mags = N }  |  { "класс", ammo = N }
--  mags = запасных обойм, ammo = точное число патронов
-- ============================================================
local LOADOUT = {
	terror_leader = {
		weapons = {
			"weapon_hands_sh", "weapon_bayonet",
			{ "weapon_vpo136", mags = 3 },
			{ "weapon_glock17", mags = 3 },
			"weapon_medkit_sh", "weapon_bigbandage_sh", "weapon_painkillers",
			"weapon_hg_grenade_tpik", "weapon_hg_pipebomb_tpik", "weapon_hg_motiontracker",
		},
		armor = { "ent_armor_vest4", "ent_armor_helmet5" },
	},
	terror_medic = {
		weapons = {
			"weapon_hands_sh", "weapon_kabar",
			{ "weapon_mp5", mags = 3 },
			{ "weapon_m1911", mags = 2 },
			"weapon_medkit_sh", "weapon_bigbandage_sh", "weapon_bandage_sh",
			"weapon_adrenaline", "weapon_painkillers", "weapon_fentanyl",
			"weapon_betablock", "weapon_mannitol", "weapon_bloodbag",
		},
		armor = { "ent_armor_helmet5", "ent_armor_vest7" },
	},
	terror_assault = {
		weapons = {
			"weapon_hands_sh", "weapon_buck200knife",
			{ "weapon_m4a1", mags = 5 },
			"weapon_medkit_sh", "weapon_painkillers", "weapon_betablock",
		},
		armor = { "ent_armor_vest5", "ent_armor_helmet1" },
	},
	terror_pyro = {
		weapons = {
			"weapon_hands_sh", "weapon_slasher_axe",
			"weapon_hg_molotov_tpik", "weapon_traitor_ied", "weapon_hg_smokenade_tpik",
			"weapon_hg_type59_tpik", "weapon_hg_f1_tpik",
			{ "weapon_ags_30_handheld", ammo = 10 },
			"weapon_medkit_sh", "weapon_painkillers", "weapon_bombvest",
		},
		armor = { "ent_armor_vest4", "ent_armor_helmet2" },
	},
	terror_junkie = {
		weapons = {
			"weapon_hands_sh", "weapon_hammer",
			{ "weapon_remington870", mags = 1 },
			{ "weapon_m9beretta", mags = 1 },
			"weapon_bombvest",
			{ "weapon_fury13", effectTime = 15 },
			{ "weapon_fury16", effectTime = 15 },
			"weapon_medkit_sh", "weapon_mannitol", "weapon_fentanyl",
			"weapon_morphine", "weapon_painkillers", "weapon_dr_meth", "weapon_lsd",
		},
		armor = {},
	},

	customer = {
		weapons = { "weapon_hands_sh", "weapon_hg_shuriken", "weapon_medkit_sh", "weapon_hammer", "weapon_hg_smokenade_tpik" },
	},
	human = {
		weapons = { "weapon_hands_sh", "weapon_bigconsumable", "weapon_ducttape" },
	},
	armed = {
		weapons = { "weapon_hands_sh" },
		randomOne = { "weapon_hammer", "weapon_kitchenknife", "weapon_bayonet", "weapon_hg_bottle" },
	},
	strong = {
		weapons = { "weapon_hg_coolhands" },
	},
}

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
		MsgC(Color(255, 80, 80), "[Теракт] не удалось выдать: ", class, "\n")
		return
	end

	if istable(entry) then
		if wep.GetPrimaryAmmoType then
			local atype = wep:GetPrimaryAmmoType()
			if atype and atype >= 0 then
				local amount = entry.ammo
				if not amount and entry.mags then amount = wep:GetMaxClip1() * entry.mags end
				if amount and amount > 0 then ply:GiveAmmo(amount, atype, true) end
			end
		end
		-- в weapon_fury13/16 параметра длительности нет, поле пока просто висит на оружии
		if entry.effectTime then wep.TeraktEffectTime = entry.effectTime end
	end
end

local function Side(ply) return ply.TeraktSide end

local function TerrorsAlive()
	local out = {}
	for _, ply in player.Iterator() do
		if Side(ply) == "terror" and ply:Alive() and not ply:GetNetVar("handcuffed", false) then
			out[#out + 1] = ply
		end
	end
	return out
end

local function CivsAlive()
	local out = {}
	for _, ply in player.Iterator() do
		if Side(ply) == "civ" and ply:Alive() and not (ply.organism and ply.organism.incapacitated) then
			out[#out + 1] = ply
		end
	end
	return out
end

local function ClearPlayer(ply)
	ply.TeraktRole = nil
	ply.TeraktSide = nil
	ply.MeleeDamageMul = nil
	ply:SetNWString("TeraktRole", "")
	ply:SetNWString("TeraktSide", "")
end

-- ============================================================
--  Основные хуки режима
-- ============================================================
function MODE:CanLaunch()
	return #zb:CheckPlaying() >= self.MinPlayers
end

function MODE:GetTeamSpawn()
	return zb.TranslatePointsToVectors(zb.GetMapPoints("TERAKT_T")),
		zb.TranslatePointsToVectors(zb.GetMapPoints("TERAKT_CIV"))
end

function MODE.GuiltCheck(Attacker, Victim, add, harm, amt)
	-- Заказчик убивает без потери кармы
	if IsValid(Attacker) and Attacker.TeraktRole == "customer" then return 0, false end
	return 1, true
end

function MODE:Intermission()
	game.CleanUpMap()

	for _, ply in player.Iterator() do ClearPlayer(ply) end

	self.Customer, self.ZonePos = nil, nil
	self.SwatCalled, self.Extracted, self.Winner = false, false, nil

	net.Start("terakt_clear")
	net.Broadcast()
end

function MODE:CheckAlivePlayers()
	return { [0] = TerrorsAlive(), [1] = CivsAlive() }
end

function MODE:GiveEquipment() end
function MODE:CanSpawn() end

-- ------------------------------------------------------------
--  Выдача роли
-- ------------------------------------------------------------
local function SetupRole(ply, roleId)
	local role = MODE.Roles[roleId]
	local loadout = LOADOUT[roleId]
	local isTerror = role.side == "terror"
	local teamId = isTerror and 0 or 1

	ClearPlayer(ply)
	ply.TeraktRole = roleId
	ply.TeraktSide = role.side
	ply:SetNWString("TeraktRole", roleId)
	ply:SetNWString("TeraktSide", role.side)

	ApplyAppearance(ply, nil, nil, nil, true)
	ply:SetTeam(teamId)
	ply:Spawn()
	ply:Freeze(false)
	ply:SetupTeam(teamId)
	if isTerror then ply:SetPlayerClass("terrorist") end

	ply:SetSuppressPickupNotices(true)
	ply.noSound = true

	for _, entry in ipairs(loadout.weapons) do GiveEntry(ply, entry) end
	if loadout.randomOne then GiveEntry(ply, loadout.randomOne[math.random(#loadout.randomOne)]) end
	if loadout.armor and #loadout.armor > 0 then hg.AddArmor(ply, loadout.armor) end

	if roleId == "strong" then ply.MeleeDamageMul = MODE.StrongDamage end

	local hands = ply:GetWeapon("weapon_hands_sh")
	if not IsValid(hands) then hands = ply:GetWeapon("weapon_hg_coolhands") end
	if IsValid(hands) then ply:SetActiveWeapon(hands) end

	timer.Simple(0.5, function()
		if not IsValid(ply) then return end
		ply.noSound = false
		ply:SetSuppressPickupNotices(false)
	end)

	zb.GiveRole(ply, role.name, role.color)
	ply:ChatPrint("[Теракт] " .. role.name .. ": " .. role.objective)
end

function MODE:RoundStart()
	self.Customer, self.ZonePos = nil, nil
	self.SwatCalled, self.Extracted, self.Winner = false, false, nil

	local players = {}
	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR then players[#players + 1] = ply end
	end
	shuffle(players)

	local n = #players
	local terrorCount = math.Clamp(math.floor(n / self.PlayersPerTerror), 1, self.MaxTerrors)
	terrorCount = math.min(terrorCount, math.max(n - 1, 1))

	-- шанс "Вооружённого": мало игроков 70%, много 25%
	local armedChance = Lerp(math.Clamp((n - 4) / 16, 0, 1), 0.7, 0.25)

	local terrors = {}
	for i, ply in ipairs(players) do
		local roleId
		if i <= terrorCount then
			roleId = self.TerrorOrder[i]
		elseif i == terrorCount + 1 then
			roleId = "customer"
		elseif i == terrorCount + 2 and n >= 6 then
			roleId = "strong"
		elseif math.random() < armedChance then
			roleId = "armed"
		else
			roleId = "human"
		end

		SetupRole(ply, roleId)

		if roleId == "customer" then self.Customer = ply end
		if self.Roles[roleId].side == "terror" then terrors[#terrors + 1] = ply end
	end

	self.SwatAt = CurTime() + self.SwatDelay

	net.Start("terakt_start")
		net.WriteFloat(self.SwatAt)
		net.WriteFloat(CurTime() + self.ROUND_TIME)
	net.Broadcast()

	-- террористам показываем заказчика (имя и модель)
	local customer = self.Customer
	if IsValid(customer) and #terrors > 0 then
		timer.Simple(1, function()
			if not IsValid(customer) then return end
			local name = (customer.CurAppearance and customer.CurAppearance.AName) or customer:Nick()
			net.Start("terakt_customer")
				net.WriteString(name)
				net.WriteString(customer:GetModel())
			net.Send(terrors)
		end)
	end
end

-- ------------------------------------------------------------
--  SWAT
-- ------------------------------------------------------------
local function SwatCount(alive, pool)
	local n
	if alive <= 1 then
		n = pool                      -- остался один: весь сервер на штурм
	elseif alive <= 4 then
		n = math.ceil(pool * 0.85)    -- почти весь сервер
	elseif alive <= 7 then
		n = math.ceil(pool * 0.5)     -- 5-7: половина (решение по умолчанию)
	else
		n = math.random(2, 3)         -- больше 7: 2-3 бойца
	end
	return math.Clamp(n, 0, pool)
end

local function PickZone(customer)
	local pts = zb.TranslatePointsToVectors(zb.GetMapPoints("TERAKT_ZONE"))
	if pts and #pts > 0 then return table.Random(pts) end

	-- запасной вариант: самая дальняя от заказчика точка RandomSpawns
	local spawns = zb.TranslatePointsToVectors(zb.GetMapPoints("RandomSpawns"))
	if not spawns or #spawns == 0 then return nil end
	local from, best, bestDist = CharPos(customer), nil, -1
	for _, pos in ipairs(spawns) do
		local d = pos:DistToSqr(from)
		if d > bestDist then best, bestDist = pos, d end
	end
	return best
end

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

	-- в SWAT идут погибшие игроки (мёртвые террористы не идут)
	local pool = {}
	for _, ply in player.Iterator() do
		if ply:Alive() or ply:Team() == TEAM_SPECTATOR then continue end
		if Side(ply) == "terror" then continue end
		if (ply.afkTime2 or 0) > 60 then continue end
		pool[#pool + 1] = ply
	end
	shuffle(pool)

	local count = SwatCount(#TerrorsAlive() + #CivsAlive(), #pool)

	local pts = zb.TranslatePointsToVectors(zb.GetMapPoints("TERAKT_SWAT"))
	local basepos = (pts and #pts > 0) and table.Random(pts) or zb:GetRandomSpawn()

	for i = 1, count do
		local ply = pool[i]
		ClearPlayer(ply)
		ply.TeraktRole = "swat"
		ply.TeraktSide = "swat"
		ply:SetNWString("TeraktRole", "swat")
		ply:SetNWString("TeraktSide", "swat")

		ply:SetTeam(1)
		ply:Spawn()
		ply:Freeze(false)
		ply:SetupTeam(1)

		if basepos then
			if i == 1 then ply:SetPos(basepos) else hg.tpPlayer(basepos, ply, i) end
		end

		EquipSwat(ply, i)
	end

	PrintMessage(HUD_PRINTTALK, "[Теракт] Приехал SWAT! (" .. count .. ")")
	EmitSound("snd_jack_hmcd_heli2.mp3", vector_origin, 0, CHAN_AUTO, 1, 125, 0, 100)

	net.Start("terakt_swat")
	net.Broadcast()

	-- точка эвакуации появляется только теперь и только если заказчик жив
	local customer = self.Customer
	if IsValid(customer) and customer:Alive() then
		self.ZonePos = PickZone(customer)

		if self.ZonePos then
			local terrors = TerrorsAlive()
			if #terrors > 0 then
				net.Start("terakt_zone")
					net.WriteBool(true)
					net.WriteVector(self.ZonePos)
				net.Send(terrors)
			end
		else
			MsgC(Color(255, 80, 80), "[Теракт] нет точек TERAKT_ZONE и RandomSpawns, эвакуации не будет\n")
		end
	end
end

-- ------------------------------------------------------------
--  Игровой цикл (раз в секунду)
-- ------------------------------------------------------------
function MODE:RoundThink()
	if zb.ROUND_STATE ~= 1 then return end

	if not self.SwatCalled and self.SwatAt and CurTime() >= self.SwatAt then
		self:CallSwat()
	end

	if self.ZonePos then
		local customer = self.Customer

		if not (IsValid(customer) and customer:Alive()) then
			-- заказчик погиб: эвакуации больше нет
			self.ZonePos = nil
			local terrors = TerrorsAlive()
			if #terrors > 0 then
				net.Start("terakt_zone")
					net.WriteBool(false)
				net.Send(terrors)
			end
			return
		end

		-- заказчик (или его тело) в зоне и рядом хотя бы один живой террорист
		local r2 = self.ZoneRadius * self.ZoneRadius
		if CharPos(customer):DistToSqr(self.ZonePos) <= r2 then
			for _, terror in ipairs(TerrorsAlive()) do
				if CharPos(terror):DistToSqr(self.ZonePos) <= r2 then
					self.Extracted = true
					break
				end
			end
		end
	end
end

function MODE:ShouldRoundEnd()
	if zb.ROUND_STATE ~= 1 then return false end

	if self.Extracted then
		self.Winner = "terror"
		return true
	end

	if #TerrorsAlive() == 0 then
		self.Winner = self.SwatCalled and "swat" or "civ"
		return true
	end

	if #CivsAlive() == 0 then
		self.Winner = "terror"
		return true
	end

	-- nil (не false): позволяет системе раундов закончить его по таймеру
	return nil
end

-- ------------------------------------------------------------
--  Силач: выбивание дверей одним пинком
--  Перед ударом ногой ставим двери перед ним 1 HP, штатный код ломает её сам
-- ------------------------------------------------------------
function MODE:PlayerCanLegAttack(ply)
	if not IsValid(ply) or ply.TeraktRole ~= "strong" then return end

	local tr = util.TraceLine({
		start = ply:EyePos(),
		endpos = ply:EyePos() + ply:GetAimVector() * 110,
		filter = ply,
	})

	if IsValid(tr.Entity) and hgIsDoor(tr.Entity) then tr.Entity.HP = 1 end
end

-- ------------------------------------------------------------
--  Конец раунда
-- ------------------------------------------------------------
function MODE:EndRound()
	local winner = self.Winner

	if not winner and zb.ROUND_BEGIN and (zb.ROUND_BEGIN + self.ROUND_TIME) <= CurTime() then
		winner = "civ" -- время вышло, террористы не победили
	end

	net.Start("terakt_roundend")
		net.WriteString(winner or "none")
	net.Broadcast()

	for _, ply in player.Iterator() do
		if ply:Team() == TEAM_SPECTATOR then continue end

		local side = Side(ply)
		local won = (winner == "terror" and side == "terror")
			or ((winner == "civ" or winner == "swat") and (side == "civ" or side == "swat"))

		if won then ply:GiveExp(math.random(15, 30)) end
		ClearPlayer(ply)
	end

	self.Customer, self.ZonePos = nil, nil
	self.SwatCalled, self.Extracted = false, false
end
