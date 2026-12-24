-- Shared configuration for EXPOSED! Admin vs. Cheater
local GameConfig = {}

-- Voxel Mine Grid (44x26x44 Procedural Multi-Tier Mineshaft & Cavern System!)
GameConfig.BLOCK_SIZE = 4
GameConfig.GRID_X = 44
GameConfig.GRID_Y = 26
GameConfig.GRID_Z = 44
GameConfig.MINE_ORIGIN = Vector3.new(-88, -112, -88)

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

GameConfig.CHEATER_QUOTA = 1800
GameConfig.DIGGER_QUOTA = 600
GameConfig.DIGGER_QUOTA_BONUS = 150
GameConfig.INVENTORY_MAX_SLOTS = 5 -- Base ores a miner can carry before depositing at the Shredder
GameConfig.INVENTORY_UPGRADED_SLOTS = 8 -- Expanded slots after buying Bigger Ore Bag for the current round
GameConfig.MIN_TOTAL_MINERS = 4 -- Bots backfill up to 4 miners so solo & small servers feel alive!

GameConfig.BASE_MINING_RANGE = 14
GameConfig.REACH_MINING_RANGE = 28
GameConfig.BASE_WALKSPEED = 16
GameConfig.CHEAT_WALKSPEED = 26

-- Cheater Timed Ability Durations, Cooldowns & Resource Vision Ranges
GameConfig.XRAY_FADE_BLOCKS_CHEATER = 10
GameConfig.XRAY_FADE_BLOCKS_ADMIN = 15
GameConfig.CHEAT_ABILITIES = {
	XRay       = {Duration = 8, Cooldown = 14, Range = GameConfig.XRAY_FADE_BLOCKS_CHEATER * GameConfig.BLOCK_SIZE},
	FastMine   = {Duration = 7, Cooldown = 15},
	SpeedReach = {Duration = 7, Cooldown = 15},
}
GameConfig.ADMIN_RESOURCE_RANGE = GameConfig.XRAY_FADE_BLOCKS_ADMIN * GameConfig.BLOCK_SIZE
GameConfig.ADMIN_ATTACK_RANGE = 42

-- World Positions
GameConfig.LOBBY_SPAWN = Vector3.new(0, 44, 16)
GameConfig.COURT_CENTER = Vector3.new(220, 40, 0)
GameConfig.COURT_SUSPECT_POS = Vector3.new(220, 43, 0)
GameConfig.COURT_JUDGE_POS = Vector3.new(220, 49, 29)
GameConfig.COURT_JURY_POS = Vector3.new(220, 43, 14)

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
		Hardness = 2.0,
		Coins = 0,
		XRay = false,
	},
	Deepslate = {
		Color = Color3.fromRGB(68, 73, 86),
		Material = Enum.Material.Basalt,
		Hardness = 2.8,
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
		Hardness = 2.2,
		Coins = 0,
		XRay = false,
	},
	MagmaRock = {
		Color = Color3.fromRGB(185, 72, 24),
		Material = Enum.Material.CrackedLava,
		Hardness = 3.2,
		Coins = 0,
		XRay = false,
	},
	Coal = {
		Color = Color3.fromRGB(116, 120, 128),
		FleckColor = Color3.fromRGB(28, 28, 32),
		Material = Enum.Material.Slate,
		Hardness = 2.6,
		Coins = 18,
		XRay = true,
		XRayColor = Color3.fromRGB(130, 136, 148),
		IsOre = true,
	},
	Iron = {
		Color = Color3.fromRGB(118, 122, 130),
		FleckColor = Color3.fromRGB(228, 188, 152),
		Material = Enum.Material.Slate,
		Hardness = 3.2,
		Coins = 34,
		XRay = true,
		XRayColor = Color3.fromRGB(235, 185, 142),
		IsOre = true,
	},
	Gold = {
		Color = Color3.fromRGB(98, 102, 114),
		FleckColor = Color3.fromRGB(255, 206, 48),
		Material = Enum.Material.Slate,
		Hardness = 3.6,
		Coins = 75,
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
		Hardness = 4.2,
		Coins = 145,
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
		Hardness = 4.6,
		Coins = 195,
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
		Hardness = 3.8,
		Coins = 145,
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
	StonePickaxe   = 1.35,
	IronPickaxe    = 1.75,
	GoldPickaxe    = 2.25,
	DiamondPickaxe = 3.00,
}

GameConfig.ROUND_UPGRADES = {
	-- Local Pickaxe Tiers (sequential progression: Wood -> Stone -> Iron -> Gold -> Diamond; resets next match!)
	{Id = "StonePickaxe",   Name = "Stone Pickaxe",   Category = "Pickaxe", Tier = 1, Price = 55,  Power = 1.35, Desc = "135% Mining Power", Color = Color3.fromRGB(165, 172, 184)},
	{Id = "IronPickaxe",    Name = "Iron Pickaxe",    Category = "Pickaxe", Tier = 2, Price = 140, Power = 1.75, Requires = "StonePickaxe", Desc = "175% Mining Power", Color = Color3.fromRGB(220, 230, 242)},
	{Id = "GoldPickaxe",    Name = "Gold Pickaxe",    Category = "Pickaxe", Tier = 3, Price = 280, Power = 2.25, Requires = "IronPickaxe",  Desc = "225% Mining Power", Color = Color3.fromRGB(255, 208, 56)},
	{Id = "DiamondPickaxe", Name = "Diamond Pickaxe", Category = "Pickaxe", Tier = 4, Price = 460, Power = 3.00, Requires = "GoldPickaxe",  Desc = "300% Mining Power", Color = Color3.fromRGB(58, 238, 255)},
	-- Local Character Boosts (reset next match!)
	{Id = "SwiftBoots1",    Name = "Swift Boots I",   Category = "Boost",   Price = 80,  SpeedBonus = 3, Desc = "+3 Move Speed (19)",          Color = Color3.fromRGB(72, 235, 145)},
	{Id = "SwiftBoots2",    Name = "Swift Boots II",  Category = "Boost",   Price = 200, SpeedBonus = 6, Requires = "SwiftBoots1", Desc = "+6 Move Speed (22)", Color = Color3.fromRGB(48, 245, 215)},
	{Id = "HasteGloves",    Name = "Mining Gloves",   Category = "Boost",   Price = 160, SwingCooldown = 0.19, Desc = "25% Faster Swings",     Color = Color3.fromRGB(255, 165, 52)},
	{Id = "BagUpgrade",     Name = "Bigger Ore Bag",  Category = "Boost",   Price = 130, ExtraSlots = 3, Desc = "Carry 8 Ores (5 -> 8)",       Color = Color3.fromRGB(255, 212, 72)},
	{Id = "OreFortune",     Name = "Lucky Charm",     Category = "Boost",   Price = 220, CoinMult = 1.25, Desc = "+25% Shredder Points",       Color = Color3.fromRGB(210, 110, 255)},
	{Id = "MinerHeadlamp",  Name = "Miner Headlamp",  Category = "Boost",   Price = 70,  Headlamp = true, Desc = "Bright Cave Light",          Color = Color3.fromRGB(255, 238, 130)},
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

return GameConfig
