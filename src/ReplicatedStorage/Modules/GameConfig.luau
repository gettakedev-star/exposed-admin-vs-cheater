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
GameConfig.ROUND_TIME = 600 -- 10 minute round limit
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
GameConfig.CHEATER_QUOTA_PER_HUMAN = 1000
GameConfig.CHEATER_QUOTA_PER_BOT = 750
GameConfig.DIGGER_QUOTA_PER_HUMAN = 800
GameConfig.DIGGER_QUOTA_PER_BOT = 420
-- Legacy fallback constants
GameConfig.CHEATER_QUOTA = GameConfig.CHEATER_QUOTA_PER_HUMAN
GameConfig.DIGGER_QUOTA = GameConfig.DIGGER_QUOTA_PER_HUMAN
GameConfig.DIGGER_QUOTA_BONUS = 200
GameConfig.INVENTORY_MAX_SLOTS = 5 -- Base ores a miner can carry before depositing at the Shredder
GameConfig.INVENTORY_UPGRADED_SLOTS = 8 -- Expanded slots after buying Bigger Ore Bag for the current round
GameConfig.MIN_TOTAL_MINERS = 0 -- No bots in normal live matches: matches run exclusively with real players
GameConfig.MIN_PLAYERS_TO_START = 3 -- Minimum 3 players in a Hub Match Portal to launch an isolated match server
GameConfig.MAX_ROUND_PLAYERS = 10 -- Max players per Hub Match Portal / isolated match server

-- Hub Lobby & Isolated Match Server Architecture (TeleportService:TeleportAsync + ReservedServerId!)
GameConfig.HUB_PLACE_ID = 80970873036980
GameConfig.MATCH_PLACE_ID = 80970873036980 -- ReservedServerId spins up isolated Match Servers on this PlaceId (or set a 2nd PlaceId!)
GameConfig.PORTAL_COUNTDOWN_TIME = 12
GameConfig.PORTAL_FULL_COUNTDOWN = 3
GameConfig.MATCH_ARRIVAL_TIMEOUT = 15
GameConfig.MATCH_RETURN_TIME = 12

-- 3 Parallel Hub Match Portals so 30-40 players in one Hub can form squads & launch simultaneously without waiting!
GameConfig.HUB_PORTALS = {
	{
		Id = 1,
		Title = "MATCH PORTAL #1",
		ShortName = "PORTAL #1",
		Center = Vector3.new(-13.6, 38.0, -6.5),
		HalfSize = Vector3.new(5.1, 10.0, 5.1),
		BoardX = -13.6,
		BoardZ = -21.8,
		Accent = Color3.fromRGB(58, 224, 118),
	},
	{
		Id = 2,
		Title = "MATCH PORTAL #2",
		ShortName = "PORTAL #2",
		Center = Vector3.new(0.0, 38.0, -6.5),
		HalfSize = Vector3.new(5.1, 10.0, 5.1),
		BoardX = 0.0,
		BoardZ = -21.8,
		Accent = Color3.fromRGB(64, 226, 255),
	},
	{
		Id = 3,
		Title = "MATCH PORTAL #3",
		ShortName = "PORTAL #3",
		Center = Vector3.new(13.6, 38.0, -6.5),
		HalfSize = Vector3.new(5.1, 10.0, 5.1),
		BoardX = 13.6,
		BoardZ = -21.8,
		Accent = Color3.fromRGB(255, 202, 56),
	},
}
GameConfig.QUEUE_ZONE_CENTER = GameConfig.HUB_PORTALS[2].Center
GameConfig.QUEUE_ZONE_HALF_SIZE = GameConfig.HUB_PORTALS[2].HalfSize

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

-- Persistent Coin Economy Balance (Scarce, high-value persistent coins: +7 per Loss, +12 per Win!)
GameConfig.STARTING_COINS = 15
GameConfig.COINS_WIN_REWARD = 12
GameConfig.COINS_LOSS_REWARD = 7

-- Rarity Palette for Shop Cosmetics & Cases
GameConfig.RARITY_COLORS = {
	COMMON    = Color3.fromRGB(168, 174, 188),
	UNCOMMON  = Color3.fromRGB(68, 232, 116),
	RARE      = Color3.fromRGB(58, 234, 255),
	EPIC      = Color3.fromRGB(198, 92, 255),
	LEGENDARY = Color3.fromRGB(255, 202, 48),
	MYTHIC    = Color3.fromRGB(255, 72, 82),
}

