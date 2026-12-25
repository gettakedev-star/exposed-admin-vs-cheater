-- Server GameManager for EXPOSED! Admin vs. Cheater
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))
local ToonyVisualsService = require(script.Parent:WaitForChild("ToonyVisualsService"))
ToonyVisualsService.EnsureInstalled()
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

-- DataStore (uses Player.UserId key; gracefully falls back in unpublished local Studio places)
local profileStore = nil
pcall(function()
	profileStore = DataStoreService:GetDataStore("ExposedGameProfiles_v1")
end)

type PlayerProfile = {
	Coins: number,
	Wins: number,
	Owned: {[string]: boolean},
	EquippedTrail: string,
	EquippedHammer: string,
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
local roundWinner: string? = nil -- "ADMIN_TEAM" | "CHEATER"
local roundWinReason = ""

-- ============================================================
-- PROFILES, LEADERSTATS & COSMETICS
-- ============================================================
local function defaultProfile(): PlayerProfile
	return {
		Coins = 120,
		Wins = 0,
		Owned = {
			BanHammer = true,
		},
		EquippedTrail = "",
		EquippedHammer = "BanHammer",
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
		RolePref = rolePrefs[player] or "AUTO",
	})
end

local function applyCosmeticTrail(player: Player)
	local prof = profiles[player]
	local char = player.Character
	if not prof or not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	for _, c in hrp:GetChildren() do
		if c.Name == "CosmeticTrail" or c.Name == "TrailAtt0" or c.Name == "TrailAtt1" then
			c:Destroy()
		end
	end
	if prof.EquippedTrail == "" then return end
	local item = GameConfig.GetShopItem(prof.EquippedTrail)
	if not item then return end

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
	tr.Lifetime = 0.45
	tr.LightEmission = 0.8
	tr.Color = ColorSequence.new(item.Color)
	tr.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1)})
	tr.Parent = hrp
end

local function loadProfile(player: Player)
	local prof = defaultProfile()
	if profileStore then
		local ok, saved = pcall(function()
			return profileStore:GetAsync("PlayerData_" .. tostring(player.UserId))
		end)
		if ok and type(saved) == "table" then
			prof.Coins = tonumber(saved.Coins) or prof.Coins
			prof.Wins = tonumber(saved.Wins) or prof.Wins
			if type(saved.Owned) == "table" then
				for k, v in pairs(saved.Owned) do
					if GameConfig.GetShopItem(k) then
						prof.Owned[k] = v == true
					end
				end
			end
			if type(saved.EquippedTrail) == "string" and (saved.EquippedTrail == "" or prof.Owned[saved.EquippedTrail]) then
				prof.EquippedTrail = saved.EquippedTrail
			end
			if type(saved.EquippedHammer) == "string" and prof.Owned[saved.EquippedHammer] then
				prof.EquippedHammer = saved.EquippedHammer
			end
		end
	end
	profiles[player] = prof
	if not rolePrefs[player] then
		rolePrefs[player] = "AUTO"
	end
	syncProfile(player)
end

local function saveProfile(player: Player)
	local prof = profiles[player]
	if not prof or not profileStore then return end
	pcall(function()
		profileStore:SetAsync("PlayerData_" .. tostring(player.UserId), {
			Coins = prof.Coins,
			Wins = prof.Wins,
			Owned = prof.Owned,
			EquippedTrail = prof.EquippedTrail,
			EquippedHammer = prof.EquippedHammer,
		})
	end)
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
				desc.Transparency = vanished and 1 or 0
			end
			if vanished then
				desc.CanCollide = false
			elseif desc.Name == "HumanoidRootPart" or desc.Name == "UpperTorso" or desc.Name == "LowerTorso" or desc.Name == "Torso" then
				desc.CanCollide = true
			end
		elseif desc:IsA("Decal") or desc:IsA("Texture") then
			desc.Transparency = vanished and 1 or 0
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
	if currentPhase == "INTERMISSION" or currentPhase == "ROUND_END" then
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
	return "SPECTATOR"
end

local function isPlayerQueued(player: Player): boolean
	for _, qp in ipairs(queuedPlayers) do
		if qp == player then return true end
	end
	return false
