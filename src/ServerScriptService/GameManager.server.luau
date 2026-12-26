-- Server GameManager for EXPOSED! Admin vs. Cheater
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local SocialService = game:GetService("SocialService")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))

-- Detect whether this cloud server instance is a Public/VIP Hub Lobby ("HUB") or an Isolated Match Server ("MATCH")!
local isDedicatedMatchPlace = (GameConfig.MATCH_PLACE_ID and GameConfig.HUB_PLACE_ID
	and GameConfig.MATCH_PLACE_ID > 0
	and GameConfig.MATCH_PLACE_ID ~= GameConfig.HUB_PLACE_ID
	and game.PlaceId == GameConfig.MATCH_PLACE_ID)
local isReservedCloudServer = (not RunService:IsStudio())
	and (game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0)
local SERVER_MODE: string = (isDedicatedMatchPlace or isReservedCloudServer) and "MATCH" or "HUB"

local ToonyVisualsService = require(script.Parent:WaitForChild("ToonyVisualsService"))
ToonyVisualsService.EnsureInstalledForMode(SERVER_MODE == "MATCH")
local VoxelMineService = require(script.Parent:WaitForChild("VoxelMineService"))
local BotMinerService = require(script.Parent:WaitForChild("BotMinerService"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ToolsAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Tools")

local MineBlockRequest     = Remotes:WaitForChild("MineBlockRequest")
local BlockMineFeedback    = Remotes:WaitForChild("BlockMineFeedback")
local ToggleCheatRequest   = Remotes:WaitForChild("ToggleCheatRequest")
local XRaySync             = Remotes:WaitForChild("XRaySync")
local AdminActionRequest   = Remotes:WaitForChild("AdminActionRequest")
local AdminAttackEffect    = Remotes:WaitForChild("AdminAttackEffect")
local AdminTelemetrySync   = Remotes:WaitForChild("AdminTelemetrySync")
local AdminAlert           = Remotes:WaitForChild("AdminAlert")
local ReportSuspectRequest = Remotes:WaitForChild("ReportSuspectRequest")
local GameStateSync        = Remotes:WaitForChild("GameStateSync")
local TrialUpdate          = Remotes:WaitForChild("TrialUpdate")
local VoteRequest          = Remotes:WaitForChild("VoteRequest")
local EmoteRequest         = Remotes:WaitForChild("EmoteRequest")
local EmoteBroadcast       = Remotes:WaitForChild("EmoteBroadcast")
local ShopActionRequest    = Remotes:WaitForChild("ShopActionRequest")
local ProfileSync          = Remotes:WaitForChild("ProfileSync")
local RolePrefRequest      = Remotes:WaitForChild("RolePrefRequest")
local PlaySFX              = Remotes:WaitForChild("PlaySFX")

local CaseRollResult = Remotes:FindFirstChild("CaseRollResult")
if not CaseRollResult then
	CaseRollResult = Instance.new("RemoteEvent")
	CaseRollResult.Name = "CaseRollResult"
	CaseRollResult.Parent = Remotes
end

local HubTeleportRequest = Remotes:FindFirstChild("HubTeleportRequest")
if not HubTeleportRequest then
	HubTeleportRequest = Instance.new("RemoteEvent")
	HubTeleportRequest.Name = "HubTeleportRequest"
	HubTeleportRequest.Parent = Remotes
end

local TeleportStatus = Remotes:FindFirstChild("TeleportStatus")
if not TeleportStatus then
	TeleportStatus = Instance.new("RemoteEvent")
	TeleportStatus.Name = "TeleportStatus"
	TeleportStatus.Parent = Remotes
end

local matchManifestMap = nil
pcall(function()
	matchManifestMap = MemoryStoreService:GetSortedMap("ExposedMatchManifests_v1")
end)

-- Multi-Portal Hub State & Match Server Arrival/Return State
type HubPortalState = {
	id: number,
	players: {Player},
	timer: number,
	launching: boolean,
}
local portalStates: {[number]: HubPortalState} = {}
for idx, pCfg in ipairs(GameConfig.HUB_PORTALS or {}) do
	local pid = pCfg.Id or idx
	portalStates[pid] = {
		id = pid,
		players = {},
		timer = GameConfig.PORTAL_COUNTDOWN_TIME or 12,
		launching = false,
	}
end

local studioFallbackSquad: {Player}? = nil
local teleportingOut: {[Player]: boolean} = {}
local rematchVoters: {[Player]: boolean} = {}
local matchOriginVipServerId = ""
local matchExpectedSquadCount = 0
local minePreGenerated = false

-- Official 2026 Roblox SafeTeleport + TeleportInitFailed Retry Handler
local TELEPORT_ATTEMPT_LIMIT = 4
local TELEPORT_RETRY_DELAY = 1.2
local TELEPORT_FLOOD_DELAY = 10.0

local function safeTeleportPlayers(targetPlaceId: number, targetPlayers: {Player}, options: TeleportOptions?): (boolean, any)
	local valid: {Player} = {}
	for _, p in ipairs(targetPlayers) do
		if p and p.Parent then
			table.insert(valid, p)
		end
	end
	if #valid == 0 then
		return false, "No valid players"
	end

	local attempt = 0
	local success = false
	local result: any = nil
	repeat
		attempt += 1
		success, result = pcall(function()
			if options then
				return TeleportService:TeleportAsync(targetPlaceId, valid, options)
			else
				return TeleportService:TeleportAsync(targetPlaceId, valid)
			end
		end)
		if not success and attempt < TELEPORT_ATTEMPT_LIMIT then
			if RunService:IsStudio() and tostring(result):lower():find("studio", 1, true) then
				break
			end
			task.wait(TELEPORT_RETRY_DELAY)
		end
	until success or attempt >= TELEPORT_ATTEMPT_LIMIT

	if not success then
		warn(string.format("[GameManager] TeleportAsync failed (place %d): %s", targetPlaceId, tostring(result)))
	end
	return success, result
end

TeleportService.TeleportInitFailed:Connect(function(player, teleportResult, errorMessage, targetPlaceId, teleportOptions)
	warn(string.format("[GameManager] TeleportInitFailed for %s [%s]: %s", player.Name, teleportResult.Name, tostring(errorMessage)))
	if not player or not player.Parent then
		return
	end
	if teleportResult == Enum.TeleportResult.Flooded then
		task.wait(TELEPORT_FLOOD_DELAY)
	elseif teleportResult == Enum.TeleportResult.Failure then
		task.wait(TELEPORT_RETRY_DELAY)
	else
		-- Non-retryable failure (e.g. restricted expired VIP server): clear lock & fall back cleanly
		teleportingOut[player] = nil
		TeleportStatus:FireClient(player, {active = false})
		if SERVER_MODE == "MATCH" and targetPlaceId == (GameConfig.HUB_PLACE_ID or game.PlaceId) then
			-- Fallback to public Hub server if origin VIP server became inaccessible
			local pubOpts = Instance.new("TeleportOptions")
			pubOpts.ForcePublicServer = true
			safeTeleportPlayers(targetPlaceId, {player}, pubOpts)
		end
		return
	end
	if player and player.Parent then
		safeTeleportPlayers(targetPlaceId, {player}, teleportOptions)
	end
end)

-- DataStores (uses Player.UserId key with RTBF userIds metadata; gracefully falls back in unpublished local Studio places)
local profileStore = nil
local receiptStore = nil
pcall(function()
	profileStore = DataStoreService:GetDataStore("ExposedGameProfiles_v1")
	receiptStore = DataStoreService:GetDataStore("ExposedPurchaseReceipts_v1")
end)
local processedReceiptsCache: {[string]: boolean} = {}
local paidRandomRestricted: {[Player]: boolean} = {}
local profileLoadSucceeded: {[Player]: boolean} = {}
local profileDirty: {[Player]: boolean} = {}
local profileSaveInFlight: {[Player]: boolean} = {}
local warnedStudioApiDisabled = false

type PlayerProfile = {
	Coins: number,
	Wins: number,
	Owned: {[string]: boolean},
	EquippedTrail: string,
	EquippedHammer: string,
	EquippedHat: string,
	EquippedPickaxeSkin: string,
	RoleTokens: {[string]: number},
	ActiveGuaranteedRole: string,
	GuaranteedRoleActivatedAt: number,
	ResetVersion: number,
	PurchaseReceipts: {[string]: number},
}

type Actor = {
	id: string,
	name: string,
	isBot: boolean,
	player: Player?,
	role: string, -- "CHEATER" | "DIGGER"
	alive: boolean,
	coins: number,
	roundGold: number,
	roundPickaxe: string,
	roundUpgrades: {[string]: boolean},
	maxInventory: number,
	inventory: {string},
	quotaClaimed: boolean?,
	oresMined: number,
	rareOres: number,
	baitOres: number,
	reports: number,
	reportedUntil: number,
	breakTimes: {number},
	peakBpm: number,
	trail: {Vector3},
	cheats: {XRay: boolean, FastMine: boolean, SpeedReach: boolean},
	abilityTimers: {[string]: {activeUntil: number, cooldownUntil: number}}?,
	minePos: Vector3?,
}

local readyPlayers: {[Player]: boolean} = {}
local queuedPlayers: {Player} = {}
local lastQueueFullToast: {[Player]: number} = {}
local profiles: {[Player]: PlayerProfile} = {}
local rolePrefs: {[Player]: string} = {}
local lastMineTime: {[Player]: number} = {}
local lastFullAlertTime: {[Player]: number} = {}
local lastReportTime: {[Player]: number} = {}
local lastXRayScanPos: {[Player]: Vector3} = {}
local lastXRayScanTime: {[Player]: number} = {}

-- Active Round State
local currentPhase = "INTERMISSION" -- INTERMISSION | MINING | TRIAL | ROUND_END
local phaseTimer = GameConfig.INTERMISSION_TIME
local roundBanner = "Waiting for miners..."
local adminPlayer: Player? = nil
local adminVanished = false
local adminLivePos: Vector3? = nil
local adminStrikes = GameConfig.ADMIN_MAX_STRIKES
local lastBaitTime = 0
local lastTrialEndTime = 0
local actors: {[string]: Actor} = {}
local playerToActorId: {[Player]: string} = {}
local cheaterActorIds: {[string]: boolean} = {}
local diggerTeamQuota = GameConfig.DIGGER_QUOTA
local diggerTeamProgress = 0
local diggerTeamCount = 0
local diggerQuotaCompleted = false
local cheaterTeamQuota = GameConfig.CHEATER_QUOTA
local cheaterTeamProgress = 0
local cheaterTeamCount = 0

-- Developer / Admin Cheat Panel Force-Start State
local devForceStartPending = false
local devForceStartRole = "AUTO" -- "AUTO" | "ADMIN" | "CHEATER" | "DIGGER"
local devForceTriggerPlayer: Player? = nil

local function isDevAuthorized(player: Player): boolean
	if not player then return false end
	if RunService:IsStudio() then return true end
	if player.UserId == 2926778517 then return true end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		if ok and type(rank) == "number" and rank >= 250 then
			return true
		end
	end
	return false
end

local function getAliveCheaterCount(): number
	local n = 0
	for cid in pairs(cheaterActorIds) do
		local act = actors[cid]
		if act and act.alive then
			n += 1
		end
	end
	return n
end

local function getAllCheaterNames(): string
	local names = {}
	for cid in pairs(cheaterActorIds) do
		local act = actors[cid]
		if act then
			table.insert(names, act.name)
		end
	end
	table.sort(names)
	return (#names > 0) and table.concat(names, ", ") or "Unknown"
end

-- Active Trial State
local trialSuspectId: string? = nil
local trialVotes: {[string]: string} = {} -- voterKey -> "GUILTY" | "INNOCENT"
local trialTriggered = false
local trialResolved = false
local trialFinished = false
local roundWinner: string? = nil -- "ADMIN_TEAM" | "CHEATER"
local roundWinReason = ""

-- ============================================================
-- PROFILES, LEADERSTATS & COSMETICS
-- ============================================================
local function defaultProfile(): PlayerProfile
	return {
		Coins = GameConfig.STARTING_COINS or 15,
		Wins = 0,
		Owned = {
			BanHammer = true,
		},
		EquippedTrail = "",
		EquippedHammer = "BanHammer",
		EquippedHat = "",
		EquippedPickaxeSkin = "",
		RoleTokens = {
			ADMIN = 0,
			CHEATER = 0,
		},
		ActiveGuaranteedRole = "",
		GuaranteedRoleActivatedAt = 0,
		ResetVersion = 0,
		PurchaseReceipts = {},
	}
end

local function updateLeaderstats(player: Player)
	local prof = profiles[player]
	if not prof then return end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
		local c = Instance.new("IntValue") c.Name = "Coins" c.Parent = ls
		local w = Instance.new("IntValue") w.Name = "Wins" w.Parent = ls
	end
	local cv = ls:FindFirstChild("Coins")
	local wv = ls:FindFirstChild("Wins")
	if cv then cv.Value = math.floor(prof.Coins) end
	if wv then wv.Value = math.floor(prof.Wins) end
end

local function syncProfile(player: Player)
	local prof = profiles[player]
	if not prof then return end
	updateLeaderstats(player)
	ProfileSync:FireClient(player, {
		Coins = math.floor(prof.Coins),
		Wins = math.floor(prof.Wins),
		Owned = prof.Owned,
		EquippedTrail = prof.EquippedTrail,
		EquippedHammer = prof.EquippedHammer,
		EquippedHat = prof.EquippedHat or "",
		EquippedPickaxeSkin = prof.EquippedPickaxeSkin or "",
		RoleTokens = {
			ADMIN = math.max(0, math.floor((prof.RoleTokens and prof.RoleTokens.ADMIN) or 0)),
			CHEATER = math.max(0, math.floor((prof.RoleTokens and prof.RoleTokens.CHEATER) or 0)),
		},
		ActiveGuaranteedRole = prof.ActiveGuaranteedRole or "",
		RolePref = rolePrefs[player] or "AUTO",
		PaidRandomRestricted = (paidRandomRestricted[player] == true),
		IsStudio = RunService:IsStudio(),
		IsDev = isDevAuthorized(player),
	})
end

local PARTICLE_PRESETS: {[string]: {c1: Color3, c2: Color3, rate: number, size0: number, speed: NumberRange}} = {
	MatrixBits     = {c1 = Color3.fromRGB(90, 255, 130),  c2 = Color3.fromRGB(26, 168, 72),   rate = 12, size0 = 0.24, speed = NumberRange.new(1.5, 3.4)},
	RedstoneSparks = {c1 = Color3.fromRGB(255, 92, 98),   c2 = Color3.fromRGB(178, 18, 28),   rate = 14, size0 = 0.22, speed = NumberRange.new(1.8, 3.8)},
	EmeraldGems    = {c1 = Color3.fromRGB(142, 255, 178), c2 = Color3.fromRGB(36, 198, 86),   rate = 11, size0 = 0.28, speed = NumberRange.new(1.2, 2.8)},
	DiamondGlint   = {c1 = Color3.fromRGB(110, 248, 255), c2 = Color3.fromRGB(196, 88, 255),  rate = 14, size0 = 0.26, speed = NumberRange.new(1.5, 3.2)},
	LavaEmbers     = {c1 = Color3.fromRGB(255, 228, 92),  c2 = Color3.fromRGB(255, 76, 18),   rate = 16, size0 = 0.28, speed = NumberRange.new(2.4, 4.8)},
	XRayCubes      = {c1 = Color3.fromRGB(96, 252, 255),  c2 = Color3.fromRGB(172, 78, 255),  rate = 15, size0 = 0.30, speed = NumberRange.new(1.4, 3.0)},
	CommandRunes   = {c1 = Color3.fromRGB(255, 184, 68),  c2 = Color3.fromRGB(72, 246, 255),  rate = 18, size0 = 0.32, speed = NumberRange.new(1.8, 3.8)},
}

local function applyCosmeticHat(player: Player)
	local prof = profiles[player]
	local char = player.Character
	if not prof or not char then return end
	local head = char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end

	for _, c in char:GetChildren() do
		if c.Name == "EquippedCustomHat" then
			c:Destroy()
		end
	end

	local hatId = prof.EquippedHat or ""
	if hatId == "" or not prof.Owned[hatId] then return end

	local acc = ToonyVisualsService.BuildCosmeticHatAccessory(hatId)
	if not acc then return end
	local handle = acc:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		acc:Destroy()
		return
	end

	handle.CFrame = head.CFrame
	acc.Parent = char
	-- Remove any auto-weld created by Humanoid and lock Handle 1:1 to Head center via C0/C1 Weld!
	for _, ch in ipairs(handle:GetChildren()) do
		if ch:IsA("Weld") or ch:IsA("WeldConstraint") then
			if ch.Part0 == head or ch.Part1 == head then
				ch:Destroy()
			end
		end
	end
	local w = Instance.new("Weld")
	w.Name = "AccessoryWeld"
	w.Part0 = head
	w.Part1 = handle
	w.C0 = CFrame.identity
	w.C1 = CFrame.identity
	w.Parent = handle

	if char:GetAttribute("AdminVanished") == true then
		for _, d in acc:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = 1
			elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") then
				d.Enabled = false
			end
		end
	end
end

local function removeLobbyBackPickaxe(player: Player)
	local char = player.Character
	if not char then return end
	for _, c in ipairs(char:GetChildren()) do
		if c.Name == "LobbyBackPickaxe" then
			c:Destroy()
		end
	end
end

local function applyLobbyBackPickaxe(player: Player)
	removeLobbyBackPickaxe(player)
	local prof = profiles[player]
	local char = player.Character
	if not prof or not char then return end

	local inActiveMatch = (currentPhase == "MINING" or currentPhase == "TRIAL")
		and ((player == adminPlayer) or (playerToActorId[player] ~= nil))
	if inActiveMatch then
		return
	end

	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end

	local pickId = (prof.EquippedPickaxeSkin and prof.EquippedPickaxeSkin ~= "" and prof.Owned[prof.EquippedPickaxeSkin])
		and prof.EquippedPickaxeSkin or "WoodPickaxe"
	local backModel = ToonyVisualsService.BuildLobbyBackPickaxe(pickId)
	if not backModel then return end
	local mount = backModel:FindFirstChild("BackMount")
	if not mount or not mount:IsA("BasePart") then
		backModel:Destroy()
		return
	end

	mount.CFrame = torso.CFrame
	backModel.Parent = char
	local w = Instance.new("Weld")
	w.Name = "BackPickaxeWeld"
	w.Part0 = torso
	w.Part1 = mount
	w.C0 = CFrame.identity
	w.C1 = CFrame.identity
	w.Parent = mount
end

local function applyCosmeticTrail(player: Player)
	local prof = profiles[player]
	local char = player.Character
	if not prof or not char then return end
	applyCosmeticHat(player)
	applyLobbyBackPickaxe(player)

	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	for _, c in hrp:GetChildren() do
		if c.Name == "CosmeticTrail" or c.Name == "CosmeticParticles" or c.Name == "TrailAtt0" or c.Name == "TrailAtt1" then
			c:Destroy()
		end
	end
	if prof.EquippedTrail == "" then return end
	local item = GameConfig.GetShopItem(prof.EquippedTrail)
	if not item then return end

	local isVanished = (char:GetAttribute("AdminVanished") == true)

	local a0 = Instance.new("Attachment")
	a0.Name = "TrailAtt0"
	a0.Position = Vector3.new(0, 1.2, 0)
	a0.Parent = hrp

	local a1 = Instance.new("Attachment")
	a1.Name = "TrailAtt1"
	a1.Position = Vector3.new(0, -1.2, 0)
	a1.Parent = hrp

	local tr = Instance.new("Trail")
	tr.Name = "CosmeticTrail"
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = 0.48
	tr.LightEmission = 0.85
	tr.Color = item.SecondaryColor
		and ColorSequence.new(item.Color, item.SecondaryColor)
		or ColorSequence.new(item.Color)
	tr.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 1)})
	tr.Enabled = not isVanished
	tr.Parent = hrp

	local pSpec = item.ParticleKind and PARTICLE_PRESETS[item.ParticleKind]
	if pSpec then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "CosmeticParticles"
		pe.Color = ColorSequence.new(pSpec.c1, pSpec.c2)
		pe.LightEmission = 0.9
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, pSpec.size0),
			NumberSequenceKeypoint.new(0.7, pSpec.size0 * 0.65),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.75, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.Lifetime = NumberRange.new(0.75, 1.35)
		pe.Rate = pSpec.rate
		pe.Speed = pSpec.speed
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Enabled = not isVanished
		pe.Parent = hrp
	end
end

local function isStudioApiBlockedError(err: any): boolean
	local msg = tostring(err or "")
	return msg:find("StudioAccessToApisNotAllowed", 1, true) ~= nil
		or msg:find("403", 1, true) ~= nil
		or msg:find("not allowed", 1, true) ~= nil
end