-- Persistent Lobby Shop Catalog (Trails/Auras, 3D Blocky Hats & Custom 3D Admin Ban Hammers!)
-- Source: "FREE" | "COINS" | "CASE" | "ROBUX"
GameConfig.SHOP_ITEMS = {
	-- 1. TRAILS & PARTICLE AURAS
	{Id = "CyanTrail",          Name = "Diamond Aura",        Category = "Trail",  Rarity = "UNCOMMON",  Source = "COINS", Price = 35,   Color = Color3.fromRGB(48, 238, 255),  Desc = "Clean diamond-cyan light ribbon"},
	{Id = "GoldTrail",          Name = "Royal Gold Trail",    Category = "Trail",  Rarity = "RARE",      Source = "COINS", Price = 65,   Color = Color3.fromRGB(255, 206, 56),  Desc = "Gleaming golden bullion trail"},
	{Id = "HackerTrail",        Name = "Matrix Neon",         Category = "Trail",  Rarity = "EPIC",      Source = "COINS", Price = 115,  Color = Color3.fromRGB(70, 255, 110),  ParticleKind = "MatrixBits",     Desc = "Hacker neon ribbon + glitch pixels"},
	{Id = "RedstoneSparkTrail", Name = "Redstone Circuit",    Category = "Trail",  Rarity = "UNCOMMON",  Source = "CASE",  Price = 0,    Color = Color3.fromRGB(242, 48, 58),   ParticleKind = "RedstoneSparks", CaseName = "Hacker Case",   Desc = "Powered redstone dust & sparks"},
	{Id = "EmeraldTradeAura",   Name = "Emerald Trader Aura", Category = "Trail",  Rarity = "RARE",      Source = "CASE",  Price = 0,    Color = Color3.fromRGB(46, 232, 102),  ParticleKind = "EmeraldGems",    CaseName = "Hacker Case",   Desc = "Villager emerald gems & aura"},
	{Id = "BaitDiamondAura",    Name = "Bait Mirage Aura",    Category = "Trail",  Rarity = "EPIC",      Source = "CASE",  Price = 0,    Color = Color3.fromRGB(64, 240, 255),  SecondaryColor = Color3.fromRGB(192, 84, 255), ParticleKind = "DiamondGlint", CaseName = "Tribunal Case", Desc = "Cyan-violet Admin bait shimmer"},
	{Id = "LavaAbyssAura",      Name = "Court Lava Embers",   Category = "Trail",  Rarity = "LEGENDARY", Source = "CASE",  Price = 0,    Color = Color3.fromRGB(255, 106, 24),  SecondaryColor = Color3.fromRGB(255, 214, 68), ParticleKind = "LavaEmbers",   CaseName = "Tribunal Case", Desc = "Molten Tribunal pit embers"},
	{Id = "XRayPhantomAura",    Name = "Ghost X-Ray Shroud",  Category = "Trail",  Rarity = "EPIC",      Source = "ROBUX", Price = 0,    RobuxPrice = 69,  ProductKey = "Cosmetic_XRayPhantomAura",  Color = Color3.fromRGB(92, 246, 255),  SecondaryColor = Color3.fromRGB(168, 76, 255), ParticleKind = "XRayCubes",    Desc = "Phantom wireframe X-Ray cubes"},
	{Id = "CommandBlockAura",   Name = "OP Command Aura",     Category = "Trail",  Rarity = "MYTHIC",    Source = "ROBUX", Price = 0,    RobuxPrice = 89,  ProductKey = "Cosmetic_CommandBlockAura", Color = Color3.fromRGB(255, 158, 56),  SecondaryColor = Color3.fromRGB(72, 244, 255), ParticleKind = "CommandRunes", Desc = "Server OP command-block aura"},

	-- 2. 3D BLOCKY HATS & HEADGEAR (Auto-hidden in 1st-person mining so vision stays 100% clear!)
	{Id = "MinerHardhat",   Name = "Digger Hardhat",      Category = "Hat", Rarity = "UNCOMMON",  Source = "COINS", Price = 45,  Color = Color3.fromRGB(255, 204, 46),  Desc = "Blocky gold helmet + mini lamp"},
	{Id = "XRayVisor",      Name = "X-Ray Goggles",       Category = "Hat", Rarity = "UNCOMMON",  Source = "CASE",  Price = 0,   Color = Color3.fromRGB(44, 248, 88),   CaseName = "Hacker Case",   Desc = "Glowing dual-lens X-Ray visor"},
	{Id = "DiamondHelmet",  Name = "Diamond Voxel Helm",  Category = "Hat", Rarity = "RARE",      Source = "CASE",  Price = 0,   Color = Color3.fromRGB(58, 238, 255),  CaseName = "Hacker Case",   Desc = "Iconic blocky diamond armor helm"},
	{Id = "SuspectHalo",    Name = "Innocent Halo",       Category = "Hat", Rarity = "RARE",      Source = "CASE",  Price = 0,   Color = Color3.fromRGB(255, 228, 92),  CaseName = "Tribunal Case", Desc = "'Totally innocent!' floating halo"},
	{Id = "GlitchHorns",    Name = "Exploit Glitch Horns",Category = "Hat", Rarity = "EPIC",      Source = "CASE",  Price = 0,   Color = Color3.fromRGB(196, 78, 255),  CaseName = "Hacker Case",   Desc = "Obsidian & neon-violet hacker horns"},
	{Id = "AdminCrown",     Name = "Supreme Judge Crown", Category = "Hat", Rarity = "MYTHIC",    Source = "CASE",  Price = 0,   Color = Color3.fromRGB(255, 196, 42),  CaseName = "Tribunal Case", Desc = "Royal gold & ruby Tribunal crown"},
	{Id = "VoidWardenHelm", Name = "Warden Deep Crown",   Category = "Hat", Rarity = "LEGENDARY", Source = "ROBUX", Price = 0,   RobuxPrice = 79, ProductKey = "Cosmetic_VoidWardenHelm", Color = Color3.fromRGB(38, 222, 236), Desc = "Deep-Dark sculk horns & core"},

	-- 3. CUSTOM BLENDER 3D PICKAXE SKINS (Works on back in Lobby, in 3rd-person & 1st-person ViewModel!)
	{Id = "RedstoneDrillPickaxe",   Name = "Redstone Overclock",    Category = "PickaxeSkin", Rarity = "RARE",      Source = "COINS", Price = 80,  Color = Color3.fromRGB(244, 52, 64),   Desc = "Blender 3D piston & redstone crystal pick"},
	{Id = "AmethystGeodePickaxe",   Name = "Crystal Geode Pick",    Category = "PickaxeSkin", Rarity = "EPIC",      Source = "COINS", Price = 135, Color = Color3.fromRGB(198, 88, 255),  Desc = "Blender 3D bursting amethyst crystal pick"},
	{Id = "EmeraldMerchantPickaxe", Name = "Villager Emerald Pick", Category = "PickaxeSkin", Rarity = "EPIC",      Source = "CASE",  Price = 0,   Color = Color3.fromRGB(52, 238, 114),  CaseName = "Hacker Case",   Desc = "Blender 3D faceted emerald & gold pick"},
	{Id = "XRayScannerPickaxe",     Name = "X-Ray Laser Pick",      Category = "PickaxeSkin", Rarity = "LEGENDARY", Source = "CASE",  Price = 0,   Color = Color3.fromRGB(44, 248, 88),   CaseName = "Hacker Case",   Desc = "Blender 3D holographic X-Ray laser pick"},
	{Id = "MoltenTribunalPickaxe",  Name = "Lava Tribunal Pick",    Category = "PickaxeSkin", Rarity = "LEGENDARY", Source = "CASE",  Price = 0,   Color = Color3.fromRGB(255, 108, 24),  CaseName = "Tribunal Case", Desc = "Blender 3D obsidian & molten lava pick"},
	{Id = "WardenSculkPickaxe",     Name = "Warden Sculk Reaper",   Category = "PickaxeSkin", Rarity = "LEGENDARY", Source = "ROBUX", Price = 0,   RobuxPrice = 89,  ProductKey = "Cosmetic_WardenSculkPickaxe",  Color = Color3.fromRGB(44, 238, 248), Desc = "Blender 3D Deep-Dark bone & sculk pick"},
	{Id = "CommandBlockPickaxe",    Name = "OP Command Pickaxe",    Category = "PickaxeSkin", Rarity = "MYTHIC",    Source = "ROBUX", Price = 0,   RobuxPrice = 119, ProductKey = "Cosmetic_CommandBlockPickaxe", Color = Color3.fromRGB(255, 156, 64), Desc = "Blender 3D Command-Block energy pick"},

	-- 4. CUSTOM BLENDER 3D ADMIN BAN HAMMERS
	{Id = "BanHammer",              Name = "Classic Hammer",     Category = "Hammer", Rarity = "COMMON",    Source = "FREE",  Price = 0,   Color = Color3.fromRGB(225, 55, 65),  Desc = "Standard issue Admin Ban Hammer"},
	{Id = "CyberBanHammer",         Name = "Cyber Hammer",       Category = "Hammer", Rarity = "RARE",      Source = "COINS", Price = 95,  Color = Color3.fromRGB(220, 50, 255), Desc = "Neon cyan & magenta crystal warhammer"},
	{Id = "GavelOfJustice",         Name = "Supreme Gold Gavel", Category = "Hammer", Rarity = "RARE",      Source = "CASE",  Price = 0,   Color = Color3.fromRGB(255, 206, 54), CaseName = "Tribunal Case", Desc = "High Judge oak & solid-gold gavel"},
	{Id = "GlitchBreaker",          Name = "404 Glitch Mallet",  Category = "Hammer", Rarity = "LEGENDARY", Source = "CASE",  Price = 0,   Color = Color3.fromRGB(76, 255, 132), CaseName = "Hacker Case",   Desc = "Matrix exploit-crusher warhammer"},
	{Id = "MagmaExecutioner",       Name = "Lava Executioner",   Category = "Hammer", Rarity = "LEGENDARY", Source = "CASE",  Price = 0,   Color = Color3.fromRGB(255, 98, 24),  CaseName = "Tribunal Case", Desc = "Forged in the Courtroom Lava Pit"},
	{Id = "EmeraldSovereignHammer", Name = "Villager Sovereign", Category = "Hammer", Rarity = "LEGENDARY", Source = "ROBUX", Price = 0,   RobuxPrice = 99,  ProductKey = "Cosmetic_EmeraldSovereignHammer", Color = Color3.fromRGB(48, 236, 108), Desc = "Faceted emerald & gold warhammer"},
	{Id = "VoidScytheHammer",       Name = "Admin Banisher 9000",Category = "Hammer", Rarity = "MYTHIC",    Source = "ROBUX", Price = 0,   RobuxPrice = 129, ProductKey = "Cosmetic_VoidScytheHammer",       Color = Color3.fromRGB(255, 58, 72),  Desc = "OP command-core Admin Warhammer"},
}