end

local function isPlayerInQueueZone(player: Player): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then return false end
	local c = GameConfig.QUEUE_ZONE_CENTER or Vector3.new(1.5, 38.0, 2.0)
	local hs = GameConfig.QUEUE_ZONE_HALF_SIZE or Vector3.new(7.0, 10.0, 7.0)
	local pos = hrp.Position
	return math.abs(pos.X - c.X) <= hs.X
		and math.abs(pos.Z - c.Z) <= hs.Z
		and pos.Y >= (c.Y - 3.0)
		and pos.Y <= (c.Y + hs.Y)
end

local ROLE_PREF_BADGES: {[string]: {text: string, col: Color3}} = {
	AUTO    = {text = "[?] AUTO",   col = Color3.fromRGB(220, 226, 240)},
	ADMIN   = {text = "[+] ADMIN",  col = Color3.fromRGB(255, 92, 98)},
	CHEATER = {text = "[X] CHEAT",  col = Color3.fromRGB(205, 110, 255)},
	DIGGER  = {text = "[T] DIGGER", col = Color3.fromRGB(68, 226, 255)},
}

local function updateLobbyQueueVisuals()
	local lobbyFolder = Workspace:FindFirstChild("Lobby")
	if not lobbyFolder then return end

	local maxP = GameConfig.MAX_ROUND_PLAYERS or 10
	local count = #queuedPlayers
	local isFull = (count >= maxP)
	local isIntermission = (currentPhase == "INTERMISSION")

	local accentCol = Color3.fromRGB(58, 178, 104)
	if not isIntermission then
		accentCol = Color3.fromRGB(214, 152, 54)
	elseif isFull then
		accentCol = Color3.fromRGB(206, 74, 78)
	elseif count > 0 and phaseTimer <= 4 then
		accentCol = Color3.fromRGB(72, 184, 212)
	end

	-- 1. Update 3D QueueBoard 10-Player Roster Screen
	local qb = lobbyFolder:FindFirstChild("QueueBoard")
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
				if currentPhase == "MINING" or currentPhase == "TRIAL" then
					statusLbl.Text = string.format("MATCH IN PROGRESS (%02d:%02d) — QUEUE OPENS NEXT INTERMISSION!", math.floor(math.max(0, phaseTimer) / 60), math.max(0, math.ceil(phaseTimer)) % 60)
					statusLbl.TextColor3 = Color3.fromRGB(255, 198, 86)
				elseif currentPhase == "ROUND_END" then
					statusLbl.Text = "ROUND FINISHED — RESETTING LOBBY QUEUE..."
					statusLbl.TextColor3 = Color3.fromRGB(255, 215, 95)
				elseif count == 0 then
					statusLbl.Text = "STEP INTO THE GREEN PLAY ZONE TO JOIN NEXT ROUND!"
					statusLbl.TextColor3 = Color3.fromRGB(210, 234, 248)
				elseif isFull then
					statusLbl.Text = string.format("QUEUE FULL (%d/%d)! STARTING IN %ds...", count, maxP, math.max(1, math.ceil(phaseTimer)))
					statusLbl.TextColor3 = Color3.fromRGB(255, 118, 122)
				else
					statusLbl.Text = string.format("STARTING IN %ds! STEP IN TO JOIN (%d/%d)", math.max(1, math.ceil(phaseTimer)), count, maxP)
					statusLbl.TextColor3 = Color3.fromRGB(115, 255, 178)
				end
			end

			if slotsGrid then
				for i = 1, maxP do
					local slot = slotsGrid:FindFirstChild("Slot_" .. tostring(i))
					if slot then
						local p = queuedPlayers[i]
						local numLbl = slot:FindFirstChild("Num")
						local nameLbl = slot:FindFirstChild("PlayerName")
						local roleTag = slot:FindFirstChild("RoleTag")
						local st = slot:FindFirstChild("SlotStroke")

						if p and p.Parent then
							slot.BackgroundColor3 = Color3.fromRGB(22, 42, 46)
							if st and st:IsA("UIStroke") then st.Color = Color3.fromRGB(48, 245, 138) end
							if numLbl and numLbl:IsA("TextLabel") then
								numLbl.BackgroundColor3 = Color3.fromRGB(34, 152, 88)
								numLbl.TextColor3 = Color3.new(1, 1, 1)
							end
							if nameLbl and nameLbl:IsA("TextLabel") then
								nameLbl.Text = p.DisplayName or p.Name
								nameLbl.TextColor3 = Color3.new(1, 1, 1)
							end
							if roleTag and roleTag:IsA("TextLabel") then
								local pref = rolePrefs[p] or "AUTO"
								local meta = ROLE_PREF_BADGES[pref] or ROLE_PREF_BADGES.AUTO
								roleTag.Visible = true
								roleTag.Text = meta.text
								roleTag.TextColor3 = meta.col
							end
						else
							slot.BackgroundColor3 = Color3.fromRGB(20, 25, 38)
							if st and st:IsA("UIStroke") then st.Color = Color3.fromRGB(52, 62, 84) end
							if numLbl and numLbl:IsA("TextLabel") then
								numLbl.BackgroundColor3 = Color3.fromRGB(30, 38, 56)
								numLbl.TextColor3 = Color3.fromRGB(130, 146, 176)
							end
							if nameLbl and nameLbl:IsA("TextLabel") then
								nameLbl.Text = "-- EMPTY SLOT --"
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

	-- 2. Update 3D QueueZone glowing rim, walls & floor text
	local qz = lobbyFolder:FindFirstChild("QueueZone")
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
			if not isIntermission then
				fSub.Text = "MATCH IN PROGRESS\nWAIT FOR NEXT ROUND"
			elseif isFull then
				fSub.Text = string.format("QUEUE FULL (%d / %d)\nSTARTING IN %ds", count, maxP, math.max(1, math.ceil(phaseTimer)))
			elseif count > 0 then
				fSub.Text = string.format("STARTING IN %ds!\n%d / %d PLAYERS READY", math.max(1, math.ceil(phaseTimer)), count, maxP)
			else
				fSub.Text = string.format("STEP IN TO JOIN NEXT ROUND\n0 / %d PLAYERS", maxP)
			end
		end
	end
