-- Shared configuration for EXPOSED! Admin vs. Cheater
local GameConfig = {}

-- Voxel Mine Grid (62x36x62 Expansive Procedural Multi-Tier Mineshaft & Deep Cavern System!)
GameConfig.BLOCK_SIZE = 4
GameConfig.GRID_X = 62
GameConfig.GRID_Y = 36
GameConfig.GRID_Z = 62
GameConfig.MINE_ORIGIN = Vector3.new(-124, -156, -124)

-- Round Timings & Win Conditions
GameConfig.INTERMISSION_TIME = 12
GameConfig.ROUND_TIME = 180
GameConfig.TRIAL_TIME = 18
GameConfig.ROUND_END_TIME = 7
GameConfig.ADMIN_MAX_STRIKES = 2
GameConfig.TRIAL_COOLDOWN = 12
GameConfig.REPORT_COOLDOWN = 60 -- 1 minute cooldown for Digger Report ability
GameConfig.REPORT_HIGHLIGHT_DURATION = 30 -- 30 seconds red aura & flag highlight for Admin
GameConfig.BAIT_COOLDOWN = 9
GameConfig.BAIT_MAX_ACTIVE = 4 -- Max active organic Bait Ore Veins (each vein is 4-6 blocks!)
GameConfig.BAIT_VEIN_MIN = 4
GameConfig.BAIT_VEIN_MAX = 6

-- Shared Team Quotas (Separate for Diggers vs Cheaters, dynamically scaled by active player counts & hidden from Admin!)
GameConfig.CHEATER_QUOTA_PER_HUMAN = 2000
GameConfig.CHEATER_QUOTA_PER_BOT = 1500
GameConfig.DIGGER_QUOTA_PER_HUMAN = 800
GameConfig.DIGGER_QUOTA_PER_BOT = 420
-- Legacy fallback constants
GameConfig.CHEATER_QUOTA = GameConfig.CHEATER_QUOTA_PER_HUMAN
GameConfig.DIGGER_QUOTA = GameConfig.DIGGER_QUOTA_PER_HUMAN
GameConfig.DIGGER_QUOTA_BONUS = 200
GameConfig.INVENTORY_MAX_SLOTS = 5 -- Base ores a miner can carry before depositing at the Shredder
GameConfig.INVENTORY_UPGRADED_SLOTS = 8 -- Expanded slots after buying Bigger Ore Bag for the current round
GameConfig.MIN_TOTAL_MINERS = 4 -- Bots backfill up to 4 miners so solo & small servers feel alive!
GameConfig.MAX_ROUND_PLAYERS = 10 -- Max players selected from the Lobby Queue Zone for a single match
GameConfig.QUEUE_ZONE_CENTER = Vector3.new(0, 38.0, 2.0)
GameConfig.QUEUE_ZONE_HALF_SIZE = Vector3.new(7.0, 10.0, 7.0) -- 14x14 stud glowing Play Zone pad in Lobby center!

GameConfig.BASE_MINING_RANGE = 14
GameConfig.REACH_MINING_RANGE = 28
GameConfig.BASE_WALKSPEED = 16
GameConfig.CHEAT_WALKSPEED = 26

-- Cheater Timed Ability Durations, Cooldowns & Resource Vision Ranges
GameConfig.XRAY_FADE_BLOCKS_CHEATER = 12
GameConfig.XRAY_FADE_BLOCKS_ADMIN = 17
GameConfig.CHEAT_ABILITIES = {
	XRay       = {Duration = 8, Cooldown = 14, Range = GameConfig.XRAY_FADE_BLOCKS_CHEATER * GameConfig.BLOCK_SIZE},
	FastMine   = {Duration = 7, Cooldown = 15},
	SpeedReach = {Duration = 7, Cooldown = 15},
}
GameConfig.ADMIN_RESOURCE_RANGE = GameConfig.XRAY_FADE_BLOCKS_ADMIN * GameConfig.BLOCK_SIZE
GameConfig.ADMIN_ATTACK_RANGE = 42

