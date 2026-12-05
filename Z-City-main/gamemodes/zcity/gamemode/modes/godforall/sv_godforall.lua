local MODE = MODE

local MODE_ID = "godforall"
local PREP_TIMER = "GodForAll_Preparation"
local GOD_TIMER = "GodForAll_Round"
local AMMO_TIMER = "GodForAll_InfiniteAmmo"

if isstring(MODE.MusicPath) and file.Exists(MODE.MusicPath, "GAME") then
    resource.AddFile(MODE.MusicPath)
else
    print("[GodForAll] Music asset missing: " .. tostring(MODE.MusicPath) .. " (add the supplied track at this path)")
end

util.AddNetworkString("gfa_reveal_start")
util.AddNetworkString("gfa_reveal_end")
util.AddNetworkString("gfa_round_state")
util.AddNetworkString("gfa_final")

local function IsModeActive()
    local round = CurrentRound()
    return round and round.name == MODE_ID
end

local function IsGod(ply)
    return IsValid(ply) and ply:IsPlayer() and ply:GetNWBool("gfa_is_god", false)
end

local function GetParticipants()
    local result = {}

    for _, ply in player.Iterator() do
        if not IsValid(ply) then continue end
        if ply:Team() == TEAM_SPECTATOR then continue end
        result[#result + 1] = ply
    end

    return result
end

local function SetRole(ply, role, color)
    if not IsValid(ply) then return end

    ply:SetNWString("gfa_role", role)
    if zb and zb.GiveRole then
        zb.GiveRole(ply, role, color)
    end
end

local function StripAndGive(ply, weapons)
    if not IsValid(ply) or not ply:Alive() then return end

    ply:SetSuppressPickupNotices(true)
    ply.noSound = true
    ply:StripWeapons()
    ply:StripAmmo()

    for _, class in ipairs(weapons) do
        if not weapons.GetStored(class) then
            ErrorNoHalt("[GodForAll] Missing weapon class: " .. class .. "\n")
            continue
        end

        ply:Give(class)
    end

    local preferred = weapons[1]
    if preferred and ply:HasWeapon(preferred) then
        ply:SelectWeapon(preferred)
    end

    timer.Simple(0.15, function()
        if not IsValid(ply) then return end
        ply.noSound = false
        ply:SetSuppressPickupNotices(false)
    end)
end

local function GiveSinnerLoadout(ply)
    StripAndGive(ply, MODE.SINNER_WEAPONS)
    if IsValid(ply) then
        ply:SetNWBool("gfa_is_god", false)
        ply:SetNWString("gfa_role", MODE.SINNER_ROLE)
    end
end

local function GiveGodLoadout(ply)
    if not IsValid(ply) or not ply:Alive() then return end

    StripAndGive(ply, MODE.GOD_WEAPONS)

    timer.Simple(0.2, function()
        if not IsValid(ply) or not ply:Alive() or not IsGod(ply) then return end

        local shotgun = ply:GetWeapon("weapon_remington870")
        if IsValid(shotgun) then
            local ammoType = shotgun:GetPrimaryAmmoType()
            if ammoType and ammoType >= 0 then
                ply:SetAmmo(9999, ammoType)
            end
        end

        ply:SetNWBool("gfa_protected", true)
    end)
end

local function SendRoundState(state, endTime)
    net.Start("gfa_round_state")
        net.WriteUInt(state, 2)
        net.WriteFloat(endTime or 0)
    net.Broadcast()
end

function MODE:Intermission()
    timer.Remove(PREP_TIMER)
    timer.Remove(GOD_TIMER)
    timer.Remove(AMMO_TIMER)

    self.God = nil
    self.RoundStartTime = nil
    self.RoundEndReason = nil
    self.PrepEndTime = CurTime() + self.start_time

    local participants = GetParticipants()
    if #participants < 2 then
        self.RoundEndReason = "not_enough_players"
        return
    end

    -- Select one active player as God. Spectators are not eligible.
    self.God = table.Random(participants)

    for _, ply in ipairs(participants) do
        if not IsValid(ply) then continue end

        ply:SetupTeam(0)
        ply:SetNWBool("gfa_is_god", false)
        ply:SetNWBool("gfa_protected", false)
        ply:SetNWString("gfa_role", MODE.SINNER_ROLE)

        if ply == self.God then
            ply:SetNWBool("gfa_is_god", true)
            ply:SetNWBool("gfa_protected", true)
            ply:SetNWString("gfa_role", MODE.GOD_ROLE)
            ply:SetTeam(TEAM_SPECTATOR)
            ply:StripWeapons()
            ply:StripAmmo()
            ply:Spectate(OBS_MODE_ROAMING)
            ply:Freeze(true)
            SetRole(ply, MODE.GOD_ROLE, Color(200, 142, 155))

            net.Start("gfa_reveal_start")
                net.WriteFloat(self.PrepEndTime)
            net.Send(ply)
        else
            if ply:Team() == TEAM_SPECTATOR then
                ply:SetTeam(0)
                ply:UnSpectate()
            end

            ply:Freeze(false)
            SetRole(ply, MODE.SINNER_ROLE, Color(175, 175, 175))
        end
    end

    SetGlobalFloat("gfa_prep_end", self.PrepEndTime)
    SetGlobalFloat("gfa_round_end", 0)
    SetGlobalString("gfa_mode", MODE_ID)
    SendRoundState(1, self.PrepEndTime)
end

function MODE:GiveEquipment()
    for _, ply in ipairs(GetParticipants()) do
        if not IsValid(ply) or ply == self.God then continue end
        GiveSinnerLoadout(ply)
    end
end

function MODE:RoundStart()
    if not IsValid(self.God) then
        self.RoundEndReason = "god_missing"
        return
    end

    local god = self.God

    -- Release God from observer mode only after the 10-second escape phase.
    god:UnSpectate()
    god:SetTeam(0)
    god:Freeze(false)
    god:Spawn()

    timer.Simple(0.15, function()
        if not IsValid(god) or not god:Alive() then return end
        GiveGodLoadout(god)
        god:SetNWBool("gfa_protected", true)
    end)

    self.RoundStartTime = CurTime()
    self.RoundEndTime = self.RoundStartTime + self.ROUND_TIME
    self.RoundEndReason = nil

    SetGlobalFloat("gfa_prep_end", 0)
    SetGlobalFloat("gfa_round_end", self.RoundEndTime)
    SendRoundState(2, self.RoundEndTime)

    net.Start("gfa_reveal_end")
    net.Send(god)

    timer.Create(AMMO_TIMER, 0.5, 0, function()
        if not IsModeActive() or zb.ROUND_STATE ~= 1 then
            timer.Remove(AMMO_TIMER)
            return
        end

        if not IsValid(god) or not god:Alive() then return end
        local shotgun = god:GetWeapon("weapon_remington870")
        if not IsValid(shotgun) then return end

        local ammoType = shotgun:GetPrimaryAmmoType()
        if ammoType and ammoType >= 0 and god:GetAmmoCount(ammoType) < 9999 then
            god:SetAmmo(9999, ammoType)
        end
    end)
end

function MODE:RoundThink()
    if not self.RoundStartTime then return end
    if self.RoundEndTime and CurTime() >= self.RoundEndTime then
        self.RoundEndReason = "sinners_survived"
    end
end

function MODE:ShouldRoundEnd()
    if self.RoundEndReason then return true end
    if not self.RoundStartTime then return false end

    if not IsValid(self.God) then
        self.RoundEndReason = "god_missing"
        return true
    end

    if not self.God:Alive() then
        self.RoundEndReason = "god_disabled"
        return true
    end

    local aliveSinners = 0
    for _, ply in player.Iterator() do
        if not IsValid(ply) or ply == self.God then continue end
        if ply:GetNWString("gfa_role", "") ~= MODE.SINNER_ROLE then continue end
        if ply:Alive() and ply:Team() ~= TEAM_SPECTATOR then
            aliveSinners = aliveSinners + 1
        end
    end

    if aliveSinners <= 0 then
        self.RoundEndReason = "god_won"
        return true
    end

    if self.RoundEndTime and CurTime() >= self.RoundEndTime then
        self.RoundEndReason = "sinners_survived"
        return true
    end

    return false
end

function MODE:EndRound()
    timer.Remove(PREP_TIMER)
    timer.Remove(GOD_TIMER)
    timer.Remove(AMMO_TIMER)

    local god = self.God
    local result = self.RoundEndReason or "round_finished"

    net.Start("gfa_final")
        net.WriteEntity(IsValid(god) and god or NULL)
    net.Broadcast()

    for _, ply in player.Iterator() do
        if not IsValid(ply) then continue end

        ply:SetNWBool("gfa_is_god", false)
        ply:SetNWBool("gfa_protected", false)
        ply:SetNWString("gfa_role", "")
        ply:Freeze(false)
    end

    -- Do not leave the selected God stuck in spectator after this mode.
    if IsValid(god) and god:Team() == TEAM_SPECTATOR then
        god:UnSpectate()
        god:SetupTeam(0)
        god:Spawn()
    end

    net.Start("gfa_reveal_end")
    if IsValid(god) then net.Send(god) else net.Broadcast() end

    SetGlobalFloat("gfa_prep_end", 0)
    SetGlobalFloat("gfa_round_end", 0)
    SetGlobalString("gfa_mode", "")
    SendRoundState(0, 0)

    self.God = nil
    self.RoundStartTime = nil
    self.RoundEndTime = nil
    self.PrepEndTime = nil
    self.RoundEndReason = nil

    print("[GodForAll] Round ended: " .. tostring(result))
end

-- Server-authoritative immunity. Returning true blocks damage before it is applied.
function MODE:EntityTakeDamage(target, damageInfo)
    if IsGod(target) and target:GetNWBool("gfa_protected", false) then
        damageInfo:SetDamage(0)
        damageInfo:SetDamageForce(vector_origin)
        return true
    end
end

function MODE:PlayerShouldTakeDamage(victim)
    if IsGod(victim) and victim:GetNWBool("gfa_protected", false) then
        return false
    end
end

function MODE:CanPlayerSuicide(ply)
    if IsGod(ply) then return false end
end

function MODE:PlayerCanPickupWeapon()
    if zb.ROUND_STATE == 1 then return false end
end

function MODE:PlayerCanPickupItem()
    if zb.ROUND_STATE == 1 then return false end
end

function MODE:PlayerCanDropWeapon(ply)
    if IsGod(ply) then return false end
end

function MODE:PlayerUse(ply, ent)
    if IsGod(ent) then return false end
end

function MODE:PhysgunPickup(ply, ent)
    if IsGod(ent) then return false end
end

function MODE:GravGunPickupAllowed(ply, ent)
    if IsGod(ent) then return false end
end

function MODE:PlayerDeath(ply)
    if not IsModeActive() or zb.ROUND_STATE ~= 1 then return end

    if ply == self.God then
        self.RoundEndReason = "god_disabled"
    end
end

function MODE:PlayerDisconnected(ply)
    if ply == self.God and zb.ROUND_STATE == 1 then
        self.RoundEndReason = "god_missing"
    end
end


print("[GodForAll] Server module loaded")
