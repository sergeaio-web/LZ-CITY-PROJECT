-- ============================================================
--  Музыка режима «Чувак»
--
--  * вступление - на объявлении раунда (экран роли). Если файла
--    sound/lmz/postal/intro.mp3 нет, вступлением служит трек раунда
--    и играет дальше без перезапуска
--  * трек раунда (Blood Path) - играет весь раунд; когда доиграл,
--    плавно повторяется поверх самого себя
--  * bloodBATH - у тех, кто не Чувак, когда Чувак в 5-10 метрах:
--    плавно нарастает, музыка раунда при этом приглушается
--
--  Фазы присылает сервер: 1 объявление, 2 охота, 0 стоп.
--  Консоль игрока: postal_music 0/1, postal_music_volume 0..1
-- ============================================================
local MODE = MODE

local TRACK_INTRO = "sound/lmz/postal/intro.mp3"
local TRACK_ROUND = "sound/lmz/postal/blood_path.mp3"
local TRACK_BLOOD = "sound/lmz/postal/bloodbath.mp3"

-- относительная громкость (Blood Path записан очень громко, bloodBATH тише)
local VOLUME = { intro = 0.5, round = 0.5, blood = 1.0 }

local CROSSFADE = 3     -- секунд: вступление -> раунд, повтор трека раунда
local STOP_FADE = 2.5   -- секунд: затухание в конце раунда
local DUCK      = 0.8   -- насколько приглушается музыка раунда при приближении Чувака
local BLOOD_IN  = 0.8   -- скорость нарастания bloodBATH (доля в секунду)
local BLOOD_OUT = 0.35  -- скорость затухания bloodBATH

local cvEnabled = CreateClientConVar("postal_music", "1", true, false, "Музыка режима Чувак", 0, 1)
local cvVolume  = CreateClientConVar("postal_music_volume", "1", true, false, "Громкость музыки режима Чувак", 0, 1)
local cvGame    = GetConVar("snd_musicvolume") -- ползунок музыки из настроек игры

local voices  = {}
local session = 0
local active  = false -- музыка режима сейчас должна играть

local blood = { chan = nil, loading = false, level = 0 }

-- ============================================================
--  Основные дорожки
-- ============================================================
local function Curve(t, curve)
	t = math.Clamp(t, 0, 1)
	if curve == "linear" then return t end
	return math.sin(t * math.pi / 2)
end

local function SetFade(v, target, duration, curve)
	v.fromLevel = v.level
	v.toLevel   = target
	v.fadeStart = CurTime()
	v.fadeDur   = math.max(duration, 0.01)
	v.curve     = curve or v.curve or "power"
end

local function RemoveVoice(v)
	if IsValid(v.chan) then v.chan:Stop() end
	v.dead = true
end

local function FadeOutAll(duration)
	for _, v in ipairs(voices) do
		if not v.dead then SetFade(v, 0, duration) end
	end
end

local function HasKey(key)
	for _, v in ipairs(voices) do
		if v.key == key and not v.dead and v.toLevel > 0 then return true end
	end
	return false
end

local function TrackPath(key)
	if key == "intro" then
		return file.Exists(TRACK_INTRO, "GAME") and TRACK_INTRO or TRACK_ROUND
	end
	return TRACK_ROUND
end

local StartVoice

local function Crossfade(from, key, duration)
	if from.nextStarted then return end
	from.nextStarted = true

	SetFade(from, 0, duration, "power")
	StartVoice(key, duration, "power")
end

StartVoice = function(key, fadeIn, curve)
	local mySession = session

	sound.PlayFile(TrackPath(key), "noplay noblock", function(chan, errCode, errStr)
		if mySession ~= session then
			if IsValid(chan) then chan:Stop() end
			return
		end

		if not IsValid(chan) then
			MsgC(Color(255, 80, 80), "[Чувак] не загрузился трек ", TrackPath(key), " (файл на клиенте: ",
				file.Exists(TrackPath(key), "GAME") and "есть" or "НЕТ", "): ", tostring(errStr), "\n")
			return
		end

		chan:SetVolume(0)
		chan:Play()
		MsgC(Color(120, 220, 120), "[Чувак] играет: ", TrackPath(key), " (", math.floor(chan:GetLength()), " с)\n")

		table.insert(voices, {
			key = key, chan = chan, length = chan:GetLength(),
			level = 0, fromLevel = 0, toLevel = 1,
			fadeStart = CurTime(), fadeDur = math.max(fadeIn or 0.5, 0.01),
			curve = curve or "power",
		})
	end)
end

local function StopAll(fade)
	session = session + 1
	FadeOutAll(fade or 0)

	if (fade or 0) <= 0 then
		for _, v in ipairs(voices) do RemoveVoice(v) end
		if IsValid(blood.chan) then blood.chan:Stop() end
		blood.chan, blood.loading, blood.level = nil, false, 0
	end
end

local function Begin(phase)
	if not cvEnabled:GetBool() then return end

	if phase == 1 then
		-- объявление раунда: чистый старт
		StopAll(0)
		session = session + 1
		active = true
		StartVoice("intro", 0.8)

	elseif phase == 2 then
		session = session + 1
		active = true

		if HasKey("intro") and file.Exists(TRACK_INTRO, "GAME") then
			-- настоящее вступление: плавно переходим в трек раунда
			FadeOutAll(CROSSFADE)
			StartVoice("round", CROSSFADE)
		elseif #voices == 0 then
			-- зашёл посреди раунда: музыка раунда плавно входит
			StartVoice("round", 1.5)
		end
		-- иначе трек раунда уже играет, ничего не трогаем
	end
end