-- World Positions
GameConfig.LOBBY_SPAWN = Vector3.new(0, 41, 28)
GameConfig.COURT_CENTER = Vector3.new(220, 40, 0)
GameConfig.COURT_SUSPECT_POS = Vector3.new(220, 43, 0)
GameConfig.COURT_JUDGE_POS = Vector3.new(220, 49.2, 29.8)
GameConfig.COURT_JURY_POS = Vector3.new(220, 43, 14)

-- Uploaded 16x16 Bare-Bones / Toony Minecraft Pixel Texture Pack (256x256 Nearest-Neighbor Crisp Assets)
GameConfig.TOONY_TEXTURES = {
	FlatNormal    = "rbxassetid://129731678112585",
	MatteRough    = "rbxassetid://82828968549674",
	Stone         = "rbxassetid://110351157703811",
	Deepslate     = "rbxassetid://132372014511347",
	StoneBrick    = "rbxassetid://110855105723200",
	MossyBrick    = "rbxassetid://90255778128645",
	Planks        = "rbxassetid://109755089198918",
	LogBark       = "rbxassetid://121494810821433",
	GrassTop      = "rbxassetid://108002893580612",
	GrassSide     = "rbxassetid://104735792839143",
	Leaves        = "rbxassetid://73009877572671",
	Plaza         = "rbxassetid://70845250299432",
	Dirt          = "rbxassetid://82777317102060",
	GlowLamp      = "rbxassetid://109566984486470",
	OreCoal       = "rbxassetid://139098495798618",
	OreIron       = "rbxassetid://96206138145647",
	OreGold       = "rbxassetid://99348109772147",
	OreDiamond    = "rbxassetid://90154121019883",
	OreEmerald    = "rbxassetid://121335753811477",
	SkySun        = "rbxassetid://113336415858640",
	SkyMoon       = "rbxassetid://107195087765864",
	SkySide       = "rbxassetid://110017481616136",
	SkyUp         = "rbxassetid://103731597944136",
	SkyDn         = "rbxassetid://95865133269942",
}

-- Block Definitions
GameConfig.BLOCKS = {
	Bedrock = {
		Color = Color3.fromRGB(36, 38, 44),
		Material = Enum.Material.Basalt,
		Hardness = 999999,
		Coins = 0,
		Unbreakable = true,
		XRay = false,
	},
	Stone = {
		Color = Color3.fromRGB(128, 132, 140),
		Material = Enum.Material.Slate,
		Hardness = 2.2,
		Coins = 0,
		XRay = false,
	},
	Deepslate = {
		Color = Color3.fromRGB(68, 73, 86),
		Material = Enum.Material.Basalt,
		Hardness = 4.2,
		Coins = 0,
		XRay = false,
	},
	WoodPlank = {
		Color = Color3.fromRGB(138, 96, 54),
		Material = Enum.Material.WoodPlanks,
		Hardness = 3.0,
		Coins = 0,
		XRay = false,
	},
	MossStone = {
		Color = Color3.fromRGB(84, 118, 76),
		Material = Enum.Material.Slate,
		Hardness = 2.4,
		Coins = 0,
		XRay = false,
	},
	MagmaRock = {
		Color = Color3.fromRGB(185, 72, 24),
		Material = Enum.Material.CrackedLava,
		Hardness = 4.4,
		Coins = 0,
		XRay = false,
	},
	Coal = {
		Color = Color3.fromRGB(116, 120, 128),
		FleckColor = Color3.fromRGB(28, 28, 32),
		Material = Enum.Material.Slate,
		Hardness = 2.8,
		Coins = 15,
		XRay = true,
		XRayColor = Color3.fromRGB(130, 136, 148),
		IsOre = true,
	},
	Iron = {
		Color = Color3.fromRGB(118, 122, 130),
		FleckColor = Color3.fromRGB(228, 188, 152),
		Material = Enum.Material.Slate,
		Hardness = 4.2,
		Coins = 30,
		XRay = true,
		XRayColor = Color3.fromRGB(235, 185, 142),
		IsOre = true,
	},
	Gold = {
		Color = Color3.fromRGB(98, 102, 114),
		FleckColor = Color3.fromRGB(255, 206, 48),
		Material = Enum.Material.Slate,
		Hardness = 6.4,
		Coins = 65,
		XRay = true,
		XRayColor = Color3.fromRGB(255, 206, 48),
		IsOre = true,
		IsRare = true,
		Glow = true,
	},
	Diamond = {
		Color = Color3.fromRGB(68, 74, 88),
		FleckColor = Color3.fromRGB(48, 238, 255),
		Material = Enum.Material.Basalt,
		Hardness = 9.6,
		Coins = 130,
		XRay = true,
		XRayColor = Color3.fromRGB(48, 238, 255),
		IsOre = true,
		IsRare = true,
		Glow = true,
	},
	Emerald = {
		Color = Color3.fromRGB(62, 72, 74),
		FleckColor = Color3.fromRGB(45, 255, 115),
		Material = Enum.Material.Basalt,
		Hardness = 12.5,
		Coins = 210,
		XRay = true,
		XRayColor = Color3.fromRGB(45, 255, 115),
		IsOre = true,
		IsRare = true,
		Glow = true,
	},
	-- Server-only Bait Ore: visually & on X-Ray 100% identical to natural Diamond veins!
	BaitDiamond = {
		DisplayAs = "Diamond",
		Color = Color3.fromRGB(68, 74, 88),
		FleckColor = Color3.fromRGB(48, 238, 255),
		Material = Enum.Material.Basalt,
		Hardness = 8.4,
		Coins = 130,
		XRay = true,
		XRayColor = Color3.fromRGB(48, 238, 255),
		IsOre = true,
		IsRare = true,
		IsBait = true,
		Glow = true,
	},
}

