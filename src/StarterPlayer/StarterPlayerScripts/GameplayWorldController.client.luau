-- Client World Controller: Fixed All-Resource X-Ray Highlights, Admin Hover Highlight & Ban Smash Animation, Mining & Flight
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local MineBlockRequest   = Remotes:WaitForChild("MineBlockRequest")
local BlockMineFeedback  = Remotes:WaitForChild("BlockMineFeedback")
local XRaySync           = Remotes:WaitForChild("XRaySync")
local AdminActionRequest = Remotes:WaitForChild("AdminActionRequest")
local AdminAttackEffect  = Remotes:WaitForChild("AdminAttackEffect")
local AdminTelemetrySync = Remotes:WaitForChild("AdminTelemetrySync")
local EmoteBroadcast     = Remotes:WaitForChild("EmoteBroadcast")

local mineFolder = Workspace:WaitForChild("VoxelMine")
local botsFolder = Workspace:WaitForChild("BotMiners")

-- Dedicated client-only visual folders (Opaque parts + Model Highlight added AFTER parts for 100% reliable AlwaysOnTop!)
local xrayFolder = Instance.new("Folder")
xrayFolder.Name = "ClientXRayESP"
xrayFolder.Parent = Workspace

local adminVisualsFolder = Instance.new("Folder")
adminVisualsFolder.Name = "ClientAdminVisuals"
adminVisualsFolder.Parent = Workspace

-- Track direct-PlayerGui BillboardGuis cleanly so they always render and never leak
local adminBillboards: {BillboardGui} = {}
local function clearAdminBillboards()
	for _, bb in ipairs(adminBillboards) do
		if bb and bb.Parent then bb:Destroy() end
	end
	table.clear(adminBillboards)
end

-- Target Selection Highlight for Mining
local selBox = Instance.new("SelectionBox")
selBox.Name = "MineTargetHighlight"
selBox.LineThickness = 0.08
selBox.SurfaceTransparency = 0.78
selBox.Color3 = Color3.fromRGB(65, 235, 255)
selBox.SurfaceColor3 = Color3.fromRGB(65, 235, 255)
selBox.Parent = Workspace

-- Persistent Hover Highlight for Admin / Digger targeting players & bots!
local hoverHighlight = Instance.new("Highlight")
hoverHighlight.Name = "SuspectHoverHighlight"
hoverHighlight.FillColor = Color3.fromRGB(255, 42, 52)
hoverHighlight.OutlineColor = Color3.fromRGB(255, 225, 70)
hoverHighlight.FillTransparency = 0.45
hoverHighlight.OutlineTransparency = 0
hoverHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
hoverHighlight.Enabled = false
hoverHighlight.Parent = Workspace

-- Input state
local isMiningHeld = false
local lastSendTime = 0
local hoveredTargetId = ""
local hoveredTargetName = ""
local hoveredModel: Model? = nil

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local phase = localPlayer:GetAttribute("GamePhase")
		local role = localPlayer:GetAttribute("GameRole")
		if phase == "MINING" and role == "ADMIN" then
			-- Admin Left Click while hovering a suspect triggers Ban Hammer Smash -> Courtroom!
			if hoveredTargetId ~= "" then
				AdminActionRequest:FireServer("HAMMER_ATTACK", hoveredTargetId)
			end
		else
			isMiningHeld = true
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isMiningHeld = false
	end
end)

local function getAimRay(): (Vector3?, Vector3?)
	local cam = Workspace.CurrentCamera
	if not cam then return nil, nil end
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		local vp = cam.ViewportSize
		local r = cam:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
		return r.Origin, r.Direction
	else
		local loc = UserInputService:GetMouseLocation()
		local r = cam:ViewportPointToRay(loc.X, loc.Y)
		return r.Origin, r.Direction
	end
end

local function getAimedMineBlock(): BasePart?
	local origin, dir = getAimRay()
	if not origin or not dir then return nil end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {mineFolder}

	local result = Workspace:Raycast(origin, dir * 60, params)
	if result and result.Instance and result.Instance:IsA("BasePart") then
		if result.Instance:GetAttribute("GX") then
			return result.Instance
		end
	end
	return nil
end