end

local function refreshLobbyQueue(allowJoin: boolean): boolean
	local changed = false
	local maxP = GameConfig.MAX_ROUND_PLAYERS or 10
	local now = os.clock()

	-- 1. Remove anyone who left, is not ready, or stepped outside the Play Zone
	for i = #queuedPlayers, 1, -1 do
		local p = queuedPlayers[i]
		if (not p.Parent) or (not readyPlayers[p]) or (not isPlayerInQueueZone(p)) then
			table.remove(queuedPlayers, i)
			changed = true
			if p.Parent and allowJoin then
				PlaySFX:FireClient(p, "UiClick")
				AdminAlert:FireClient(p, {
					kind = "INFO",
					text = string.format("Left Next Round Queue (%d/%d).", #queuedPlayers, maxP),
				})
			end
		end
	end

	-- 2. Add players currently standing inside the Play Zone (up to MAX_ROUND_PLAYERS = 10)
	if allowJoin then
		for _, p in ipairs(Players:GetPlayers()) do
			if readyPlayers[p] and not isPlayerQueued(p) and isPlayerInQueueZone(p) then
				if #queuedPlayers < maxP then
					table.insert(queuedPlayers, p)
					changed = true
					PlaySFX:FireClient(p, "OreCollect")
					AdminAlert:FireClient(p, {
						kind = "QUEUE",
						text = string.format("✅ JOINED NEXT ROUND QUEUE (%d/%d)!", #queuedPlayers, maxP),
					})
				elseif (not lastQueueFullToast[p]) or (now - lastQueueFullToast[p]) >= 3.5 then
					lastQueueFullToast[p] = now
					PlaySFX:FireClient(p, "MetalClang")
					AdminAlert:FireClient(p, {
						kind = "INFO",
						text = string.format("🚫 QUEUE FULL (%d/%d)! Wait for the next round.", maxP, maxP),
					})
				end
			end
		end
	end

	return changed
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

	for _, p in ipairs(Players:GetPlayers()) do
		local role = getPlayerRole(p)
		local aid = playerToActorId[p]
		local act = aid and actors[aid]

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
			inQueue = isPlayerQueued(p),
			queueCount = #queuedPlayers,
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

	if act.player and profiles[act.player] then
		profiles[act.player].Coins += amount
		syncProfile(act.player)
	end

	-- Add shredded ore points to the actor's SEPARATE SHARED TEAM QUOTA (Diggers vs Cheaters!)
	if act.role == "DIGGER" then
		diggerTeamProgress += amount
		if not diggerQuotaCompleted and diggerTeamProgress >= diggerTeamQuota and currentPhase == "MINING" then
			diggerQuotaCompleted = true
			local bonus = GameConfig.DIGGER_QUOTA_BONUS or 200
			for _, other in pairs(actors) do
				if other.role == "DIGGER" and other.player and profiles[other.player] then
					profiles[other.player].Coins += bonus
					syncProfile(other.player)
					AdminAlert:FireClient(other.player, {
						kind = "SHRED",
						text = string.format("🏆 DIGGERS TEAM QUOTA COMPLETE! +%d Bonus Coins!", bonus),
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

	currentPhase = "TRIAL"
	phaseTimer = GameConfig.TRIAL_TIME
	trialSuspectId = suspectId
	table.clear(trialVotes)
	trialResolved = false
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
			adminStrikes -= 1
			roundBanner = "FALSE BAN! " .. suspect.name .. " WAS INNOCENT! (Strikes left: " .. adminStrikes .. ")"
			pushTrialSync("FALSE BAN! " .. suspect.name .. " WAS INNOCENT!")
			PlaySFX:FireAllClients("MetalClang")
			if adminStrikes <= 0 then
				roundWinner = "CHEATER"
				roundWinReason = "Admin ran out of Strikes from false bans and was DEMOTED!"
			end
		end
		broadcastGameState()
		task.wait(3.2)
	else
		roundBanner = "VERDICT: SPARED! " .. suspect.name .. " RETURNS TO THE MINE!"
		pushTrialSync("VERDICT: INNOCENT! SPARED!")
		PlaySFX:FireAllClients("RareBell")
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
		currentPhase = "MINING"
		roundBanner = "BACK TO THE MINE! Catch the Cheater!"
		local spawns = VoxelMineService.GetCavernSpawns()
		local idx = 0
		for id, act in pairs(actors) do
			if act.alive then
				idx += 1
				local returnPos = act.minePos or spawns[((idx - 1) % #spawns) + 1]
				if act.isBot then
					BotMinerService.TeleportBot(id, CFrame.new(returnPos))
				elseif act.player then
					setCharacterFrozen(act.player, false)
					teleportPlayer(act.player, returnPos)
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
			teleportPlayer(adminPlayer, aSpawn)
		end
		BotMinerService.SetAllFrozen(false)
		syncAdminTelemetryAndXRay()
		broadcastGameState()
	end
end

-- ============================================================
-- START & END ROUND
-- ============================================================
local function startRound(selectedPlayers: {Player}?)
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

	-- Gather ONLY queued players from the Lobby Play Zone (capped at MAX_ROUND_PLAYERS = 10!)
	local maxP = GameConfig.MAX_ROUND_PLAYERS or 10
	local pool = {}
	local sourceList = selectedPlayers or queuedPlayers
	for _, p in ipairs(sourceList) do
		if p and p.Parent and readyPlayers[p] and #pool < maxP then
			table.insert(pool, p)
		end
	end
	table.clear(queuedPlayers)
	if #pool == 0 then
		updateLobbyQueueVisuals()
		return false
	end

	-- Generate fresh voxel mine with Persistent Central Starting Platform, 2x2 Industrial Shredder & Mine Trader!
	VoxelMineService.GenerateMine()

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

	-- Helper to pick a player by rolePref while excluding already-assigned players
	local function pickPlayer(preferredRole: string, excluded: {[Player]: boolean}): Player?
		local preferred = {}
		local fallback = {}
		for _, p in ipairs(pool) do
			if not excluded[p] then
				if rolePrefs[p] == preferredRole then
					table.insert(preferred, p)
				else
					table.insert(fallback, p)
				end
			end
		end
		if #preferred > 0 then
			return preferred[math.random(1, #preferred)]
		elseif #fallback > 0 then
			return fallback[math.random(1, #fallback)]
		end
		return nil
	end

	local humanCheatersMap: {[Player]: boolean} = {}
	local chosenHumanCheaterCount = 0

	if #pool == 1 then
		-- Solo / Studio Testing Mode: honor player's Role Preference Pad!
		local solo = pool[1]
		local pref = rolePrefs[solo] or "AUTO"
		if pref == "CHEATER" then
			humanCheatersMap[solo] = true
			chosenHumanCheaterCount = 1
		elseif pref == "DIGGER" then
			-- Solo plays Digger alongside 3 bots (1 is secret Cheater Bot!)
		else
			-- AUTO or ADMIN -> Solo plays the signature ADMIN role hunting 4 bots (1 is secret Cheater Bot)!
			adminPlayer = solo
		end
	else
		-- Multiplayer: pick 1 Admin first, then 1 or 2 Cheaters (scaled by total miners!), rest Diggers
		local excluded: {[Player]: boolean} = {}
		adminPlayer = pickPlayer("ADMIN", excluded)
		if adminPlayer then
			excluded[adminPlayer] = true
		end
		local projectedMiners = math.max(GameConfig.MIN_TOTAL_MINERS, #pool - (adminPlayer and 1 or 0))
		local desiredCheaters = GameConfig.GetCheaterCount(projectedMiners)
		local maxHumanCheaters = math.min(desiredCheaters, math.max(1, #pool - (adminPlayer and 1 or 0)))
		for _ = 1, maxHumanCheaters do
			local ch = pickPlayer("CHEATER", excluded)
			if ch then
				humanCheatersMap[ch] = true
				excluded[ch] = true
				chosenHumanCheaterCount += 1
			end
		end
	end

	local spawns = VoxelMineService.GetStartZoneSpawns()
	local shredCenter = VoxelMineService.GetShredderPosition()
	local spawnIdx = 0

	-- Set up human players (ALL spawn safely on the Persistent Central Starting Platform!)
	for _, p in ipairs(pool) do
		clearTools(p)
		applyMinerHeadlamp(p, false)
		setCharacterFrozen(p, false)
		setCharacterVanished(p, false)
		applyCosmeticTrail(p)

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
			-- Every miner starts every round with a fresh WoodPickaxe (upgrades are match-local at the Central Room Trader!)
			giveTool(p, "WoodPickaxe", true)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = GameConfig.BASE_WALKSPEED end
			teleportPlayer(p, sp, shredCenter, 0.45)
		end
	end

	-- Backfill with NPC Bot Miners up to MIN_TOTAL_MINERS (4) — also spawning in the Central Starting Zone!
	local humanMiners = 0
	for _ in pairs(actors) do humanMiners += 1 end
	local botsNeeded = math.max(0, GameConfig.MIN_TOTAL_MINERS - humanMiners)
	local needBotCheater = (chosenHumanCheaterCount == 0)

	if botsNeeded > 0 then
		local botSpawns = {}
		for i = 1, botsNeeded do
			spawnIdx += 1
			local sp = spawns[((spawnIdx - 1) % #spawns) + 1]
			table.insert(botSpawns, sp - Vector3.new(0, 1.7, 0))
		end
		local spawnedBots = BotMinerService.SpawnBots(botsNeeded, needBotCheater, botSpawns,
			function(bot, res, usedFast)
				local act = actors[bot.Id]
				if act and act.alive and currentPhase == "MINING" then
					recordBreakAndTelemetry(act, res, usedFast)
					PlaySFX:FireAllClients("RockBreak", res.worldPos)
					if res.gx and res.gy and res.gz then
						BlockMineFeedback:FireAllClients(nil, res.gx, res.gy, res.gz, 0, res.maxHp, true, res.displayType, 0, false, 0, res.worldPos, Vector3.new(0, 1, 0), usedFast == true)
					end
				end
			end,
			function(bot, pos)
				local act = actors[bot.Id]
				if act then
					recordTrailPoint(act, pos)
					act.minePos = pos
				end
			end,
			function(bot)
				local act = actors[bot.Id]
				return (act and act.inventory) and #act.inventory or 0
			end,
			function(bot)
				local act = actors[bot.Id]
				if act and act.alive and currentPhase == "MINING" then
					depositActorInventory(act)
				end
			end
		)

		for botId, bot in pairs(spawnedBots) do
			actors[botId] = {
				id = botId,
				name = bot.DisplayName,
				isBot = true,
				player = nil,
				role = bot.IsCheater and "CHEATER" or "DIGGER",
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
				trail = {bot.Root.Position},
				cheats = {XRay = bot.IsCheater, FastMine = false, SpeedReach = false},
				minePos = bot.Root.Position,
			}
			if bot.IsCheater then cheaterActorIds[botId] = true end
		end
	end

	-- Compute Dynamic Shared Team Quotas based on exact count of human & bot Diggers vs Cheaters!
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
	phaseTimer = GameConfig.ROUND_END_TIME
	adminLivePos = nil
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

	-- Award end-of-round payouts & return ONLY match participants back to Lobby (AFK Lobby players stay undisturbed!)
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
				if won then
					prof.Coins += 150
					prof.Wins += 1
				else
					prof.Coins += 40
				end
				syncProfile(p)
			end
			teleportPlayer(p, GameConfig.LOBBY_SPAWN + Vector3.new(math.random(-5, 5), 0, math.random(-5, 5)))
		end
	end

	PlaySFX:FireAllClients("RareBell")
	updateLobbyQueueVisuals()
	broadcastGameState()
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
			giveTool(player, upg.Id, true)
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

	-- 2. Persistent Lobby Cosmetics & Ban Hammers Shop (NO Pickaxe upgrades!)
	local prof = profiles[player]
	local item = GameConfig.GetShopItem(tostring(itemId))
	if not prof or not item then return end

	if action == "BUY" then
		if prof.Owned[item.Id] then return end
		if prof.Coins < item.Price then return end
		prof.Coins -= item.Price
		prof.Owned[item.Id] = true
		if item.Category == "Trail" then prof.EquippedTrail = item.Id
		elseif item.Category == "Hammer" then prof.EquippedHammer = item.Id end
		applyCosmeticTrail(player)
		PlaySFX:FireClient(player, "OreCollect")
		syncProfile(player)
	elseif action == "EQUIP" then
		if not prof.Owned[item.Id] then return end
		if item.Category == "Trail" then
			prof.EquippedTrail = (prof.EquippedTrail == item.Id) and "" or item.Id
		elseif item.Category == "Hammer" then prof.EquippedHammer = item.Id end
		applyCosmeticTrail(player)
		PlaySFX:FireClient(player, "UiClick")
		syncProfile(player)
	end
end)

RolePrefRequest.OnServerEvent:Connect(function(player, pref)
	if pref == "AUTO" or pref == "ADMIN" or pref == "CHEATER" or pref == "DIGGER" then
		rolePrefs[player] = pref
		PlaySFX:FireClient(player, "UiClick")
		syncProfile(player)
		updateLobbyQueueVisuals()
		broadcastGameState()
	end
end)

-- Connect Lobby Role Preference Pads (walk onto a pad to set preference!)
local lobby = Workspace:FindFirstChild("Lobby")
local rolePads = lobby and lobby:FindFirstChild("RolePads")
if rolePads then
	local padCooldown: {[Player]: number} = {}
	for _, pad in rolePads:GetChildren() do
		if pad:IsA("BasePart") then
			local prefName = pad:GetAttribute("RolePref") or pad.Name
			pad.Touched:Connect(function(hit)
				local char = hit.Parent
				local p = char and Players:GetPlayerFromCharacter(char)
				if not p then return end
				local now = os.clock()
				if padCooldown[p] and (now - padCooldown[p]) < 0.8 then return end
				padCooldown[p] = now
				if rolePrefs[p] ~= prefName then
					rolePrefs[p] = prefName
					PlaySFX:FireClient(p, "UiClick")
					syncProfile(p)
					updateLobbyQueueVisuals()
					broadcastGameState()
				end
			end)
		end
	end
end

-- ============================================================
-- PLAYER CONNECTION (Modern Player.Presence check!)
-- ============================================================
local function onPlayerConnected(player: Player)
	readyPlayers[player] = true
	loadProfile(player)
	if player.Character then
		applyCosmeticTrail(player)
	end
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
			if currentPhase == "INTERMISSION" or currentPhase == "ROUND_END" then
				teleportPlayer(player, GameConfig.LOBBY_SPAWN)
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
	rolePrefs[player] = nil
	lastQueueFullToast[player] = nil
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
		if act.role == "CHEATER" and currentPhase == "MINING" and getAliveCheaterCount() <= 0 then
			roundWinner = "ADMIN_TEAM"
			roundWinReason = act.name .. " Combat-Logged (Auto-Banned)!"
		end
	end
	playerToActorId[player] = nil
	if player == adminPlayer and currentPhase == "MINING" then
		roundWinner = "CHEATER"
		roundWinReason = "Admin left the server!"
	end
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		saveProfile(p)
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
			if currentPhase == "INTERMISSION" or currentPhase == "ROUND_END" then
				if pos.Y < 32 or math.abs(pos.X) > 58 or math.abs(pos.Z) > 58 then
					teleportPlayer(p, GameConfig.LOBBY_SPAWN)
				end
			elseif currentPhase == "MINING" then
				local role = getPlayerRole(p)
				if role == "SPECTATOR" or role == "LOBBY" then
					if pos.Y < 32 or math.abs(pos.X) > 58 or math.abs(pos.Z) > 58 then
						teleportPlayer(p, GameConfig.LOBBY_SPAWN)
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
-- MAIN GAME LOOP
-- ============================================================
task.spawn(function()
	while true do
		-- 1. INTERMISSION (Wait for >= 1 player inside the Lobby Queue Zone, up to MAX_ROUND_PLAYERS = 10!)
		currentPhase = "INTERMISSION"
		phaseTimer = GameConfig.INTERMISSION_TIME
		table.clear(queuedPlayers)
		local maxP = GameConfig.MAX_ROUND_PLAYERS or 10
		roundBanner = string.format("Step into the GREEN PLAY ZONE to join next round! (0/%d)", maxP)
		updateLobbyQueueVisuals()
		broadcastGameState()

		local lastShownSec = -1
		while true do
			task.wait(0.25)
			enforceMapBounds()
			local changed = refreshLobbyQueue(true)
			local qCount = #queuedPlayers

			if qCount == 0 then
				if phaseTimer ~= GameConfig.INTERMISSION_TIME then
					phaseTimer = GameConfig.INTERMISSION_TIME
					changed = true
				end
				roundBanner = string.format("Step into the GREEN PLAY ZONE to join next round! (0/%d)", maxP)
			else
				phaseTimer -= 0.25
				roundBanner = string.format("NEXT ROUND IN %ds! (%d/%d in Play Zone)", math.max(1, math.ceil(phaseTimer)), qCount, maxP)
			end

			local curSec = math.ceil(phaseTimer)
			if changed or curSec ~= lastShownSec then
				lastShownSec = curSec
				updateLobbyQueueVisuals()
				broadcastGameState()
			end

			if qCount > 0 and phaseTimer <= 0 then
				break
			end
		end

		-- 2. MINING PHASE (Only players currently inside the Lobby Queue Zone enter!)
		table.clear(lastXRayScanPos)
		table.clear(lastXRayScanTime)
		local roundPool = table.clone(queuedPlayers)
		local started = startRound(roundPool)
		if not started then
			continue
		end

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
					updateLobbyQueueVisuals()
					broadcastGameState()
				end
				if phaseTimer <= 0 or roundWinner ~= nil then
					break
				end
			else
				enforceMapBounds()
				-- Waiting while runTrialPhase finishes
				if roundWinner ~= nil and trialResolved then
					break
				end
			end
		end

		-- 3. ROUND END
		endRound()
		while phaseTimer > 0 do
			task.wait(1)
			phaseTimer -= 1
			enforceMapBounds()
			updateLobbyQueueVisuals()
			broadcastGameState()
		end
	end
end)