-- 100% Guaranteed Next-Round Role Passes (Developer Products — repeatable, saved in profile until consumed in a match!)
GameConfig.ROLE_PASSES = {
	{
		Id = "GuaranteedAdmin",
		Role = "ADMIN",
		Name = "100% Admin Pass",
		RobuxPrice = 39,
		ProductKey = "Role_GuaranteedAdmin",
		Color = Color3.fromRGB(255, 76, 82),
		Sprite = "CROWN",
		Desc = "100% guaranteed ADMIN next round! Token stays saved until used.",
	},
	{
		Id = "GuaranteedCheater",
		Role = "CHEATER",
		Name = "100% Cheater Pass",
		RobuxPrice = 35,
		ProductKey = "Role_GuaranteedCheater",
		Color = Color3.fromRGB(198, 86, 255),
		Sprite = "SKULL",
		Desc = "100% guaranteed CHEATER next round! Token stays saved until used.",
	},
}

-- Themed Cosmetic Cases / Crates (Purchasable with Robux OR earned Coins; Base weights sum to exact 100%!)
GameConfig.COSMETIC_CASES = {
	{
		Id = "HackerCase",
		Name = "Hacker & Miner Case",
		RobuxPrice = 49,
		CoinPrice = 75,
		DuplicateCoins = 35,
		ProductKey = "Case_Hacker",
		Color = Color3.fromRGB(70, 245, 130),
		Desc = "Emerald Pick, X-Ray Laser Pick, Goggles, Diamond Helm & 404 Mallet!",
		Drops = {
			{ItemId = "RedstoneSparkTrail",     Weight = 24},
			{ItemId = "XRayVisor",              Weight = 22},
			{ItemId = "DiamondHelmet",          Weight = 16},
			{ItemId = "EmeraldTradeAura",       Weight = 12},
			{ItemId = "EmeraldMerchantPickaxe", Weight = 12},
			{ItemId = "GlitchHorns",            Weight = 7},
			{ItemId = "XRayScannerPickaxe",     Weight = 4},
			{ItemId = "GlitchBreaker",          Weight = 3},
		},
	},
	{
		Id = "TribunalCase",
		Name = "Supreme Tribunal Case",
		RobuxPrice = 99,
		CoinPrice = 150,
		DuplicateCoins = 70,
		ProductKey = "Case_Tribunal",
		Color = Color3.fromRGB(255, 198, 48),
		Desc = "Lava Tribunal Pick, Gold Gavel, Halo, Lava Hammer & Admin Crown!",
		Drops = {
			{ItemId = "SuspectHalo",           Weight = 28},
			{ItemId = "GavelOfJustice",        Weight = 22},
			{ItemId = "BaitDiamondAura",       Weight = 18},
			{ItemId = "LavaAbyssAura",         Weight = 12},
			{ItemId = "MoltenTribunalPickaxe", Weight = 9},
			{ItemId = "MagmaExecutioner",      Weight = 7},
			{ItemId = "AdminCrown",            Weight = 4},
		},
	},
}