net.Receive("postal_music", function()
	local phase = net.ReadUInt(2)
	MsgC(Color(150, 200, 255), "[Чувак] музыка: получена фаза ", phase, "\n")

	if cvGame and cvGame:GetFloat() <= 0 then
		MsgC(Color(255, 200, 80), "[Чувак] громкость музыки в настройках игры (snd_musicvolume) равна 0, ничего не будет слышно\n")
	end

	if phase == 0 then
		active = false
		StopAll(STOP_FADE)
	else
		Begin(phase)
	end
end)

-- ============================================================
--  bloodBATH: близость Чувака
-- ============================================================
local function ProximityTarget()
	if not (active and cvEnabled:GetBool()) then return 0 end
	if not GetGlobalBool("PostalHunt", false) then return 0 end

	local lply = LocalPlayer()
	if not IsValid(lply) or lply:GetNWBool("PostalIsDude", false) then return 0 end

	local dude = GetGlobalEntity("PostalDude")
	if not (IsValid(dude) and dude:Alive()) then return 0 end

	local char = hg and hg.GetCurrentCharacter and hg.GetCurrentCharacter(dude)
	local pos = IsValid(char) and char:GetPos() or dude:GetPos()
	local d = EyePos():Distance(pos)

	local near, far = MODE.NearDist or 262, MODE.FarDist or 525
	if d >= far then return 0 end
	if d <= near then return 1 end

	local t = 1 - (d - near) / (far - near)
	return t * t * (3 - 2 * t) -- плавная кривая
end

local function StartBlood()
	if blood.chan or blood.loading then return end
	blood.loading = true

	local mySession = session
	sound.PlayFile(TRACK_BLOOD, "noplay noblock", function(chan, errCode, errStr)
		blood.loading = false

		if mySession ~= session or not active then
			if IsValid(chan) then chan:Stop() end
			return
		end

		if not IsValid(chan) then
			MsgC(Color(255, 80, 80), "[Чувак] не загрузился bloodBATH: ", tostring(errStr), "\n")
			return
		end

		chan:SetVolume(0)
		chan:EnableLooping(true)
		chan:Play()
		blood.chan = chan
	end)
end

-- ============================================================
--  Обновление громкости и переходов
-- ============================================================
hook.Add("Think", "Postal_Music", function()
	if #voices == 0 and not blood.chan and blood.level <= 0 then
		-- проверяем, не пора ли запускать bloodBATH
		if ProximityTarget() <= 0.02 then return end
	end

	local now = CurTime()
	local master = cvVolume:GetFloat() * (cvGame and cvGame:GetFloat() or 1)
	if not cvEnabled:GetBool() then master = 0 end

	-- слой bloodBATH
	local target = ProximityTarget()
	blood.level = math.Approach(blood.level, target, FrameTime() * (target > blood.level and BLOOD_IN or BLOOD_OUT))

	if blood.level > 0.02 then StartBlood() end

	if IsValid(blood.chan) then
		blood.chan:SetVolume(blood.level * VOLUME.blood * master)

		if blood.chan:GetState() == GMOD_CHANNEL_STOPPED and blood.level > 0 then
			blood.chan:SetTime(0)
			blood.chan:Play() -- страховка, если зацикливание не сработало
		end

		if blood.level <= 0.005 and target <= 0 then
			blood.chan:Stop()
			blood.chan = nil
		end
	end

	local duck = 1 - DUCK * blood.level

	-- основные дорожки
	for i = #voices, 1, -1 do
		local v = voices[i]

		if v.dead or not IsValid(v.chan) then
			table.remove(voices, i)
		else
			local t = (now - v.fadeStart) / v.fadeDur
			local k = Curve(t, v.curve)
			if v.toLevel < v.fromLevel then k = 1 - Curve(1 - t, v.curve) end
			v.level = Lerp(k, v.fromLevel, v.toLevel)
			v.chan:SetVolume(v.level * (VOLUME[v.key] or 1) * master * duck)

			if v.toLevel <= 0 and t >= 1 then
				RemoveVoice(v)
				table.remove(voices, i)
			else
				local remaining = v.length - v.chan:GetTime()

				-- трек раунда доигрывает: плавно перетекает в свой же повтор
				if v.key == "round" and v.toLevel > 0 and not v.nextStarted and v.length > 0 and remaining <= CROSSFADE then
					Crossfade(v, "round", CROSSFADE)
				end

				if v.length > 0 and remaining <= 0.05 and v.chan:GetState() ~= GMOD_CHANNEL_PLAYING then
					RemoveVoice(v)
					table.remove(voices, i)
				end
			end
		end
	end
end)

hook.Add("ShutDown", "Postal_MusicShutdown", function()
	for _, v in ipairs(voices) do RemoveVoice(v) end
	if IsValid(blood.chan) then blood.chan:Stop() end
end)

-- ============================================================
--  Проверка музыки: postal_music_test в консоли
--  Показывает настройки, есть ли файлы на клиенте, и играет трек раунда 10 секунд
-- ============================================================
concommand.Add("postal_music_test", function()
	local function Check(path)
		print("  " .. path .. ": " .. (file.Exists(path, "GAME") and "есть" or "НЕТ НА КЛИЕНТЕ"))
	end

	print("[Чувак] музыка включена (postal_music): " .. tostring(cvEnabled:GetBool()))
	print("[Чувак] postal_music_volume: " .. cvVolume:GetFloat() .. ", snd_musicvolume: " .. tostring(cvGame and cvGame:GetFloat()))
	Check(TRACK_ROUND)
	Check(TRACK_BLOOD)
	Check(TRACK_INTRO)

	active = true
	StopAll(0)
	session = session + 1
	StartVoice("round", 0.5)

	timer.Simple(10, function()
		active = false
		StopAll(2)
	end)
end)
