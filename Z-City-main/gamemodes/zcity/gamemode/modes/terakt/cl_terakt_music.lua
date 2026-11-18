-- ============================================================
--  Музыка режима «Теракт» с плавными переходами
--
--  1) вступление  - пока показывают роль (вместо звука Homicide)
--  2) трек раунда - начинается со стартом раунда, вступление плавно уходит
--  3) финальный   - включается, когда трек раунда закончился, и повторяется
--                   до конца раунда (каждый повтор тоже плавно перетекает)
--
--  Фазы присылает сервер (net "terakt_music"): 1 вступление, 2 раунд, 0 стоп.
--  Консоль игрока: terakt_music 0/1 (вкл/выкл), terakt_music_volume 0..1
-- ============================================================
local MODE = MODE

-- Файлы лежат в sound/lmz/ (как остальная музыка проекта)
local TRACKS = {
	intro = "sound/lmz/terakt_intro.mp3",
	round = "sound/lmz/terakt_round.mp3",
	after = "sound/lmz/terakt_siren.mp3",
}

-- Относительная громкость треков (трек раунда записан заметно громче сирены)
local TRACK_VOLUME = { intro = 0.6, round = 0.6, after = 0.85 }

local CROSSFADE      = 3   -- секунд: вступление -> раунд, раунд -> финальный
local LOOP_CROSSFADE = 2   -- секунд: повтор финального трека поверх самого себя
local STOP_FADE      = 2.5 -- секунд: затухание в конце раунда

local cvEnabled = CreateClientConVar("terakt_music", "1", true, false, "Музыка режима Теракт", 0, 1)
local cvVolume  = CreateClientConVar("terakt_music_volume", "1", true, false, "Громкость музыки режима Теракт", 0, 1)
local cvGameMusic = GetConVar("snd_musicvolume") -- ползунок музыки из настроек игры

local voices = {}   -- играющие дорожки
local session = 0   -- номер "сеанса": позволяет игнорировать запоздавшие загрузки

-- ============================================================
--  Дорожка
-- ============================================================
-- Громкость от 0 до 1 по кривой. "power" - равная мощность (для разных треков),
-- "linear" - сумма не проседает (для повтора одного и того же трека).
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

local function FadeOutAll(duration, exceptVoice)
	for _, v in ipairs(voices) do
		if v ~= exceptVoice and not v.dead then SetFade(v, 0, duration) end
	end
end

local StartVoice

-- Запускает следующую дорожку того же сеанса и перетекает в неё
local function Crossfade(from, key, duration, curve)
	if from.nextStarted then return end
	from.nextStarted = true

	SetFade(from, 0, duration, curve)
	StartVoice(key, duration, curve)
end

StartVoice = function(key, fadeIn, curve)
	local mySession = session

	sound.PlayFile(TRACKS[key], "noplay noblock", function(chan, errCode, errStr)
		if mySession ~= session then
			if IsValid(chan) then chan:Stop() end
			return
		end

		if not IsValid(chan) then
			MsgC(Color(255, 80, 80), "[Теракт] не загрузился трек ", TRACKS[key], ": ", tostring(errStr), "\n")
			return
		end

		chan:SetVolume(0)
		chan:Play()

		local v = {
			key = key, chan = chan, length = chan:GetLength(),
			level = 0, fromLevel = 0, toLevel = 1,
			fadeStart = CurTime(), fadeDur = math.max(fadeIn or 0.5, 0.01),
			curve = curve or "power",
		}
		table.insert(voices, v)
	end)
end

-- ============================================================
--  Управление
-- ============================================================
local function StopAll(fade)
	session = session + 1
	FadeOutAll(fade or 0)
	if (fade or 0) <= 0 then
		for _, v in ipairs(voices) do RemoveVoice(v) end
	end
end

local function Begin(phase)
	if not cvEnabled:GetBool() then return end

	if phase == 1 then
		-- вступление: чистый старт нового раунда
		StopAll(0)
		session = session + 1
		StartVoice("intro", 0.8)

	elseif phase == 2 then
		-- раунд начался: вступление плавно уходит, трек раунда плавно входит
		session = session + 1
		FadeOutAll(CROSSFADE)
		StartVoice("round", CROSSFADE)
	end
end

net.Receive("terakt_music", function()
	local phase = net.ReadUInt(2)

	if phase == 0 then
		StopAll(STOP_FADE)
	else
		Begin(phase)
	end
end)

-- ============================================================
--  Обновление громкости и автоматические переходы
-- ============================================================
hook.Add("Think", "Terakt_Music", function()
	if #voices == 0 then return end

	local now = CurTime()
	local master = cvVolume:GetFloat() * (cvGameMusic and cvGameMusic:GetFloat() or 1)
	if not cvEnabled:GetBool() then master = 0 end

	for i = #voices, 1, -1 do
		local v = voices[i]

		if v.dead or not IsValid(v.chan) then
			table.remove(voices, i)
		else
			-- громкость
			local t = (now - v.fadeStart) / v.fadeDur
			local k = Curve(t, v.curve)
			if v.toLevel < v.fromLevel then k = 1 - Curve(1 - t, v.curve) end
			v.level = Lerp(k, v.fromLevel, v.toLevel)
			v.chan:SetVolume(v.level * (TRACK_VOLUME[v.key] or 1) * master)

			-- затухла полностью: убираем
			if v.toLevel <= 0 and t >= 1 then
				RemoveVoice(v)
				table.remove(voices, i)
			else
				-- переходы по концу трека
				local remaining = v.length - v.chan:GetTime()

				if v.toLevel > 0 and not v.nextStarted and v.length > 0 then
					if v.key == "round" and remaining <= CROSSFADE then
						-- трек раунда заканчивается: плавно переходим в финальный
						Crossfade(v, "after", CROSSFADE, "power")

					elseif v.key == "after" and remaining <= LOOP_CROSSFADE then
						-- финальный трек повторяется поверх себя, без провала громкости
						Crossfade(v, "after", LOOP_CROSSFADE, "linear")
					end
				end

				-- трек доиграл до конца сам
				if v.length > 0 and remaining <= 0.05 and v.chan:GetState() ~= GMOD_CHANNEL_PLAYING then
					RemoveVoice(v)
					table.remove(voices, i)
				end
			end
		end
	end
end)

-- на всякий случай глушим при выходе игрока из режима/смене карты
hook.Add("ShutDown", "Terakt_MusicShutdown", function()
	for _, v in ipairs(voices) do RemoveVoice(v) end
end)