-- Persistent Lobby Shop Catalog (Cosmetics & Admin Ban Hammers ONLY — Pickaxe upgrades are match-local at the Mine Trader!)
GameConfig.SHOP_ITEMS = {
	{Id = "CyanTrail",      Name = "Diamond Aura",     Category = "Trail",  Price = 200, Color = Color3.fromRGB(48, 238, 255)},
	{Id = "GoldTrail",      Name = "Royal Gold Trail", Category = "Trail",  Price = 400, Color = Color3.fromRGB(255, 206, 56)},
	{Id = "HackerTrail",    Name = "Matrix Neon",      Category = "Trail",  Price = 650, Color = Color3.fromRGB(70, 255, 110)},
	{Id = "BanHammer",      Name = "Classic Hammer",   Category = "Hammer", Price = 0,   Color = Color3.fromRGB(225, 55, 65)},
	{Id = "CyberBanHammer", Name = "Cyber Hammer",     Category = "Hammer", Price = 750, Color = Color3.fromRGB(220, 50, 255)},
}

-- Match-Local Mine Trader Upgrades (Bought with Match Gold inside the Central Room; RESET every round!)
GameConfig.PICKAXE_POWER = {
	WoodPickaxe    = 1.0,
	StonePickaxe   = 1.6,
	IronPickaxe    = 2.4,
	GoldPickaxe    = 3.5,
	DiamondPickaxe = 5.0,
}