-- Find hovered miner (real player OR BotMiner) under crosshair/cursor!
local function findHoveredSuspect(maxRange: number): (string, string, Model?)
	local origin, dir = getAimRay()
	local myChar = localPlayer.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if not origin or not dir or not myHrp then return "", "", nil end

	local candidates: {{id: string, name: string, model: Model, root: BasePart}} = {}
	local includeList = {}

	-- Gather Bot Miners
	for _, botModel in botsFolder:GetChildren() do
		if botModel:IsA("Model") then
			local aid = botModel:GetAttribute("ActorId")
			local root = botModel:FindFirstChild("HumanoidRootPart")
			if aid and root and root:IsA("BasePart") then
				table.insert(candidates, {id = tostring(aid), name = botModel.Name, model = botModel, root = root})
				table.insert(includeList, botModel)
			end
		end
	end

	-- Gather Other Alive Human Players
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= localPlayer and p.Character then
			local root = p.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				table.insert(candidates, {id = "P_" .. p.UserId, name = p.DisplayName or p.Name, model = p.Character, root = root})
				table.insert(includeList, p.Character)
			end
		end
	end

	if #candidates == 0 then return "", "", nil end

	-- 1. Direct raycast hit check (pixel-accurate hover!)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = includeList
	local res = Workspace:Raycast(origin, dir * 80, params)
	if res and res.Instance then
		for _, c in ipairs(candidates) do
			if res.Instance:IsDescendantOf(c.model) then
				if (c.root.Position - myHrp.Position).Magnitude <= maxRange then
					return c.id, c.name, c.model
				end
			end
		end
	end

	-- 2. Forgiving aim-cone assist (so hovering moving miners in dark caves feels effortless!)
	local unitDir = dir.Unit
	local bestCandidate = nil
	local bestScore = 0.965 -- ~15 degree cone around cursor ray
	for _, c in ipairs(candidates) do
		local distFromPlayer = (c.root.Position - myHrp.Position).Magnitude
		if distFromPlayer <= maxRange then
			local toTarget = c.root.Position - origin
			local dCam = toTarget.Magnitude
			if dCam > 0.5 and dCam <= maxRange + 24 then
				local dot = unitDir:Dot(toTarget / dCam)
				if dot > bestScore then
					bestScore = dot
					bestCandidate = c
				end
			end
		end
	end

	if bestCandidate then
		return bestCandidate.id, bestCandidate.name, bestCandidate.model
	end
	return "", "", nil
end

