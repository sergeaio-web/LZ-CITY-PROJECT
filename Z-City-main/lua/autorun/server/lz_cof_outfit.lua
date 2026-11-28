-- ============================================================
--  Одежда COF (Cry of Fear): худи, джинсы, обувь, перчатки, сумка
--
--  Положи файл сюда:  lua/autorun/lz_cof_outfit.lua
--
--  Не использует таблицы Z-City (hg.Appearance, hg.Accessories), поэтому
--  мод внешности и другие моды одежды на неё не влияют. Все пять вещей
--  можно носить одновременно.
--
--  Команды игрока (консоль):
--     lz_cof all                 надеть всё
--     lz_cof hoodie jeans        надеть выбранное (hoodie jeans shoes gloves bag)
--     lz_cof none                снять всё
--     lz_cof                     показать, что надето
--  Выбор запоминается по SteamID.
--
--  Для режимов (сервер):  LZCOF.Set(ply, { "hoodie", "jeans" })
-- ============================================================
AddCSLuaFile()

LZCOF = LZCOF or {}

LZCOF.Items = {
	hoodie = "models/zcity/clothes/cry_of_fear/hoodie.mdl",
	jeans  = "models/zcity/clothes/cry_of_fear/jeans.mdl",
	shoes  = "models/zcity/clothes/cry_of_fear/shoes.mdl",
	gloves = "models/zcity/clothes/cry_of_fear/gloves.mdl",
	bag    = "models/zcity/clothes/cry_of_fear/bag.mdl",
}
LZCOF.Order = { "hoodie", "jeans", "shoes", "gloves", "bag" }

local NW = "LZCOF"

-- "hoodie,jeans" -> { "hoodie", "jeans" } (только существующие вещи, без повторов)
local function Parse(str)
	local out, seen = {}, {}
	for word in string.gmatch(string.lower(str or ""), "[%a_]+") do
		if LZCOF.Items[word] and not seen[word] then
			seen[word] = true
			out[#out + 1] = word
		end
	end
	return out
end

-- ============================================================
--  Сервер
-- ============================================================
if SERVER then
	-- файлы для скачивания клиентами (если есть на сервере)
	for _, path in pairs(LZCOF.Items) do
		local base = string.StripExtension(path)
		for _, ext in ipairs({ ".mdl", ".vvd", ".dx80.vtx", ".dx90.vtx" }) do
			if file.Exists(base .. ext, "GAME") then resource.AddFile(base .. ext) end
		end
	end
	for _, name in ipairs({ "bag", "glove_256", "hoodie_grey", "jeans", "shoe_cut" }) do
		for _, ext in ipairs({ ".vmt", ".vtf" }) do
			local path = "materials/models/zcity/clothes/cry_of_fear/" .. name .. ext
			if file.Exists(path, "GAME") then resource.AddFile(path) end
		end
	end

	-- для режимов: надеть список вещей на игрока (без сохранения)
	function LZCOF.Set(ply, list)
		if not IsValid(ply) then return end
		ply:SetNWString(NW, table.concat(Parse(table.concat(list or {}, ",")), ","))
	end

	-- сохранённый выбор загружаем при входе
	hook.Add("PlayerInitialSpawn", "LZCOF_Load", function(ply)
		timer.Simple(2, function()
			if IsValid(ply) then ply:SetNWString(NW, table.concat(Parse(ply:GetPData("lz_cof_outfit", "")), ",")) end
		end)
	end)

	concommand.Add("lz_cof", function(ply, cmd, args)
		if not IsValid(ply) then return end

		local first = args[1] and string.lower(args[1])

		if first then
			local list
			if first == "all" then
				list = table.Copy(LZCOF.Order)
			elseif first == "none" or first == "off" then
				list = {}
			else
				list = Parse(table.concat(args, ","))
			end

			ply:SetNWString(NW, table.concat(list, ","))
			ply:SetPData("lz_cof_outfit", table.concat(list, ","))
		end

		local now = Parse(ply:GetNWString(NW, ""))
		ply:PrintMessage(HUD_PRINTCONSOLE, "[COF] надето: " .. ((#now > 0) and table.concat(now, ", ") or "ничего")
			.. "  (доступно: " .. table.concat(LZCOF.Order, ", ") .. ")\n")
	end)
end

-- ============================================================
--  Клиент: рисуем вещи как bonemerge-модели на теле игрока
--  (на ragdoll, если Z-City превратил игрока в ragdoll)
-- ============================================================
if CLIENT then
	local cache = {} -- [ply] = { char = сущность, models = { [вещь] = модель } }

	local function Remove(ply)
		local entry = cache[ply]
		if not entry then return end

		for _, mdl in pairs(entry.models) do
			if IsValid(mdl) then mdl:Remove() end
		end
		cache[ply] = nil
	end

	local function Character(ply)
		local char = hg and hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply)
		if IsValid(char) then return char end
		return ply
	end

	hook.Add("Think", "LZCOF_Think", function()
		-- убрать записи про вышедших игроков
		for ply in pairs(cache) do
			if not IsValid(ply) then Remove(ply) end
		end

		local me = LocalPlayer()

		for _, ply in player.Iterator() do
			local wanted = Parse(ply:GetNWString(NW, ""))
			local char = Character(ply)
			local visible = IsValid(char) and not ply:IsDormant() and (ply:Alive() or char ~= ply)

			if #wanted == 0 or not visible then
				Remove(ply)
				continue
			end

			-- сменилось тело (игрок <-> ragdoll): пересоздаём вещи на новом теле
			local entry = cache[ply]
			if not entry or entry.char ~= char then
				Remove(ply)
				entry = { char = char, models = {} }
				cache[ply] = entry
			end

			local want = {}
			for _, item in ipairs(wanted) do
				want[item] = true

				local mdl = entry.models[item]
				if not IsValid(mdl) then
					mdl = ClientsideModel(LZCOF.Items[item], RENDERGROUP_OPAQUE)

					if IsValid(mdl) then
						mdl:SetParent(char)
						mdl:AddEffects(EF_BONEMERGE)
						entry.models[item] = mdl
					end
				end

				-- от первого лица собственную одежду не рисуем
				if IsValid(mdl) then
					mdl:SetNoDraw(ply == me and not ply:ShouldDrawLocalPlayer())
				end
			end

			-- снятые вещи убираем
			for item, mdl in pairs(entry.models) do
				if not want[item] then
					if IsValid(mdl) then mdl:Remove() end
					entry.models[item] = nil
				end
			end
		end
	end)

	hook.Add("ShutDown", "LZCOF_Shutdown", function()
		for ply in pairs(cache) do Remove(ply) end
	end)
end