GameConfig.ROUND_UPGRADES = {
	-- Local Pickaxe Tiers (sequential progression: Wood -> Stone -> Iron -> Gold -> Diamond; resets next match!)
	{Id = "StonePickaxe",   Name = "Stone Pickaxe",   Category = "Pickaxe", Tier = 1, Price = 65,  Power = 1.6, Desc = "160% Mining Power", Color = Color3.fromRGB(165, 172, 184)},
	{Id = "IronPickaxe",    Name = "Iron Pickaxe",    Category = "Pickaxe", Tier = 2, Price = 150, Power = 2.4, Requires = "StonePickaxe", Desc = "240% Mining Power", Color = Color3.fromRGB(220, 230, 242)},
	{Id = "GoldPickaxe",    Name = "Gold Pickaxe",    Category = "Pickaxe", Tier = 3, Price = 280, Power = 3.5, Requires = "IronPickaxe",  Desc = "350% Mining Power", Color = Color3.fromRGB(255, 208, 56)},
	{Id = "DiamondPickaxe", Name = "Diamond Pickaxe", Category = "Pickaxe", Tier = 4, Price = 460, Power = 5.0, Requires = "GoldPickaxe",  Desc = "500% Mining Power", Color = Color3.fromRGB(58, 238, 255)},
	-- Local Character Boosts (reset next match!)
	{Id = "SwiftBoots1",    Name = "Swift Boots I",   Category = "Boost",   Price = 90,  SpeedBonus = 3, Desc = "+3 Move Speed (19)",          Color = Color3.fromRGB(72, 235, 145)},
	{Id = "SwiftBoots2",    Name = "Swift Boots II",  Category = "Boost",   Price = 210, SpeedBonus = 6, Requires = "SwiftBoots1", Desc = "+6 Move Speed (22)", Color = Color3.fromRGB(48, 245, 215)},
	{Id = "HasteGloves",    Name = "Mining Gloves",   Category = "Boost",   Price = 175, SwingCooldown = 0.19, Desc = "25% Faster Swings",     Color = Color3.fromRGB(255, 165, 52)},
	{Id = "BagUpgrade",     Name = "Bigger Ore Bag",  Category = "Boost",   Price = 140, ExtraSlots = 3, Desc = "Carry 8 Ores (5 -> 8)",       Color = Color3.fromRGB(255, 212, 72)},
	{Id = "OreFortune",     Name = "Lucky Charm",     Category = "Boost",   Price = 240, CoinMult = 1.25, Desc = "+25% Shredder Points",       Color = Color3.fromRGB(210, 110, 255)},
	{Id = "MinerHeadlamp",  Name = "Miner Headlamp",  Category = "Boost",   Price = 60,  Headlamp = true, Desc = "Bright Cave Light",          Color = Color3.fromRGB(255, 238, 130)},
}

-- Non-Text Courtroom Emotes
GameConfig.EMOTES = {
	{Id = "INNOCENT", Icon = "😇", Text = "I'M INNOCENT!", Color = Color3.fromRGB(70, 235, 130)},
	{Id = "SWEAT",    Icon = "😰", Text = "UH OH...",       Color = Color3.fromRGB(255, 195, 65)},
	{Id = "SUS",      Icon = "🔍", Text = "SUPER SUS!",     Color = Color3.fromRGB(255, 80, 80)},
	{Id = "LUCKY",    Icon = "💎", Text = "JUST LUCKY!",    Color = Color3.fromRGB(65, 230, 255)},
}

-- Verified Free Roblox Creator Store SFX Assets (for AudioPlayer.Asset)
GameConfig.SFX = {
	RockHit     = "rbxassetid://9118608146",
	RockBreak   = "rbxassetid://9118588165",
	OreCollect  = "rbxassetid://73185454281235",
	RareBell    = "rbxassetid://107123499340448",
	TrialAlarm  = "rbxassetid://82844146352901",
	HammerSlam  = "rbxassetid://110143052710363",
	MetalClang  = "rbxassetid://9125660048",
	UiClick     = "rbxassetid://101404943278256",
	AlertBeep   = "rbxassetid://78456742583226",
}

