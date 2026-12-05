local MODE = MODE

-- God Against All / original Z-City round mode.
MODE.name = "godforall"
MODE.PrintName = "Бог против всех"
MODE.Description = "У грешников есть 10 секунд, чтобы скрыться. Затем Бог начинает охоту."
MODE.Chance = 0.025
MODE.ForBigMaps = false
MODE.randomSpawns = true
MODE.LootSpawn = false
MODE.Lootables = {}

MODE.start_time = 10
MODE.ROUND_TIME = 120
MODE.end_time = 8

MODE.GOD_ROLE = "GODL"
MODE.SINNER_ROLE = "greshnik"

MODE.GOD_WEAPONS = {
    "weapon_hg_coolhands",
    "weapon_physgun",
    "weapon_kabar",
    "weapon_remington870"
}

MODE.SINNER_WEAPONS = {
    "weapon_hands_sh",
    "weapon_medkit_sh"
}

MODE.MusicPath = "sound/lzcity/godforall_theme.mp3"

function MODE:CanLaunch()
    local count = 0

    for _, ply in player.Iterator() do
        if IsValid(ply) and ply:Team() ~= TEAM_SPECTATOR then
            count = count + 1
        end
    end

    return count >= 2
end