local function trimPurchaseReceipts(receipts: {[string]: number}?): {[string]: number}
	local clean: {[string]: number} = {}
	if type(receipts) ~= "table" then
		return clean
	end
	local entries: {{k: string, t: number}} = {}
	for k, v in pairs(receipts) do
		if type(k) == "string" then
			table.insert(entries, {k = k, t = tonumber(v) or 0})
		end
	end
	table.sort(entries, function(a, b)
		return a.t > b.t
	end)
	local limit = math.min(#entries, 120)
	for i = 1, limit do
		clean[entries[i].k] = entries[i].t
	end
	return clean
end

local function loadProfile(player: Player)
	-- Query per-user PolicyService regulations for paid random items (lootboxes/cases)
	local restricted = false
	local polOk, polInfo = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if polOk and type(polInfo) == "table" and polInfo.ArePaidRandomItemsRestricted == true then
		restricted = true
	end
	paidRandomRestricted[player] = restricted

	local prof = defaultProfile()
	local loadedFromCloud = false
	if profileStore then
		local key = "PlayerData_" .. tostring(player.UserId)
		local lastErr: any = nil
		for attempt = 1, 3 do
			local ok, saved = pcall(function()
				return profileStore:GetAsync(key)
			end)
			if ok then
				loadedFromCloud = true
				if type(saved) == "table" then
					prof.Coins = tonumber(saved.Coins) or prof.Coins
					prof.Wins = tonumber(saved.Wins) or prof.Wins
					prof.ResetVersion = math.max(0, math.floor(tonumber(saved.ResetVersion) or 0))
					if type(saved.Owned) == "table" then
						for k, v in pairs(saved.Owned) do
							if v == true and GameConfig.GetShopItem(k) then
								prof.Owned[k] = true
							end
						end
					end
					prof.Owned.BanHammer = true
					if type(saved.EquippedTrail) == "string" and (saved.EquippedTrail == "" or prof.Owned[saved.EquippedTrail]) then
						prof.EquippedTrail = saved.EquippedTrail
					end
					if type(saved.EquippedHammer) == "string" and prof.Owned[saved.EquippedHammer] then
						prof.EquippedHammer = saved.EquippedHammer
					end
					if type(saved.EquippedHat) == "string" and (saved.EquippedHat == "" or prof.Owned[saved.EquippedHat]) then
						prof.EquippedHat = saved.EquippedHat
					end
					if type(saved.EquippedPickaxeSkin) == "string" and (saved.EquippedPickaxeSkin == "" or prof.Owned[saved.EquippedPickaxeSkin]) then
						prof.EquippedPickaxeSkin = saved.EquippedPickaxeSkin
					end
					if type(saved.RoleTokens) == "table" then
						prof.RoleTokens.ADMIN = math.max(0, math.floor(tonumber(saved.RoleTokens.ADMIN) or 0))
						prof.RoleTokens.CHEATER = math.max(0, math.floor(tonumber(saved.RoleTokens.CHEATER) or 0))
					end
					if saved.ActiveGuaranteedRole == "ADMIN" and prof.RoleTokens.ADMIN > 0 then
						prof.ActiveGuaranteedRole = "ADMIN"
						prof.GuaranteedRoleActivatedAt = os.clock()
					elseif saved.ActiveGuaranteedRole == "CHEATER" and prof.RoleTokens.CHEATER > 0 then
						prof.ActiveGuaranteedRole = "CHEATER"
						prof.GuaranteedRoleActivatedAt = os.clock()
					end
					if type(saved.PurchaseReceipts) == "table" then
						prof.PurchaseReceipts = trimPurchaseReceipts(saved.PurchaseReceipts)
						for rk in pairs(prof.PurchaseReceipts) do
							processedReceiptsCache[rk] = true
						end
					end
				end
				break
			else
				lastErr = saved
				if isStudioApiBlockedError(saved) then
					if not warnedStudioApiDisabled then
						warnedStudioApiDisabled = true
						warn("[GameManager] DataStore Studio API access is disabled. Enable 'Game Settings -> Security -> Enable Studio Access to API Services' to persist purchases in Studio playtests (live Roblox servers always persist!).")
					end
					break
				end
				if attempt < 3 then
					task.wait(0.6 * attempt)
				end
			end
		end
		if not loadedFromCloud and lastErr and not isStudioApiBlockedError(lastErr) then
			warn(string.format("[GameManager] Failed to load profile for %s (%d): %s", player.Name, player.UserId, tostring(lastErr)))
		end
	end

	profileLoadSucceeded[player] = loadedFromCloud
	profileDirty[player] = false
	profiles[player] = prof
	if not rolePrefs[player] then
		rolePrefs[player] = "AUTO"
	end
	syncProfile(player)
end

local function saveProfile(player: Player, opts: {forceMerge: boolean?}?): boolean
	local prof = profiles[player]
	if not prof or not profileStore then return false end
	profileDirty[player] = true

	local forceMerge = (opts ~= nil and opts.forceMerge == true)
	-- Never overwrite existing cloud purchases if initial GetAsync failed (unless merging a newly paid purchase!)
	if not profileLoadSucceeded[player] and not forceMerge then
		return false
	end

	-- Wait briefly if another save for this player is already in flight
	local waitStart = os.clock()
	while profileSaveInFlight[player] and (os.clock() - waitStart) < 5 do
		task.wait(0.1)
	end
	profileSaveInFlight[player] = true

	local key = "PlayerData_" .. tostring(player.UserId)
	local uid = player.UserId
	local savedOk = false
	local lastErr: any = nil

	for attempt = 1, 3 do
		local ok, err = pcall(function()
			profileStore:UpdateAsync(key, function(oldData)
				local mergedOwned: {[string]: boolean} = {}
				local mergedReceipts: {[string]: number} = {}
				local localResetVer = prof.ResetVersion or 0
				local oldResetVer = (type(oldData) == "table" and tonumber(oldData.ResetVersion)) or 0

				-- Union-merge Owned cosmetics unless an explicit Dev RESET_SKINS incremented ResetVersion!
				if type(oldData) == "table" and type(oldData.Owned) == "table" and localResetVer <= oldResetVer then
					for itemId, ownedFlag in pairs(oldData.Owned) do
						if ownedFlag == true and GameConfig.GetShopItem(itemId) then
							mergedOwned[itemId] = true
						end
					end
				end
				for itemId, ownedFlag in pairs(prof.Owned) do
					if ownedFlag == true and GameConfig.GetShopItem(itemId) then
						mergedOwned[itemId] = true
					end
				end
				mergedOwned.BanHammer = true

				-- Union-merge processed Robux receipts so paid purchases are strictly idempotent
				if type(oldData) == "table" and type(oldData.PurchaseReceipts) == "table" then
					for rk, ts in pairs(oldData.PurchaseReceipts) do
						mergedReceipts[rk] = tonumber(ts) or 0
					end
				end
				if type(prof.PurchaseReceipts) == "table" then
					for rk, ts in pairs(prof.PurchaseReceipts) do
						mergedReceipts[rk] = tonumber(ts) or os.time()
					end
				end

				-- Preserve existing coins/wins/tokens if force-merging on a session whose initial load had failed
				local outCoins = prof.Coins
				local outWins = prof.Wins
				local outTokens = {
					ADMIN = math.max(0, math.floor((prof.RoleTokens and prof.RoleTokens.ADMIN) or 0)),
					CHEATER = math.max(0, math.floor((prof.RoleTokens and prof.RoleTokens.CHEATER) or 0)),
				}
				if not profileLoadSucceeded[player] and type(oldData) == "table" then
					outCoins = math.max(tonumber(oldData.Coins) or 0, outCoins)
					outWins = math.max(tonumber(oldData.Wins) or 0, outWins)
					if type(oldData.RoleTokens) == "table" then
						outTokens.ADMIN = (tonumber(oldData.RoleTokens.ADMIN) or 0) + outTokens.ADMIN
						outTokens.CHEATER = (tonumber(oldData.RoleTokens.CHEATER) or 0) + outTokens.CHEATER
					end
				end

				local payload = {
					Coins = math.max(0, math.floor(outCoins)),
					Wins = math.max(0, math.floor(outWins)),
					Owned = mergedOwned,
					EquippedTrail = prof.EquippedTrail or "",
					EquippedHammer = prof.EquippedHammer or "BanHammer",
					EquippedHat = prof.EquippedHat or "",
					EquippedPickaxeSkin = prof.EquippedPickaxeSkin or "",
					RoleTokens = outTokens,
					ActiveGuaranteedRole = prof.ActiveGuaranteedRole or "",
					ResetVersion = math.max(localResetVer, oldResetVer),
					PurchaseReceipts = trimPurchaseReceipts(mergedReceipts),
					LastSavedAt = os.time(),
				}
				return payload, {uid}
			end)
		end)
		if ok then
			savedOk = true
			profileDirty[player] = false
			break
		else
			lastErr = err
			if isStudioApiBlockedError(err) then
				if not warnedStudioApiDisabled then
					warnedStudioApiDisabled = true
					warn("[GameManager] DataStore Studio API access is disabled. Enable 'Game Settings -> Security -> Enable Studio Access to API Services' to persist purchases in Studio playtests.")
				end
				break
			end
			if attempt < 3 then
				task.wait(0.6 * attempt)
			end
		end
	end

	profileSaveInFlight[player] = nil
	if not savedOk and lastErr and not isStudioApiBlockedError(lastErr) then
		warn(string.format("[GameManager] Failed to save profile for %s (%d): %s", player.Name, uid, tostring(lastErr)))
	end
	return savedOk
end

local function markProfileDirtyAndSave(player: Player)
	profileDirty[player] = true
	task.spawn(saveProfile, player)
end

-- ============================================================
-- CHARACTER HELPERS (TOOLS, VANISH, TELEPORT, FREEZE)
-- ============================================================
local function clearTools(player: Player)
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		for _, t in bp:GetChildren() do if t:IsA("Tool") then t:Destroy() end end
	end
	if player.Character then
		for _, t in player.Character:GetChildren() do if t:IsA("Tool") then t:Destroy() end end
	end
end

local function giveTool(player: Player, toolName: string, autoEquip: boolean)
	local template = ToolsAssets:FindFirstChild(toolName)
	if not template then return end
	local clone = template:Clone()
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		clone.Parent = bp
		if autoEquip and player.Character then
			local hum = player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				pcall(function() hum:EquipTool(clone) end)
			end
		end
	end
end

local function setCharacterVanished(player: Player, vanished: boolean)
	local char = player.Character
	if not char then return end
	char:SetAttribute("AdminVanished", vanished)
	for _, desc in char:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc.Name == "HumanoidRootPart" then
				desc.Transparency = 1
			else
				local origT = desc:GetAttribute("OrigTrans")
				desc.Transparency = vanished and 1 or (type(origT) == "number" and origT or 0)
			end
			if vanished then
				desc.CanCollide = false
			elseif desc.Name == "HumanoidRootPart" or desc.Name == "UpperTorso" or desc.Name == "LowerTorso" or desc.Name == "Torso" then
				desc.CanCollide = true
			end
		elseif desc:IsA("Decal") or desc:IsA("Texture") then
			desc.Transparency = vanished and 1 or 0
		elseif desc:IsA("Trail") or desc:IsA("ParticleEmitter") or desc:IsA("PointLight") then
			desc.Enabled = not vanished
		end
	end
end

local function getActorWalkSpeed(act: Actor?): number
	if not act then
		return GameConfig.BASE_WALKSPEED
	end
	if act.cheats and act.cheats.SpeedReach then
		return GameConfig.CHEAT_WALKSPEED
	end
	if act.roundUpgrades then
		if act.roundUpgrades.SwiftBoots2 then
			return GameConfig.BASE_WALKSPEED + 6
		elseif act.roundUpgrades.SwiftBoots1 then
			return GameConfig.BASE_WALKSPEED + 3
		end
	end
	return GameConfig.BASE_WALKSPEED
end

local function applyMinerHeadlamp(player: Player, enabled: boolean)
	local char = player.Character
	if not char then return end
	local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
	if not head or not head:IsA("BasePart") then return end

	for _, c in head:GetChildren() do
		if c.Name == "MinerHeadlampLight" or c.Name == "MinerHeadlampVisor" then
			c:Destroy()
		end
	end
	if not enabled then return end

	local light = Instance.new("PointLight")
	light.Name = "MinerHeadlampLight"
	light.Color = Color3.fromRGB(255, 240, 185)
	light.Brightness = 1.65
	light.Range = 36
	light.Shadows = false
	light.Parent = head

	local visor = Instance.new("Part")
	visor.Name = "MinerHeadlampVisor"
	visor.Size = Vector3.new(0.65, 0.34, 0.24)
	visor.Color = Color3.fromRGB(255, 246, 175)
	visor.Material = Enum.Material.Neon
	visor.CanCollide = false
	visor.CanQuery = false
	visor.CanTouch = false
	visor.Massless = true
	visor.CFrame = head.CFrame * CFrame.new(0, 0.42, -0.62)
	visor.Parent = head

	local w = Instance.new("WeldConstraint")
	w.Part0 = head
	w.Part1 = visor
	w.Parent = visor
end

local function setCharacterFrozen(player: Player, frozen: boolean)
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hrp:IsA("BasePart") then
		hrp.Anchored = frozen
	end
	if hum then
		if frozen then
			hum.WalkSpeed = 0
		else
			local aid = playerToActorId[player]
			local act = aid and actors[aid]
			hum.WalkSpeed = (currentPhase == "MINING") and getActorWalkSpeed(act) or GameConfig.BASE_WALKSPEED
		end
	end
end

local function teleportPlayer(player: Player, pos: Vector3, lookAtPos: Vector3?, settleSec: number?)
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hrp:IsA("BasePart") then
		if settleSec and settleSec > 0 then
			pcall(function()
				player:RequestStreamAroundAsync(pos, 1.5)
			end)
		end

		local targetPos = pos
		local targetCF = lookAtPos
			and CFrame.lookAt(targetPos, Vector3.new(lookAtPos.X, targetPos.Y, lookAtPos.Z))
			or CFrame.new(targetPos)

		local wasAnchored = hrp.Anchored
		if settleSec and settleSec > 0 then
			hrp.Anchored = true
		end

		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		char:PivotTo(targetCF)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero

		if hum then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end

		if settleSec and settleSec > 0 then
			task.delay(settleSec, function()
				if hrp and hrp.Parent and currentPhase == "MINING" then
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
					if not wasAnchored then
						hrp.Anchored = false
					end
				end
			end)
		end
	end
end

-- ============================================================
-- BROADCAST GAME STATE & TELEMETRY
-- ============================================================
local function getPlayerRole(player: Player): string
	if currentPhase == "INTERMISSION" or currentPhase == "ROUND_END" or currentPhase == "MATCH_ARRIVAL" then
		return "LOBBY"
	end
	if player == adminPlayer then
		return "ADMIN"
	end
	local aid = playerToActorId[player]
	local act = aid and actors[aid]
	if act then
		if not act.alive then return "SPECTATOR" end
		return act.role
	end
	return (SERVER_MODE == "HUB") and "LOBBY" or "SPECTATOR"
end

local function getPlayerPortalId(player: Player): number
	for pid, ps in pairs(portalStates) do
		for _, qp in ipairs(ps.players) do
			if qp == player then
				return pid
			end
		end
	end
	return 0
end

local function isPlayerQueued(player: Player): boolean
	return getPlayerPortalId(player) > 0
end

local function isPlayerInsidePortalBox(player: Player, pCfg: any): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then return false end
	local c = pCfg.Center
	local hs = pCfg.HalfSize
	local pos = hrp.Position
	return math.abs(pos.X - c.X) <= hs.X
		and math.abs(pos.Z - c.Z) <= hs.Z
		and pos.Y >= (c.Y - 3.0)
		and pos.Y <= (c.Y + hs.Y)
end

local function findStandingPortalId(player: Player): number
	for idx, pCfg in ipairs(GameConfig.HUB_PORTALS or {}) do
		local pid = pCfg.Id or idx
		if isPlayerInsidePortalBox(player, pCfg) then
			return pid
		end
	end
	return 0
end

local ROLE_PREF_BADGES: {[string]: {text: string, col: Color3}} = {
	AUTO    = {text = "[?] AUTO",   col = Color3.fromRGB(220, 226, 240)},
	ADMIN   = {text = "[+] ADMIN",  col = Color3.fromRGB(255, 92, 98)},
	CHEATER = {text = "[X] CHEAT",  col = Color3.fromRGB(205, 110, 255)},
	DIGGER  = {text = "[T] DIGGER", col = Color3.fromRGB(68, 226, 255)},
}

local function getPlayerPartyIdSafe(player: Player): string
	local ok, pid = pcall(function()
		return player.PartyId
	end)
	if ok and type(pid) == "string" then
		return pid
	end
	return ""
end

local function updateLobbyQueueVisuals()
	if SERVER_MODE == "MATCH" then return end
	local lobbyFolder = Workspace:FindFirstChild("Lobby")
	if not lobbyFolder then return end
	local portalsFolder = lobbyFolder:FindFirstChild("HubPortals")
	if not portalsFolder then return end

	local minP = GameConfig.MIN_PLAYERS_TO_START or 3
	local maxP = GameConfig.MAX_ROUND_PLAYERS or 10

	for idx, pCfg in ipairs(GameConfig.HUB_PORTALS or {}) do
		local pid = pCfg.Id or idx
		local ps = portalStates[pid]
		local pModel = portalsFolder:FindFirstChild("Portal_" .. tostring(pid))
		if ps and pModel then
			local count = #ps.players
			local hasEnough = (count >= minP)
			local isFull = (count >= maxP)
			local pTimer = math.max(1, math.ceil(ps.timer))

			local accentCol = pCfg.Accent or Color3.fromRGB(58, 224, 118)
			if ps.launching then
				accentCol = Color3.fromRGB(198, 92, 255)
			elseif isFull then
				accentCol = Color3.fromRGB(238, 76, 82)
			elseif count > 0 and not hasEnough then
				accentCol = Color3.fromRGB(242, 188, 56)
			end

			local qb = pModel:FindFirstChild("QueueBoard")
			if qb then
				for _, partName in ipairs({"BoardTrimTop", "BoardTrimBot", "BoardTrimL", "BoardTrimR"}) do
					local p = qb:FindFirstChild(partName)
					if p and p:IsA("BasePart") then
						p.Color = accentCol
					end
				end
				local screenBody = qb:FindFirstChild("ScreenBody")
				local sGui = screenBody and screenBody:FindFirstChild("QueueScreenGui")
				local root = sGui and sGui:FindFirstChild("Root")
				if root then
					local hdr = root:FindFirstChild("Header")
					local countBadge = hdr and hdr:FindFirstChild("CountBadge")
					local statusLbl = root:FindFirstChild("StatusLabel")
					local slotsGrid = root:FindFirstChild("SlotsGrid")

					if countBadge and countBadge:IsA("TextLabel") then
						countBadge.Text = string.format("%d / %d", count, maxP)
						countBadge.TextColor3 = isFull and Color3.fromRGB(255, 105, 110) or Color3.fromRGB(255, 224, 82)
					end
					if statusLbl and statusLbl:IsA("TextLabel") then
						if ps.launching then
							statusLbl.Text = "LAUNCHING ISOLATED MATCH SERVER..."
							statusLbl.TextColor3 = Color3.fromRGB(216, 138, 255)
						elseif count == 0 then
							statusLbl.Text = string.format("STEP INTO PORTAL #%d! (MIN %d PLAYERS)", pid, minP)
							statusLbl.TextColor3 = Color3.fromRGB(214, 234, 248)
						elseif not hasEnough then
							statusLbl.Text = string.format("WAITING (%d/%d) — NEED %d MORE TO LAUNCH!", count, minP, minP - count)
							statusLbl.TextColor3 = Color3.fromRGB(255, 214, 92)
						elseif isFull then
							statusLbl.Text = string.format("PORTAL FULL (%d/%d)! TELEPORTING IN %ds...", count, maxP, pTimer)
							statusLbl.TextColor3 = Color3.fromRGB(255, 118, 122)
						else
							statusLbl.Text = string.format("TELEPORTING TO MATCH IN %ds! (%d/%d)", pTimer, count, maxP)
							statusLbl.TextColor3 = Color3.fromRGB(115, 255, 178)
						end
					end

					if slotsGrid then
						for i = 1, maxP do
							local slot = slotsGrid:FindFirstChild("Slot_" .. tostring(i))
							if slot then
								local p = ps.players[i]
								local numLbl = slot:FindFirstChild("Num")
								local nameLbl = slot:FindFirstChild("PlayerName")
								local roleTag = slot:FindFirstChild("RoleTag")
								local st = slot:FindFirstChild("SlotStroke")

								if p and p.Parent then
									slot.BackgroundColor3 = Color3.fromRGB(22, 42, 46)
									if st and st:IsA("UIStroke") then st.Color = accentCol end
									if numLbl and numLbl:IsA("TextLabel") then
										numLbl.BackgroundColor3 = Color3.fromRGB(34, 152, 88)
										numLbl.TextColor3 = Color3.new(1, 1, 1)
									end
									if nameLbl and nameLbl:IsA("TextLabel") then
										nameLbl.Text = p.DisplayName or p.Name
										nameLbl.TextColor3 = Color3.new(1, 1, 1)
									end
									if roleTag and roleTag:IsA("TextLabel") then
										roleTag.Visible = true
										local pr = profiles[p]
										local armed = pr and pr.ActiveGuaranteedRole or ""
										local tok = (pr and pr.RoleTokens and armed ~= "" and pr.RoleTokens[armed]) or 0
										local partyId = getPlayerPartyIdSafe(p)
										if armed == "ADMIN" and tok > 0 then
											roleTag.Text = "[100% ADMIN]"
											roleTag.TextColor3 = Color3.fromRGB(255, 102, 108)
										elseif armed == "CHEATER" and tok > 0 then
											roleTag.Text = "[100% HACKER]"
											roleTag.TextColor3 = Color3.fromRGB(212, 116, 255)
										elseif partyId ~= "" then
											roleTag.Text = "[PARTY SQUAD]"
											roleTag.TextColor3 = Color3.fromRGB(98, 245, 162)
										else
											roleTag.Text = "[?] RANDOM"
											roleTag.TextColor3 = Color3.fromRGB(165, 228, 255)
										end
									end
								else
									slot.BackgroundColor3 = Color3.fromRGB(20, 25, 38)
									if st and st:IsA("UIStroke") then st.Color = Color3.fromRGB(52, 62, 84) end
									if numLbl and numLbl:IsA("TextLabel") then
										numLbl.BackgroundColor3 = Color3.fromRGB(30, 38, 56)
										numLbl.TextColor3 = Color3.fromRGB(130, 146, 176)
									end
									if nameLbl and nameLbl:IsA("TextLabel") then
										nameLbl.Text = "-- EMPTY --"
										nameLbl.TextColor3 = Color3.fromRGB(98, 110, 134)
									end
									if roleTag and roleTag:IsA("TextLabel") then
										roleTag.Visible = false
									end
								end
							end
						end
					end
				end
			end

			local qz = pModel:FindFirstChild("QueueZone")
			if qz then
				for _, child in qz:GetChildren() do
					if child:IsA("BasePart") then
						if string.sub(child.Name, 1, 7) == "ZoneRim" or string.sub(child.Name, 1, 8) == "ZoneWall" or child.Name == "CornerBeacon" then
							child.Color = accentCol
						end
					end
				end
				local floorPad = qz:FindFirstChild("QueueFloor")
				local fGui = floorPad and floorPad:FindFirstChild("QueueFloorGui")
				local fSub = fGui and fGui:FindFirstChild("FloorSub", true)
				if fSub and fSub:IsA("TextLabel") then
					if ps.launching then
						fSub.Text = "TELEPORTING SQUAD\nTO MATCH SERVER!"
					elseif isFull then
						fSub.Text = string.format("FULL (%d / %d)\nLAUNCHING IN %ds", count, maxP, pTimer)
					elseif hasEnough then
						fSub.Text = string.format("LAUNCHING IN %ds!\n%d / %d READY", pTimer, count, maxP)
					else
						fSub.Text = string.format("NEED %d+ PLAYERS\n%d / %d READY", minP, count, maxP)
					end
				end
			end
		end
	end
end

local function launchPortalSquadToMatchServer(portalIdx: number)
	local ps = portalStates[portalIdx]
	if not ps or ps.launching then return end
	local minP = GameConfig.MIN_PLAYERS_TO_START or 3
	local squad: {Player} = {}
	for _, p in ipairs(ps.players) do
		if p and p.Parent and readyPlayers[p] and not teleportingOut[p] then
			table.insert(squad, p)
		end
	end
	if #squad < minP then
		ps.timer = GameConfig.PORTAL_COUNTDOWN_TIME or 12
		return
	end

	ps.launching = true
	for _, p in ipairs(squad) do
		teleportingOut[p] = true
		PlaySFX:FireClient(p, "RareBell")
		TeleportStatus:FireClient(p, {
			active = true,
			title = "LAUNCHING ISOLATED MATCH SERVER",
			subtitle = string.format("Match Portal #%d  |  %d Players", portalIdx, #squad),
		})
	end
	updateLobbyQueueVisuals()

	-- Flush any unsaved cosmetic/role-pass purchases to DataStore BEFORE teleporting so Match Server reads fresh data!
	local pendingSaves = 0
	for _, p in ipairs(squad) do
		if profileDirty[p] then
			pendingSaves += 1
			task.spawn(function()
				pcall(saveProfile, p)
				pendingSaves -= 1
			end)
		end
	end
	local saveDeadline = os.clock() + 3.0
	while pendingSaves > 0 and os.clock() < saveDeadline do
		task.wait(0.08)
	end

	local targetMatchPlaceId = (GameConfig.MATCH_PLACE_ID and GameConfig.MATCH_PLACE_ID > 0) and GameConfig.MATCH_PLACE_ID or game.PlaceId
	local reservedServerId = HttpService:GenerateGUID(false)
	local isOriginVip = (not RunService:IsStudio()) and (game.PrivateServerId ~= "" and game.PrivateServerOwnerId ~= 0)
	local originVipId = isOriginVip and game.PrivateServerId or ""

	local expectedIds = {}
	for _, p in ipairs(squad) do
		if p and p.Parent then
			table.insert(expectedIds, p.UserId)
		end
	end
	if matchManifestMap then
		pcall(function()
			matchManifestMap:SetAsync(reservedServerId, {
				expectedIds = expectedIds,
				expectedCount = #expectedIds,
				originVipServerId = originVipId,
				portalId = portalIdx,
				createdAt = os.time(),
			}, 180)
		end)
	end

	local opts = Instance.new("TeleportOptions")
	opts.ReservedServerId = reservedServerId
	opts:SetTeleportData({
		serverTarget = "MATCH",
		expectedCount = #expectedIds,
		portalId = portalIdx,
		originVipServerId = originVipId,
	})

	local ok, _ = safeTeleportPlayers(targetMatchPlaceId, squad, opts)
	if not ok then
		for _, p in ipairs(squad) do
			teleportingOut[p] = nil
			if p and p.Parent then
				TeleportStatus:FireClient(p, {active = false})
			end
		end
		if RunService:IsStudio() then
			-- In local Studio Playtest where cloud TeleportAsync is unavailable, seamlessly simulate the Match Server in-place!
			for _, p in ipairs(squad) do
				if p and p.Parent then
					AdminAlert:FireClient(p, {
						kind = "UPGRADE",
						text = "⚡ Studio Local Fallback: Running Match Server simulation in Studio!",
					})
				end
			end
			studioFallbackSquad = squad
		else
			for _, p in ipairs(squad) do
				if p and p.Parent then
					AdminAlert:FireClient(p, {
						kind = "INFO",
						text = "Teleport busy — step back into the Match Portal to retry!",
					})
				end
			end
		end
	else
		-- Keep teleportingOut lock for 10s while Roblox transfers clients to the Reserved Match Server
		task.delay(10, function()
			for _, p in ipairs(squad) do
				teleportingOut[p] = nil
				if p and p.Parent then
					TeleportStatus:FireClient(p, {active = false})
				end
			end
		end)
	end

	table.clear(ps.players)
	ps.timer = GameConfig.PORTAL_COUNTDOWN_TIME or 12
	ps.launching = false
	updateLobbyQueueVisuals()
end

local function refreshHubPortals(dt: number): boolean
	if SERVER_MODE ~= "HUB" then return false end
	local changed = false
	local minP = GameConfig.MIN_PLAYERS_TO_START or 3
	local maxP = GameConfig.MAX_ROUND_PLAYERS or 10
	local defaultCd = GameConfig.PORTAL_COUNTDOWN_TIME or 12
	local fullCd = GameConfig.PORTAL_FULL_COUNTDOWN or 3
	local now = os.clock()

	-- 1. Remove players who stepped out of their portal or disconnected
	for pid, ps in pairs(portalStates) do
		if not ps.launching then
			local pCfg = (GameConfig.HUB_PORTALS and GameConfig.HUB_PORTALS[pid])
			for i = #ps.players, 1, -1 do
				local p = ps.players[i]
				if (not p.Parent) or (not readyPlayers[p]) or teleportingOut[p] or (not pCfg) or (not isPlayerInsidePortalBox(p, pCfg)) then
					table.remove(ps.players, i)
					changed = true
					if p and p.Parent and readyPlayers[p] and not teleportingOut[p] then
						PlaySFX:FireClient(p, "UiClick")
						AdminAlert:FireClient(p, {
							kind = "INFO",
							text = string.format("Left Match Portal #%d (%d/%d).", pid, #ps.players, maxP),
						})
					end
				end
			end
		end
	end

	-- 2. Add ready players standing inside any of the 3 Match Portals (keeping Roblox Party members together when room permits!)
	for _, p in ipairs(Players:GetPlayers()) do
		if readyPlayers[p] and not teleportingOut[p] and getPlayerPortalId(p) == 0 then
			local standPid = findStandingPortalId(p)
			if standPid > 0 then
				local ps = portalStates[standPid]
				if ps and not ps.launching then
					if #ps.players < maxP then
						table.insert(ps.players, p)
						changed = true
						PlaySFX:FireClient(p, "OreCollect")
						local cnt = #ps.players
						local joinMsg = (cnt < minP)
							and string.format("✅ PORTAL #%d (%d/%d) — Need %d more to launch Match Server!", standPid, cnt, minP, minP - cnt)
							or string.format("🚀 PORTAL #%d READY (%d/%d) — Teleporting in %ds!", standPid, cnt, maxP, math.max(1, math.ceil(ps.timer)))
						AdminAlert:FireClient(p, {kind = "QUEUE", text = joinMsg})

						-- Invite/notify same-server Party members which portal their party mate entered!
						local partyId = getPlayerPartyIdSafe(p)
						if partyId ~= "" then
							local okParty, members = pcall(function()
								return SocialService:GetPlayersByPartyId(partyId)
							end)
							if okParty and type(members) == "table" then
								for _, mp in ipairs(members) do
									if mp ~= p and mp.Parent and getPlayerPortalId(mp) == 0 then
										AdminAlert:FireClient(mp, {
											kind = "QUEUE",
											text = string.format("👥 Party mate %s entered MATCH PORTAL #%d!", p.DisplayName or p.Name, standPid),
										})
									end
								end
							end
						end
					elseif (not lastQueueFullToast[p]) or (now - lastQueueFullToast[p]) >= 3.5 then
						lastQueueFullToast[p] = now
						PlaySFX:FireClient(p, "MetalClang")
						AdminAlert:FireClient(p, {
							kind = "INFO",
							text = string.format("🚫 PORTAL #%d FULL (%d/%d)! Step into another Match Portal!", standPid, maxP, maxP),
						})
					end
				end
			end
		end
	end

	-- 3. Advance independent countdown timers & launch isolated Reserved Match Servers when ready!
	for pid, ps in pairs(portalStates) do
		if not ps.launching then
			local cnt = #ps.players
			if cnt < minP then
				if ps.timer ~= defaultCd then
					ps.timer = defaultCd
					changed = true
				end
			else
				if cnt >= maxP and ps.timer > fullCd then
					ps.timer = fullCd
				end
				local prevCeil = math.ceil(ps.timer)
				ps.timer = math.max(0, ps.timer - dt)
				if math.ceil(ps.timer) ~= prevCeil then
					changed = true
				end
				if ps.timer <= 0 then
					task.spawn(launchPortalSquadToMatchServer, pid)
				end
			end
		end
	end

	return changed
end

local function countRematchVotes(): number
	local n = 0
	for p, v in pairs(rematchVoters) do
		if v == true and p and p.Parent then
			n += 1
		end
	end
	return n
end

local function teleportPlayersToHub(targetPlayers: {Player})
	local valid: {Player} = {}
	for _, p in ipairs(targetPlayers) do
		if p and p.Parent and not teleportingOut[p] then
			teleportingOut[p] = true
			table.insert(valid, p)
		end
	end
	if #valid == 0 then return end

	-- Ensure all earned coins/wins/purchases are durably flushed before returning to Hub!
	local pending = 0
	for _, p in ipairs(valid) do
		if profileDirty[p] then
			pending += 1
			task.spawn(function()
				pcall(saveProfile, p)
				pending -= 1
			end)
		end
	end
	local deadline = os.clock() + 3.5
	while pending > 0 and os.clock() < deadline do
		task.wait(0.08)
	end

	for _, p in ipairs(valid) do
		if p and p.Parent then
			TeleportStatus:FireClient(p, {
				active = true,
				title = "RETURNING TO HUB LOBBY",
				subtitle = "Connecting to Public Village Hub...",
			})
		end
	end

	local hubPlaceId = (GameConfig.HUB_PLACE_ID and GameConfig.HUB_PLACE_ID > 0) and GameConfig.HUB_PLACE_ID or game.PlaceId
	local opts = Instance.new("TeleportOptions")
	if matchOriginVipServerId ~= "" and not RunService:IsStudio() then
		opts.VipServerId = matchOriginVipServerId
	elseif #valid == 1 then
		opts.ForcePublicServer = true
	end

	local ok, _ = safeTeleportPlayers(hubPlaceId, valid, opts)
	if not ok and matchOriginVipServerId ~= "" then
		-- Fallback to public Hub if origin VIP server closed
		local pubOpts = Instance.new("TeleportOptions")
		if #valid == 1 then
			pubOpts.ForcePublicServer = true
		end
		ok, _ = safeTeleportPlayers(hubPlaceId, valid, pubOpts)
	end

	if not ok then
		for _, p in ipairs(valid) do
			teleportingOut[p] = nil
			if p and p.Parent then
				TeleportStatus:FireClient(p, {active = false})
				if RunService:IsStudio() then
					AdminAlert:FireClient(p, {kind = "INFO", text = "⚡ Studio: Returned to Hub mode!"})
				end
			end
		end
	end
end

local function broadcastGameState()
	local suspectList = {}
	for id, act in pairs(actors) do
		if act.alive then
			table.insert(suspectList, {
				id = id,
				name = act.name,
				isBot = act.isBot,
			})
		end
	end
	table.sort(suspectList, function(a, b) return a.name < b.name end)

	local shredPos = (currentPhase == "MINING") and VoxelMineService.GetShredderPosition() or nil
	local portalsSummary = {}
	for idx, pCfg in ipairs(GameConfig.HUB_PORTALS or {}) do
		local pid = pCfg.Id or idx
		local ps = portalStates[pid]
		portalsSummary[idx] = {
			id = pid,
			count = ps and #ps.players or 0,
			timer = ps and math.max(1, math.ceil(ps.timer)) or (GameConfig.PORTAL_COUNTDOWN_TIME or 12),
			launching = ps and ps.launching or false,
		}
	end
	local rematchCnt = countRematchVotes()
	local effectiveMode = (SERVER_MODE == "HUB" and (currentPhase == "MINING" or currentPhase == "TRIAL")) and "STUDIO_MATCH" or SERVER_MODE

	for _, p in ipairs(Players:GetPlayers()) do
		local role = getPlayerRole(p)
		local aid = playerToActorId[p]
		local act = aid and actors[aid]
		local myPid = (SERVER_MODE == "HUB") and getPlayerPortalId(p) or 0
		local myPs = (myPid > 0) and portalStates[myPid] or nil

		-- Shared Team Quotas are STRICTLY hidden from the Admin (and each team only sees its own quota!)
		local isDigger = (role == "DIGGER")
		local isCheater = (role == "CHEATER")
		local teamProgress = isDigger and diggerTeamProgress or (isCheater and cheaterTeamProgress or nil)
		local teamQuota = isDigger and diggerTeamQuota or (isCheater and cheaterTeamQuota or nil)
		local teamCount = isDigger and diggerTeamCount or (isCheater and cheaterTeamCount or nil)
		local myContribution = (isDigger or isCheater) and (act and act.coins or 0) or nil

		local abilityState = nil
		if act and act.abilityTimers then
			local now = os.clock()
			abilityState = {}
			for abName, cfg in pairs(GameConfig.CHEAT_ABILITIES) do
				local st = act.abilityTimers[abName]
				local activeLeft = st and math.max(0, st.activeUntil - now) or 0
				local cdLeft = (st and activeLeft <= 0) and math.max(0, st.cooldownUntil - now) or 0
				abilityState[abName] = {
					activeLeft = math.floor(activeLeft * 10) / 10,
					cdLeft = math.floor(cdLeft * 10) / 10,
					duration = cfg.Duration,
					cooldown = cfg.Cooldown,
				}
			end
		end

		GameStateSync:FireClient(p, {
			phase = currentPhase,
			timer = math.max(0, math.ceil(phaseTimer)),
			banner = roundBanner,
			role = role,
			myActorId = aid,
			adminStrikes = adminStrikes,
			maxStrikes = GameConfig.ADMIN_MAX_STRIKES,
			adminVanished = (p == adminPlayer) and adminVanished or false,
			roundCoins = myContribution,
			roundGold = (isDigger or isCheater) and (act and act.roundGold or 0) or nil,
			roundPickaxe = (isDigger or isCheater) and (act and act.roundPickaxe or "WoodPickaxe") or nil,
			roundUpgrades = (isDigger or isCheater) and (act and act.roundUpgrades or nil) or nil,
			teamQuotaProgress = teamProgress,
			teamQuotaTarget = teamQuota,
			teamMemberCount = teamCount,
			quotaTarget = teamQuota,
			shredderPos = shredPos,
			suspects = suspectList,
			cheats = act and act.cheats or nil,
			abilities = abilityState,
			inventory = act and act.inventory or nil,
			maxInventory = (act and act.maxInventory) or GameConfig.INVENTORY_MAX_SLOTS,
			trialCooldown = math.max(0, math.ceil((lastTrialEndTime + GameConfig.TRIAL_COOLDOWN) - os.clock())),
			baitCooldown = math.max(0, math.ceil((lastBaitTime + GameConfig.BAIT_COOLDOWN) - os.clock())),
			reportCooldown = lastReportTime[p] and math.max(0, math.ceil((lastReportTime[p] + (GameConfig.REPORT_COOLDOWN or 60)) - os.clock())) or 0,
			rolePref = rolePrefs[p] or "AUTO",
			serverMode = effectiveMode,
			inQueue = (myPid > 0),
			portalId = myPid,
			queueCount = myPs and #myPs.players or 0,
			portalTimer = myPs and math.max(1, math.ceil(myPs.timer)) or (GameConfig.PORTAL_COUNTDOWN_TIME or 12),
			portalsSummary = portalsSummary,
			rematchVotes = rematchCnt,
			rematchVoted = (rematchVoters[p] == true),
			minRoundPlayers = GameConfig.MIN_PLAYERS_TO_START or 3,
			maxRoundPlayers = GameConfig.MAX_ROUND_PLAYERS or 10,
		})
	end
end

local function getEffectiveAdminMinePos(): Vector3?
	if not adminPlayer or not adminPlayer.Parent then return nil end
	if adminLivePos then
		return adminLivePos
	end
	local aHrp = adminPlayer.Character and adminPlayer.Character:FindFirstChild("HumanoidRootPart")
	if aHrp and aHrp:IsA("BasePart") then
		return aHrp.Position
	end
	return nil
end

local function refreshAdminOres()
	if currentPhase ~= "MINING" or not adminPlayer or not adminPlayer.Parent then return end
	local scanPos = getEffectiveAdminMinePos()
	if not scanPos then return end
	lastXRayScanPos[adminPlayer] = scanPos
	lastXRayScanTime[adminPlayer] = os.clock()
	local ores = VoxelMineService.GetHiddenOresNear(scanPos, GameConfig.ADMIN_RESOURCE_RANGE or (15 * GameConfig.BLOCK_SIZE), true)
	XRaySync:FireClient(adminPlayer, ores)
end

local function refreshActiveCheaterXRay()
	if currentPhase ~= "MINING" then return end
	local now = os.clock()
	local range = (GameConfig.CHEAT_ABILITIES.XRay and GameConfig.CHEAT_ABILITIES.XRay.Range) or (10 * GameConfig.BLOCK_SIZE)
	for _, act in pairs(actors) do
		if act.alive and not act.isBot and act.role == "CHEATER" and act.player and act.player.Parent and act.abilityTimers then
			if now < act.abilityTimers.XRay.activeUntil and act.player.Character then
				local hrp = act.player.Character:FindFirstChild("HumanoidRootPart")
				if hrp then
					lastXRayScanPos[act.player] = hrp.Position
					lastXRayScanTime[act.player] = now
					local ores = VoxelMineService.GetHiddenOresNear(hrp.Position, range, false)
					XRaySync:FireClient(act.player, ores)
				end
			end
		end
	end
end

local function awardShredderCoins(act: Actor, amount: number)
	if amount <= 0 then return end
	act.coins += amount
	act.roundGold = (act.roundGold or 0) + amount

	-- Persistent Lobby Coins are strictly awarded at endRound (+12 Win / +7 Loss)!
	-- Shredding ores awards Match Gold (for the underground Mine Trader) & fills the Shared Team Quota!
	if act.role == "DIGGER" then
		diggerTeamProgress += amount
		if not diggerQuotaCompleted and diggerTeamProgress >= diggerTeamQuota and currentPhase == "MINING" then
			diggerQuotaCompleted = true
			for _, other in pairs(actors) do
				if other.role == "DIGGER" and other.player and profiles[other.player] then
					AdminAlert:FireClient(other.player, {
						kind = "SHRED",
						text = "🏆 DIGGERS TEAM QUOTA COMPLETE! Admin & Diggers win the round!",
					})
					PlaySFX:FireClient(other.player, "RareBell")
				end
			end
			if not roundWinner then
				roundWinner = "ADMIN_TEAM"
				roundWinReason = string.format("Diggers completed the shared %d pt Team Quota!", diggerTeamQuota)
			end
		end
	elseif act.role == "CHEATER" then
		cheaterTeamProgress += amount
		if act.alive and cheaterTeamProgress >= cheaterTeamQuota and currentPhase == "MINING" and not roundWinner then
			roundWinner = "CHEATER"
			roundWinReason = (cheaterTeamCount > 1)
				and string.format("Cheaters completed their shared %d pt Team Quota!", cheaterTeamQuota)
				or string.format("%s hit the %d pt Cheater Quota!", act.name, cheaterTeamQuota)
		end
	end
end

local function depositActorInventory(act: Actor): (number, number)
	if not act or not act.alive or not act.inventory or #act.inventory == 0 then
		return 0, 0
	end

	local count = #act.inventory
	local totalCoins = 0
	local oreColors: {Color3} = {}
	for _, oreType in ipairs(act.inventory) do
		local def = GameConfig.BLOCKS[oreType]
		if def and def.IsOre then
			totalCoins += (def.Coins or 0)
			table.insert(oreColors, def.FleckColor or def.Color)
		end
	end
	table.clear(act.inventory)

	local hasFortune = (act.roundUpgrades and act.roundUpgrades.OreFortune == true)
	if hasFortune and totalCoins > 0 then
		totalCoins = math.floor(totalCoins * 1.25 + 0.5)
	end

	local shredPos = VoxelMineService.GetShredderPosition()
	VoxelMineService.PlayShredderEffect(oreColors)
	PlaySFX:FireAllClients("MetalClang", shredPos)

	if totalCoins > 0 then
		awardShredderCoins(act, totalCoins)
	end

	if act.player and act.player.Parent then
		PlaySFX:FireClient(act.player, (totalCoins >= 140) and "RareBell" or "OreCollect")
		local bonusTag = hasFortune and " (🍀+25%)" or ""
		AdminAlert:FireClient(act.player, {
			kind = "SHRED",
			text = string.format("⚙️ SHREDDED %d ORE%s -> +%d TEAM QUOTA & GOLD%s!", count, count == 1 and "" or "S", totalCoins, bonusTag),
		})
		-- Notify human teammates on the SAME team (NEVER the Admin!)
		if totalCoins > 0 then
			local curProg = (act.role == "CHEATER") and cheaterTeamProgress or diggerTeamProgress
			local curGoal = (act.role == "CHEATER") and cheaterTeamQuota or diggerTeamQuota
			for _, other in pairs(actors) do
				if other ~= act and other.role == act.role and other.alive and other.player and other.player.Parent then
					AdminAlert:FireClient(other.player, {
						kind = "SHRED",
						text = string.format("⚙️ %s deposited +%d to Team Quota (%d / %d)!", act.name, totalCoins, curProg, curGoal),
					})
				end
			end
		end
	end

	broadcastGameState()
	return count, totalCoins
end

local function recordBreakAndTelemetry(act: Actor, res: any, forcedFast: boolean?)
	local now = os.clock()
	table.insert(act.breakTimes, now)
	while #act.breakTimes > 0 and (now - act.breakTimes[1]) > 8 do
		table.remove(act.breakTimes, 1)
	end
	local bpm = #act.breakTimes / 8
	if forcedFast then
		bpm = math.max(bpm, 2.8)
	end
	if bpm > act.peakBpm then
		act.peakBpm = bpm
	end

	-- Stone & non-ores award 0 points. Ores go into the miner's ore bag and award points & Match Gold at the Shredder!
	if res.isOre then
		act.oresMined += 1
		local cap = act.maxInventory or GameConfig.INVENTORY_MAX_SLOTS
		if act.inventory and #act.inventory < cap then
			table.insert(act.inventory, res.displayType or "Coal")
		end
	end
	if res.isRare then
		act.rareOres += 1
		refreshAdminOres()
	end
	if res.isOre or res.isBait then
		refreshActiveCheaterXRay()
	end
	if res.isBait then
		act.baitOres += 1
		if adminPlayer and adminPlayer.Parent then
			AdminAlert:FireClient(adminPlayer, {
				kind = "BAIT",
				text = "BAIT VEIN MINED BY " .. act.name .. "! (" .. act.baitOres .. " bait blocks!)",
				pos = res.worldPos,
				suspectId = act.id,
			})
			PlaySFX:FireClient(adminPlayer, "AlertBeep")
		end
	end
end

local function recordTrailPoint(act: Actor, pos: Vector3)
	local n = #act.trail
	if n == 0 or (act.trail[n] - pos).Magnitude >= 4.5 then
		table.insert(act.trail, pos)
		if #act.trail > 18 then
			table.remove(act.trail, 1)
		end
	end
end

local function syncAdminTelemetryAndXRay()
	if currentPhase ~= "MINING" then return end

	-- 1. Update player positions into trail
	for _, act in pairs(actors) do
		if act.alive and not act.isBot and act.player and act.player.Character then
			local hrp = act.player.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				recordTrailPoint(act, hrp.Position)
				act.minePos = hrp.Position
			end
		end
	end

	-- 2. Send Telemetry + Trails + Active Baits + Nearby Valuable Resources to Admin ONLY
	local now = os.clock()
	if adminPlayer and adminPlayer.Parent then
		local payload = {}
		for id, act in pairs(actors) do
			if act.alive then
				local pos = nil
				if act.isBot then
					local b = BotMinerService.GetBot(id)
					if b and b.Root and b.Root.Parent then pos = b.Root.Position end
				elseif act.player and act.player.Character then
					local hrp = act.player.Character:FindFirstChild("HumanoidRootPart")
					if hrp then pos = hrp.Position end
				end
				local reportedLeft = math.max(0, (act.reportedUntil or 0) - now)
				table.insert(payload, {
					id = id,
					name = act.name,
					pos = pos,
					oresMined = act.oresMined,
					rareOres = act.rareOres,
					baitOres = act.baitOres,
					peakBpm = math.floor(act.peakBpm * 10) / 10,
					reports = act.reports,
					reportedActive = (reportedLeft > 0),
					reportedLeft = math.ceil(reportedLeft),
					trail = act.trail,
				})
			end
		end
		AdminTelemetrySync:FireClient(adminPlayer, {
			actors = payload,
			baits = VoxelMineService.GetActiveBaitOres(),
		})

		-- Continuously refresh nearby valuable resources (Gold, Diamond, Emerald) around Admin's live position!
		refreshAdminOres()
	end

	-- 3. Tick Cheater timed abilities & send Limited-Range All-Resources X-Ray ONLY while active!
	for _, act in pairs(actors) do
		if act.alive and not act.isBot and act.role == "CHEATER" and act.player and act.player.Parent and act.abilityTimers then
			local wasXRay = act.cheats.XRay
			local wasSpeed = act.cheats.SpeedReach
			act.cheats.XRay       = (now < act.abilityTimers.XRay.activeUntil)
			act.cheats.FastMine   = (now < act.abilityTimers.FastMine.activeUntil)
			act.cheats.SpeedReach = (now < act.abilityTimers.SpeedReach.activeUntil)

			if wasSpeed and not act.cheats.SpeedReach then
				local hum = act.player.Character and act.player.Character:FindFirstChildOfClass("Humanoid")
				if hum then hum.WalkSpeed = getActorWalkSpeed(act) end
			end

			if act.cheats.XRay and act.player.Character then
				local hrp = act.player.Character:FindFirstChild("HumanoidRootPart")
				if hrp then
					lastXRayScanPos[act.player] = hrp.Position
					lastXRayScanTime[act.player] = now
					local range = (GameConfig.CHEAT_ABILITIES.XRay and GameConfig.CHEAT_ABILITIES.XRay.Range) or (10 * GameConfig.BLOCK_SIZE)
					local ores = VoxelMineService.GetHiddenOresNear(hrp.Position, range, false)
					XRaySync:FireClient(act.player, ores)
				end
			elseif wasXRay and not act.cheats.XRay then
				lastXRayScanPos[act.player] = nil
				XRaySync:FireClient(act.player, {})
			end
		end
	end
end

-- ============================================================
-- COURTROOM EVIDENCE BOARD & BAN HAMMER ANIMATION
-- ============================================================
local function computeEvidence(suspect: Actor)
	local totalRare, count = 0, 0
	for _, act in pairs(actors) do
		if act.alive then
			totalRare += act.rareOres
			count += 1
		end
	end
	local avgRare = count > 0 and (math.floor((totalRare / count) * 10) / 10) or 0
	return {
		name = suspect.name,
		oresMined = suspect.oresMined,
		rareOres = suspect.rareOres,
		avgRare = avgRare,
		baitOres = suspect.baitOres,
		peakBpm = math.floor(suspect.peakBpm * 10) / 10,
		reports = suspect.reports,
	}
end

local function updateCourtroomEvidenceBoard(ev: any, guiltyCount: number, innocentCount: number, verdictText: string?)
	local court = Workspace:FindFirstChild("Courtroom")
	if not court then return end
	local evBoard = court:FindFirstChild("EvidenceBoard")
	if evBoard then
		local sg = evBoard:FindFirstChild("EvidenceGui")
		local root = sg and sg:FindFirstChild("Root")
		if root then
			local title = root:FindFirstChild("SuspectTitle")
			local body = root:FindFirstChild("EvidenceBody")
			local tally = root:FindFirstChild("VoteTally")
			local innerRim = root:FindFirstChild("InnerPixelRim")
			local rimStroke = innerRim and innerRim:FindFirstChildOfClass("UIStroke")

			local colGold    = Color3.fromRGB(242, 194, 54)
			local colCrimson = Color3.fromRGB(242, 66, 74)
			local colEmerald = Color3.fromRGB(62, 230, 114)
			local colCyan    = Color3.fromRGB(74, 224, 248)

			if title then
				title.Text = string.upper(verdictText or ("ON TRIAL: " .. tostring(ev.name)))
				if verdictText then
					local isG = string.find(string.upper(verdictText), "GUILTY") or string.find(string.upper(verdictText), "EXPOSED") or string.find(string.upper(verdictText), "FALSE")
					title.TextColor3 = isG and colCrimson or colEmerald
					if rimStroke then rimStroke.Color = title.TextColor3 end
				else
					title.TextColor3 = colGold
					if rimStroke then rimStroke.Color = colGold end
				end
			end

			if body then
				local baitFlag = (ev.baitOres > 0) and ("CAUGHT ON " .. ev.baitOres .. " BAIT ORE(S)!") or "0 (Clean)"
				local speedFlag = (ev.peakBpm >= 2.7) and (ev.peakBpm .. " blk/s [FAST-MINE SPIKE!]") or (ev.peakBpm .. " blk/s (Normal)")
				body.Text = string.format(
					"RARE ORES: %d  (Lobby Avg: %.1f)\nPEAK SPEED: %s\nADMIN BAIT ORES: %s\nREPORTS: %d   |   ORES MINED: %d",
					ev.rareOres, ev.avgRare, speedFlag, baitFlag, ev.reports, ev.oresMined
				)
			end

			-- Update 4 Structured Minecraft Evidence Telemetry Cards!
			local function setCard(cardName: string, valTxt: string, subTxt: string, accentCol: Color3)
				local card = root:FindFirstChild(cardName)
				if not card then return end
				local valLbl = card:FindFirstChild("CardValue")
				local subLbl = card:FindFirstChild("CardSub")
				local bar = card:FindFirstChild("AccentBar")
				local st = card:FindFirstChild("CardStroke")
				if valLbl and valLbl:IsA("TextLabel") then
					valLbl.Text = valTxt
					valLbl.TextColor3 = accentCol
				end
				if subLbl and subLbl:IsA("TextLabel") then
					subLbl.Text = subTxt
				end
				if bar and bar:IsA("Frame") then
					bar.BackgroundColor3 = accentCol
				end
				if st and st:IsA("UIStroke") then
					st.Color = accentCol
				end
			end

			local rareSus = (ev.rareOres >= 4) and (ev.rareOres > (ev.avgRare * 1.75 + 1))
			setCard("CardRare", tostring(ev.rareOres), string.format("Lobby Avg: %.1f", ev.avgRare), rareSus and colCrimson or colCyan)

			local speedSus = (ev.peakBpm >= 2.6)
			setCard("CardSpeed", string.format("%.1f/s", ev.peakBpm), speedSus and "FAST-MINE SPIKE!" or "Normal Cadence", speedSus and colCrimson or colEmerald)

			local baitSus = (ev.baitOres > 0)
			setCard("CardBait", baitSus and (tostring(ev.baitOres) .. " BAIT!") or "0 CLEAN", baitSus and "CAUGHT ON BAIT VEIN!" or "No Bait Mined", baitSus and colCrimson or colEmerald)

			local repSus = (ev.reports > 0)
			setCard("CardReports", tostring(ev.reports) .. (ev.reports == 1 and " FLAG" or " FLAGS"), string.format("%d Total Ores Mined", ev.oresMined), repSus and colGold or colCyan)

			-- Update Giant Wall Verdict Tug-of-War Bar & Tally!
			local totalV = guiltyCount + innocentCount
			local redShare = (totalV > 0) and (guiltyCount / totalV) or 0.5
			local barTrack = root:FindFirstChild("VerdictBarTrack")
			local redFill = barTrack and barTrack:FindFirstChild("VerdictFillRed")
			if redFill and redFill:IsA("Frame") then
				redFill.Size = UDim2.fromScale(redShare, 1)
			end
			if tally then
				tally.Text = string.format("GUILTY: %d   VS   INNOCENT: %d", guiltyCount, innocentCount)
			end
		end
	end

	-- Update Walk-On Floor Stage Vote Badges (GuiltyPad & InnocentPad)
	local function syncPadBadge(padName: string, count: number)
		local pad = court:FindFirstChild(padName)
		local sg = pad and pad:FindFirstChild("VotePadGui")
		local lbl = sg and sg:FindFirstChild("PadCount", true)
		if lbl and lbl:IsA("TextLabel") then
			lbl.Text = string.format("%d %s", count, count == 1 and "VOTE" or "VOTES")
		end
	end
	syncPadBadge("GuiltyPad", guiltyCount)
	syncPadBadge("InnocentPad", innocentCount)

	-- Update Flanking 3D Live Vote Totem Columns (GuiltyTotem & InnocentTotem)
	local maxScaleVotes = math.max(4, guiltyCount + innocentCount)
	local function syncTotem(totemName: string, count: number)
		local tot = court:FindFirstChild(totemName)
		if not tot then return end
		local meter = tot:FindFirstChild("MeterFill")
		if meter and meter:IsA("BasePart") then
			local baseBottom = tonumber(meter:GetAttribute("BaseBottomY")) or 43.4
			local maxH = tonumber(meter:GetAttribute("MaxHeight")) or 19.6
			local frac = math.clamp(count / maxScaleVotes, 0.06, 1.0)
			local h = math.max(1.0, maxH * frac)
			meter.Size = Vector3.new(meter.Size.X, h, meter.Size.Z)
			meter.Position = Vector3.new(meter.Position.X, baseBottom + h * 0.5, meter.Position.Z)
		end
		local plaque = tot:FindFirstChild("TotemPlaque")
		local sg = plaque and plaque:FindFirstChild("MinecraftSignGui")
		if sg then
			for _, d in ipairs(sg:GetDescendants()) do
				if d:IsA("TextLabel") and d.Font == Enum.Font.Code then
					d.Text = string.format("%d %s", count, count == 1 and "VOTE" or "VOTES")
				end
			end
		end
	end
	syncTotem("GuiltyTotem", guiltyCount)
	syncTotem("InnocentTotem", innocentCount)
end

local function setTrapdoorClosed(closed: boolean)
	local court = Workspace:FindFirstChild("Courtroom")
	local cage = court and court:FindFirstChild("InterrogationCage")
	local td = cage and cage:FindFirstChild("Trapdoor")
	if td and td:IsA("BasePart") then
		td.CanCollide = closed
		-- Keep invisible physics floor when upgraded trap leaves exist; fallback translucent glass for legacy cage
		local hasLeaves = (cage:FindFirstChild("TrapLeafW") ~= nil)
		td.Transparency = hasLeaves and 1 or (closed and 0.45 or 1)
	end

	-- Articulated twin iron-grate trapdoor leaves swing 82 deg downward into the molten abyss!
	if cage then
		local CX, CY, CZ = GameConfig.COURT_CENTER.X, GameConfig.COURT_CENTER.Y, GameConfig.COURT_CENTER.Z
		local leafW = cage:FindFirstChild("TrapLeafW")
		local leafE = cage:FindFirstChild("TrapLeafE")
		local targetAng = closed and 0 or 82
		if leafW and leafW:IsA("Model") and leafW.PrimaryPart then
			leafW:PivotTo(CFrame.new(CX - 6.05, CY - 0.22, CZ) * CFrame.Angles(0, 0, math.rad(-targetAng)))
		end
		if leafE and leafE:IsA("Model") and leafE.PrimaryPart then
			leafE:PivotTo(CFrame.new(CX + 6.05, CY - 0.22, CZ) * CFrame.Angles(0, 0, math.rad(targetAng)))
		end
	end
end

local function animateGiantBanHammer(smash: boolean)
	local court = Workspace:FindFirstChild("Courtroom")
	local hammer = court and court:FindFirstChild("GiantBanHammer")
	if not hammer or not hammer.PrimaryPart then return end

	local CX, CY, CZ = GameConfig.COURT_CENTER.X, GameConfig.COURT_CENTER.Y, GameConfig.COURT_CENTER.Z
	local pivotPos = Vector3.new(CX + 13, CY + 13, CZ)

	local cage = court:FindFirstChild("InterrogationCage")
	local spotPart = cage and cage:FindFirstChild("CageSpotFixture")
	local spotLight = spotPart and spotPart:FindFirstChildOfClass("SpotLight")

	if not smash then
		hammer:PivotTo(CFrame.new(pivotPos) * CFrame.Angles(0, 0, math.rad(-22)))
		if spotLight then
			spotLight.Color = Color3.fromRGB(255, 244, 214)
			spotLight.Brightness = 2.2
		end
		return
	end

	if spotLight then
		spotLight.Color = Color3.fromRGB(255, 58, 64)
		spotLight.Brightness = 3.4
	end

	-- Dramatic wind-up and SLAM onto the cage!
	for i = 1, 6 do
		local ang = math.rad(-22 - i * 4)
		hammer:PivotTo(CFrame.new(pivotPos) * CFrame.Angles(0, 0, ang))
		task.wait(0.03)
	end
	task.wait(0.12)
	for i = 1, 8 do
		local t = i / 8
		local ang = math.rad(-46 + t * 116) -- slams right onto +70 deg across the cage crown!
		hammer:PivotTo(CFrame.new(pivotPos) * CFrame.Angles(0, 0, ang))
		task.wait(0.02)
	end

	-- Burst crimson impact shockwave & sparks atop the cage crown!
	task.spawn(function()
		local ring = Instance.new("Part")
		ring.Name = "VerdictImpactRing"
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(255, 64, 72)
		ring.Size = Vector3.new(3, 0.45, 3)
		ring.CFrame = CFrame.new(CX, CY + 13.4, CZ)
		ring.Parent = court
		for s = 1, 10 do
			local f = s / 10
			ring.Size = Vector3.new(3 + f * 22, 0.45 * (1 - f * 0.6), 3 + f * 22)
			ring.Transparency = f
			task.wait(0.025)
		end
		ring:Destroy()
	end)
end

local function countVotes(): (number, number)
	local g, inn = 0, 0
	for voterKey, choice in pairs(trialVotes) do
		local weight = (adminPlayer and voterKey == "P_" .. adminPlayer.UserId) and 2 or 1
		if choice == "GUILTY" then g += weight
		elseif choice == "INNOCENT" then inn += weight end
	end
	return g, inn
end

-- ============================================================
-- COURTROOM TRIAL EXECUTION
-- ============================================================
local function runTrialPhase(suspectId: string)
	local suspect = actors[suspectId]
	if not suspect or not suspect.alive then return end

	-- Preserve remaining mining round timer so the round resumes cleanly if not won during trial!
	local savedMiningTimer = math.max(5, phaseTimer)
	currentPhase = "TRIAL"
	phaseTimer = GameConfig.TRIAL_TIME
	trialSuspectId = suspectId
	table.clear(trialVotes)
	trialResolved = false
	trialFinished = false
	roundBanner = "TRIAL IN SESSION: " .. suspect.name .. " IS IN THE CAGE!"

	-- Freeze bots & prepare Courtroom
	BotMinerService.SetAllFrozen(true)
	setTrapdoorClosed(true)
	animateGiantBanHammer(false)

	-- Teleport Admin, Suspect, Diggers, and Bots into Supreme Courtroom
	if adminPlayer and adminPlayer.Parent then
		adminVanished = false
		adminLivePos = nil
		setCharacterVanished(adminPlayer, false)
		setCharacterFrozen(adminPlayer, false)
		teleportPlayer(adminPlayer, GameConfig.COURT_JUDGE_POS, GameConfig.COURT_SUSPECT_POS)
	end

	local juryIdx = 0
	for id, act in pairs(actors) do
		if act.alive then
			if id == suspectId then
				if act.isBot then
					BotMinerService.TeleportBot(id, CFrame.lookAt(GameConfig.COURT_SUSPECT_POS, GameConfig.COURT_JURY_POS))
				elseif act.player then
					teleportPlayer(act.player, GameConfig.COURT_SUSPECT_POS, GameConfig.COURT_JURY_POS)
					setCharacterFrozen(act.player, true)
				end
			else
				juryIdx += 1
				local offset = Vector3.new(((juryIdx - 2) * 5), 0, (juryIdx % 2) * 3)
				local jPos = GameConfig.COURT_JURY_POS + offset
				if act.isBot then
					BotMinerService.TeleportBot(id, CFrame.lookAt(jPos, GameConfig.COURT_SUSPECT_POS))
				elseif act.player then
					setCharacterFrozen(act.player, false)
					teleportPlayer(act.player, jPos, GameConfig.COURT_SUSPECT_POS)
				end
			end
		end
	end

	-- Clear X-Ray highlights during trial
	for _, p in ipairs(Players:GetPlayers()) do
		XRaySync:FireClient(p, {})
	end

	local ev = computeEvidence(suspect)
	updateCourtroomEvidenceBoard(ev, 0, 0)
	PlaySFX:FireAllClients("TrialAlarm")

	local function pushTrialSync(verdictMsg: string?)
		local g, inn = countVotes()
		updateCourtroomEvidenceBoard(ev, g, inn, verdictMsg)
		TrialUpdate:FireAllClients({
			active = true,
			suspectId = suspectId,
			evidence = ev,
			guilty = g,
			innocent = inn,
			timer = math.max(0, math.ceil(phaseTimer)),
			verdict = verdictMsg,
		})
	end

	-- Bot Jurors walk onto GUILTY / INNOCENT pads automatically based on Evidence!
	BotMinerService.CastBotJuryVotes(suspectId, ev, function(botId, vote)
		if currentPhase == "TRIAL" and not trialResolved then
			trialVotes[botId] = vote
			pushTrialSync()
		end
	end)

	pushTrialSync()
	broadcastGameState()

	-- Wait out voting timer while checking physical Walk-On Pads!
	local CX, CZ = GameConfig.COURT_CENTER.X, GameConfig.COURT_CENTER.Z
	while phaseTimer > 0 and currentPhase == "TRIAL" do
		task.wait(0.35)
		phaseTimer -= 0.35

		-- Check physical walk-on pads for real players (non-suspect)
		for _, p in ipairs(Players:GetPlayers()) do
			local pid = "P_" .. p.UserId
			if pid ~= suspectId and p.Character then
				local hrp = p.Character:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					local pos = hrp.Position
					-- GuiltyPad centered at (CX-14, CY, CZ+20), size 22x14
					if math.abs(pos.X - (CX - 14)) <= 11 and math.abs(pos.Z - (CZ + 20)) <= 7 then
						if trialVotes[pid] ~= "GUILTY" then
							trialVotes[pid] = "GUILTY"
							PlaySFX:FireClient(p, "UiClick")
						end
					-- InnocentPad centered at (CX+14, CY, CZ+20), size 22x14
					elseif math.abs(pos.X - (CX + 14)) <= 11 and math.abs(pos.Z - (CZ + 20)) <= 7 then
						if trialVotes[pid] ~= "INNOCENT" then
							trialVotes[pid] = "INNOCENT"
							PlaySFX:FireClient(p, "UiClick")
						end
					end
				end
			end
		end

		pushTrialSync()
		broadcastGameState()
	end

	-- Tally Final Verdict!
	trialResolved = true
	local g, inn = countVotes()
	local isGuilty = (g > inn) or (g == inn and g > 0)

	if isGuilty then
		roundBanner = "VERDICT: GUILTY! DROP THE BAN HAMMER!"
		pushTrialSync("VERDICT: GUILTY! BANNING " .. suspect.name .. "...")
		broadcastGameState()

		-- Swing the Giant Ban Hammer!
		animateGiantBanHammer(true)
		PlaySFX:FireAllClients("HammerSlam")
		task.wait(0.15)
		-- Open Trapdoor & Drop Suspect into Lava!
		setTrapdoorClosed(false)
		suspect.alive = false

		if suspect.isBot then
			BotMinerService.DropBotIntoLava(suspectId)
		elseif suspect.player then
			setCharacterFrozen(suspect.player, false)
			local char = suspect.player.Character
			if char then
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if hrp then hrp.AssemblyLinearVelocity = Vector3.new(0, -35, 0) end
			end
		end

		task.wait(1.6)
		if suspect.role == "CHEATER" then
			local remainingCheaters = getAliveCheaterCount()
			PlaySFX:FireAllClients("RareBell")
			if remainingCheaters <= 0 then
				roundBanner = "EXPOSED! " .. suspect.name .. " WAS THE CHEATER!"
				pushTrialSync("EXPOSED! " .. suspect.name .. " WAS THE CHEATER!")
				roundWinner = "ADMIN_TEAM"
				roundWinReason = (cheaterTeamCount > 1)
					and "All Cheaters were EXPOSED and BANNED in Supreme Court!"
					or (suspect.name .. " was EXPOSED and BANNED in Supreme Court!")
			else
				roundBanner = string.format("EXPOSED! %s WAS A CHEATER! (%d Cheater%s STILL AT LARGE!)",
					suspect.name, remainingCheaters, remainingCheaters == 1 and "" or "s")
				pushTrialSync(string.format("EXPOSED! %s WAS A CHEATER! (%d LEFT)", suspect.name, remainingCheaters))
			end
		else
			adminStrikes = math.max(0, adminStrikes - 1)
			roundBanner = string.format("FALSE BAN! %s WAS INNOCENT! (Attempts left: %d/%d)", suspect.name, adminStrikes, GameConfig.ADMIN_MAX_STRIKES)
			pushTrialSync(string.format("FALSE BAN! %s WAS INNOCENT! (%d/%d LEFT)", suspect.name, adminStrikes, GameConfig.ADMIN_MAX_STRIKES))
			PlaySFX:FireAllClients("MetalClang")
			if adminStrikes <= 0 then
				roundWinner = "CHEATER"
				roundWinReason = string.format("Admin failed to ban the Cheater within %d attempts!", GameConfig.ADMIN_MAX_STRIKES)
			end
		end
		broadcastGameState()
		task.wait(3.2)
	else
		-- Suspect was acquitted (NOT excluded): consumes 1 of Admin's 2 ban attempts!
		adminStrikes = math.max(0, adminStrikes - 1)
		if adminStrikes <= 0 then
			roundWinner = "CHEATER"
			roundWinReason = string.format("Admin failed to ban the Cheater within %d attempts!", GameConfig.ADMIN_MAX_STRIKES)
			roundBanner = string.format("VERDICT: SPARED! Admin ran out of ban attempts (0/%d)! CHEATER WINS!", GameConfig.ADMIN_MAX_STRIKES)
			pushTrialSync(string.format("SPARED! OUT OF ATTEMPTS (0/%d) — CHEATER WINS!", GameConfig.ADMIN_MAX_STRIKES))
			PlaySFX:FireAllClients("MetalClang")
		else
			roundBanner = string.format("VERDICT: SPARED! %s RETURNS TO THE MINE! (Attempts left: %d/%d)", suspect.name, adminStrikes, GameConfig.ADMIN_MAX_STRIKES)
			pushTrialSync(string.format("VERDICT: INNOCENT! SPARED! (%d/%d ATTEMPTS LEFT)", adminStrikes, GameConfig.ADMIN_MAX_STRIKES))
			PlaySFX:FireAllClients("RareBell")
		end
		broadcastGameState()
		task.wait(2.8)
	end

	-- Reset Courtroom & return survivors to the Mine (unless round ended!)
	TrialUpdate:FireAllClients({active = false})
	setTrapdoorClosed(true)
	animateGiantBanHammer(false)
	lastTrialEndTime = os.clock()
	trialSuspectId = nil

	if not roundWinner then
		-- Restore mining timer BEFORE switching back to MINING so main loop never sees phaseTimer <= 0!
		phaseTimer = savedMiningTimer
		currentPhase = "MINING"
		roundBanner = string.format("BACK TO THE MINE! Catch the Cheater! (Admin attempts left: %d/%d)", adminStrikes, GameConfig.ADMIN_MAX_STRIKES)
		local startSpawns = VoxelMineService.GetStartZoneSpawns()
		local spawns = (#startSpawns > 0) and startSpawns or VoxelMineService.GetCavernSpawns()
		local idx = 0
		for id, act in pairs(actors) do
			if act.alive then
				idx += 1
				local mp = act.minePos
				local validMinePos = mp ~= nil and mp.Y < 5 and math.abs(mp.X) < 92 and math.abs(mp.Z) < 92
				local returnPos = validMinePos and mp or spawns[((idx - 1) % #spawns) + 1]
				if act.isBot then
					BotMinerService.TeleportBot(id, CFrame.new(returnPos))
				elseif act.player then
					setCharacterFrozen(act.player, false)
					teleportPlayer(act.player, returnPos, nil, 0.35)
				end
			elseif not act.isBot and act.player then
				-- Banned player returns to Lobby as Spectator
				setCharacterFrozen(act.player, false)
				teleportPlayer(act.player, GameConfig.LOBBY_SPAWN)
			end
		end
		if adminPlayer and adminPlayer.Parent then
			local aSpawn = VoxelMineService.GetAdminSpawn()
			adminLivePos = aSpawn
			teleportPlayer(adminPlayer, aSpawn, nil, 0.35)
		end
		BotMinerService.SetAllFrozen(false)
		syncAdminTelemetryAndXRay()
		broadcastGameState()
	end
	trialFinished = true
end

-- ============================================================
-- START & END ROUND
-- ============================================================
local function startRound(selectedPlayers: {Player}?, isDevForce: boolean?, devTrigger: Player?, devRole: string?)
	table.clear(actors)
	table.clear(playerToActorId)
	table.clear(cheaterActorIds)
	table.clear(lastReportTime)
	table.clear(lastFullAlertTime)
	adminPlayer = nil
	diggerTeamQuota = GameConfig.DIGGER_QUOTA
	diggerTeamProgress = 0
	diggerTeamCount = 0
	diggerQuotaCompleted = false
	cheaterTeamQuota = GameConfig.CHEATER_QUOTA
	cheaterTeamProgress = 0
	cheaterTeamCount = 0
	adminVanished = false
	adminLivePos = nil
	adminStrikes = GameConfig.ADMIN_MAX_STRIKES
	lastBaitTime = 0
	roundWinner = nil
	roundWinReason = ""
	trialTriggered = false
	trialSuspectId = nil

	-- Gather participants (from Hub Portal / Match Server arrival pool, or Dev Force-Start!)
	local minP = (isDevForce or SERVER_MODE == "MATCH") and 1 or (GameConfig.MIN_PLAYERS_TO_START or 3)
	local maxP = GameConfig.MAX_ROUND_PLAYERS or 10
	local pool = {}
	local seenInPool: {[Player]: boolean} = {}
	local sourceList = selectedPlayers or queuedPlayers
	for _, p in ipairs(sourceList) do
		if p and p.Parent and readyPlayers[p] and not seenInPool[p] and #pool < maxP then
			seenInPool[p] = true
			table.insert(pool, p)
		end
	end
	if isDevForce or SERVER_MODE == "MATCH" then
		if devTrigger and devTrigger.Parent and not seenInPool[devTrigger] and #pool < maxP then
			seenInPool[devTrigger] = true
			table.insert(pool, 1, devTrigger)
		end
		for _, p in ipairs(Players:GetPlayers()) do
			if p and p.Parent and readyPlayers[p] and not seenInPool[p] and #pool < maxP then
				seenInPool[p] = true
				table.insert(pool, p)
			end
		end
	end
	table.clear(queuedPlayers)
	BotMinerService.ClearBots()
	if #pool < minP then
		updateLobbyQueueVisuals()
		return false
	end

	-- Generate fresh voxel mine (or reuse pre-generated mine on first boot of an isolated Match Server!)
	if minePreGenerated then
		minePreGenerated = false
	else
		VoxelMineService.GenerateMine()
	end

	local shredPrompt = VoxelMineService.GetShredderPrompt()
	if shredPrompt then
		shredPrompt.Triggered:Connect(function(triggerPlayer)
			if currentPhase ~= "MINING" then return end
			if triggerPlayer == adminPlayer then return end
			local aid = playerToActorId[triggerPlayer]
			local act = aid and actors[aid]
			if not act or not act.alive then return end
			local char = triggerPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if not hrp or (hrp.Position - VoxelMineService.GetShredderPosition()).Magnitude > 22 then
				return
			end
			if #act.inventory == 0 then
				AdminAlert:FireClient(triggerPlayer, {
					kind = "INFO",
					text = "Your Ore Bag is empty! Mine ores and bring them here.",
				})
				PlaySFX:FireClient(triggerPlayer, "UiClick")
				return
			end
			depositActorInventory(act)
		end)
	end

	-- Random role assignment with 100% Paid Role Pass Priority:
	-- 1) Players holding an armed 100% ADMIN or 100% CHEATER Pass get priority (FIFO; extra buyers keep their token saved for next round!).
	-- 2) Remaining slots are assigned purely randomly (1 Admin, 1-2 Cheaters scaled by pool, rest Diggers)!
	local shuffled = table.clone(pool)
	for i = #shuffled, 2, -1 do
		local j = math.random(1, i)
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	end

	local guaranteedAdmins: {Player} = {}
	local guaranteedCheaters: {Player} = {}
	local hasCheaterGuarantee: {[Player]: boolean} = {}
	for _, p in ipairs(pool) do
		local pr = profiles[p]
		if pr then
			if pr.ActiveGuaranteedRole == "ADMIN" and (pr.RoleTokens.ADMIN or 0) > 0 then
				table.insert(guaranteedAdmins, p)
			elseif pr.ActiveGuaranteedRole == "CHEATER" and (pr.RoleTokens.CHEATER or 0) > 0 then
				table.insert(guaranteedCheaters, p)
				hasCheaterGuarantee[p] = true
			end
		end
	end
	table.sort(guaranteedAdmins, function(a, b)
		return ((profiles[a] and profiles[a].GuaranteedRoleActivatedAt) or 0) < ((profiles[b] and profiles[b].GuaranteedRoleActivatedAt) or 0)
	end)
	table.sort(guaranteedCheaters, function(a, b)
		return ((profiles[a] and profiles[a].GuaranteedRoleActivatedAt) or 0) < ((profiles[b] and profiles[b].GuaranteedRoleActivatedAt) or 0)
	end)

	local function consumeRoleToken(p: Player, roleKey: string)
		local pr = profiles[p]
		if not pr or not pr.RoleTokens then return end
		pr.RoleTokens[roleKey] = math.max(0, (pr.RoleTokens[roleKey] or 0) - 1)
		if pr.RoleTokens[roleKey] <= 0 and pr.ActiveGuaranteedRole == roleKey then
			pr.ActiveGuaranteedRole = ""
		end
		syncProfile(p)
		markProfileDirtyAndSave(p)
	end

	local humanCheatersMap: {[Player]: boolean} = {}
	local chosenHumanCheaterCount = 0
	local excluded: {[Player]: boolean} = {}

	-- 1. Pick 1 Admin (Dev Force Role first, else 100% Admin Pass holder, else random player)
	local forceP = (isDevForce and devTrigger and seenInPool[devTrigger]) and devTrigger or nil
	local forceR = (isDevForce and type(devRole) == "string") and devRole or "AUTO"

	if forceP and forceR == "ADMIN" then
		adminPlayer = forceP
		excluded[adminPlayer] = true
	elseif forceP and (forceR == "CHEATER" or forceR == "DIGGER") and #pool == 1 then
		adminPlayer = nil
	elseif isDevForce and #pool == 1 and forceR == "AUTO" then
		adminPlayer = nil
	elseif #guaranteedAdmins > 0 then
		adminPlayer = guaranteedAdmins[1]
		excluded[adminPlayer] = true
		consumeRoleToken(adminPlayer, "ADMIN")
		AdminAlert:FireClient(adminPlayer, {kind = "UPGRADE", text = "100% ADMIN PASS ACTIVATED! You are the Admin this round!"})
		for idx = 2, #guaranteedAdmins do
			AdminAlert:FireClient(guaranteedAdmins[idx], {
				kind = "INFO",
				text = "Another player activated 100% Admin slightly earlier — your 100% Admin Pass is SAVED for next round!",
			})
		end
	elseif #pool == 1 and #guaranteedCheaters > 0 then
		-- Solo testing with 100% Cheater Pass armed -> leave adminPlayer nil so solo plays Cheater!
		adminPlayer = nil
	else
		for _, p in ipairs(shuffled) do
			if not hasCheaterGuarantee[p] then
				adminPlayer = p
				break
			end
		end
		if not adminPlayer then
			adminPlayer = shuffled[1]
		end
		if adminPlayer then
			excluded[adminPlayer] = true
		end
	end

	-- 2. Pick Cheater(s) (100% Cheater Pass holders first, then random fill!)
	local remainingPlayers = math.max(0, #pool - (adminPlayer and 1 or 0))
	local desiredCheaters = GameConfig.GetCheaterCount(math.max(1, remainingPlayers))
	local maxHumanCheaters = math.min(desiredCheaters, remainingPlayers)

	if forceP and forceR == "CHEATER" and not excluded[forceP] then
		humanCheatersMap[forceP] = true
		excluded[forceP] = true
		chosenHumanCheaterCount += 1
	elseif forceP and forceR == "DIGGER" and not excluded[forceP] then
		excluded[forceP] = true
	elseif isDevForce and #pool == 1 and forceR == "AUTO" and not adminPlayer then
		humanCheatersMap[pool[1]] = true
		excluded[pool[1]] = true
		chosenHumanCheaterCount += 1
	end

	for _, cp in ipairs(guaranteedCheaters) do
		if not excluded[cp] then
			if chosenHumanCheaterCount < maxHumanCheaters then
				humanCheatersMap[cp] = true
				excluded[cp] = true
				chosenHumanCheaterCount += 1
				consumeRoleToken(cp, "CHEATER")
				AdminAlert:FireClient(cp, {kind = "BAIT_PLACED", text = "100% CHEATER PASS ACTIVATED! You are the secret Cheater!"})
			else
				AdminAlert:FireClient(cp, {
					kind = "INFO",
					text = "Cheater slots full this round — your 100% Cheater Pass is SAVED for next round!",
				})
			end
		end
	end

	for _, p in ipairs(shuffled) do
		if chosenHumanCheaterCount >= maxHumanCheaters then break end
		if not excluded[p] then
			humanCheatersMap[p] = true
			excluded[p] = true
			chosenHumanCheaterCount += 1
		end
	end

	local spawns = VoxelMineService.GetStartZoneSpawns()
	local shredCenter = VoxelMineService.GetShredderPosition()
	local spawnIdx = 0

	-- Set up human players (ALL spawn safely on the Persistent Central Starting Platform!)
	for _, p in ipairs(pool) do
		clearTools(p)
		removeLobbyBackPickaxe(p)
		applyMinerHeadlamp(p, false)
		setCharacterFrozen(p, false)
		setCharacterVanished(p, false)
		applyCosmeticHat(p)

		local prof = profiles[p] or defaultProfile()
		if p == adminPlayer then
			local aSpawn = VoxelMineService.GetAdminSpawn()
			adminLivePos = aSpawn
			giveTool(p, prof.EquippedHammer or "BanHammer", true)
			teleportPlayer(p, aSpawn, shredCenter, 0.45)
		else
			spawnIdx += 1
			local aid = "P_" .. p.UserId
			local isCheat = (humanCheatersMap[p] == true)
			local sp = spawns[((spawnIdx - 1) % #spawns) + 1]
			actors[aid] = {
				id = aid,
				name = p.DisplayName or p.Name,
				isBot = false,
				player = p,
				role = isCheat and "CHEATER" or "DIGGER",
				alive = true,
				coins = 0,
				roundGold = 0,
				roundPickaxe = "WoodPickaxe",
				roundUpgrades = {},
				maxInventory = GameConfig.INVENTORY_MAX_SLOTS,
				inventory = {},
				oresMined = 0,
				rareOres = 0,
				baitOres = 0,
				reports = 0,
				reportedUntil = 0,
				breakTimes = {},
				peakBpm = 0,
				trail = {},
				cheats = {XRay = false, FastMine = false, SpeedReach = false},
				abilityTimers = {
					XRay       = {activeUntil = 0, cooldownUntil = 0},
					FastMine   = {activeUntil = 0, cooldownUntil = 0},
					SpeedReach = {activeUntil = 0, cooldownUntil = 0},
				},
				minePos = sp,
			}
			playerToActorId[p] = aid
			if isCheat then cheaterActorIds[aid] = true end
			-- Every miner starts every round with WoodPickaxe mining power (visually showing their custom Blender 3D PickaxeSkin if equipped!)
			local startVisualPick = (prof.EquippedPickaxeSkin and prof.EquippedPickaxeSkin ~= "" and prof.Owned[prof.EquippedPickaxeSkin])
				and prof.EquippedPickaxeSkin or "WoodPickaxe"
			giveTool(p, startVisualPick, true)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = GameConfig.BASE_WALKSPEED end
			teleportPlayer(p, sp, shredCenter, 0.45)
		end
	end

	-- Normal matches run with real players; spawn fallback AI Bots only in Dev Force-Start or if a teleported player dropped mid-load leaving 0 cheaters!
	BotMinerService.ClearBots()
	if (isDevForce or SERVER_MODE == "MATCH") and chosenHumanCheaterCount == 0 then
		local botCount = (adminPlayer ~= nil) and math.max(2, 3 - (#pool - 1)) or 1
		local spawnedBots = BotMinerService.SpawnBots(
			botCount,
			true,
			spawns,
			function(bot, res, usedFast)
				local bAct = actors[bot.Id]
				if not bAct or not bAct.alive then return end
				recordBreakAndTelemetry(bAct, res, usedFast)
				if res.broke and res.isOre and #bAct.inventory < bAct.maxInventory then
					table.insert(bAct.inventory, res.blockType)
				end
			end,
			function(bot, newPos)
				local bAct = actors[bot.Id]
				if bAct then
					bAct.minePos = newPos
					table.insert(bAct.trail, newPos)
					if #bAct.trail > 18 then table.remove(bAct.trail, 1) end
				end
			end,
			function(bot)
				local bAct = actors[bot.Id]
				return (bAct and #bAct.inventory >= bAct.maxInventory) and bAct.maxInventory or 0
			end,
			function(bot)
				local bAct = actors[bot.Id]
				if bAct then depositActorInventory(bAct) end
			end
		)
		for bId, bRec in pairs(spawnedBots) do
			actors[bId] = {
				id = bId,
				name = bRec.DisplayName,
				isBot = true,
				player = nil,
				role = bRec.IsCheater and "CHEATER" or "DIGGER",
				alive = true,
				coins = 0,
				roundGold = 0,
				roundPickaxe = "IronPickaxe",
				roundUpgrades = {},
				maxInventory = GameConfig.INVENTORY_MAX_SLOTS,
				inventory = {},
				oresMined = 0,
				rareOres = 0,
				baitOres = 0,
				reports = 0,
				reportedUntil = 0,
				breakTimes = {},
				peakBpm = 0,
				trail = {bRec.Root.Position},
				cheats = {XRay = bRec.IsCheater, FastMine = false, SpeedReach = false},
				minePos = bRec.Root.Position,
			}
			if bRec.IsCheater then
				cheaterActorIds[bId] = true
			end
		end
	end

	-- Compute Dynamic Shared Team Quotas based on exact count of Diggers vs Cheaters!
	local humanDiggers, botDiggers = 0, 0
	local humanCheaters, botCheaters = 0, 0
	for _, act in pairs(actors) do
		if act.role == "CHEATER" then
			if act.isBot then botCheaters += 1 else humanCheaters += 1 end
		else
			if act.isBot then botDiggers += 1 else humanDiggers += 1 end
		end
	end
	diggerTeamCount = humanDiggers + botDiggers
	cheaterTeamCount = humanCheaters + botCheaters
	diggerTeamQuota = GameConfig.ComputeDiggerTeamQuota(humanDiggers, botDiggers)
	cheaterTeamQuota = GameConfig.ComputeCheaterTeamQuota(humanCheaters, botCheaters)

	-- In Solo Cheater mode (no human Admin), plant 2 secret Security Bait Ores automatically!
	if not adminPlayer and chosenHumanCheaterCount > 0 then
		for _ = 1, 2 do
			local angle = math.random() * math.pi * 2
			VoxelMineService.PlaceBaitOre(VoxelMineService.GetAdminSpawn(), Vector3.new(math.cos(angle), -0.3, math.sin(angle)))
		end
	end

	currentPhase = "MINING"
	phaseTimer = GameConfig.ROUND_TIME
	roundBanner = "MINING STARTED! Watch closely... someone is cheating!"
	lastTrialEndTime = os.clock() - GameConfig.TRIAL_COOLDOWN -- Ready immediately once evidence builds!
	updateLobbyQueueVisuals()
	syncAdminTelemetryAndXRay()
	broadcastGameState()
	return true
end

local function endRound()
	currentPhase = "ROUND_END"
	phaseTimer = (SERVER_MODE == "MATCH") and (GameConfig.MATCH_RETURN_TIME or 12) or GameConfig.ROUND_END_TIME
	table.clear(rematchVoters)
	adminLivePos = nil
	TrialUpdate:FireAllClients({active = false})
	BotMinerService.ClearBots()

	if not roundWinner then
		-- Timer expired without Cheater hitting quota -> Admin & Diggers Win!
		roundWinner = "ADMIN_TEAM"
		roundWinReason = "Time expired before the Cheater hit their quota!"
	end

	local cheaterLabel = (cheaterTeamCount > 1) and "Cheaters were: " or "Cheater was: "
	local cheaterNames = getAllCheaterNames()
	roundBanner = ((roundWinner == "ADMIN_TEAM") and "ADMIN & DIGGERS WIN! " or "CHEATERS WIN! ")
		.. roundWinReason .. " (" .. cheaterLabel .. cheaterNames .. ")"

	local pendingEndSaves = 0
	local safePlatformPos = (SERVER_MODE == "MATCH") and VoxelMineService.GetAdminSpawn() or GameConfig.LOBBY_SPAWN

	-- Award end-of-round payouts & durably save before returning to Hub!
	for _, p in ipairs(Players:GetPlayers()) do
		local participated = (p == adminPlayer) or (playerToActorId[p] ~= nil)
		if participated then
			clearTools(p)
			applyMinerHeadlamp(p, false)
			setCharacterFrozen(p, false)
			setCharacterVanished(p, false)
			XRaySync:FireClient(p, {})
			AdminTelemetrySync:FireClient(p, {actors = {}, baits = {}})

			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = GameConfig.BASE_WALKSPEED end

			local prof = profiles[p]
			if prof then
				local aid = playerToActorId[p]
				local act = aid and actors[aid]
				local won = false
				if roundWinner == "ADMIN_TEAM" and (p == adminPlayer or (act and act.role == "DIGGER")) then
					won = true
				elseif roundWinner == "CHEATER" and act and act.role == "CHEATER" then
					won = true
				end
				local winReward = GameConfig.COINS_WIN_REWARD or 12
				local lossReward = GameConfig.COINS_LOSS_REWARD or 7
				if won then
					prof.Coins += winReward
					prof.Wins += 1
					AdminAlert:FireClient(p, {kind = "UPGRADE", text = string.format("🏆 VICTORY! +%d Coins!", winReward)})
				else
					prof.Coins += lossReward
					AdminAlert:FireClient(p, {kind = "INFO", text = string.format("Round Complete! +%d Coins", lossReward)})
				end
				syncProfile(p)
				profileDirty[p] = true
				pendingEndSaves += 1
				task.spawn(function()
					pcall(saveProfile, p)
					pendingEndSaves -= 1
				end)
			end
			teleportPlayer(p, safePlatformPos + Vector3.new(math.random(-4, 4), 0, math.random(-4, 4)))
			task.defer(function()
				if p and p.Parent then
					applyLobbyBackPickaxe(p)
				end
			end)
		end
	end

	PlaySFX:FireAllClients("RareBell")
	updateLobbyQueueVisuals()
	broadcastGameState()

	-- Wait briefly on Match Servers so DataStore rewards finish committing before any Return-to-Hub teleport!
	if SERVER_MODE == "MATCH" and pendingEndSaves > 0 then
		local saveWaitDeadline = os.clock() + 3.0
		while pendingEndSaves > 0 and os.clock() < saveWaitDeadline do
			task.wait(0.08)
		end
	end
end

-- ============================================================
-- REMOTE HANDLERS
-- ============================================================
MineBlockRequest.OnServerEvent:Connect(function(player, gx, gy, gz, hitPos, hitNormal)
	if currentPhase ~= "MINING" then return end
	if type(gx) ~= "number" or type(gy) ~= "number" or type(gz) ~= "number" then return end

	local aid = playerToActorId[player]
	local act = aid and actors[aid]
	if not act or not act.alive then return end

	local now = os.clock()
	local hasHaste = (act.roundUpgrades and act.roundUpgrades.HasteGloves == true)
	local cooldown = act.cheats.FastMine and 0.10 or (hasHaste and 0.19 or 0.24)
	if lastMineTime[player] and (now - lastMineTime[player]) < cooldown then return end
	lastMineTime[player] = now

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local blockPos = GameConfig.GridToWorld(gx, gy, gz)
	local maxRange = act.cheats.SpeedReach and GameConfig.REACH_MINING_RANGE or GameConfig.BASE_MINING_RANGE
	if (hrp.Position - blockPos).Magnitude > maxRange then return end

	-- Prevent breaking ore blocks when the miner's Ore Inventory is full (stone can still be mined to tunnel back!)
	local maxSlots = act.maxInventory or GameConfig.INVENTORY_MAX_SLOTS
	local targetType = VoxelMineService.GetBlockType(gx, gy, gz)
	local targetDef = targetType and GameConfig.BLOCKS[targetType]
	if targetDef and targetDef.IsOre and #act.inventory >= maxSlots then
		if (not lastFullAlertTime[player]) or (now - lastFullAlertTime[player]) >= 1.6 then
			lastFullAlertTime[player] = now
			AdminAlert:FireClient(player, {
				kind = "INFO",
				text = string.format("ORE BAG FULL (%d/%d)! Deposit ores at the Shredder!", #act.inventory, maxSlots),
			})
			PlaySFX:FireClient(player, "MetalClang")
		end
		return
	end

	-- Validate optional raycast surface impact position & normal for crisp chip/spark VFX
	local toMiner = hrp.Position - blockPos
	local fallbackNorm = (toMiner.Magnitude > 0.05) and toMiner.Unit or Vector3.new(0, 1, 0)
	local safeHitNormal = fallbackNorm
	if typeof(hitNormal) == "Vector3" and hitNormal.Magnitude > 0.1 and hitNormal.X == hitNormal.X then
		safeHitNormal = hitNormal.Unit
	end
	local safeHitPos = blockPos + safeHitNormal * (GameConfig.BLOCK_SIZE * 0.5)
	if typeof(hitPos) == "Vector3" and hitPos.X == hitPos.X and (hitPos - blockPos).Magnitude <= (GameConfig.BLOCK_SIZE * 0.95) then
		safeHitPos = hitPos
	end

	local pickPower = GameConfig.GetPickaxePower(act.roundPickaxe)
	local damage = pickPower * (act.cheats.FastMine and 3.2 or 1.0)

	local res = VoxelMineService.DamageBlock(gx, gy, gz, damage)
	if not res then return end

	if res.broke then
		recordBreakAndTelemetry(act, res, act.cheats.FastMine)
		BlockMineFeedback:FireAllClients(player, gx, gy, gz, res.hp, res.maxHp, true, res.displayType, 0, res.isOre == true, #act.inventory, safeHitPos, safeHitNormal, act.cheats.FastMine)
		PlaySFX:FireAllClients("RockBreak", res.worldPos)
		if res.isRare then
			PlaySFX:FireClient(player, "RareBell")
		elseif res.isOre then
			PlaySFX:FireClient(player, "OreCollect")
		end
		if res.isOre then
			broadcastGameState()
		end
		if res.isBait and not adminPlayer and not trialTriggered then
			trialTriggered = true
			task.spawn(function()
				task.wait(0.8)
				if currentPhase == "MINING" then
					runTrialPhase(act.id)
					trialTriggered = false
				end
			end)
		end
	else
		BlockMineFeedback:FireAllClients(player, gx, gy, gz, res.hp, res.maxHp, false, res.displayType, 0, false, #act.inventory, safeHitPos, safeHitNormal, act.cheats.FastMine)
		PlaySFX:FireAllClients("RockHit", safeHitPos)
	end
end)

ToggleCheatRequest.OnServerEvent:Connect(function(player, cheatName)
	if currentPhase ~= "MINING" then return end
	local aid = playerToActorId[player]
	local act = aid and actors[aid]
	if not act or not act.alive or act.role ~= "CHEATER" or not act.abilityTimers then return end

	local cfg = GameConfig.CHEAT_ABILITIES[cheatName]
	local st = act.abilityTimers[cheatName]
	if not cfg or not st then return end

	local now = os.clock()
	-- Cannot activate while already active or on cooldown!
	if now < st.activeUntil or now < st.cooldownUntil then
		return
	end

	st.activeUntil = now + cfg.Duration
	st.cooldownUntil = now + cfg.Duration + cfg.Cooldown
	act.cheats[cheatName] = true

	if cheatName == "XRay" then
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			lastXRayScanPos[player] = hrp.Position
			lastXRayScanTime[player] = now
			local ores = VoxelMineService.GetHiddenOresNear(hrp.Position, cfg.Range or (10 * GameConfig.BLOCK_SIZE), false)
			XRaySync:FireClient(player, ores)
		end
		PlaySFX:FireClient(player, "AlertBeep")
	elseif cheatName == "SpeedReach" then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = GameConfig.CHEAT_WALKSPEED
		end
		PlaySFX:FireClient(player, "OreCollect")
	else
		PlaySFX:FireClient(player, "OreCollect")
	end

	broadcastGameState()
end)

AdminActionRequest.OnServerEvent:Connect(function(player, action, payload)
	if player ~= adminPlayer then return end

	if action == "SYNC_POS" and currentPhase == "MINING" then
		if typeof(payload) ~= "Vector3" then return end
		if payload.X ~= payload.X or payload.Y ~= payload.Y or payload.Z ~= payload.Z then return end
		local minB = GameConfig.MINE_ORIGIN
		local maxB = GameConfig.MINE_ORIGIN + Vector3.new(
			GameConfig.GRID_X * GameConfig.BLOCK_SIZE,
			GameConfig.GRID_Y * GameConfig.BLOCK_SIZE,
			GameConfig.GRID_Z * GameConfig.BLOCK_SIZE
		)
		adminLivePos = Vector3.new(
			math.clamp(payload.X, minB.X, maxB.X),
			math.clamp(payload.Y, minB.Y, maxB.Y),
			math.clamp(payload.Z, minB.Z, maxB.Z)
		)
		local prevScan = lastXRayScanPos[player]
		if (not prevScan) or ((adminLivePos - prevScan).Magnitude >= 4.0) then
			refreshAdminOres()
		end

	elseif action == "TOGGLE_VANISH" and currentPhase == "MINING" then
		adminVanished = not adminVanished
		setCharacterVanished(player, adminVanished)
		PlaySFX:FireAllClients(adminVanished and "UiClick" or "MetalClang")
		refreshAdminOres()
		broadcastGameState()

	elseif action == "PLACE_BAIT" and currentPhase == "MINING" then
		local now = os.clock()
		if (now - lastBaitTime) < GameConfig.BAIT_COOLDOWN then
			AdminAlert:FireClient(player, {kind = "INFO", text = "Bait Vein on cooldown!"})
			return
		end
		if type(payload) ~= "table" or typeof(payload.origin) ~= "Vector3" or typeof(payload.lookDir) ~= "Vector3" then return end
		local bait, err = VoxelMineService.PlaceBaitOre(payload.origin, payload.lookDir)
		if bait then
			lastBaitTime = now
			PlaySFX:FireClient(player, "OreCollect")
			AdminAlert:FireClient(player, {
				kind = "BAIT_PLACED",
				text = "Planted organic " .. tostring(bait.count) .. "x Bait Diamond Vein!",
				pos = bait.worldPos,
			})
			syncAdminTelemetryAndXRay()
			broadcastGameState()
		else
			AdminAlert:FireClient(player, {kind = "INFO", text = err or "Aim at stone wall!"})
		end

	elseif (action == "HAMMER_ATTACK" or action == "START_TRIAL") and currentPhase == "MINING" and not trialTriggered then
		if adminStrikes <= 0 then
			AdminAlert:FireClient(player, {kind = "INFO", text = "No ban attempts remaining!"})
			return
		end
		local now = os.clock()
		if (now - lastTrialEndTime) < GameConfig.TRIAL_COOLDOWN then
			AdminAlert:FireClient(player, {kind = "INFO", text = "Ban Hammer on cooldown (" .. math.ceil((lastTrialEndTime + GameConfig.TRIAL_COOLDOWN) - now) .. "s)!"})
			return
		end
		local targetId = tostring(payload)
		local target = actors[targetId]
		if not target or not target.alive then return end

		-- Resolve target world position & validate range for HAMMER_ATTACK
		local targetPos: Vector3? = nil
		if target.isBot then
			local b = BotMinerService.GetBot(targetId)
			if b and b.Root and b.Root.Parent then targetPos = b.Root.Position end
		elseif target.player and target.player.Character then
			local thrp = target.player.Character:FindFirstChild("HumanoidRootPart")
			if thrp then targetPos = thrp.Position end
		end

		local effAdminPos = getEffectiveAdminMinePos()
		if action == "HAMMER_ATTACK" and effAdminPos and targetPos then
			if (effAdminPos - targetPos).Magnitude > (GameConfig.ADMIN_ATTACK_RANGE or 42) then
				AdminAlert:FireClient(player, {kind = "INFO", text = "Move closer to Ban Smash " .. target.name .. "!"})
				return
			end
		end

		trialTriggered = true
		task.spawn(function()
			-- Dramatic Unvanish + Shadow-Step right in front of suspect + Face Target + Ban Hammer Smash!
			if adminVanished then
				adminVanished = false
				setCharacterVanished(player, false)
			end
			if effAdminPos and targetPos and player.Character then
				local toAdmin = effAdminPos - targetPos
				local flatDir = Vector3.new(toAdmin.X, 0, toAdmin.Z)
				if flatDir.Magnitude < 0.2 then flatDir = Vector3.new(0, 0, 1) end
				local strikePos = (toAdmin.Magnitude > 8) and (targetPos + flatDir.Unit * 5.2 + Vector3.new(0, 0.5, 0)) or effAdminPos
				adminLivePos = strikePos
				player.Character:PivotTo(CFrame.lookAt(strikePos, Vector3.new(targetPos.X, strikePos.Y, targetPos.Z)))
			end

			-- Stun/freeze target immediately on hit!
			if target.isBot then
				local b = BotMinerService.GetBot(targetId)
				if b then b.Frozen = true end
			elseif target.player then
				setCharacterFrozen(target.player, true)
			end

			roundBanner = "🔨 ADMIN SMASHED " .. target.name .. "! DRAGGING TO SUPREME COURT!"
			broadcastGameState()
			AdminAttackEffect:FireAllClients(player, targetPos or Vector3.zero, targetId, target.name)
			PlaySFX:FireAllClients("MetalClang", targetPos)
			task.wait(0.24)
			PlaySFX:FireAllClients("HammerSlam", targetPos)
			task.wait(0.55)

			if currentPhase == "MINING" then
				runTrialPhase(targetId)
			end
			trialTriggered = false
		end)
	end
end)

ReportSuspectRequest.OnServerEvent:Connect(function(player, targetId)
	if currentPhase ~= "MINING" then return end
	if player == adminPlayer then return end
	local reporterId = playerToActorId[player]
	local reporter = reporterId and actors[reporterId]
	if not reporter or not reporter.alive then return end

	local now = os.clock()
	local cooldown = GameConfig.REPORT_COOLDOWN or 60
	if lastReportTime[player] and (now - lastReportTime[player]) < cooldown then
		local left = math.ceil((lastReportTime[player] + cooldown) - now)
		AdminAlert:FireClient(player, {
			kind = "INFO",
			text = "Report on cooldown (" .. tostring(left) .. "s)!",
		})
		return
	end

	local target = actors[tostring(targetId)]
	if not target or not target.alive then return end
	if reporterId == target.id then return end

	local duration = GameConfig.REPORT_HIGHLIGHT_DURATION or 30
	lastReportTime[player] = now
	target.reports += 1
	target.reportedUntil = now + duration
	PlaySFX:FireClient(player, "AlertBeep")

	AdminAlert:FireClient(player, {
		kind = "INFO",
		text = "🚩 REPORTED " .. target.name .. "! Highlighted for Admin (" .. tostring(duration) .. "s).",
	})

	if adminPlayer and adminPlayer.Parent then
		AdminAlert:FireClient(adminPlayer, {
			kind = "REPORT",
			text = "🚩 " .. (player.DisplayName or player.Name) .. " REPORTED " .. target.name .. "! (" .. tostring(duration) .. "s)",
			suspectId = target.id,
		})
		PlaySFX:FireClient(adminPlayer, "AlertBeep")
	end

	syncAdminTelemetryAndXRay()
	broadcastGameState()
end)

VoteRequest.OnServerEvent:Connect(function(player, choice)
	if currentPhase ~= "TRIAL" or trialResolved then return end
	if choice ~= "GUILTY" and choice ~= "INNOCENT" then return end
	-- Only active match participants (Admin or alive miners) can vote!
	local aid = playerToActorId[player]
	local act = aid and actors[aid]
	if player ~= adminPlayer and (not act or not act.alive) then return end
	local pid = "P_" .. player.UserId
	if pid == trialSuspectId then return end -- Suspect cannot vote on themselves!
	trialVotes[pid] = choice
	PlaySFX:FireClient(player, "UiClick")
end)

EmoteRequest.OnServerEvent:Connect(function(player, emoteId)
	if currentPhase ~= "TRIAL" then return end
	local valid = false
	for _, em in ipairs(GameConfig.EMOTES) do
		if em.Id == emoteId then valid = true break end
	end
	if not valid then return end
	EmoteBroadcast:FireAllClients("P_" .. player.UserId, emoteId)
	PlaySFX:FireAllClients("UiClick")
end)

ShopActionRequest.OnServerEvent:Connect(function(player, action, itemId)
	-- 1. Match-Local Central Room Mine Trader Upgrades (ONLY valid during MINING & reset every round!)
	if action == "BUY_ROUND_UPGRADE" then
		if currentPhase ~= "MINING" then return end
		if player == adminPlayer then return end
		local aid = playerToActorId[player]
		local act = aid and actors[aid]
		if not act or not act.alive then return end

		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp or (hrp.Position - VoxelMineService.GetTraderPosition()).Magnitude > 24 then
			AdminAlert:FireClient(player, {kind = "INFO", text = "Move closer to the Mine Trader in the Central Room!"})
			return
		end

		local upg = GameConfig.GetRoundUpgrade(tostring(itemId))
		if not upg then return end

		act.roundUpgrades = act.roundUpgrades or {}
		if upg.Requires and not act.roundUpgrades[upg.Requires] then
			local reqDef = GameConfig.GetRoundUpgrade(upg.Requires)
			AdminAlert:FireClient(player, {kind = "INFO", text = "Buy " .. (reqDef and reqDef.Name or upg.Requires) .. " first!"})
			PlaySFX:FireClient(player, "MetalClang")
			return
		end

		if upg.Category == "Pickaxe" then
			local curUpg = GameConfig.GetRoundUpgrade(act.roundPickaxe)
			local curTier = (curUpg and curUpg.Tier) or 0
			if curTier >= (upg.Tier or 1) then
				return
			end
		elseif act.roundUpgrades[upg.Id] then
			return
		end

		local balance = act.roundGold or 0
		if balance < upg.Price then
			AdminAlert:FireClient(player, {
				kind = "INFO",
				text = string.format("Need %d Match Gold! Shred ores to earn more (Have: %d)", upg.Price, balance),
			})
			PlaySFX:FireClient(player, "MetalClang")
			return
		end

		act.roundGold = balance - upg.Price
		act.roundUpgrades[upg.Id] = true

		if upg.Category == "Pickaxe" then
			act.roundPickaxe = upg.Id
			-- Mark lower pickaxe tiers owned so player can't accidentally downgrade
			for _, other in ipairs(GameConfig.ROUND_UPGRADES) do
				if other.Category == "Pickaxe" and (other.Tier or 0) <= (upg.Tier or 0) then
					act.roundUpgrades[other.Id] = true
				end
			end
			clearTools(player)
			local curProf = profiles[player]
			local visPick = (curProf and curProf.EquippedPickaxeSkin and curProf.EquippedPickaxeSkin ~= "" and curProf.Owned[curProf.EquippedPickaxeSkin])
				and curProf.EquippedPickaxeSkin or upg.Id
			giveTool(player, visPick, true)
		elseif upg.SpeedBonus then
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and not act.cheats.SpeedReach then
				hum.WalkSpeed = getActorWalkSpeed(act)
			end
		elseif upg.ExtraSlots then
			act.maxInventory = GameConfig.INVENTORY_MAX_SLOTS + upg.ExtraSlots
		elseif upg.Headlamp then
			applyMinerHeadlamp(player, true)
		end

		PlaySFX:FireClient(player, (upg.Category == "Pickaxe" or upg.Price >= 200) and "RareBell" or "OreCollect")
		AdminAlert:FireClient(player, {
			kind = "UPGRADE",
			text = "🏪 UPGRADED: " .. upg.Name .. " (" .. upg.Desc .. ") — Active This Match!",
		})
		broadcastGameState()
		return
	end

	-- 2. Persistent Lobby Shop: Cosmetics, 100% Role Passes, Cases & Robux Monetization!
	local prof = profiles[player]
	if not prof then return end

	local function refreshWeaponCosmeticPreview(targetPlayer: Player, category: string)
		local pProf = profiles[targetPlayer]
		if not pProf then return end
		if currentPhase == "INTERMISSION" or currentPhase == "ROUND_END" then
			clearTools(targetPlayer)
			applyLobbyBackPickaxe(targetPlayer)
		elseif currentPhase == "MINING" then
			if targetPlayer == adminPlayer and category == "Hammer" then
				clearTools(targetPlayer)
				giveTool(targetPlayer, pProf.EquippedHammer or "BanHammer", true)
			elseif category == "PickaxeSkin" then
				local aid = playerToActorId[targetPlayer]
				local act = aid and actors[aid]
				if act and act.alive then
					clearTools(targetPlayer)
					local visPick = (pProf.EquippedPickaxeSkin and pProf.EquippedPickaxeSkin ~= "" and pProf.Owned[pProf.EquippedPickaxeSkin])
						and pProf.EquippedPickaxeSkin or act.roundPickaxe
					giveTool(targetPlayer, visPick, true)
				end
			end
		end
	end

	local function equipCosmeticItem(item)
		if item.Category == "Trail" then
			prof.EquippedTrail = item.Id
		elseif item.Category == "Hammer" then
			prof.EquippedHammer = item.Id
		elseif item.Category == "Hat" then
			prof.EquippedHat = item.Id
		elseif item.Category == "PickaxeSkin" then
			prof.EquippedPickaxeSkin = item.Id
		end
		applyCosmeticTrail(player)
		refreshWeaponCosmeticPreview(player, item.Category)
	end

	local function openCosmeticCase(caseId: string): boolean
		local caseDef = GameConfig.GetCosmeticCase(caseId)
		if not caseDef then return false end

		local oddsList, allOwned = GameConfig.ComputeCaseOdds(caseId, prof.Owned)
		if #oddsList == 0 then return false end

		local totalW = 0
		for _, entry in ipairs(oddsList) do
			totalW += entry.ActiveWeight
		end
		local roll = math.random() * math.max(0.0001, totalW)
		local accum = 0
		local wonItemId = oddsList[1].ItemId
		for _, entry in ipairs(oddsList) do
			if entry.ActiveWeight > 0 then
				accum += entry.ActiveWeight
				if roll <= accum then
					wonItemId = entry.ItemId
					break
				end
			end
		end

		local wasAlreadyOwned = (prof.Owned[wonItemId] == true)
		local bonusCoins = 0
		if wasAlreadyOwned or allOwned then
			bonusCoins = caseDef.DuplicateCoins or 350
			prof.Coins += bonusCoins
		else
			prof.Owned[wonItemId] = true
		end

		-- Build 28-slot visual spin reel landing deterministically on index 24!
		local reel = {}
		local winIndex = 24
		local dropCount = #caseDef.Drops
		for idx = 1, 28 do
			if idx == winIndex then
				reel[idx] = wonItemId
			else
				local pick = caseDef.Drops[math.random(1, dropCount)]
				reel[idx] = pick.ItemId
			end
		end

		syncProfile(player)
		task.spawn(saveProfile, player)
		CaseRollResult:FireClient(player, {
			caseId = caseId,
			wonItemId = wonItemId,
			isDuplicate = wasAlreadyOwned,
			bonusCoins = bonusCoins,
			reel = reel,
			winIndex = winIndex,
		})
		return true
	end

	local function grantPurchasedRobuxKey(targetPlayer: Player, productKey: string): boolean
		local pProf = profiles[targetPlayer]
		local prod = GameConfig.ROBUX_PRODUCTS[productKey]
		if not pProf or not prod then return false end

		if prod.Kind == "ROLE" then
			local roleKey = prod.TargetId -- "ADMIN" | "CHEATER"
			pProf.RoleTokens = pProf.RoleTokens or {ADMIN = 0, CHEATER = 0}
			pProf.RoleTokens[roleKey] = (pProf.RoleTokens[roleKey] or 0) + 1
			pProf.ActiveGuaranteedRole = roleKey
			pProf.GuaranteedRoleActivatedAt = os.clock()
			PlaySFX:FireClient(targetPlayer, "RareBell")
			AdminAlert:FireClient(targetPlayer, {
				kind = (roleKey == "ADMIN") and "UPGRADE" or "BAIT_PLACED",
				text = string.format("PURCHASED %s! Active for your next round (Tokens: %dx)", prod.Name, pProf.RoleTokens[roleKey]),
			})
			syncProfile(targetPlayer)
			updateLobbyQueueVisuals()
			broadcastGameState()
			task.spawn(saveProfile, targetPlayer)
			return true

		elseif prod.Kind == "CASE" then
			if paidRandomRestricted[targetPlayer] == true then
				pProf.Coins += 100
				syncProfile(targetPlayer)
				task.spawn(saveProfile, targetPlayer)
				return true
			end
			if targetPlayer == player then
				return openCosmeticCase(prod.TargetId)
			end
			local cDef = GameConfig.GetCosmeticCase(prod.TargetId)
			if not cDef then return false end
			local oList, allOwn = GameConfig.ComputeCaseOdds(prod.TargetId, pProf.Owned)
			local tW = 0
			for _, e in ipairs(oList) do tW += e.ActiveWeight end
			local r = math.random() * math.max(0.0001, tW)
			local acc = 0
			local wId = oList[1] and oList[1].ItemId or "CyanTrail"
			for _, e in ipairs(oList) do
				if e.ActiveWeight > 0 then
					acc += e.ActiveWeight
					if r <= acc then wId = e.ItemId break end
				end
			end
			local dup = (pProf.Owned[wId] == true)
			local bCoins = 0
			if dup or allOwn then
				bCoins = cDef.DuplicateCoins or 350
				pProf.Coins += bCoins
			else
				pProf.Owned[wId] = true
			end
			local reel = {}
			for idx = 1, 28 do
				reel[idx] = (idx == 24) and wId or cDef.Drops[math.random(1, #cDef.Drops)].ItemId
			end
			syncProfile(targetPlayer)
			task.spawn(saveProfile, targetPlayer)
			CaseRollResult:FireClient(targetPlayer, {
				caseId = prod.TargetId,
				wonItemId = wId,
				isDuplicate = dup,
				bonusCoins = bCoins,
				reel = reel,
				winIndex = 24,
			})
			return true

		elseif prod.Kind == "COSMETIC" then
			local item = GameConfig.GetShopItem(prod.TargetId)
			if not item then return false end
			if pProf.Owned[item.Id] then
				pProf.Coins += 90
				AdminAlert:FireClient(targetPlayer, {kind = "UPGRADE", text = "Already owned " .. item.Name .. " -> +90 Bonus Coins!"})
			else
				pProf.Owned[item.Id] = true
				AdminAlert:FireClient(targetPlayer, {kind = "UPGRADE", text = "UNLOCKED ROBUX ITEM: " .. item.Name .. "!"})
			end
			if item.Category == "Trail" then pProf.EquippedTrail = item.Id
			elseif item.Category == "Hammer" then pProf.EquippedHammer = item.Id
			elseif item.Category == "Hat" then pProf.EquippedHat = item.Id
			elseif item.Category == "PickaxeSkin" then pProf.EquippedPickaxeSkin = item.Id end
			applyCosmeticTrail(targetPlayer)
			refreshWeaponCosmeticPreview(targetPlayer, item.Category)
			PlaySFX:FireClient(targetPlayer, "RareBell")
			syncProfile(targetPlayer)
			task.spawn(saveProfile, targetPlayer)
			return true
		end
		return false
	end

	if action == "BUY" then
		local item = GameConfig.GetShopItem(tostring(itemId))
		if not item or item.Source ~= "COINS" then return end
		if prof.Owned[item.Id] then return end
		if prof.Coins < item.Price then
			PlaySFX:FireClient(player, "MetalClang")
			return
		end
		prof.Coins -= item.Price
		prof.Owned[item.Id] = true
		equipCosmeticItem(item)
		PlaySFX:FireClient(player, "OreCollect")
		syncProfile(player)
		task.spawn(saveProfile, player)

	elseif action == "EQUIP" then
		local item = GameConfig.GetShopItem(tostring(itemId))
		if not item or not prof.Owned[item.Id] then return end
		if item.Category == "Trail" then
			prof.EquippedTrail = (prof.EquippedTrail == item.Id) and "" or item.Id
		elseif item.Category == "Hat" then
			prof.EquippedHat = (prof.EquippedHat == item.Id) and "" or item.Id
		elseif item.Category == "Hammer" then
			prof.EquippedHammer = item.Id
		elseif item.Category == "PickaxeSkin" then
			prof.EquippedPickaxeSkin = (prof.EquippedPickaxeSkin == item.Id) and "" or item.Id
		end
		applyCosmeticTrail(player)
		refreshWeaponCosmeticPreview(player, item.Category)
		PlaySFX:FireClient(player, "UiClick")
		syncProfile(player)
		task.spawn(saveProfile, player)

	elseif action == "BUY_CASE_COINS" then
		local caseDef = GameConfig.GetCosmeticCase(tostring(itemId))
		if not caseDef then return end
		if prof.Coins < caseDef.CoinPrice then
			AdminAlert:FireClient(player, {
				kind = "INFO",
				text = string.format("Need %d Coins to open %s!", caseDef.CoinPrice, caseDef.Name),
			})
			PlaySFX:FireClient(player, "MetalClang")
			return
		end
		prof.Coins -= caseDef.CoinPrice
		PlaySFX:FireClient(player, "OreCollect")
		openCosmeticCase(caseDef.Id)

	elseif action == "TOGGLE_ROLE_PASS" then
		local roleKey = tostring(itemId)
		if roleKey ~= "ADMIN" and roleKey ~= "CHEATER" then return end
		local tokens = (prof.RoleTokens and prof.RoleTokens[roleKey]) or 0
		if tokens <= 0 then return end
		if prof.ActiveGuaranteedRole == roleKey then
			prof.ActiveGuaranteedRole = ""
			AdminAlert:FireClient(player, {kind = "INFO", text = "100% " .. roleKey .. " Pass saved on hold."})
		else
			prof.ActiveGuaranteedRole = roleKey
			prof.GuaranteedRoleActivatedAt = os.clock()
			AdminAlert:FireClient(player, {kind = "UPGRADE", text = "100% " .. roleKey .. " Pass ARMED for next round!"})
		end
		PlaySFX:FireClient(player, "UiClick")
		syncProfile(player)
		markProfileDirtyAndSave(player)
		updateLobbyQueueVisuals()
		broadcastGameState()

	elseif action == "PROMPT_ROBUX" then
		local productKey = tostring(itemId)
		local prod = GameConfig.ROBUX_PRODUCTS[productKey]
		if not prod then return end
		if prod.Kind == "ROLE" then
			local inLobby = (SERVER_MODE == "HUB")
				and ((currentPhase == "INTERMISSION" or currentPhase == "ROUND_END")
					or (player ~= adminPlayer and playerToActorId[player] == nil))
			if not inLobby then
				AdminAlert:FireClient(player, {
					kind = "INFO",
					text = "100% Admin & Hacker Passes can only be bought in the Lobby!",
				})
				PlaySFX:FireClient(player, "MetalClang")
				return
			end
		end
		if prod.Kind == "CASE" and paidRandomRestricted[player] == true then
			AdminAlert:FireClient(player, {
				kind = "INFO",
				text = "Paid random crates are restricted in your region. Open with earned Coins instead!",
			})
			PlaySFX:FireClient(player, "MetalClang")
			return
		end
		if prod.Kind == "COSMETIC" and prof.Owned[prod.TargetId] then
			AdminAlert:FireClient(player, {kind = "INFO", text = "You already own " .. prod.Name .. "!"})
			return
		end
		if prod.ProductId and prod.ProductId > 0 then
			pcall(function()
				MarketplaceService:PromptProductPurchase(player, prod.ProductId)
			end)
		else
			AdminAlert:FireClient(player, {
				kind = "INFO",
				text = "Enable developer-product:write in Studio MCP Permissions (or set ProductId in GameConfig) to link live Robux IDs!",
			})
			PlaySFX:FireClient(player, "MetalClang")
		end

	elseif action == "DEV_ACTION" then
		if not isDevAuthorized(player) then
			return
		end
		local cmd = tostring(itemId)
		if cmd == "UNLOCK_ALL_SKINS" then
			local count = 0
			for _, it in ipairs(GameConfig.SHOP_ITEMS) do
				prof.Owned[it.Id] = true
				count += 1
			end
			applyCosmeticTrail(player)
			syncProfile(player)
			task.spawn(saveProfile, player)
			PlaySFX:FireClient(player, "RareBell")
			AdminAlert:FireClient(player, {kind = "UPGRADE", text = string.format("⚡ DEV: Unlocked all %d skins!", count)})

		elseif cmd == "RESET_SKINS" then
			prof.Owned = {BanHammer = true}
			prof.EquippedTrail = ""
			prof.EquippedHat = ""
			prof.EquippedHammer = "BanHammer"
			prof.EquippedPickaxeSkin = ""
			prof.ResetVersion = (prof.ResetVersion or 0) + 1
			clearTools(player)
			applyCosmeticTrail(player)
			syncProfile(player)
			markProfileDirtyAndSave(player)
			PlaySFX:FireClient(player, "UiClick")
			AdminAlert:FireClient(player, {kind = "INFO", text = "⚡ DEV: Reset owned skins to default."})

		elseif cmd == "ADD_COINS_100" then
			prof.Coins += 100
			syncProfile(player)
			task.spawn(saveProfile, player)
			PlaySFX:FireClient(player, "OreCollect")
			AdminAlert:FireClient(player, {kind = "UPGRADE", text = "⚡ DEV: +100 Coins!"})

		elseif cmd == "ADD_COINS_1000" then
			prof.Coins += 1000
			syncProfile(player)
			task.spawn(saveProfile, player)
			PlaySFX:FireClient(player, "RareBell")
			AdminAlert:FireClient(player, {kind = "UPGRADE", text = "⚡ DEV: +1,000 Coins!"})

		elseif cmd == "RESET_COINS" then
			prof.Coins = 0
			syncProfile(player)
			task.spawn(saveProfile, player)
			PlaySFX:FireClient(player, "UiClick")
			AdminAlert:FireClient(player, {kind = "INFO", text = "⚡ DEV: Coins set to 0."})

		elseif cmd == "ADD_ROLE_TOKENS" then
			prof.RoleTokens = prof.RoleTokens or {ADMIN = 0, CHEATER = 0}
			prof.RoleTokens.ADMIN = (prof.RoleTokens.ADMIN or 0) + 1
			prof.RoleTokens.CHEATER = (prof.RoleTokens.CHEATER or 0) + 1
			syncProfile(player)
			task.spawn(saveProfile, player)
			PlaySFX:FireClient(player, "RareBell")
			AdminAlert:FireClient(player, {kind = "UPGRADE", text = "⚡ DEV: +1 Admin Pass & +1 Cheater Pass!"})

		elseif cmd == "ADD_MATCH_GOLD" then
			local aid = playerToActorId[player]
			local act = aid and actors[aid]
			if act and currentPhase == "MINING" then
				act.roundGold = (act.roundGold or 0) + 500
				PlaySFX:FireClient(player, "OreCollect")
				AdminAlert:FireClient(player, {kind = "UPGRADE", text = "⚡ DEV: +500 Match Gold for Mine Trader!"})
				broadcastGameState()
			else
				PlaySFX:FireClient(player, "MetalClang")
				AdminAlert:FireClient(player, {kind = "INFO", text = "⚡ DEV: Start a round as Miner first to add Match Gold!"})
			end

		elseif cmd == "FREE_HACKER_CASE" then
			openCosmeticCase("HackerCase")

		elseif cmd == "FREE_TRIBUNAL_CASE" then
			openCosmeticCase("TribunalCase")

		elseif cmd == "FORCE_START_AUTO" or cmd == "FORCE_START_ADMIN" or cmd == "FORCE_START_CHEATER" or cmd == "FORCE_START_DIGGER" then
			if currentPhase ~= "INTERMISSION" and currentPhase ~= "MATCH_ARRIVAL" then
				PlaySFX:FireClient(player, "MetalClang")
				AdminAlert:FireClient(player, {kind = "INFO", text = "⚡ DEV: Round already running! Click END ROUND first."})
				return
			end
			local roleMap = {
				FORCE_START_AUTO    = "AUTO",
				FORCE_START_ADMIN   = "ADMIN",
				FORCE_START_CHEATER = "CHEATER",
				FORCE_START_DIGGER  = "DIGGER",
			}
			devForceStartRole = roleMap[cmd] or "AUTO"
			devForceTriggerPlayer = player
			devForceStartPending = true
			PlaySFX:FireClient(player, "RareBell")
			AdminAlert:FireClient(player, {kind = "UPGRADE", text = "⚡ DEV: Force-starting round (" .. devForceStartRole .. ")!"})

		elseif cmd == "FORCE_END_ROUND" then
			if currentPhase == "MINING" or currentPhase == "TRIAL" then
				roundWinner = "ADMIN_TEAM"
				roundWinReason = "Force-ended via Admin Dev Panel!"
				trialFinished = true
				phaseTimer = 0
				PlaySFX:FireClient(player, "UiClick")
			else
				AdminAlert:FireClient(player, {kind = "INFO", text = "⚡ DEV: Already in Lobby!"})
			end
		end
	end
end)

-- ============================================================
-- ROBLOX MARKETPLACESERVICE.PROCESSRECEIPT (Idempotent & Transactional Robux Handler!)
-- ============================================================
MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local prof = profiles[player]
	if not prof then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- On live servers, wait for cloud profile load before granting so we never race or lose existing purchases
	if not profileLoadSucceeded[player] and not RunService:IsStudio() then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local receiptKey = string.format("%d_%s", receiptInfo.PlayerId, tostring(receiptInfo.PurchaseId))
	if processedReceiptsCache[receiptKey] or (prof.PurchaseReceipts and prof.PurchaseReceipts[receiptKey] ~= nil) then
		processedReceiptsCache[receiptKey] = true
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	if receiptStore then
		local okRead, alreadyDone = pcall(function()
			return receiptStore:GetAsync(receiptKey)
		end)
		if okRead and alreadyDone == true then
			processedReceiptsCache[receiptKey] = true
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end

	local productKey, prod = GameConfig.GetProductByRobuxId(receiptInfo.ProductId)
	if not productKey or not prod then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Snapshot mutable fields so we can cleanly roll back if cloud DataStore commit fails on a live server
	local snapCoins = prof.Coins
	local snapOwned = table.clone(prof.Owned)
	local snapTrail = prof.EquippedTrail
	local snapHammer = prof.EquippedHammer
	local snapHat = prof.EquippedHat
	local snapPick = prof.EquippedPickaxeSkin
	local snapAdminTok = (prof.RoleTokens and prof.RoleTokens.ADMIN) or 0
	local snapCheaterTok = (prof.RoleTokens and prof.RoleTokens.CHEATER) or 0
	local snapArmed = prof.ActiveGuaranteedRole

	local pendingCaseEvent: any = nil
	local pendingAlert: any = nil
	local pendingSfx: string? = nil
	local refreshCosmetics = false
	local refreshQueue = false

	local grantOk = pcall(function()
		if prod.Kind == "ROLE" then
			local roleKey = prod.TargetId
			prof.RoleTokens = prof.RoleTokens or {ADMIN = 0, CHEATER = 0}
			prof.RoleTokens[roleKey] = (prof.RoleTokens[roleKey] or 0) + 1
			prof.ActiveGuaranteedRole = roleKey
			prof.GuaranteedRoleActivatedAt = os.clock()
			pendingSfx = "RareBell"
			pendingAlert = {
				kind = (roleKey == "ADMIN") and "UPGRADE" or "BAIT_PLACED",
				text = string.format("PURCHASED %s! Saved & active for next round (%dx)", prod.Name, prof.RoleTokens[roleKey]),
			}
			refreshQueue = true
		elseif prod.Kind == "CASE" then
			local caseDef = GameConfig.GetCosmeticCase(prod.TargetId)
			if caseDef then
				if paidRandomRestricted[player] == true then
					prof.Coins += 100
				else
					local oddsList, allOwned = GameConfig.ComputeCaseOdds(caseDef.Id, prof.Owned)
					local totalW = 0
					for _, e in ipairs(oddsList) do totalW += e.ActiveWeight end
					local roll = math.random() * math.max(0.0001, totalW)
					local accum = 0
					local wonItemId = oddsList[1].ItemId
					for _, e in ipairs(oddsList) do
						if e.ActiveWeight > 0 then
							accum += e.ActiveWeight
							if roll <= accum then wonItemId = e.ItemId break end
						end
					end
					local wasOwned = (prof.Owned[wonItemId] == true)
					local bonusCoins = 0
					if wasOwned or allOwned then
						bonusCoins = caseDef.DuplicateCoins or 35
						prof.Coins += bonusCoins
					else
						prof.Owned[wonItemId] = true
					end
					local reel = {}
					for idx = 1, 28 do
						reel[idx] = (idx == 24) and wonItemId or caseDef.Drops[math.random(1, #caseDef.Drops)].ItemId
					end
					pendingCaseEvent = {
						caseId = caseDef.Id,
						wonItemId = wonItemId,
						isDuplicate = wasOwned,
						bonusCoins = bonusCoins,
						reel = reel,
						winIndex = 24,
					}
				end
			end
		elseif prod.Kind == "COSMETIC" then
			local item = GameConfig.GetShopItem(prod.TargetId)
			if item then
				if prof.Owned[item.Id] then
					prof.Coins += 90
				else
					prof.Owned[item.Id] = true
				end
				if item.Category == "Trail" then prof.EquippedTrail = item.Id
				elseif item.Category == "Hammer" then prof.EquippedHammer = item.Id
				elseif item.Category == "Hat" then prof.EquippedHat = item.Id
				elseif item.Category == "PickaxeSkin" then prof.EquippedPickaxeSkin = item.Id end
				refreshCosmetics = true
				pendingSfx = "RareBell"
				pendingAlert = {kind = "UPGRADE", text = "UNLOCKED & SAVED: " .. item.Name .. "!"}
			end
		end
	end)

	if not grantOk then
		prof.Coins = snapCoins
		prof.Owned = snapOwned
		prof.EquippedTrail = snapTrail
		prof.EquippedHammer = snapHammer
		prof.EquippedHat = snapHat
		prof.EquippedPickaxeSkin = snapPick
		prof.RoleTokens = {ADMIN = snapAdminTok, CHEATER = snapCheaterTok}
		prof.ActiveGuaranteedRole = snapArmed
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	prof.PurchaseReceipts = prof.PurchaseReceipts or {}
	prof.PurchaseReceipts[receiptKey] = os.time()
	profileDirty[player] = true

	-- Commit durably to DataStore BEFORE returning PurchaseGranted!
	local savedOk = saveProfile(player, {forceMerge = true})
	if not savedOk and not RunService:IsStudio() then
		-- Roll back in-memory state so Roblox safely retries ProcessReceipt until DataStore succeeds
		prof.Coins = snapCoins
		prof.Owned = snapOwned
		prof.EquippedTrail = snapTrail
		prof.EquippedHammer = snapHammer
		prof.EquippedHat = snapHat
		prof.EquippedPickaxeSkin = snapPick
		prof.RoleTokens = {ADMIN = snapAdminTok, CHEATER = snapCheaterTok}
		prof.ActiveGuaranteedRole = snapArmed
		prof.PurchaseReceipts[receiptKey] = nil
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	processedReceiptsCache[receiptKey] = true
	if receiptStore and savedOk then
		task.spawn(function()
			pcall(function()
				receiptStore:SetAsync(receiptKey, true, {receiptInfo.PlayerId})
			end)
		end)
	end

	-- Deliver visual feedback & sync after durable commit
	if refreshCosmetics then
		applyCosmeticTrail(player)
	end
	if pendingSfx then
		PlaySFX:FireClient(player, pendingSfx)
	end
	if pendingAlert then
		AdminAlert:FireClient(player, pendingAlert)
	end
	if pendingCaseEvent then
		CaseRollResult:FireClient(player, pendingCaseEvent)
	end
	syncProfile(player)
	if refreshQueue then
		updateLobbyQueueVisuals()
		broadcastGameState()
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Hub Return & Rematch Voting Remote (from Isolated Match Servers!)
HubTeleportRequest.OnServerEvent:Connect(function(player, action)
	if not player or not player.Parent then return end
	local actStr = tostring(action or "")
	if actStr == "RETURN_HUB" then
		if SERVER_MODE == "MATCH" then
			local role = getPlayerRole(player)
			if currentPhase == "ROUND_END" or currentPhase == "MATCH_ARRIVAL" or role == "SPECTATOR" then
				PlaySFX:FireClient(player, "UiClick")
				teleportPlayersToHub({player})
			end
		elseif RunService:IsStudio() and currentPhase == "ROUND_END" then
			phaseTimer = 0
			PlaySFX:FireClient(player, "UiClick")
		end
	elseif actStr == "VOTE_REMATCH" then
		if SERVER_MODE == "MATCH" and currentPhase == "ROUND_END" then
			rematchVoters[player] = not rematchVoters[player]
			PlaySFX:FireClient(player, "UiClick")
			broadcastGameState()
		end
	end
end)

-- Role selection is disabled: roles are assigned purely randomly at round start (1 Admin, 1 Cheater, rest Diggers)
RolePrefRequest.OnServerEvent:Connect(function(_player, _pref)
	-- Intentionally ignored
end)

-- Remove any legacy RolePads folder in Lobby if present
local lobby = Workspace:FindFirstChild("Lobby")
local legacyRolePads = lobby and lobby:FindFirstChild("RolePads")
if legacyRolePads then
	legacyRolePads:Destroy()
end

-- ============================================================
-- PLAYER CONNECTION (Modern Player.Presence check!)
-- ============================================================
local function onPlayerConnected(player: Player)
	-- Inspect TeleportData on arrival (handles Studio multi-server TeleportAsync tests & VIP return routing!)
	local okJd, joinData = pcall(function()
		return player:GetJoinData()
	end)
	local td = (okJd and type(joinData) == "table" and type(joinData.TeleportData) == "table") and joinData.TeleportData or nil
	if td then
		if type(td.originVipServerId) == "string" and td.originVipServerId ~= "" and matchOriginVipServerId == "" then
			matchOriginVipServerId = td.originVipServerId
		end
		if type(td.expectedCount) == "number" and td.expectedCount > 0 and matchExpectedSquadCount == 0 then
			matchExpectedSquadCount = math.clamp(math.floor(td.expectedCount), 1, GameConfig.MAX_ROUND_PLAYERS or 10)
		end
		if RunService:IsStudio() and td.serverTarget == "MATCH" and SERVER_MODE == "HUB" then
			SERVER_MODE = "MATCH"
			ToonyVisualsService.PrepareMatchServerWorld()
		end
	end

	readyPlayers[player] = true
	loadProfile(player)
	if player.Character then
		applyCosmeticTrail(player)
	end
	TeleportStatus:FireClient(player, {active = false})
	broadcastGameState()
end

local BLOCKY_SHIRT_PALETTE = {
	Color3.fromRGB(48, 156, 192), -- Classic Steve Cyan
	Color3.fromRGB(88, 162, 68),  -- Classic Alex Sage
	Color3.fromRGB(64, 112, 206), -- Cobalt Blue
	Color3.fromRGB(186, 68, 72),  -- Crimson Tunic
	Color3.fromRGB(204, 148, 52), -- Warm Gold Ochre
	Color3.fromRGB(132, 82, 186), -- Amethyst Purple
}

local LAYERED_CLOTHING_TYPES: {[Enum.AccessoryType]: boolean} = {
	[Enum.AccessoryType.TShirt]     = true,
	[Enum.AccessoryType.Shirt]      = true,
	[Enum.AccessoryType.Sweater]    = true,
	[Enum.AccessoryType.Jacket]     = true,
	[Enum.AccessoryType.Pants]      = true,
	[Enum.AccessoryType.Shorts]     = true,
	[Enum.AccessoryType.DressSkirt] = true,
	[Enum.AccessoryType.LeftShoe]   = true,
	[Enum.AccessoryType.RightShoe]  = true,
}

-- Enforce classic blocky Roblox proportions (zero high-detail 3D Rthro bundles or 3D layered clothing!)
local function enforceBlockyCharacter(player: Player, char: Model)
	if not char or not char.Parent then return end
	if char:GetAttribute("BlockyApplyBusy") then return end
	char:SetAttribute("BlockyApplyBusy", true)

	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 4)
	if hum and hum:IsA("Humanoid") and char.Parent then
		local ok, desc = pcall(function()
			return hum:GetAppliedDescription()
		end)
		if not ok or not desc then
			desc = Instance.new("HumanoidDescription")
		end

		local needsApply = (desc.Head ~= 0) or (desc.Torso ~= 0)
			or (desc.LeftArm ~= 0) or (desc.RightArm ~= 0)
			or (desc.LeftLeg ~= 0) or (desc.RightLeg ~= 0)
			or (math.abs(desc.BodyTypeScale) > 0.01)
			or (math.abs(desc.ProportionScale) > 0.01)
			or (math.abs(desc.DepthScale - 1) > 0.01)
			or (math.abs(desc.HeightScale - 1) > 0.01)
			or (math.abs(desc.WidthScale - 1) > 0.01)
			or (math.abs(desc.HeadScale - 1) > 0.01)

		-- Reset all 6 body part bundles to 0 (classic blocky 1.0 parts & head, no 3D sculpted meshes!)
		desc.Head     = 0
		desc.Torso    = 0
		desc.LeftArm  = 0
		desc.RightArm = 0
		desc.LeftLeg  = 0
		desc.RightLeg = 0

		-- Force classic square blocky proportions (no Rthro/slender/tall scaling)
		desc.BodyTypeScale   = 0
		desc.ProportionScale = 0
		desc.DepthScale      = 1
		desc.HeightScale     = 1
		desc.WidthScale      = 1
		desc.HeadScale       = 1

		-- Strip 3D Layered Clothing accessories while preserving classic hats, hair & face accessories
		local removedLayered = false
		pcall(function()
			local accList = desc:GetAccessories(true)
			local kept = {}
			for _, acc in ipairs(accList) do
				local isLayered = (acc.IsLayered == true) or (acc.AccessoryType ~= nil and LAYERED_CLOTHING_TYPES[acc.AccessoryType] == true)
				if isLayered then
					removedLayered = true
				else
					table.insert(kept, acc)
				end
			end
			if removedLayered then
				desc:SetAccessories(kept, true)
			end
		end)

		-- If stripping 3D layered clothes left a player without a classic 2D Shirt/Pants, apply crisp blocky miner colors!
		if removedLayered then
			needsApply = true
			local shirtCol = BLOCKY_SHIRT_PALETTE[(math.abs(player.UserId) % #BLOCKY_SHIRT_PALETTE) + 1]
			if desc.Shirt == 0 then
				desc.TorsoColor    = shirtCol
				desc.LeftArmColor  = shirtCol
				desc.RightArmColor = shirtCol
			end
			if desc.Pants == 0 then
				local pantsCol = Color3.fromRGB(48, 58, 92)
				desc.LeftLegColor  = pantsCol
				desc.RightLegColor = pantsCol
			end
		end

		if needsApply then
			pcall(function()
				hum:ApplyDescription(desc)
			end)
		end

		-- Clean up any residual 3D CharacterMesh, WrapLayer, WrapTarget, or PBR SurfaceAppearance on body limbs
		if char.Parent then
			for _, d in ipairs(char:GetDescendants()) do
				if d:IsA("CharacterMesh") or d:IsA("WrapLayer") or d:IsA("WrapTarget") then
					d:Destroy()
				elseif d:IsA("SurfaceAppearance") and d.Parent and d.Parent.Parent == char then
					d:Destroy()
				elseif d:IsA("BasePart") and d.Parent == char and d.Name ~= "HumanoidRootPart" then
					d.Material = Enum.Material.SmoothPlastic
				end
			end
		end
	end

	if char.Parent then
		char:SetAttribute("BlockyApplyBusy", nil)
		char:SetAttribute("BlockyApplied", true)
	end
end

local function onPlayerAdded(player: Player)
	local function handleCharacter(char: Model)
		task.spawn(function()
			enforceBlockyCharacter(player, char)
			applyCosmeticTrail(player)
			if SERVER_MODE == "HUB" then
				if currentPhase == "INTERMISSION" or currentPhase == "ROUND_END" or (player ~= adminPlayer and playerToActorId[player] == nil) then
					teleportPlayer(player, GameConfig.LOBBY_SPAWN)
				end
			else
				if currentPhase == "MATCH_ARRIVAL" or currentPhase == "ROUND_END" then
					teleportPlayer(player, VoxelMineService.GetAdminSpawn() + Vector3.new(math.random(-4, 4), 0, math.random(-4, 4)))
				elseif (currentPhase == "MINING" or currentPhase == "TRIAL") and (player ~= adminPlayer and playerToActorId[player] == nil) then
					teleportPlayer(player, GameConfig.COURT_JURY_POS)
				end
			end
		end)
	end

	player.CharacterAdded:Connect(handleCharacter)
	player.CharacterAppearanceLoaded:Connect(function(char)
		task.spawn(function()
			enforceBlockyCharacter(player, char)
			applyCosmeticTrail(player)
		end)
	end)
	if player.Character then
		handleCharacter(player.Character)
	end

	-- Wait for Player.Presence == Connected before entering active gameplay
	local ok, presence = pcall(function() return player.Presence end)
	if not ok or presence == Enum.PlayerPresence.Connected then
		onPlayerConnected(player)
	else
		local conn
		conn = player:GetPropertyChangedSignal("Presence"):Connect(function()
			if player.Presence == Enum.PlayerPresence.Connected then
				conn:Disconnect()
				onPlayerConnected(player)
			end
		end)
	end
end

for _, p in ipairs(Players:GetPlayers()) do
	onPlayerAdded(p)
end
Players.PlayerAdded:Connect(onPlayerAdded)

Players.PlayerRemoving:Connect(function(player)
	saveProfile(player)
	readyPlayers[player] = nil
	profiles[player] = nil
	profileLoadSucceeded[player] = nil
	profileDirty[player] = nil
	profileSaveInFlight[player] = nil
	rolePrefs[player] = nil
	paidRandomRestricted[player] = nil
	lastQueueFullToast[player] = nil
	teleportingOut[player] = nil
	rematchVoters[player] = nil
	for _, ps in pairs(portalStates) do
		for i = #ps.players, 1, -1 do
			if ps.players[i] == player then
				table.remove(ps.players, i)
			end
		end
	end
	for i = #queuedPlayers, 1, -1 do
		if queuedPlayers[i] == player then
			table.remove(queuedPlayers, i)
		end
	end
	updateLobbyQueueVisuals()
	local aid = playerToActorId[player]
	if aid and actors[aid] then
		local act = actors[aid]
		act.alive = false
		if act.role == "CHEATER" and (currentPhase == "MINING" or currentPhase == "TRIAL") and getAliveCheaterCount() <= 0 then
			roundWinner = "ADMIN_TEAM"
			roundWinReason = act.name .. " Combat-Logged (Auto-Banned)!"
		end
	end
	playerToActorId[player] = nil
	if player == adminPlayer and (currentPhase == "MINING" or currentPhase == "TRIAL") then
		roundWinner = "CHEATER"
		roundWinReason = "Admin left the server!"
	end
end)

-- Periodic 60-second background autosave for any player with unsaved coins/purchases/equips
task.spawn(function()
	while true do
		task.wait(60)
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Parent and profileDirty[p] and profileLoadSucceeded[p] then
				task.spawn(saveProfile, p)
			end
		end
	end
end)

-- Parallel BindToClose ensures all connected players' purchases save cleanly before server shutdown!
game:BindToClose(function()
	local list = Players:GetPlayers()
	local remaining = #list
	if remaining == 0 then return end
	for _, p in ipairs(list) do
		task.spawn(function()
			pcall(saveProfile, p)
			remaining -= 1
		end)
	end
	local deadline = os.clock() + 25
	while remaining > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

-- ============================================================
-- GLOBAL OUT-OF-BOUNDS / VOID GUARD (Impossible to fall off the map!)
-- ============================================================
local function enforceMapBounds()
	local minMine = GameConfig.MINE_ORIGIN + Vector3.new(2, 2, 2)
	local maxMine = GameConfig.MINE_ORIGIN + Vector3.new(
		GameConfig.GRID_X * GameConfig.BLOCK_SIZE - 2,
		GameConfig.GRID_Y * GameConfig.BLOCK_SIZE - 2,
		GameConfig.GRID_Z * GameConfig.BLOCK_SIZE - 2
	)
	local courtC = GameConfig.COURT_CENTER

	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			local pos = hrp.Position
			if currentPhase == "INTERMISSION" or currentPhase == "ROUND_END" or currentPhase == "MATCH_ARRIVAL" then
				if SERVER_MODE == "HUB" then
					if pos.Y < 32 or math.abs(pos.X) > 58 or math.abs(pos.Z) > 58 then
						teleportPlayer(p, GameConfig.LOBBY_SPAWN)
					end
				else
					if pos.X < minMine.X or pos.X > maxMine.X or pos.Y < minMine.Y or pos.Y > maxMine.Y or pos.Z < minMine.Z or pos.Z > maxMine.Z then
						teleportPlayer(p, VoxelMineService.GetAdminSpawn())
					end
				end
			elseif currentPhase == "MINING" then
				local role = getPlayerRole(p)
				if role == "SPECTATOR" or role == "LOBBY" then
					if SERVER_MODE == "HUB" then
						if pos.Y < 32 or math.abs(pos.X) > 58 or math.abs(pos.Z) > 58 then
							teleportPlayer(p, GameConfig.LOBBY_SPAWN)
						end
					else
						if math.abs(pos.X - courtC.X) > 42 or math.abs(pos.Z - courtC.Z) > 42 or pos.Y < (courtC.Y - 24) then
							teleportPlayer(p, GameConfig.COURT_JURY_POS, GameConfig.COURT_SUSPECT_POS)
						end
					end
				else
					local checkPos = (role == "ADMIN" and adminLivePos) or pos
					local pad = (role == "ADMIN" and adminVanished) and 3 or 0
					if checkPos.X < (minMine.X - pad) or checkPos.X > (maxMine.X + pad)
						or checkPos.Y < (minMine.Y - pad) or checkPos.Y > (maxMine.Y + pad)
						or checkPos.Z < (minMine.Z - pad) or checkPos.Z > (maxMine.Z + pad) then
						local safeSpot = (role == "ADMIN") and VoxelMineService.GetAdminSpawn() or VoxelMineService.GetRandomSafeSpawn()
						if role == "ADMIN" then adminLivePos = safeSpot end
						teleportPlayer(p, safeSpot)
					end
				end
			elseif currentPhase == "TRIAL" then
				if math.abs(pos.X - courtC.X) > 42 or math.abs(pos.Z - courtC.Z) > 42 or pos.Y < (courtC.Y - 24) then
					local dest = (p == adminPlayer) and GameConfig.COURT_JUDGE_POS or GameConfig.COURT_JURY_POS
					teleportPlayer(p, dest, GameConfig.COURT_SUSPECT_POS)
				end
			end
		end
	end
end

-- ============================================================
-- MAIN SERVER LOOP (VARIANT B: DEDICATED MULTI-PORTAL HUB + ISOLATED RESERVED MATCH SERVERS!)
-- ============================================================
local function runActiveMatchLoop()
	local syncAccum = 0
	while currentPhase == "MINING" or currentPhase == "TRIAL" do
		task.wait(0.25)
		if currentPhase == "MINING" then
			phaseTimer -= 0.25
			syncAccum += 0.25
			if syncAccum >= 0.45 then
				syncAccum = 0
				enforceMapBounds()
				syncAdminTelemetryAndXRay()
				if SERVER_MODE == "HUB" then
					updateLobbyQueueVisuals()
				end
				broadcastGameState()
			end
			if phaseTimer <= 0 or roundWinner ~= nil then
				break
			end
		else
			enforceMapBounds()
			if roundWinner ~= nil and trialFinished then
				break
			end
		end
	end
end

task.spawn(function()
	while true do
		if SERVER_MODE == "HUB" then
			-- ============================================================
			-- MODE A: 30-PLAYER HUB LOBBY SERVER (3 INDEPENDENT MATCH PORTALS -> TELEPORTASYNC!)
			-- ============================================================
			currentPhase = "INTERMISSION"
			phaseTimer = GameConfig.PORTAL_COUNTDOWN_TIME or 12
			devForceStartPending = false
			studioFallbackSquad = nil
			for _, p in ipairs(Players:GetPlayers()) do
				applyLobbyBackPickaxe(p)
			end
			local minP = GameConfig.MIN_PLAYERS_TO_START or 3
			roundBanner = string.format("HUB LOBBY — Step into any MATCH PORTAL (#1 - #3) to launch an isolated match! (Min %d)", minP)
			updateLobbyQueueVisuals()
			broadcastGameState()

			local syncTick = 0
			while SERVER_MODE == "HUB" do
				task.wait(0.25)
				enforceMapBounds()
				local changed = refreshHubPortals(0.25)
				syncTick += 1

				-- Compute dynamic Hub banner summarizing active portals
				local activePortals = 0
				local bestCount = 0
				local bestTimer = GameConfig.PORTAL_COUNTDOWN_TIME or 12
				local bestPid = 1
				for idx, pCfg in ipairs(GameConfig.HUB_PORTALS or {}) do
					local pid = pCfg.Id or idx
					local ps = portalStates[pid]
					if ps and #ps.players > 0 then
						activePortals += 1
						if #ps.players > bestCount then
							bestCount = #ps.players
							bestTimer = math.max(1, math.ceil(ps.timer))
							bestPid = pid
						end
					end
				end
				if bestCount >= minP then
					roundBanner = string.format("PORTAL #%d LAUNCHING MATCH SERVER IN %ds! (%d/%d Ready)", bestPid, bestTimer, bestCount, GameConfig.MAX_ROUND_PLAYERS or 10)
					phaseTimer = bestTimer
				elseif bestCount > 0 then
					roundBanner = string.format("PORTAL #%d WAITING FOR PLAYERS (%d/%d — Need %d more!)", bestPid, bestCount, minP, minP - bestCount)
					phaseTimer = GameConfig.PORTAL_COUNTDOWN_TIME or 12
				else
					roundBanner = string.format("HUB LOBBY — Step into MATCH PORTAL #1, #2 or #3 to start a match! (Min %d)", minP)
					phaseTimer = GameConfig.PORTAL_COUNTDOWN_TIME or 12
				end

				if changed or syncTick >= 3 then
					syncTick = 0
					updateLobbyQueueVisuals()
					broadcastGameState()
				end

				if devForceStartPending or studioFallbackSquad ~= nil then
					break
				end
			end

			if SERVER_MODE == "HUB" and (devForceStartPending or studioFallbackSquad ~= nil) then
				-- Studio Dev Cheat Panel Force-Start (or Studio local fallback when TeleportAsync isn't available locally)
				local wasDevForce = devForceStartPending
				local forcePlayer = devForceTriggerPlayer
				local forceRole = devForceStartRole
				local squadPool = studioFallbackSquad or {}
				devForceStartPending = false
				devForceTriggerPlayer = nil
				devForceStartRole = "AUTO"
				studioFallbackSquad = nil

				table.clear(lastXRayScanPos)
				table.clear(lastXRayScanTime)
				local started = startRound(squadPool, wasDevForce, forcePlayer, forceRole)
				if started then
					runActiveMatchLoop()
					endRound()
					while phaseTimer > 0 and SERVER_MODE == "HUB" do
						task.wait(1)
						phaseTimer -= 1
						enforceMapBounds()
						broadcastGameState()
					end
				end
			end

		else
			-- ============================================================
			-- MODE B: ISOLATED RESERVED MATCH SERVER (DEDICATED MINE + COURTROOM -> RETURN TO HUB!)
			-- ============================================================
			ToonyVisualsService.PrepareMatchServerWorld()
			if not minePreGenerated then
				VoxelMineService.GenerateMine()
				minePreGenerated = true
			end

			-- Look up expected squad manifest from MemoryStore (if created by Hub Portal)
			if matchManifestMap and game.PrivateServerId ~= "" and matchExpectedSquadCount == 0 then
				local okM, manifest = pcall(function()
					return matchManifestMap:GetAsync(game.PrivateServerId)
				end)
				if okM and type(manifest) == "table" then
					if type(manifest.expectedCount) == "number" and manifest.expectedCount > 0 then
						matchExpectedSquadCount = math.clamp(math.floor(manifest.expectedCount), 1, GameConfig.MAX_ROUND_PLAYERS or 10)
					end
					if type(manifest.originVipServerId) == "string" and manifest.originVipServerId ~= "" then
						matchOriginVipServerId = manifest.originVipServerId
					end
				end
			end

			-- 1. MATCH_ARRIVAL: Wait for teleported squad members to connect & load DataStore profiles!
			currentPhase = "MATCH_ARRIVAL"
			local arrivalTimeout = GameConfig.MATCH_ARRIVAL_TIMEOUT or 15
			phaseTimer = arrivalTimeout
			local minP = GameConfig.MIN_PLAYERS_TO_START or 3
			local arrivalStart = os.clock()
			local allArrivedSince: number? = nil

			while phaseTimer > 0 do
				local readyList: {Player} = {}
				for _, p in ipairs(Players:GetPlayers()) do
					if p.Parent and readyPlayers[p] then
						table.insert(readyList, p)
					end
				end
				local targetCnt = (matchExpectedSquadCount > 0) and matchExpectedSquadCount or math.max(minP, #readyList)
				roundBanner = string.format("ISOLATED MATCH SERVER — Waiting for squad (%d/%d connected)...", #readyList, targetCnt)
				enforceMapBounds()
				broadcastGameState()

				if #readyList >= targetCnt and #readyList >= 1 and (os.clock() - arrivalStart) >= 1.5 then
					if not allArrivedSince then
						allArrivedSince = os.clock()
					elseif (os.clock() - allArrivedSince) >= 1.0 then
						break
					end
				else
					allArrivedSince = nil
				end

				if devForceStartPending then
					break
				end

				task.wait(0.35)
				phaseTimer = math.max(0, arrivalTimeout - (os.clock() - arrivalStart))
			end

			-- Wait if server is still completely empty (e.g. cold boot before first packet)
			while #Players:GetPlayers() == 0 do
				task.wait(0.5)
			end

			local arrivedPool: {Player} = {}
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Parent and readyPlayers[p] then
					table.insert(arrivedPool, p)
				end
			end
			if #arrivedPool == 0 then
				task.wait(0.5)
				continue
			end

			local wasDevForce = devForceStartPending
			local forcePlayer = devForceTriggerPlayer
			local forceRole = devForceStartRole
			devForceStartPending = false
			devForceTriggerPlayer = nil
			devForceStartRole = "AUTO"

			table.clear(lastXRayScanPos)
			table.clear(lastXRayScanTime)

			-- 2. MINING & COURTROOM TRIAL
			local started = startRound(arrivedPool, wasDevForce, forcePlayer, forceRole)
			if not started then
				task.wait(1)
				continue
			end

			runActiveMatchLoop()

			-- 3. ROUND END -> SAVE REWARDS -> INSTANT REMATCH OR TELEPORT BACK TO HUB LOBBY!
			endRound()
			local launchRematch = false
			while phaseTimer > 0 do
				task.wait(0.5)
				phaseTimer = math.max(0, phaseTimer - 0.5)
				enforceMapBounds()

				local activePlayers = Players:GetPlayers()
				local rVotes = countRematchVotes()
				if #activePlayers >= minP and rVotes >= #activePlayers then
					launchRematch = true
					break
				end
				broadcastGameState()
			end

			if not launchRematch then
				local rVotes = countRematchVotes()
				if rVotes >= minP then
					launchRematch = true
				end
			end

			if launchRematch then
				-- Keep rematch voters for an instant fresh round, and send non-voters back to Hub if they wish!
				roundBanner = "REMATCH APPROVED! Generating new procedural mineshaft..."
				broadcastGameState()
				matchExpectedSquadCount = #Players:GetPlayers()
				task.wait(1.0)
			else
				local remainingPlayers = Players:GetPlayers()
				if #remainingPlayers > 0 then
					roundBanner = "RETURNING SQUAD TO HUB LOBBY..."
					broadcastGameState()
					teleportPlayersToHub(remainingPlayers)
				end
				task.wait(4.0)
			end
		end
	end
end)