-- Verified Free Roblox Creator Store Music Playlists (Smooth Lo-Fi, Chillhop & Minecraft-Style Ambient — Zero Annoying Tracks!)
GameConfig.MUSIC = {
	MASTER_VOLUME = 1.0,
	CROSSFADE_TIME = 1.8,
	TRIAL_CROSSFADE_TIME = 1.1,
	END_CROSSFADE_LEAD = 3.0, -- Smooth equal-power crossfade into next random track before end

	-- Floating Village Lobby (Warm, iconic Roblox chill & lo-fi vibes — shuffled)
	LOBBY = {
		{Id = "rbxassetid://1848354536", Name = "Relaxed Scene",    Volume = 0.20},
		{Id = "rbxassetid://9043887091", Name = "Lo-fi Chill A",    Volume = 0.19},
		{Id = "rbxassetid://9043990074", Name = "Chilling Vibes",   Volume = 0.19},
	},

	-- In-Game Underground Mining (Smooth lo-fi beats & dreamy ambient piano/pads — randomized, zero repeats!)
	MINING = {
		{Id = "rbxassetid://9040069669", Name = "Peace Serenity",   Volume = 0.21},
		{Id = "rbxassetid://9043887320", Name = "Lo-fi Chill C",    Volume = 0.19},
		{Id = "rbxassetid://1840047246", Name = "Buzzin Groove",    Volume = 0.18},
		{Id = "rbxassetid://9039548687", Name = "Sunny Day Drift",  Volume = 0.18},
		{Id = "rbxassetid://1839904013", Name = "Just Passing By",  Volume = 0.20},
		{Id = "rbxassetid://9045761990", Name = "Gate of Orion",    Volume = 0.20},
	},

	-- Courtroom Trial (Subtle, sleek minimal piano & ambient synth mystery — calm & focused!)
	TRIAL = {
		{Id = "rbxassetid://9046884469", Name = "Profound Enigma",  Volume = 0.22},
		{Id = "rbxassetid://9045782281", Name = "Isolation Days",   Volume = 0.21},
	},
}

function GameConfig.GridToWorld(gx: number, gy: number, gz: number): Vector3
	local bs = GameConfig.BLOCK_SIZE
	return GameConfig.MINE_ORIGIN + Vector3.new((gx - 0.5) * bs, (gy - 0.5) * bs, (gz - 0.5) * bs)
end

function GameConfig.WorldToGrid(pos: Vector3): (number, number, number)
	local rel = pos - GameConfig.MINE_ORIGIN
	local bs = GameConfig.BLOCK_SIZE
	return math.floor(rel.X / bs) + 1, math.floor(rel.Y / bs) + 1, math.floor(rel.Z / bs) + 1
end

function GameConfig.GetShopItem(itemId: string)
	for _, item in ipairs(GameConfig.SHOP_ITEMS) do
		if item.Id == itemId then
			return item
		end
	end
	return nil
end

function GameConfig.GetRoundUpgrade(upgradeId: string)
	for _, upg in ipairs(GameConfig.ROUND_UPGRADES) do
		if upg.Id == upgradeId then
			return upg
		end
	end
	return nil
end

function GameConfig.GetPickaxePower(pickaxeId: string?): number
	if pickaxeId and GameConfig.PICKAXE_POWER[pickaxeId] then
		return GameConfig.PICKAXE_POWER[pickaxeId]
	end
	return 1.0
end

function GameConfig.GetCheaterCount(totalMiners: number): number
	if totalMiners >= 6 then
		return 2
	end
	return 1
end

function GameConfig.ComputeDiggerTeamQuota(humanDiggers: number, botDiggers: number): number
	local h = math.max(0, humanDiggers)
	local b = math.max(0, botDiggers)
	local raw = h * GameConfig.DIGGER_QUOTA_PER_HUMAN + b * GameConfig.DIGGER_QUOTA_PER_BOT
	return math.max(GameConfig.DIGGER_QUOTA_PER_HUMAN, math.floor((raw + 25) / 50) * 50)
end

function GameConfig.ComputeCheaterTeamQuota(humanCheaters: number, botCheaters: number): number
	local h = math.max(0, humanCheaters)
	local b = math.max(0, botCheaters)
	local raw = h * GameConfig.CHEATER_QUOTA_PER_HUMAN + b * GameConfig.CHEATER_QUOTA_PER_BOT
	return math.max(GameConfig.CHEATER_QUOTA_PER_BOT, math.floor((raw + 25) / 50) * 50)
end

return GameConfig