-- Centralized Roblox Developer Product Registry (Live Developer Product IDs for Universe 10793619431!)
GameConfig.ROBUX_PRODUCTS = {
	Role_GuaranteedAdmin            = {ProductId = 3752218683, RobuxPrice = 39,  Kind = "ROLE",     TargetId = "ADMIN",                  Name = "100% Admin Pass"},
	Role_GuaranteedCheater          = {ProductId = 3752218697, RobuxPrice = 35,  Kind = "ROLE",     TargetId = "CHEATER",                Name = "100% Cheater Pass"},
	Case_Hacker                     = {ProductId = 3752218703, RobuxPrice = 49,  Kind = "CASE",     TargetId = "HackerCase",             Name = "Hacker & Miner Case"},
	Case_Tribunal                   = {ProductId = 3752218706, RobuxPrice = 99,  Kind = "CASE",     TargetId = "TribunalCase",           Name = "Supreme Tribunal Case"},
	Cosmetic_XRayPhantomAura        = {ProductId = 3752218715, RobuxPrice = 69,  Kind = "COSMETIC", TargetId = "XRayPhantomAura",        Name = "Ghost X-Ray Shroud"},
	Cosmetic_VoidWardenHelm         = {ProductId = 3752218723, RobuxPrice = 79,  Kind = "COSMETIC", TargetId = "VoidWardenHelm",         Name = "Warden Deep Crown"},
	Cosmetic_CommandBlockAura       = {ProductId = 3752218726, RobuxPrice = 89,  Kind = "COSMETIC", TargetId = "CommandBlockAura",       Name = "OP Command Aura"},
	Cosmetic_EmeraldSovereignHammer = {ProductId = 3752218731, RobuxPrice = 99,  Kind = "COSMETIC", TargetId = "EmeraldSovereignHammer", Name = "Villager Sovereign Hammer"},
	Cosmetic_VoidScytheHammer       = {ProductId = 3752218734, RobuxPrice = 129, Kind = "COSMETIC", TargetId = "VoidScytheHammer",       Name = "Admin Banisher 9000"},
	Cosmetic_WardenSculkPickaxe     = {ProductId = 3752218740, RobuxPrice = 89,  Kind = "COSMETIC", TargetId = "WardenSculkPickaxe",     Name = "Warden Sculk Reaper Pick"},
	Cosmetic_CommandBlockPickaxe    = {ProductId = 3752218746, RobuxPrice = 119, Kind = "COSMETIC", TargetId = "CommandBlockPickaxe",    Name = "OP Command Pickaxe"},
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

function GameConfig.GetCosmeticCase(caseId: string)
	for _, c in ipairs(GameConfig.COSMETIC_CASES) do
		if c.Id == caseId then
			return c
		end
	end
	return nil
end

function GameConfig.GetProductByRobuxId(productId: number)
	if type(productId) ~= "number" or productId <= 0 then
		return nil, nil
	end
	for key, prod in pairs(GameConfig.ROBUX_PRODUCTS) do
		if prod.ProductId == productId then
			return key, prod
		end
	end
	return nil, nil
end

-- Computes up-to-date numerical % odds summing to 100% (prioritizes unowned items so players never get 0-value rolls!)
function GameConfig.ComputeCaseOdds(caseId: string, ownedMap: {[string]: boolean}?)
	local caseDef = GameConfig.GetCosmeticCase(caseId)
	if not caseDef then
		return {}, true
	end
	local owned = ownedMap or {}
	local unownedWeight = 0
	local totalWeight = 0
	for _, d in ipairs(caseDef.Drops) do
		totalWeight += d.Weight
		if not owned[d.ItemId] then
			unownedWeight += d.Weight
		end
	end
	local allOwned = (unownedWeight <= 0)
	local denom = allOwned and math.max(1, totalWeight) or unownedWeight
	local out = {}
	for _, d in ipairs(caseDef.Drops) do
		local isOwned = (owned[d.ItemId] == true)
		local activeWeight = (allOwned or not isOwned) and d.Weight or 0
		local pct = (activeWeight / denom) * 100
		table.insert(out, {
			ItemId = d.ItemId,
			BaseWeight = d.Weight,
			ActiveWeight = activeWeight,
			Percent = pct,
			Owned = isOwned,
		})
	end
	return out, allOwned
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

function GameConfig.GetCheaterCount(_totalMiners: number): number
	return 1 -- Strictly 1 Cheater and 1 Admin per round; all remaining players are Diggers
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