-- Floating +Coins Popup
local function spawnCoinPopup(worldPos: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = worldPos + Vector3.new(0, 1, 0)
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(140, 38)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.2
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Parent = bb

	task.spawn(function()
		for i = 1, 20 do
			if not anchor.Parent then break end
			anchor.Position += Vector3.new(0, 0.14, 0)
			lbl.TextTransparency = i / 22
			task.wait(0.03)
		end
		if anchor.Parent then anchor:Destroy() end
	end)
	Debris:AddItem(anchor, 1.2)
end

BlockMineFeedback.OnClientEvent:Connect(function(gx, gy, gz, hp, maxHp, broke, displayType, coins)
	local wp = GameConfig.GridToWorld(gx, gy, gz)
	if broke and coins > 0 then
		local def = GameConfig.BLOCKS[displayType]
		local col = (def and def.FleckColor) or Color3.fromRGB(255, 220, 85)
		local prefix = (def and def.IsRare) and "💎 " or "+"
		spawnCoinPopup(wp, prefix .. tostring(coins) .. " Coins", col)
	end
end)

-- ============================================================
-- COMFORTABLE, NON-INTRUSIVE RESOURCE HIGHLIGHTING (Cheater X-Ray Pulse & Admin Nearby Vision)
-- Sleek small inner crystal cores + subtle transparent outlines so mining & navigation stay 100% clear!
-- ============================================================
local XRAY_STYLES = {
	Diamond = {Fill = Color3.fromRGB(45, 240, 255),  Outline = Color3.fromRGB(130, 250, 255), FillTrans = 0.86, OutlineTrans = 0.14},
	Emerald = {Fill = Color3.fromRGB(45, 255, 125),  Outline = Color3.fromRGB(145, 255, 185), FillTrans = 0.86, OutlineTrans = 0.14},
	Gold    = {Fill = Color3.fromRGB(255, 204, 48),  Outline = Color3.fromRGB(255, 232, 120), FillTrans = 0.89, OutlineTrans = 0.24},
	Iron    = {Fill = Color3.fromRGB(228, 178, 138), Outline = Color3.fromRGB(245, 212, 185), FillTrans = 0.93, OutlineTrans = 0.48},
	Coal    = {Fill = Color3.fromRGB(115, 122, 138), Outline = Color3.fromRGB(185, 194, 210), FillTrans = 0.96, OutlineTrans = 0.62},
}

local wasXRayActive = false
local oreBucketModels: {[string]: Model} = {}
local activeOreProxies: {[string]: {part: Part, oreType: string}} = {}

local function clearAllXRayProxies()
	for _, entry in pairs(activeOreProxies) do
		if entry.part and entry.part.Parent then
			entry.part:Destroy()
		end
	end
	table.clear(activeOreProxies)
	for _, m in pairs(oreBucketModels) do
		if m then m:Destroy() end
	end
	table.clear(oreBucketModels)
	xrayFolder:ClearAllChildren()
end

local function rebuildBucketHighlight(oreType: string)
	local m = oreBucketModels[oreType]
	local style = XRAY_STYLES[oreType]
	if not m or not style then return end

	local oldHl = m:FindFirstChildOfClass("Highlight")
	if oldHl then oldHl:Destroy() end

	if m:FindFirstChildWhichIsA("BasePart") then
		m.Parent = xrayFolder
		local hl = Instance.new("Highlight")
		hl.Adornee = m
		hl.FillColor = style.Fill
		hl.OutlineColor = style.Outline
		hl.FillTransparency = style.FillTrans
		hl.OutlineTransparency = style.OutlineTrans
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = m
	else
		m.Parent = nil
	end
end

local function spawnXRayRadarPulse()
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local ring = Instance.new("Part")
	ring.Name = "XRayPulseSphere"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Shape = Enum.PartType.Ball
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(40, 240, 255)
	ring.Transparency = 0.72
	ring.Size = Vector3.new(2, 2, 2)
	ring.Position = hrp.Position
	ring.Parent = Workspace

	task.spawn(function()
		for i = 1, 16 do
			if not ring.Parent then break end
			local t = i / 16
			local d = 2 + t * 76
			ring.Size = Vector3.new(d, d, d)
			ring.Transparency = 0.72 + t * 0.28
			task.wait(0.025)
		end
		if ring.Parent then ring:Destroy() end
	end)
	Debris:AddItem(ring, 0.8)
end

XRaySync.OnClientEvent:Connect(function(ores)
	if not ores or #ores == 0 then
		clearAllXRayProxies()
		wasXRayActive = false
		return
	end

	-- Only fire the expanding radar pulse when Cheater activates X-Ray (not continuously for Admin!)
	if not wasXRayActive then
		wasXRayActive = true
		if localPlayer:GetAttribute("GameRole") == "CHEATER" then
			spawnXRayRadarPulse()
		end
	end

	-- Incremental key-based diffing: zero flicker & zero unnecessary instance churn as Admin/Cheater moves!
	local incoming: {[string]: {pos: Vector3, oreType: string}} = {}
	for _, o in ipairs(ores) do
		local t = XRAY_STYLES[o.oreType] and o.oreType or "Diamond"
		local k = o.key or string.format("%d_%d_%d", math.round(o.pos.X), math.round(o.pos.Y), math.round(o.pos.Z))
		incoming[k] = {pos = o.pos, oreType = t}
	end

	local dirtyBuckets: {[string]: boolean} = {}

	-- 1. Remove ores that left range, were mined, or changed type
	for k, existing in pairs(activeOreProxies) do
		local inc = incoming[k]
		if (not inc) or (inc.oreType ~= existing.oreType) then
			if existing.part and existing.part.Parent then
				existing.part:Destroy()
			end
			dirtyBuckets[existing.oreType] = true
			activeOreProxies[k] = nil
		end
	end

	-- 2. Add newly discovered ores entering range
	for k, inc in pairs(incoming) do
		if not activeOreProxies[k] then
			local oreType = inc.oreType
			local style = XRAY_STYLES[oreType]
			local m = oreBucketModels[oreType]
			if not m then
				m = Instance.new("Model")
				m.Name = "XRay_" .. oreType
				oreBucketModels[oreType] = m
			end

			local proxy = Instance.new("Part")
			proxy.Name = "Ore_" .. k
			proxy.Anchored = true
			proxy.CanCollide = false
			proxy.CanQuery = false
			proxy.CanTouch = false
			proxy.CastShadow = false
			proxy.Transparency = 0 -- MUST be 0 (opaque) so Roblox AlwaysOnTop Highlight always draws it!
			proxy.Color = style.Fill
			proxy.Material = Enum.Material.SmoothPlastic
			-- Sleek 1.85 inner core gives crisp spacing between blocks so walls & tunnels stay completely readable!
			proxy.Size = Vector3.new(1.85, 1.85, 1.85)
			proxy.Position = inc.pos
			proxy.Parent = m

			activeOreProxies[k] = {part = proxy, oreType = oreType}
			dirtyBuckets[oreType] = true
		end
	end

	-- 3. Rebind Highlight only on buckets whose children changed
	for oreType in pairs(dirtyBuckets) do
		rebuildBucketHighlight(oreType)
	end
end)

-- ============================================================
-- ADMIN BAN HAMMER OVERHEAD SMASH ANIMATION + IMPACT SHOCKWAVE!
-- ============================================================
AdminAttackEffect.OnClientEvent:Connect(function(attackerPlayer: Player, targetPos: Vector3, _targetId: string, _targetName: string)
	-- 1. Animate Admin's equipped Ban Hammer Tool.Grip cleanly (works on ALL R15 AnimationConstraint & R6 avatars!)
	if attackerPlayer and attackerPlayer.Character then
		local hammerTool: Tool? = nil
		for _, child in attackerPlayer.Character:GetChildren() do
			if child:IsA("Tool") then
				hammerTool = child
				break
			end
		end

		if hammerTool then
			local origGrip = hammerTool.Grip
			task.spawn(function()
				-- Dramatic Wind-up overhead (0.18s)
				for i = 1, 6 do
					if not hammerTool or not hammerTool.Parent then break end
					local t = i / 6
					hammerTool.Grip = origGrip * CFrame.new(0, 0.5 * t, 0.35 * t) * CFrame.Angles(math.rad(68 * t), 0, math.rad(-12 * t))
					task.wait(0.03)
				end
				-- Violent Overhead SMASH DOWN (0.10s)
				for i = 1, 5 do
					if not hammerTool or not hammerTool.Parent then break end
					local t = i / 5
					local angle = 68 - (t * 175) -- swings down to -107 deg!
					hammerTool.Grip = origGrip * CFrame.new(0, 0.5 - 0.9 * t, 0.35 - 1.1 * t) * CFrame.Angles(math.rad(angle), 0, 0)
					task.wait(0.02)
				end
				task.wait(0.18)
				-- Smooth recovery to rest
				for i = 1, 6 do
					if not hammerTool or not hammerTool.Parent then break end
					local t = i / 6
					hammerTool.Grip = hammerTool.Grip:Lerp(origGrip, t)
					task.wait(0.025)
				end
				if hammerTool and hammerTool.Parent then
					hammerTool.Grip = origGrip
				end
			end)
		end
	end

	-- 2. Crimson-Gold Impact Shockwave + Sparks at suspect position right when hammer lands!
	task.delay(0.22, function()
		if typeof(targetPos) ~= "Vector3" or targetPos == Vector3.zero then return end

		local wave = Instance.new("Part")
		wave.Name = "BanSmashWave"
		wave.Anchored = true
		wave.CanCollide = false
		wave.CanQuery = false
		wave.Shape = Enum.PartType.Ball
		wave.Material = Enum.Material.Neon
		wave.Color = Color3.fromRGB(255, 45, 55)
		wave.Transparency = 0.25
		wave.Size = Vector3.new(2, 2, 2)
		wave.Position = targetPos
		wave.Parent = Workspace

		-- Flying crimson-gold smash sparks
		for _ = 1, 10 do
			local sp = Instance.new("Part")
			sp.Size = Vector3.new(0.55, 0.55, 0.55)
			sp.Color = (math.random() < 0.5) and Color3.fromRGB(255, 55, 65) or Color3.fromRGB(255, 215, 65)
			sp.Material = Enum.Material.Neon
			sp.CanCollide = false
			sp.Position = targetPos + Vector3.new(0, 1, 0)
			sp.AssemblyLinearVelocity = Vector3.new(math.random(-26, 26), math.random(10, 26), math.random(-26, 26))
			sp.Parent = Workspace
			Debris:AddItem(sp, 0.55)
		end

		-- Micro camera punch for the Admin!
		if attackerPlayer == localPlayer and Workspace.CurrentCamera then
			local cam = Workspace.CurrentCamera
			local baseCF = cam.CFrame
			task.spawn(function()
				for k = 1, 6 do
					local mag = (1 - k / 6) * 0.7
					cam.CFrame = baseCF * CFrame.new(math.random(-10, 10) / 10 * mag, math.random(-10, 10) / 10 * mag, 0)
					task.wait(0.025)
				end
			end)
		end

		task.spawn(function()
			for i = 1, 14 do
				if not wave.Parent then break end
				local t = i / 14
				local sz = 2 + t * 18
				wave.Size = Vector3.new(sz, sz, sz)
				wave.Transparency = 0.25 + t * 0.75
				task.wait(0.025)
			end
			if wave.Parent then wave:Destroy() end
		end)
		Debris:AddItem(wave, 0.7)
	end)
end)

-- ============================================================
-- ADMIN TELEMETRY TAGS, BREADCRUMB TRAILS & BAIT VEIN HIGHLIGHTS
-- ============================================================
local TRAIL_COLORS = {
	Color3.fromRGB(65, 225, 255),
	Color3.fromRGB(255, 190, 55),
	Color3.fromRGB(110, 255, 130),
	Color3.fromRGB(255, 110, 215),
	Color3.fromRGB(255, 95, 95),
}

-- Track bait-flagged suspect IDs so Admin's through-wall player silhouettes turn red!
local baitFlaggedActors: {[string]: boolean} = {}
local adminEspHighlights: {[Model]: Highlight} = {}

local function clearAdminPlayerESP()
	for model, hl in pairs(adminEspHighlights) do
		if hl and hl.Parent then hl:Destroy() end
		adminEspHighlights[model] = nil
	end
end

local function updateAdminPlayerESP(activeHoverModel: Model?)
	local phase = localPlayer:GetAttribute("GamePhase")
	local role = localPlayer:GetAttribute("GameRole")
	if phase ~= "MINING" or role ~= "ADMIN" then
		clearAdminPlayerESP()
		return
	end

	local validModels: {[Model]: {id: string, isBaitFlagged: boolean}} = {}

	-- All alive Bot Miners
	for _, botModel in botsFolder:GetChildren() do
		if botModel:IsA("Model") and botModel:FindFirstChild("HumanoidRootPart") then
			local aid = tostring(botModel:GetAttribute("ActorId") or "")
			validModels[botModel] = {id = aid, isBaitFlagged = (baitFlaggedActors[aid] == true)}
		end
	end

	-- All other real human players
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= localPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
			local aid = "P_" .. p.UserId
			validModels[p.Character] = {id = aid, isBaitFlagged = (baitFlaggedActors[aid] == true)}
		end
	end

	-- Remove stale highlights
	for model, hl in pairs(adminEspHighlights) do
		if not validModels[model] or not model.Parent then
			if hl and hl.Parent then hl:Destroy() end
			adminEspHighlights[model] = nil
		end
	end

	-- Create or update subtle crisp AlwaysOnTop player silhouette Highlights!
	for model, info in pairs(validModels) do
		local hl = adminEspHighlights[model]
		if not hl or not hl.Parent then
			hl = Instance.new("Highlight")
			hl.Name = "AdminPlayerWallhack"
			hl.Adornee = model
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = Workspace
			adminEspHighlights[model] = hl
		end

		-- Step aside when hoverHighlight is actively targeting this character (prevents double-highlight!)
		if model == activeHoverModel then
			hl.Enabled = false
		else
			hl.Enabled = true
			if info.isBaitFlagged then
				hl.FillColor = Color3.fromRGB(255, 48, 58)
				hl.OutlineColor = Color3.fromRGB(255, 215, 70)
				hl.FillTransparency = 0.58
				hl.OutlineTransparency = 0
			else
				hl.FillColor = Color3.fromRGB(95, 225, 255)
				hl.OutlineColor = Color3.fromRGB(220, 248, 255)
				hl.FillTransparency = 0.76
				hl.OutlineTransparency = 0.08
			end
		end
	end
end

AdminTelemetrySync.OnClientEvent:Connect(function(data)
	adminVisualsFolder:ClearAllChildren()
	clearAdminBillboards()
	table.clear(baitFlaggedActors)
	if localPlayer:GetAttribute("GameRole") ~= "ADMIN" or localPlayer:GetAttribute("GamePhase") ~= "MINING" then
		return
	end

	local showTrails = localPlayer:GetAttribute("AdminTrailsEnabled") ~= false

	-- 1. Suspect Telemetry Tags + Breadcrumb Mining Trails
	for idx, a in ipairs(data.actors or {}) do
		local tCol = TRAIL_COLORS[((idx - 1) % #TRAIL_COLORS) + 1]
		if a.baitOres > 0 then
			tCol = Color3.fromRGB(255, 45, 55)
			baitFlaggedActors[a.id] = true
		end

		if a.pos then
			local marker = Instance.new("Part")
			marker.Anchored = true
			marker.CanCollide = false
			marker.CanQuery = false
			marker.Transparency = 1
			marker.Size = Vector3.new(1, 1, 1)
			marker.Position = a.pos + Vector3.new(0, 6.2, 0)
			marker.Parent = adminVisualsFolder

			local bb = Instance.new("BillboardGui")
			bb.Name = "AdminTelTag"
			bb.Adornee = marker
			bb.Size = UDim2.fromOffset(172, 46)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 140
			bb.Parent = playerGui
			table.insert(adminBillboards, bb)

			local bg = Instance.new("Frame")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = (a.baitOres > 0) and Color3.fromRGB(145, 18, 28) or Color3.fromRGB(16, 20, 30)
			bg.BackgroundTransparency = 0.2
			bg.BorderSizePixel = 0
			bg.Parent = bb
			local uic = Instance.new("UICorner") uic.CornerRadius = UDim.new(0, 8) uic.Parent = bg
			local st = Instance.new("UIStroke") st.Color = tCol st.Thickness = 2 st.Parent = bg

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(0.94, 0.92)
			lbl.Position = UDim2.fromScale(0.03, 0.04)
			lbl.BackgroundTransparency = 1
			lbl.Text = string.format("%s\n💎%d | ⚡%.1f/s | Bait:%d", a.name, a.rareOres, a.peakBpm, a.baitOres)
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Font = Enum.Font.GothamBold
			lbl.TextScaled = true
			lbl.Parent = bg
		end

		if showTrails and a.trail then
			for i, pt in ipairs(a.trail) do
				local dot = Instance.new("Part")
				dot.Anchored = true
				dot.CanCollide = false
				dot.CanQuery = false
				dot.Shape = Enum.PartType.Ball
				dot.Size = Vector3.new(0.85, 0.85, 0.85)
				dot.Position = pt
				dot.Color = tCol
				dot.Material = Enum.Material.Neon
				dot.Transparency = 0.35
				dot.Parent = adminVisualsFolder

				if i > 1 then
					local prev = a.trail[i - 1]
					local dist = (pt - prev).Magnitude
					if dist > 0.5 and dist < 24 then
						local seg = Instance.new("Part")
						seg.Anchored = true
						seg.CanCollide = false
						seg.CanQuery = false
						seg.Size = Vector3.new(0.26, 0.26, dist)
						seg.CFrame = CFrame.lookAt((pt + prev) * 0.5, pt)
						seg.Color = tCol
						seg.Material = Enum.Material.Neon
						seg.Transparency = 0.45
						seg.Parent = adminVisualsFolder
					end
				end
			end
		end
	end

	-- 2. Admin's Planted Organic Bait Veins (Opaque parts added BEFORE Highlight + Parent!)
	local baits = data.baits or {}
	if #baits > 0 then
		local baitModel = Instance.new("Model")
		baitModel.Name = "AdminBaitVeins"
		local totalParts = 0

		for _, vein in ipairs(baits) do
			local positions = vein.positions or (vein.worldPos and {vein.worldPos}) or {}
			for _, pos in ipairs(positions) do
				local bp = Instance.new("Part")
				bp.Anchored = true
				bp.CanCollide = false
				bp.CanQuery = false
				bp.CanTouch = false
				bp.CastShadow = false
				bp.Transparency = 0 -- Opaque so AlwaysOnTop Highlight always draws!
				bp.Color = Color3.fromRGB(255, 50, 225)
				bp.Material = Enum.Material.SmoothPlastic
				bp.Size = Vector3.new(2.3, 2.3, 2.3)
				bp.Position = pos
				bp.Parent = baitModel
				totalParts += 1
			end

			if vein.centerPos then
				local labelPart = Instance.new("Part")
				labelPart.Anchored = true
				labelPart.CanCollide = false
				labelPart.CanQuery = false
				labelPart.Transparency = 1
				labelPart.Size = Vector3.new(1, 1, 1)
				labelPart.Position = vein.centerPos + Vector3.new(0, 3.2, 0)
				labelPart.Parent = adminVisualsFolder

				local bb = Instance.new("BillboardGui")
				bb.Name = "BaitVeinTag"
				bb.Adornee = labelPart
				bb.Size = UDim2.fromOffset(138, 28)
				bb.AlwaysOnTop = true
				bb.MaxDistance = 130
				bb.Parent = playerGui
				table.insert(adminBillboards, bb)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromScale(1, 1)
				lbl.BackgroundColor3 = Color3.fromRGB(40, 12, 48)
				lbl.BackgroundTransparency = 0.18
				lbl.Text = "⚠️ BAIT VEIN (" .. tostring(vein.count or #positions) .. "x)"
				lbl.TextColor3 = Color3.fromRGB(255, 130, 250)
				lbl.TextStrokeTransparency = 0.1
				lbl.Font = Enum.Font.FredokaOne
				lbl.TextScaled = true
				lbl.Parent = bb
				local uic = Instance.new("UICorner") uic.CornerRadius = UDim.new(0, 6) uic.Parent = lbl
			end
		end

		if totalParts > 0 then
			local hl = Instance.new("Highlight")
			hl.Adornee = baitModel
			hl.FillColor = Color3.fromRGB(255, 50, 225)
			hl.OutlineColor = Color3.fromRGB(255, 225, 70)
			hl.FillTransparency = 0.74
			hl.OutlineTransparency = 0.06
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = baitModel
			baitModel.Parent = adminVisualsFolder
		else
			baitModel:Destroy()
		end
	end
end)

-- ============================================================
-- COURTROOM 3D NON-TEXT EMOTE REACTION BUBBLES
-- ============================================================
EmoteBroadcast.OnClientEvent:Connect(function(actorId, emoteId)
	local emoteDef = nil
	for _, e in ipairs(GameConfig.EMOTES) do
		if e.Id == emoteId then emoteDef = e break end
	end
	if not emoteDef then return end

	local targetPart: BasePart? = nil
	if string.sub(actorId, 1, 2) == "P_" then
		local uid = tonumber(string.sub(actorId, 3))
		for _, p in ipairs(Players:GetPlayers()) do
			if p.UserId == uid and p.Character then
				targetPart = p.Character:FindFirstChild("Head") or p.Character:FindFirstChild("HumanoidRootPart")
				break
			end
		end
	end
	if not targetPart then return end

	local old = targetPart:FindFirstChild("EmoteBubble")
	if old then old:Destroy() end

	local bb = Instance.new("BillboardGui")
	bb.Name = "EmoteBubble"
	bb.Size = UDim2.fromOffset(180, 52)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.AlwaysOnTop = true
	bb.Parent = targetPart

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local uic = Instance.new("UICorner") uic.CornerRadius = UDim.new(0, 12) uic.Parent = bg
	local st = Instance.new("UIStroke") st.Color = emoteDef.Color st.Thickness = 3 st.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.92, 0.88)
	lbl.Position = UDim2.fromScale(0.04, 0.06)
	lbl.BackgroundTransparency = 1
	lbl.Text = emoteDef.Icon .. " " .. emoteDef.Text
	lbl.TextColor3 = emoteDef.Color
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Parent = bg

	Debris:AddItem(bb, 3.2)
end)

-- ============================================================
-- PER-FRAME LOOP: ADMIN HOVER HIGHLIGHT + FLY + MINING + COURTROOM CAMERA
-- ============================================================
local wasFlying = false
local lastPhaseSeen = ""
local isUndergroundLighting = false

-- Capture baseline surface (Lobby / Courtroom) Lighting & Atmosphere so we can toggle rich subterranean cave ambiance underground!
local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
local surfaceLighting = {
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	Brightness = Lighting.Brightness,
	AtmoDensity = atmo and atmo.Density or 0.3,
	AtmoColor = atmo and atmo.Color or Color3.fromRGB(199, 218, 245),
	AtmoDecay = atmo and atmo.Decay or Color3.fromRGB(106, 132, 175),
	AtmoHaze = atmo and atmo.Haze or 0,
	AtmoGlare = atmo and atmo.Glare or 0,
}

local function setUndergroundAmbiance(underground: boolean)
	if isUndergroundLighting == underground then return end
	isUndergroundLighting = underground
	local curAtmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if underground then
		Lighting.Ambient = Color3.fromRGB(52, 58, 74)
		Lighting.OutdoorAmbient = Color3.fromRGB(18, 20, 28)
		Lighting.Brightness = 0.4
		if curAtmo then
			curAtmo.Density = 0.24
			curAtmo.Color = Color3.fromRGB(16, 18, 26)
			curAtmo.Decay = Color3.fromRGB(10, 12, 18)
			curAtmo.Haze = 2.2
			curAtmo.Glare = 0
		end
	else
		Lighting.Ambient = surfaceLighting.Ambient
		Lighting.OutdoorAmbient = surfaceLighting.OutdoorAmbient
		Lighting.Brightness = surfaceLighting.Brightness
		if curAtmo then
			curAtmo.Density = surfaceLighting.AtmoDensity
			curAtmo.Color = surfaceLighting.AtmoColor
			curAtmo.Decay = surfaceLighting.AtmoDecay
			curAtmo.Haze = surfaceLighting.AtmoHaze
			curAtmo.Glare = surfaceLighting.AtmoGlare
		end
	end
end
local flightHrp: BasePart? = nil
local flightAtt: Attachment? = nil
local flightVel: LinearVelocity? = nil
local flightOri: AlignOrientation? = nil
local lastAdminPosSyncTime = 0
local lastSyncedAdminPos: Vector3? = nil

local function cleanupFlightMovers()
	if flightVel then flightVel:Destroy() flightVel = nil end
	if flightOri then flightOri:Destroy() flightOri = nil end
	if flightAtt then flightAtt:Destroy() flightAtt = nil end
	flightHrp = nil
end

local function ensureFlightMovers(hrp: BasePart): (LinearVelocity, AlignOrientation)
	if flightHrp ~= hrp or not flightAtt or not flightAtt.Parent or not flightVel or not flightVel.Parent or not flightOri or not flightOri.Parent then
		cleanupFlightMovers()
		flightHrp = hrp

		local att = Instance.new("Attachment")
		att.Name = "AdminFlightAtt"
		att.Parent = hrp
		flightAtt = att

		local lv = Instance.new("LinearVelocity")
		lv.Name = "AdminFlightVel"
		lv.Attachment0 = att
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.MaxForce = math.huge
		lv.VectorVelocity = Vector3.zero
		lv.Parent = hrp
		flightVel = lv

		local ao = Instance.new("AlignOrientation")
		ao.Name = "AdminFlightOri"
		ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.Attachment0 = att
		ao.RigidityEnabled = true
		ao.CFrame = hrp.CFrame.Rotation
		ao.Parent = hrp
		flightOri = ao
	end
	return flightVel :: LinearVelocity, flightOri :: AlignOrientation
end

RunService.RenderStepped:Connect(function(dt)
	local phase = localPlayer:GetAttribute("GamePhase")
	local role  = localPlayer:GetAttribute("GameRole")
	local vanished = localPlayer:GetAttribute("AdminVanished") == true
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	-- Snap camera nicely when entering Mining or Trial, and adapt Underground Cave Atmosphere & Zoom!
	local undergroundNow = (phase == "MINING" and hrp ~= nil and hrp.Position.Y < 5)
	setUndergroundAmbiance(undergroundNow)
	if undergroundNow then
		local desiredMaxZoom = vanished and 24 or 14
		if localPlayer.CameraMaxZoomDistance ~= desiredMaxZoom then
			localPlayer.CameraMaxZoomDistance = desiredMaxZoom
		end
		if lastPhaseSeen ~= "MINING" and hrp then
			-- Pull camera cleanly inside the procedural shaft right on round start!
			localPlayer.CameraMinZoomDistance = 8
			task.delay(0.1, function()
				localPlayer.CameraMinZoomDistance = 0.5
			end)
		end
	else
		if localPlayer.CameraMaxZoomDistance ~= 45 then
			localPlayer.CameraMaxZoomDistance = 45
		end
	end

	if phase == "TRIAL" and lastPhaseSeen ~= "TRIAL" then
		local cam = Workspace.CurrentCamera
		if cam and hrp then
			task.delay(0.12, function()
				if localPlayer:GetAttribute("GamePhase") == "TRIAL" and Workspace.CurrentCamera and hrp.Parent then
					local eyePos = hrp.Position + Vector3.new(0, 5, 11)
					Workspace.CurrentCamera.CFrame = CFrame.lookAt(eyePos, GameConfig.COURT_CENTER + Vector3.new(0, 7, -8))
				end
			end)
		end
	end
	lastPhaseSeen = phase or ""

	-- 1. Suspect Hover Highlight (Admin for Ban Hammer Smash; Digger for Report!)
	if phase == "MINING" and (role == "ADMIN" or role == "DIGGER") then
		local range = (role == "ADMIN") and (GameConfig.ADMIN_ATTACK_RANGE or 38) or 34
		local tid, tname, tmodel = findHoveredSuspect(range)
		hoveredTargetId = tid
		hoveredTargetName = tname
		hoveredModel = tmodel

		if tmodel and tid ~= "" then
			hoverHighlight.Adornee = tmodel
			hoverHighlight.FillColor = (role == "ADMIN") and Color3.fromRGB(255, 42, 52) or Color3.fromRGB(255, 165, 35)
			hoverHighlight.OutlineColor = Color3.fromRGB(255, 225, 70)
			hoverHighlight.Enabled = true
		else
			hoverHighlight.Enabled = false
			hoverHighlight.Adornee = nil
		end
	else
		hoveredTargetId = ""
		hoveredTargetName = ""
		hoveredModel = nil
		hoverHighlight.Enabled = false
		hoverHighlight.Adornee = nil
	end

	if localPlayer:GetAttribute("HoveredTargetId") ~= hoveredTargetId then
		localPlayer:SetAttribute("HoveredTargetId", hoveredTargetId)
		localPlayer:SetAttribute("HoveredTargetName", hoveredTargetName)
	end

	-- 1b. Admin Through-Wall Player Silhouettes (AlwaysOnTop ESP on all miners!)
	updateAdminPlayerESP(hoveredModel)

	-- 1c. Live Admin Position Heartbeat (keeps server ore scanning & attack checks 100% synced while walking or flying!)
	if phase == "MINING" and role == "ADMIN" and hrp then
		local now = os.clock()
		local moved = (not lastSyncedAdminPos) or ((hrp.Position - lastSyncedAdminPos).Magnitude >= 1.5)
		if (moved and (now - lastAdminPosSyncTime) >= 0.18) or ((now - lastAdminPosSyncTime) >= 0.50) then
			lastAdminPosSyncTime = now
			lastSyncedAdminPos = hrp.Position
			AdminActionRequest:FireServer("SYNC_POS", hrp.Position)
		end
	else
		lastSyncedAdminPos = nil
	end

	-- 2. Admin Vanish Smooth 3D Noclip Flight (Unanchored LinearVelocity so client-to-server physics replication stays live!)
	local shouldFly = (phase == "MINING" and role == "ADMIN" and vanished and hrp and hum)
	if shouldFly then
		wasFlying = true
		hum.PlatformStand = true
		hrp.Anchored = false

		for _, p in char:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = false
				if p.Name ~= "HumanoidRootPart" then
					p.LocalTransparencyModifier = 0.65
				end
			end
		end

		local lv, ao = ensureFlightMovers(hrp)
		local cam = Workspace.CurrentCamera
		if cam then
			local moveVec = Vector3.zero
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveVec += cam.CFrame.LookVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveVec -= cam.CFrame.LookVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveVec += cam.CFrame.RightVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveVec -= cam.CFrame.RightVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then
				moveVec += Vector3.new(0, 1, 0)
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then
				moveVec -= Vector3.new(0, 1, 0)
			end
			if moveVec.Magnitude == 0 and hum.MoveDirection.Magnitude > 0.05 then
				moveVec = hum.MoveDirection
			end

			local bs = GameConfig.BLOCK_SIZE
			local minB = GameConfig.MINE_ORIGIN + Vector3.new(5, 5, 5)
			local maxB = GameConfig.MINE_ORIGIN + Vector3.new(GameConfig.GRID_X * bs - 5, GameConfig.GRID_Y * bs - 5, GameConfig.GRID_Z * bs - 5)

			local speed = 44
			local vel = (moveVec.Magnitude > 0.01) and (moveVec.Unit * speed) or Vector3.zero
			local pos = hrp.Position

			-- Stop outward velocity at Bedrock walls so Admin glides cleanly along boundaries and never clips outside!
			local vx, vy, vz = vel.X, vel.Y, vel.Z
			if (pos.X <= minB.X and vx < 0) or (pos.X >= maxB.X and vx > 0) then vx = 0 end
			if (pos.Y <= minB.Y and vy < 0) or (pos.Y >= maxB.Y and vy > 0) then vy = 0 end
			if (pos.Z <= minB.Z and vz < 0) or (pos.Z >= maxB.Z and vz > 0) then vz = 0 end
			lv.VectorVelocity = Vector3.new(vx, vy, vz)

			if pos.X < minB.X - 0.5 or pos.X > maxB.X + 0.5
				or pos.Y < minB.Y - 0.5 or pos.Y > maxB.Y + 0.5
				or pos.Z < minB.Z - 0.5 or pos.Z > maxB.Z + 0.5 then
				local clamped = Vector3.new(
					math.clamp(pos.X, minB.X, maxB.X),
					math.clamp(pos.Y, minB.Y, maxB.Y),
					math.clamp(pos.Z, minB.Z, maxB.Z)
				)
				hrp.CFrame = CFrame.new(clamped) * hrp.CFrame.Rotation
			end

			local flatLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			if flatLook.Magnitude > 0.05 then
				ao.CFrame = CFrame.lookAt(Vector3.zero, flatLook)
			end
		else
			lv.VectorVelocity = Vector3.zero
		end
	elseif wasFlying then
		wasFlying = false
		cleanupFlightMovers()
		if hum then hum.PlatformStand = false end
		if hrp and phase ~= "TRIAL" then
			hrp.Anchored = false
			hrp.CanCollide = true
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
		if char then
			for _, p in char:GetDescendants() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 0
				end
			end
		end
	end

	-- 3. Mining Block Highlight & Hold-to-Mine
	local canMine = (phase == "MINING" and (role == "CHEATER" or role == "DIGGER") and hrp)
	if canMine then
		local target = getAimedMineBlock()
		if target then
			local maxRange = (localPlayer:GetAttribute("CheatSpeedReach") == true)
				and GameConfig.REACH_MINING_RANGE or GameConfig.BASE_MINING_RANGE
			local inRange = (hrp.Position - target.Position).Magnitude <= maxRange
			selBox.Adornee = target
			selBox.Color3 = inRange and Color3.fromRGB(65, 235, 255) or Color3.fromRGB(255, 70, 75)
			selBox.SurfaceColor3 = selBox.Color3

			if isMiningHeld and inRange then
				local now = os.clock()
				local interval = (localPlayer:GetAttribute("CheatFastMine") == true) and 0.11 or 0.25
				if (now - lastSendTime) >= interval then
					lastSendTime = now
					local gx = target:GetAttribute("GX")
					local gy = target:GetAttribute("GY")
					local gz = target:GetAttribute("GZ")
					if gx and gy and gz then
						MineBlockRequest:FireServer(gx, gy, gz)
					end
				end
			end
		else
			selBox.Adornee = nil
		end
	else
		selBox.Adornee = nil
	end
end)

