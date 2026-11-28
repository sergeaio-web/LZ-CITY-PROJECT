-- ============================================================
--  LZ-CITY :: розовые режимы - серверная часть
--  смена карты, "один раз", возврат на прошлую карту
-- ============================================================
zb = zb or {}

local PENDING_FILE = "zbattle/mapmode_pending.json"

local cv_return = CreateConVar("zb_mapmode_return", "1", FCVAR_ARCHIVE,
	"1 = после розового режима вернуться на прошлую карту")

file.CreateDir("zbattle")

local function CountPoints(map, group)
	local raw = file.Read("zbattle/mappoints/" .. map .. "/" .. group .. ".json", "DATA")
	local t = raw and util.JSONToTable(raw)
	return istable(t) and #t or 0
end

-- данные для F6: тип режима и состояние розового режима
function zb.GetModeExtra(mode)
	local ok, can = pcall(function() return mode:CanLaunch() end)
	can = ok and can

	if not mode.MapMode then
		return { mtype = can and "green" or "red" }
	end

	local map = mode.MapMode.map
	return {
		mtype = "pink",
		map = map,
		maphere = (game.GetMap() == map),
		mapexists = file.Exists("maps/" .. map .. ".bsp", "GAME"),
		pts_players = CountPoints(map, zb.MapModePoints.players),
		pts_monster = CountPoints(map, zb.MapModePoints.monster),
	}
end

local function ResetForce()
	local cv = GetConVar("zb_forcemode")
	if cv and cv:GetString() ~= "random" then cv:SetString("random") end
	if zb.SyncForceModeToAdmins then zb.SyncForceModeToAdmins() end
end

-- ============================================================
--  Смена карты перед розовым раундом
-- ============================================================
function zb.BeginMapMode(key, mode)
	if zb.MapModeChanging then return end

	local target = mode.MapMode.map

	if not file.Exists("maps/" .. target .. ".bsp", "GAME") then
		PrintMessage(HUD_PRINTTALK, "[Розовый режим] Карта " .. target .. " не установлена на сервере. Режим отменён.")
		zb.nextround = zb.CROUND or "hmcd"
		ResetForce()
		return
	end

	zb.MapModeChanging = true

	file.Write(PENDING_FILE, util.TableToJSON({
		mode = key,
		map = target,
		from = game.GetMap(),
		time = os.time(),
	}))

	-- этот раунд просто повторится, пока идёт смена карты
	zb.nextround = zb.CROUND or "hmcd"

	PrintMessage(HUD_PRINTTALK, "[Розовый режим] «" .. (mode.PrintName or key) .. "»: смена карты на " .. target .. " через 3 секунды...")

	timer.Simple(3, function()
		RunConsoleCommand("changelevel", target)
	end)
end

-- перед стартом следующего раунда: если дальше розовый режим не на своей карте - меняем карту
hook.Add("ZB_PreRoundStart", "zb_mapmode_switch", function()
	local nxt = zb.nextround
	if not nxt then return end

	local name = zb.GetMode and zb:GetMode(nxt) or nxt
	local mode = name and zb.modes[name]
	if not (mode and mode.MapMode) then return end
	if game.GetMap() == mode.MapMode.map then return end

	zb.BeginMapMode(nxt, mode)
end)

-- ============================================================
--  Новая карта: если ждали розовый режим - ставим его первым раундом (один раз)
-- ============================================================
hook.Add("InitPostEntity", "zb_mapmode_pending", function()
	if not file.Exists(PENDING_FILE, "DATA") then return end

	local data = util.JSONToTable(file.Read(PENDING_FILE, "DATA") or "")
	file.Delete(PENDING_FILE) -- один раз

	if not istable(data) or data.map ~= game.GetMap() then return end
	if os.time() - (data.time or 0) > 600 then return end

	local name = zb.GetMode and zb:GetMode(data.mode) or data.mode
	if not (name and zb.modes[name]) then return end

	zb.CROUND = data.mode
	zb.CROUND_MAIN = nil
	zb.MapModeReturn = (data.from and data.from ~= data.map) and data.from or nil

	print("[LZ-CITY] Розовый режим '" .. data.mode .. "' запущен на " .. data.map .. ", вернёмся на " .. tostring(zb.MapModeReturn))
end)

-- ============================================================
--  Конец розового раунда: возвращаемся на прошлую карту
-- ============================================================
hook.Add("ZB_EndRound", "zb_mapmode_return", function()
	local cur = CurrentRound()
	if not (cur and cur.MapMode) then return end

	local from = zb.MapModeReturn
	if not from or not cv_return:GetBool() then return end
	if not file.Exists("maps/" .. from .. ".bsp", "GAME") then return end

	zb.MapModeReturn = nil

	local delay = math.max((cur.end_time or 8) - 1, 2)
	PrintMessage(HUD_PRINTTALK, "[Розовый режим] Возвращаемся на " .. from .. "...")
	timer.Simple(delay, function() RunConsoleCommand("changelevel", from) end)
end)
