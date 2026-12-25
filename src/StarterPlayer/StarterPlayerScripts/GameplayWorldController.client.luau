-- Client World Controller: Fixed All-Resource X-Ray Highlights, Admin Hover Highlight & Ban Smash Animation, Mining & Flight
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))
local AudioHelper = require(ReplicatedStorage.Modules:WaitForChild("AudioHelper"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local MineBlockRequest   = Remotes:WaitForChild("MineBlockRequest")
local BlockMineFeedback  = Remotes:WaitForChild("BlockMineFeedback")
local XRaySync           = Remotes:WaitForChild("XRaySync")
local AdminActionRequest = Remotes:WaitForChild("AdminActionRequest")
local AdminAttackEffect  = Remotes:WaitForChild("AdminAttackEffect")
local AdminTelemetrySync = Remotes:WaitForChild("AdminTelemetrySync")
local EmoteBroadcast     = Remotes:WaitForChild("EmoteBroadcast")
local ProfileSyncRemote  = Remotes:FindFirstChild("ProfileSync")
local GameStateRemote    = Remotes:FindFirstChild("GameStateUpdate")

local mineFolder = Workspace:WaitForChild("VoxelMine")
local botsFolder = Workspace:WaitForChild("BotMiners")

-- Dedicated client-only visual folders (Opaque parts + Model Highlight added AFTER parts for 100% reliable AlwaysOnTop!)
local xrayFolder = Instance.new("Folder")
xrayFolder.Name = "ClientXRayESP"
xrayFolder.Parent = Workspace

local adminVisualsFolder = Instance.new("Folder")
adminVisualsFolder.Name = "ClientAdminVisuals"
adminVisualsFolder.Parent = Workspace

local mineVfxFolder = Instance.new("Folder")
mineVfxFolder.Name = "ClientMineVFX"
mineVfxFolder.Parent = Workspace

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
local swingPendingClick = false
local lastSendTime = 0
local lastLocalImpactKey = ""
local lastLocalImpactTime = 0
local hoveredTargetId = ""
local hoveredTargetName = ""
local hoveredModel: Model? = nil

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if localPlayer:GetAttribute("CutsceneActive") == true then return end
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
			swingPendingClick = true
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
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch
		or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		local vp = cam.ViewportSize
		local r = cam:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
		return r.Origin, r.Direction
	else
		local loc = UserInputService:GetMouseLocation()
		local r = cam:ViewportPointToRay(loc.X, loc.Y)
		return r.Origin, r.Direction
	end
end

local function getAimedMineBlock(): (BasePart?, Vector3?, Vector3?)
	local origin, dir = getAimRay()
	if not origin or not dir then return nil, nil, nil end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {mineFolder}

	local result = Workspace:Raycast(origin, dir * 60, params)
	if result and result.Instance and result.Instance:IsA("BasePart") then
		if result.Instance:GetAttribute("GX") then
			return result.Instance, result.Position, result.Normal
		elseif result.Instance.Parent and result.Instance.Parent:IsA("BasePart") and result.Instance.Parent:GetAttribute("GX") then
			return result.Instance.Parent, result.Position, result.Normal
		end
	end
	return nil, nil, nil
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

-- Floating +Ore / +Coins Popup with Spring Pop & Smooth Tween Float
local function spawnCoinPopup(worldPos: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = worldPos + Vector3.new(0, 1.1, 0)
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(156, 36)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.AnchorPoint = Vector2.new(0.5, 0.5)
	lbl.Position = UDim2.fromScale(0.5, 0.5)
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Color3.fromRGB(10, 10, 14)
	lbl.TextStrokeTransparency = 0.05
	lbl.Font = Enum.Font.Arcade
	lbl.TextScaled = true
	lbl.Parent = bb

	local sc = Instance.new("UIScale")
	sc.Scale = 0.52
	sc.Parent = lbl
	TweenService:Create(sc, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()

	TweenService:Create(anchor, TweenInfo.new(0.82, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Position = worldPos + Vector3.new(0, 3.6, 0),
	}):Play()
	task.delay(0.38, function()
		if lbl.Parent then
			TweenService:Create(lbl, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			}):Play()
		end
	end)
	Debris:AddItem(anchor, 0.9)
end

-- ============================================================
-- WEIGHTY PICKAXE IMPACT ANIMATION + HIT CHIPS/SPARKS + BLOCK SHATTER/DUST + 2s EVAPORATION
-- ============================================================
local toolBaseGrips: {[Tool]: CFrame} = {}
local toolSwingSeq: {[Tool]: number} = {}
local blockShakeSeq: {[BasePart]: number} = {}
local blockCrackCache: {[BasePart]: {folder: Folder, segs: {{core: Frame, shadow: Frame, p0: number, p1: number, x1: number, y1: number, dx: number, dy: number, len: number, baseW: number, curFrac: number}}, chips: {{frame: Frame, p0: number, p1: number, maxSize: number, curFrac: number}}, tints: {Frame}, lastProgress: number}} = {}

local CRACK_CANVAS = 128
local CRACK_FACES = {
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
	Enum.NormalId.Top,
	Enum.NormalId.Bottom,
}

-- Multi-stage jagged rock-fissure polylines in [0..1]x[0..1] face UV space
-- Short crooked kinks that taper toward the outer edges and fuse seamlessly without joint seams
-- {x1, y1, x2, y2, baseWidthPx, startProgress, endProgress}
local CRACK_SEGMENTS = {
	-- Stage 1 (0.02..0.28): Jagged central impact star
	{0.50, 0.50, 0.42, 0.43, 3.4, 0.02, 0.17},
	{0.42, 0.43, 0.34, 0.46, 3.0, 0.11, 0.26},
	{0.50, 0.50, 0.59, 0.44, 3.3, 0.02, 0.17},
	{0.59, 0.44, 0.67, 0.48, 2.9, 0.12, 0.27},
	{0.50, 0.50, 0.55, 0.60, 3.4, 0.04, 0.19},
	{0.55, 0.60, 0.49, 0.68, 2.9, 0.14, 0.29},
	{0.50, 0.50, 0.44, 0.57, 3.1, 0.05, 0.21},
	{0.50, 0.50, 0.49, 0.37, 2.9, 0.07, 0.24},

	-- Stage 2 (0.20..0.54): Crooked outward branches spreading across inner 70% of the block
	{0.34, 0.46, 0.24, 0.36, 2.7, 0.22, 0.40},
	{0.24, 0.36, 0.17, 0.40, 2.3, 0.35, 0.51},
	{0.67, 0.48, 0.77, 0.37, 2.7, 0.23, 0.41},
	{0.77, 0.37, 0.85, 0.41, 2.3, 0.36, 0.52},
	{0.49, 0.68, 0.61, 0.76, 2.7, 0.25, 0.43},
	{0.61, 0.76, 0.58, 0.85, 2.3, 0.38, 0.54},
	{0.44, 0.57, 0.31, 0.66, 2.6, 0.24, 0.42},
	{0.31, 0.66, 0.26, 0.77, 2.3, 0.37, 0.53},
	{0.49, 0.37, 0.57, 0.26, 2.6, 0.26, 0.44},
	{0.57, 0.26, 0.51, 0.16, 2.2, 0.39, 0.55},
	-- Secondary forks off main kinks
	{0.42, 0.43, 0.35, 0.27, 2.2, 0.29, 0.48},
	{0.59, 0.44, 0.69, 0.29, 2.2, 0.30, 0.49},
	{0.55, 0.60, 0.70, 0.63, 2.3, 0.31, 0.50},
	{0.34, 0.46, 0.23, 0.55, 2.1, 0.33, 0.52},

	-- Stage 3 (0.45..0.78): Fissures reach all 4 edges & corners
	{0.17, 0.40, 0.02, 0.29, 2.1, 0.46, 0.66},
	{0.24, 0.36, 0.11, 0.14, 2.0, 0.48, 0.68},
	{0.11, 0.14, 0.03, 0.03, 1.7, 0.61, 0.76},
	{0.85, 0.41, 0.99, 0.31, 2.1, 0.47, 0.67},
	{0.77, 0.37, 0.89, 0.17, 2.0, 0.49, 0.69},
	{0.89, 0.17, 0.97, 0.04, 1.7, 0.62, 0.77},
	{0.58, 0.85, 0.69, 0.98, 2.0, 0.50, 0.70},
	{0.61, 0.76, 0.81, 0.84, 2.1, 0.48, 0.68},
	{0.81, 0.84, 0.95, 0.96, 1.8, 0.62, 0.77},
	{0.26, 0.77, 0.12, 0.86, 2.0, 0.49, 0.69},
	{0.12, 0.86, 0.02, 0.96, 1.7, 0.62, 0.77},
	{0.26, 0.77, 0.37, 0.97, 1.9, 0.53, 0.74},
	{0.51, 0.16, 0.43, 0.01, 2.0, 0.51, 0.71},
	{0.35, 0.27, 0.27, 0.03, 1.8, 0.54, 0.74},
	{0.69, 0.29, 0.78, 0.04, 1.8, 0.55, 0.75},
	{0.70, 0.63, 0.86, 0.69, 2.0, 0.52, 0.72},
	{0.86, 0.69, 0.99, 0.62, 1.7, 0.64, 0.79},
	{0.23, 0.55, 0.02, 0.62, 1.9, 0.54, 0.75},

	-- Stage 4 (0.68..0.95): Fine hairline spiderweb cross-fractures covering the entire block
	{0.35, 0.27, 0.51, 0.16, 1.6, 0.68, 0.85},
	{0.57, 0.26, 0.69, 0.29, 1.6, 0.69, 0.86},
	{0.67, 0.48, 0.70, 0.63, 1.7, 0.70, 0.87},
	{0.44, 0.57, 0.49, 0.68, 1.7, 0.71, 0.87},
	{0.31, 0.66, 0.23, 0.55, 1.6, 0.72, 0.88},
	{0.70, 0.63, 0.81, 0.84, 1.6, 0.74, 0.90},
	{0.17, 0.40, 0.23, 0.55, 1.5, 0.75, 0.91},
	{0.85, 0.41, 0.86, 0.69, 1.5, 0.76, 0.92},
	{0.11, 0.14, 0.27, 0.03, 1.5, 0.78, 0.93},
	{0.89, 0.17, 0.78, 0.04, 1.5, 0.79, 0.94},
	{0.12, 0.86, 0.02, 0.62, 1.5, 0.80, 0.95},
	{0.81, 0.84, 0.99, 0.62, 1.5, 0.80, 0.95},
}

-- Small jagged rock-pit splinters at main impact center & major crack junctions
local CRACK_CHIPS = {
	{0.50, 0.50, 10, 0.12, 0.68, 19},
	{0.42, 0.43,  7, 0.38, 0.84, -24},
	{0.59, 0.44,  7, 0.40, 0.86, 31},
	{0.55, 0.60,  8, 0.44, 0.88, -17},
	{0.24, 0.36,  6, 0.60, 0.94, 42},
	{0.61, 0.76,  6, 0.62, 0.95, -35},
}

local function transformCrackUV(u: number, v: number, variant: number): (number, number)
	local rot = variant % 4
	local flip = math.floor(variant / 4) % 2 == 1
	local x = flip and (1 - u) or u
	local y = v
	if rot == 1 then
		return 1 - y, x
	elseif rot == 2 then
		return 1 - x, 1 - y
	elseif rot == 3 then
		return y, 1 - x
	end
	return x, y
end

local function clearBlockCracks(block: BasePart?)
	if not block then return end
	local state = blockCrackCache[block]
	if state then
		if state.folder and state.folder.Parent then
			state.folder:Destroy()
		end
		blockCrackCache[block] = nil
	else
		local existing = block:FindFirstChild("BlockCrackOverlay")
		if existing then
			existing:Destroy()
		end
	end
end

local function getOrCreateBlockCracks(block: BasePart, gx: number, gy: number, gz: number, displayType: string?)
	local existing = blockCrackCache[block]
	if existing and existing.folder and existing.folder.Parent == block then
		return existing
	end

	local old = block:FindFirstChild("BlockCrackOverlay")
	if old then old:Destroy() end

	local def = displayType and GameConfig.BLOCKS[displayType]
	local baseCol = (def and def.Color) or block.Color
	local lum = baseCol.R * 0.299 + baseCol.G * 0.587 + baseCol.B * 0.114
	-- Soft translucent stone fracture color (~50% lower opacity, blended with block tone instead of harsh solid black!)
	local coreCol = lum < 0.30 and Color3.fromRGB(22, 24, 30) or baseCol:Lerp(Color3.fromRGB(28, 30, 38), 0.62)
	local shadowCol = lum < 0.30 and Color3.fromRGB(155, 165, 185) or baseCol:Lerp(Color3.fromRGB(40, 44, 52), 0.45)
	local shadowBaseTrans = lum < 0.30 and 0.90 or 0.86

	local folder = Instance.new("Folder")
	folder.Name = "BlockCrackOverlay"
	folder.Parent = block

	local segs = {}
	local chips = {}
	local tints = {}
	local blockSeed = math.abs(gx * 13 + gy * 29 + gz * 47)

	for faceIdx, normalId in ipairs(CRACK_FACES) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "CrackFace_" .. normalId.Name
		sg.Adornee = block
		sg.Face = normalId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = CRACK_CANVAS / GameConfig.BLOCK_SIZE
		sg.ZOffset = 0.08
		sg.LightInfluence = 0.75
		sg.AlwaysOnTop = false
		sg.Active = false
		sg.ClipsDescendants = true
		sg.ResetOnSpawn = false
		sg.Parent = folder

		local tint = Instance.new("Frame")
		tint.Name = "StressTint"
		tint.Size = UDim2.fromScale(1, 1)
		tint.BackgroundColor3 = Color3.fromRGB(10, 11, 14)
		tint.BackgroundTransparency = 1
		tint.BorderSizePixel = 0
		tint.ZIndex = 1
		tint.Parent = sg
		table.insert(tints, tint)

		local variant = (blockSeed + faceIdx * 3) % 8

		for _, s in ipairs(CRACK_SEGMENTS) do
			local x1, y1 = transformCrackUV(s[1], s[2], variant)
			local x2, y2 = transformCrackUV(s[3], s[4], variant)
			local px1, py1 = x1 * CRACK_CANVAS, y1 * CRACK_CANVAS
			local dx, dy = (x2 - x1) * CRACK_CANVAS, (y2 - y1) * CRACK_CANVAS
			local len = math.sqrt(dx * dx + dy * dy)
			local angleDeg = math.deg(math.atan2(dy, dx))

			-- Soft outer fissure bevel/shadow behind the core (ZIndex 2, zero seams at joints!)
			local shadowFrame = Instance.new("Frame")
			shadowFrame.AnchorPoint = Vector2.new(0.5, 0.5)
			shadowFrame.Position = UDim2.fromOffset(px1, py1)
			shadowFrame.Size = UDim2.fromOffset(0, s[5] + 2.2)
			shadowFrame.Rotation = angleDeg
			shadowFrame.BackgroundColor3 = shadowCol
			shadowFrame.BackgroundTransparency = shadowBaseTrans
			shadowFrame.BorderSizePixel = 0
			shadowFrame.Visible = false
			shadowFrame.ZIndex = 2
			shadowFrame.Parent = sg

			-- Soft inner crack core (ZIndex 3, ~50% reduced opacity)
			local coreFrame = Instance.new("Frame")
			coreFrame.AnchorPoint = Vector2.new(0.5, 0.5)
			coreFrame.Position = UDim2.fromOffset(px1, py1)
			coreFrame.Size = UDim2.fromOffset(0, s[5])
			coreFrame.Rotation = angleDeg
			coreFrame.BackgroundColor3 = coreCol
			coreFrame.BackgroundTransparency = 0.64
			coreFrame.BorderSizePixel = 0
			coreFrame.Visible = false
			coreFrame.ZIndex = 3
			coreFrame.Parent = sg

			table.insert(segs, {
				core = coreFrame,
				shadow = shadowFrame,
				p0 = s[6],
				p1 = s[7],
				x1 = px1,
				y1 = py1,
				dx = dx,
				dy = dy,
				len = len,
				baseW = s[5],
				curFrac = 0,
			})
		end

		for _, c in ipairs(CRACK_CHIPS) do
			local cx, cy = transformCrackUV(c[1], c[2], variant)
			local chipFrame = Instance.new("Frame")
			chipFrame.AnchorPoint = Vector2.new(0.5, 0.5)
			chipFrame.Position = UDim2.fromOffset(cx * CRACK_CANVAS, cy * CRACK_CANVAS)
			chipFrame.Size = UDim2.fromOffset(0, 0)
			chipFrame.Rotation = c[6] + (variant * 25)
			chipFrame.BackgroundColor3 = coreCol
			chipFrame.BackgroundTransparency = 0.64
			chipFrame.BorderSizePixel = 0
			chipFrame.Visible = false
			chipFrame.ZIndex = 4
			chipFrame.Parent = sg

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 2)
			corner.Parent = chipFrame

			table.insert(chips, {
				frame = chipFrame,
				p0 = c[4],
				p1 = c[5],
				maxSize = c[3],
				curFrac = 0,
			})
		end
	end

	local state = {
		folder = folder,
		segs = segs,
		chips = chips,
		tints = tints,
		lastProgress = 0,
	}
	blockCrackCache[block] = state

	block.Destroying:Connect(function()
		blockCrackCache[block] = nil
	end)

	return state
end

local function updateBlockCrackProgress(gx: number, gy: number, gz: number, hp: number, maxHp: number, broke: boolean, displayType: string?)
	local blockName = string.format("Block_%d_%d_%d", gx, gy, gz)
	local block = mineFolder:FindFirstChild(blockName)
	if not block or not block:IsA("BasePart") then return end

	if broke or (hp and hp <= 0) or (localPlayer:GetAttribute("SettingBlockCracks") == false) then
		clearBlockCracks(block)
		return
	end
	if not maxHp or maxHp <= 0 or not hp then return end

	local progress = math.clamp(1 - (hp / maxHp), 0.08, 0.99)
	local state = getOrCreateBlockCracks(block, gx, gy, gz, displayType)
	state.lastProgress = progress

	-- Smoothly animate crack propagation across all 6 faces (soft ~50% reduced opacity so cracks blend naturally on rock!)
	local animInfo = TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local thickBoost = 1 + progress * 0.22

	local targetTintTrans = 1 - (progress * progress * 0.07)
	for _, tint in ipairs(state.tints) do
		if tint.Parent then
			TweenService:Create(tint, animInfo, {BackgroundTransparency = targetTintTrans}):Play()
		end
	end

	local coreTrans = math.clamp(0.68 - progress * 0.18, 0.50, 0.68)

	for _, seg in ipairs(state.segs) do
		local frac = math.clamp((progress - seg.p0) / math.max(0.01, seg.p1 - seg.p0), 0, 1)
		if frac > 0.01 then
			local core = seg.core
			local shadow = seg.shadow
			if core.Parent then
				local targetW = seg.baseW * (0.76 + 0.24 * frac) * thickBoost
				-- +1.6px overlap at joints so crooked segments fuse seamlessly without tiny corner gaps
				local targetLen = seg.len * frac + 1.6
				local midX = seg.x1 + seg.dx * (frac * 0.5)
				local midY = seg.y1 + seg.dy * (frac * 0.5)
				local posUDim = UDim2.fromOffset(midX, midY)

				if not core.Visible then
					core.Visible = true
					core.Position = UDim2.fromOffset(seg.x1, seg.y1)
					core.Size = UDim2.fromOffset(0, targetW * 0.65)
					shadow.Visible = true
					shadow.Position = UDim2.fromOffset(seg.x1, seg.y1)
					shadow.Size = UDim2.fromOffset(0, targetW + 2.0)
				end
				if math.abs(frac - seg.curFrac) > 0.01 or progress > 0.2 then
					seg.curFrac = frac
					TweenService:Create(core, animInfo, {
						Position = posUDim,
						Size = UDim2.fromOffset(targetLen, targetW),
						BackgroundTransparency = coreTrans,
					}):Play()
					TweenService:Create(shadow, animInfo, {
						Position = posUDim,
						Size = UDim2.fromOffset(targetLen + 1.6, targetW + 2.2),
					}):Play()
				end
			end
		end
	end

	for _, chip in ipairs(state.chips) do
		local frac = math.clamp((progress - chip.p0) / math.max(0.01, chip.p1 - chip.p0), 0, 1)
		if frac > 0.01 then
			local f = chip.frame
			if f.Parent then
				if not f.Visible then
					f.Visible = true
					f.Size = UDim2.fromOffset(0, 0)
				end
				if math.abs(frac - chip.curFrac) > 0.01 then
					chip.curFrac = frac
					local sz = chip.maxSize * frac
					TweenService:Create(f, animInfo, {
						Size = UDim2.fromOffset(sz, sz * 0.72),
						BackgroundTransparency = coreTrans,
					}):Play()
				end
			end
		end
	end
end
local cameraShakeAmp = 0
local cameraShakeElapsed = 1
local cameraShakeDuration = 0.11

local function triggerMineCameraPunch(strength: number)
	if localPlayer:GetAttribute("SettingCameraShake") == false then return end
	-- Uses Humanoid.CameraOffset (pure temporary shake, NEVER rotates or shifts Workspace.CurrentCamera!)
	cameraShakeAmp = math.clamp(0.15 * strength, 0.08, 0.26)
	cameraShakeElapsed = 0
end

local function scheduleEvaporatePart(part: BasePart, totalLifetime: number?)
	local life = totalLifetime or 2.0
	local holdTime = life * 0.48
	local fadeTime = life - holdTime
	Debris:AddItem(part, life + 0.35)

	task.delay(holdTime, function()
		if not part or not part.Parent then return end
		part.Anchored = true
		part.CanCollide = false
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero

		local drift = Vector3.new((math.random() - 0.5) * 0.5, 0.72 + math.random() * 0.45, (math.random() - 0.5) * 0.5)
		local targetCF = part.CFrame + drift
		local targetSize = part.Size * 0.22

		local tw = TweenService:Create(
			part,
			TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{
				Transparency = 1,
				Size = targetSize,
				CFrame = targetCF,
			}
		)
		tw.Completed:Connect(function()
			if part and part.Parent then
				part:Destroy()
			end
		end)
		tw:Play()
	end)
end

local function pulseStruckBlock(gx: number, gy: number, gz: number, hitNormal: Vector3)
	local blockName = string.format("Block_%d_%d_%d", gx, gy, gz)
	local block = mineFolder:FindFirstChild(blockName)
	if not block or not block:IsA("BasePart") then return end

	local basePos = GameConfig.GridToWorld(gx, gy, gz)
	local seq = (blockShakeSeq[block] or 0) + 1
	blockShakeSeq[block] = seq

	local pushDir = (hitNormal.Magnitude > 0.1) and (-hitNormal.Unit) or Vector3.new(0, -1, 0)
	local jitter = Vector3.new((math.random() - 0.5) * 0.06, (math.random() - 0.5) * 0.06, (math.random() - 0.5) * 0.06)
	local baseCF = CFrame.new(basePos) * block.CFrame.Rotation
	local detailRel: {{part: BasePart, rel: CFrame}} = {}
	for _, ch in block:GetChildren() do
		if ch:IsA("BasePart") then
			table.insert(detailRel, {part = ch, rel = block.CFrame:ToObjectSpace(ch.CFrame)})
		end
	end

	local function applyCF(cf: CFrame)
		block.CFrame = cf
		for _, d in ipairs(detailRel) do
			if d.part.Parent == block then
				d.part.CFrame = cf * d.rel
			end
		end
	end

	task.spawn(function()
		if block.Parent and blockShakeSeq[block] == seq then
			applyCF(CFrame.new(basePos + pushDir * 0.12 + jitter) * baseCF.Rotation)
		end
		task.wait(0.035)
		if block.Parent and blockShakeSeq[block] == seq then
			applyCF(CFrame.new(basePos - pushDir * 0.04) * baseCF.Rotation)
		end
		task.wait(0.03)
		if block.Parent and blockShakeSeq[block] == seq then
			applyCF(baseCF)
		end
	end)
end

local function playPickaxeSwing(minerPlayer: Player?, fastMode: boolean, broke: boolean)
	if not minerPlayer or not minerPlayer.Character then return end

	local pickTool: Tool? = nil
	for _, child in minerPlayer.Character:GetChildren() do
		if child:IsA("Tool") then
			pickTool = child
			break
		end
	end
	if not pickTool then return end

	if not toolBaseGrips[pickTool] then
		toolBaseGrips[pickTool] = pickTool.Grip
		pickTool.Destroying:Connect(function()
			toolBaseGrips[pickTool] = nil
			toolSwingSeq[pickTool] = nil
		end)
	end

	local origGrip = toolBaseGrips[pickTool]
	local seq = (toolSwingSeq[pickTool] or 0) + 1
	toolSwingSeq[pickTool] = seq

	local speedScale = fastMode and 0.48 or 1.0
	local windupPose = origGrip * CFrame.new(0, 0.30, 0.28) * CFrame.Angles(math.rad(48), math.rad(-4), math.rad(-14))
	local impactPose = origGrip * CFrame.new(0, -0.34, -0.84) * CFrame.Angles(math.rad(-96), math.rad(8), math.rad(16))
	local bouncePose = origGrip * CFrame.new(0, -0.18, -0.58) * CFrame.Angles(math.rad(-74), math.rad(4), math.rad(10))

	task.spawn(function()
		local windSteps = fastMode and 2 or 3
		for i = 1, windSteps do
			if not pickTool or not pickTool.Parent or toolSwingSeq[pickTool] ~= seq then return end
			local t = i / windSteps
			pickTool.Grip = origGrip:Lerp(windupPose, 1 - (1 - t) * (1 - t))
			task.wait(0.014 * speedScale)
		end

		local strikeSteps = fastMode and 2 or 3
		for i = 1, strikeSteps do
			if not pickTool or not pickTool.Parent or toolSwingSeq[pickTool] ~= seq then return end
			local t = i / strikeSteps
			pickTool.Grip = windupPose:Lerp(impactPose, t * t)
			task.wait(0.012 * speedScale)
		end

		if not pickTool or not pickTool.Parent or toolSwingSeq[pickTool] ~= seq then return end
		pickTool.Grip = impactPose
		if minerPlayer == localPlayer then
			triggerMineCameraPunch(broke and 1.35 or 0.85)
		end
		task.wait(fastMode and 0.014 or 0.032)

		if not pickTool or not pickTool.Parent or toolSwingSeq[pickTool] ~= seq then return end
		pickTool.Grip = bouncePose
		task.wait(fastMode and 0.016 or 0.032)

		local recSteps = fastMode and 3 or 5
		for i = 1, recSteps do
			if not pickTool or not pickTool.Parent or toolSwingSeq[pickTool] ~= seq then return end
			local t = i / recSteps
			local ease = 1 - (1 - t) * (1 - t)
			pickTool.Grip = bouncePose:Lerp(origGrip, ease)
			task.wait(0.016 * speedScale)
		end

		if pickTool and pickTool.Parent and toolSwingSeq[pickTool] == seq then
			pickTool.Grip = origGrip
		end
	end)
end

local function spawnHitChipAndSparkVFX(hitPos: Vector3, hitNormal: Vector3, displayType: string)
	local def = GameConfig.BLOCKS[displayType]
	local baseCol = (def and def.Color) or Color3.fromRGB(128, 132, 140)
	local fleckCol = (def and def.FleckColor) or baseCol
	local mat = (def and def.Material) or Enum.Material.Slate
	local isOre = def and def.IsOre == true
	local isRare = def and def.IsRare == true
	local norm = (hitNormal.Magnitude > 0.1) and hitNormal.Unit or Vector3.new(0, 1, 0)
	local spawnOrigin = hitPos + norm * 0.18

	local lowVfx = (localPlayer:GetAttribute("SettingLowParticles") == true)
	local chipCount = lowVfx and (isOre and 3 or 2) or (isOre and 9 or 7)
	for i = 1, chipCount do
		local chip = Instance.new("Part")
		chip.Name = "HitChip"
		chip.Size = Vector3.new(0.20 + math.random() * 0.24, 0.18 + math.random() * 0.24, 0.20 + math.random() * 0.24)
		local useFleck = isOre and (i % 2 == 0)
		chip.Color = useFleck and fleckCol or baseCol
		chip.Material = (useFleck and isRare) and Enum.Material.Neon or mat
		chip.TopSurface = Enum.SurfaceType.Smooth
		chip.BottomSurface = Enum.SurfaceType.Smooth
		chip.CanCollide = true
		chip.CanQuery = false
		chip.CanTouch = false
		chip.Massless = true
		chip.CastShadow = false
		chip.CFrame = CFrame.new(
			spawnOrigin + Vector3.new((math.random() - 0.5) * 0.65, (math.random() - 0.5) * 0.65, (math.random() - 0.5) * 0.65)
		) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)

		local spread = Vector3.new((math.random() - 0.5) * 1.1, 0.35 + math.random() * 0.75, (math.random() - 0.5) * 1.1)
		local launchDir = (norm + spread * 0.85).Unit
		chip.AssemblyLinearVelocity = launchDir * (6.5 + math.random() * 7.5)
		chip.AssemblyAngularVelocity = Vector3.new(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
		chip.Parent = mineVfxFolder
		scheduleEvaporatePart(chip, 2.0)
	end

	local emitterPart = Instance.new("Part")
	emitterPart.Name = "HitSparkEmitter"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(0.2, 0.2, 0.2)
	emitterPart.CFrame = CFrame.lookAt(spawnOrigin, spawnOrigin + norm)
	emitterPart.Parent = mineVfxFolder
	Debris:AddItem(emitterPart, 2.3)

	local sparkColor = isRare and ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 225)),
		ColorSequenceKeypoint.new(0.45, fleckCol),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 165, 55)),
	}) or ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 205)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 190, 70)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 95, 25)),
	})

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "ImpactSparks"
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Color = sparkColor
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.20),
		NumberSequenceKeypoint.new(0.5, 0.11),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.65, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.Lifetime = NumberRange.new(0.25, 0.55)
	sparks.Speed = NumberRange.new(10, 22)
	sparks.SpreadAngle = Vector2.new(68, 68)
	sparks.Acceleration = Vector3.new(0, -34, 0)
	sparks.Drag = 1.8
	sparks.Rate = 0
	sparks.Parent = emitterPart
	sparks:Emit(lowVfx and 5 or 14)

	local dustCol = baseCol:Lerp(Color3.fromRGB(210, 206, 198), 0.45)
	local hitDust = Instance.new("ParticleEmitter")
	hitDust.Name = "ImpactDust"
	hitDust.EmissionDirection = Enum.NormalId.Front
	hitDust.Color = ColorSequence.new(dustCol)
	hitDust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 1.35),
		NumberSequenceKeypoint.new(1, 1.95),
	})
	hitDust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.55, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	hitDust.Lifetime = NumberRange.new(1.1, 1.95)
	hitDust.Speed = NumberRange.new(2, 5.5)
	hitDust.SpreadAngle = Vector2.new(60, 60)
	hitDust.Acceleration = Vector3.new(0, 1.1, 0)
	hitDust.Drag = 3.2
	hitDust.RotSpeed = NumberRange.new(-45, 45)
	hitDust.Rate = 0
	hitDust.Parent = emitterPart
	hitDust:Emit(lowVfx and 2 or 7)

	for _ = 1, (lowVfx and 1 or 3) do
		local sp = Instance.new("Part")
		sp.Name = "HitSparkChip"
		sp.Size = Vector3.new(0.10, 0.10, 0.30)
		sp.Color = isRare and fleckCol or Color3.fromRGB(255, 212, 92)
		sp.Material = Enum.Material.Neon
		sp.CanCollide = true
		sp.CanQuery = false
		sp.CanTouch = false
		sp.Massless = true
		sp.CastShadow = false
		sp.CFrame = CFrame.new(spawnOrigin)
		local dir = (norm + Vector3.new((math.random() - 0.5) * 1.4, 0.25 + math.random() * 0.8, (math.random() - 0.5) * 1.4)).Unit
		sp.AssemblyLinearVelocity = dir * (12 + math.random() * 10)
		sp.AssemblyAngularVelocity = Vector3.new(math.random(-22, 22), math.random(-22, 22), math.random(-22, 22))
		sp.Parent = mineVfxFolder
		scheduleEvaporatePart(sp, 0.65)
	end
end

local function spawnBlockBreakVFX(worldPos: Vector3, displayType: string)
	local def = GameConfig.BLOCKS[displayType]
	local baseCol = (def and def.Color) or Color3.fromRGB(128, 132, 140)
	local fleckCol = (def and def.FleckColor) or baseCol
	local mat = (def and def.Material) or Enum.Material.Slate
	local isOre = def and def.IsOre == true
	local isRare = def and def.IsRare == true

	local offsets = {
		Vector3.new(-0.95, -0.95, -0.95), Vector3.new( 0.95, -0.95, -0.95),
		Vector3.new(-0.95,  0.95, -0.95), Vector3.new( 0.95,  0.95, -0.95),
		Vector3.new(-0.95, -0.95,  0.95), Vector3.new( 0.95, -0.95,  0.95),
		Vector3.new(-0.95,  0.95,  0.95), Vector3.new( 0.95,  0.95,  0.95),
		Vector3.new( 0.0,   0.45,  0.0),  Vector3.new( 0.0,  -0.55,  0.0),
		Vector3.new( 0.65,  0.0,  -0.45), Vector3.new(-0.65,  0.0,   0.45),
		Vector3.new(-0.45,  0.35, -0.55), Vector3.new( 0.45, -0.35,  0.55),
	}

	local lowVfx = (localPlayer:GetAttribute("SettingLowParticles") == true)
	for i, off in ipairs(offsets) do
		if lowVfx and (i % 2 == 0) then continue end
		local chunk = Instance.new("Part")
		chunk.Name = "BrokenBlockChunk"
		local big = (i <= 8)
		local sz = big and (0.68 + math.random() * 0.44) or (0.34 + math.random() * 0.28)
		chunk.Size = Vector3.new(
			sz * (0.85 + math.random() * 0.3),
			sz * (0.80 + math.random() * 0.35),
			sz * (0.85 + math.random() * 0.3)
		)
		local useFleck = isOre and (i % 2 == 1)
		chunk.Color = useFleck and fleckCol or baseCol
		chunk.Material = (useFleck and isRare) and Enum.Material.Neon or mat
		chunk.TopSurface = Enum.SurfaceType.Smooth
		chunk.BottomSurface = Enum.SurfaceType.Smooth
		chunk.CanCollide = true
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.Massless = true
		chunk.CastShadow = false

		local jitter = Vector3.new((math.random() - 0.5) * 0.5, (math.random() - 0.5) * 0.5, (math.random() - 0.5) * 0.5)
		local spawnPos = worldPos + off + jitter
		chunk.CFrame = CFrame.new(spawnPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)

		local outward = (off.Magnitude > 0.1) and off.Unit or Vector3.new(math.random() - 0.5, 0.5, math.random() - 0.5).Unit
		chunk.AssemblyLinearVelocity = outward * (4.5 + math.random() * 7.5) + Vector3.new(0, 3.5 + math.random() * 6.5, 0)
		chunk.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12))
		chunk.Parent = mineVfxFolder
		scheduleEvaporatePart(chunk, 2.0)
	end

	local emitterPart = Instance.new("Part")
	emitterPart.Name = "BreakDustEmitter"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(2.4, 2.4, 2.4)
	emitterPart.Position = worldPos
	emitterPart.Parent = mineVfxFolder
	Debris:AddItem(emitterPart, 2.35)

	local dustCol = baseCol:Lerp(Color3.fromRGB(206, 202, 194), 0.48)
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "BreakDustCloud"
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.Color = ColorSequence.new(dustCol)
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.45, 2.6),
		NumberSequenceKeypoint.new(1, 3.6),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.36),
		NumberSequenceKeypoint.new(0.55, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(1.6, 2.05)
	dust.Speed = NumberRange.new(1.5, 5.5)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Acceleration = Vector3.new(0, 1.5, 0)
	dust.Drag = 3.4
	dust.RotSpeed = NumberRange.new(-35, 35)
	dust.Rotation = NumberRange.new(0, 360)
	dust.Rate = 0
	dust.Parent = emitterPart
	dust:Emit(16)

	local vapor = Instance.new("ParticleEmitter")
	vapor.Name = "EvaporatingGrit"
	vapor.Shape = Enum.ParticleEmitterShape.Box
	vapor.Color = ColorSequence.new(isOre and fleckCol or dustCol)
	vapor.LightEmission = isRare and 0.9 or 0.15
	vapor.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.6, 0.16),
		NumberSequenceKeypoint.new(1, 0),
	})
	vapor.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	vapor.Lifetime = NumberRange.new(1.5, 2.0)
	vapor.Speed = NumberRange.new(2.5, 8.5)
	vapor.SpreadAngle = Vector2.new(180, 180)
	vapor.Acceleration = Vector3.new(0, 2.2, 0)
	vapor.Drag = 2.6
	vapor.Rate = 0
	vapor.Parent = emitterPart
	vapor:Emit(isRare and 18 or 12)
end

BlockMineFeedback.OnClientEvent:Connect(function(minerPlayer, gx, gy, gz, hp, maxHp, broke, displayType, coins, storedOre, invCount, hitPos, hitNormal, fastMode)
	local wp = GameConfig.GridToWorld(gx, gy, gz)
	local cam = Workspace.CurrentCamera
	local nearCam = (not cam) or ((cam.CFrame.Position - wp).Magnitude <= 95)

	if nearCam then
		if minerPlayer and minerPlayer ~= localPlayer then
			playPickaxeSwing(minerPlayer, fastMode == true, broke == true)
		end

		local norm = (typeof(hitNormal) == "Vector3" and hitNormal.Magnitude > 0.1) and hitNormal.Unit or Vector3.new(0, 1, 0)
		local impactPos = (typeof(hitPos) == "Vector3") and hitPos or (wp + norm * (GameConfig.BLOCK_SIZE * 0.5))
		local blockKey = string.format("%d_%d_%d", gx, gy, gz)
		local alreadySpawnedLocalVFX = (minerPlayer == localPlayer)
			and (blockKey == lastLocalImpactKey)
			and ((os.clock() - lastLocalImpactTime) < 0.22)

		if broke then
			updateBlockCrackProgress(gx, gy, gz, 0, maxHp, true, displayType)
			if not alreadySpawnedLocalVFX then
				spawnHitChipAndSparkVFX(impactPos, norm, displayType)
			end
			spawnBlockBreakVFX(wp, displayType)
			if minerPlayer == localPlayer then
				triggerMineCameraPunch(1.30)
			end
		else
			updateBlockCrackProgress(gx, gy, gz, hp, maxHp, false, displayType)
			if not alreadySpawnedLocalVFX then
				pulseStruckBlock(gx, gy, gz, norm)
				spawnHitChipAndSparkVFX(impactPos, norm, displayType)
			end
		end
	end

	if minerPlayer == localPlayer then
		if broke and storedOre then
			local def = GameConfig.BLOCKS[displayType]
			local col = (def and (def.XRayColor or def.FleckColor)) or Color3.fromRGB(255, 220, 85)
			local maxSlots = localPlayer:GetAttribute("OreBagCap") or GameConfig.INVENTORY_MAX_SLOTS or 5
			spawnCoinPopup(wp, string.format("+1 %s [%d/%d]", string.upper(tostring(displayType)), invCount or 1, maxSlots), col)
		elseif broke and coins and coins > 0 then
			local def = GameConfig.BLOCKS[displayType]
			local col = (def and def.FleckColor) or Color3.fromRGB(255, 220, 85)
			spawnCoinPopup(wp, "+" .. tostring(coins) .. " COINS", col)
		end
	end
end)

-- ============================================================
-- FULL-BLOCK RESOURCE X-RAY WITH VIVID INNER GEM CORE & SMOOTH DISTANCE FADE
-- Dual-layer BoxHandleAdornments (outer glowing block + bright hot inner crystal core, no 31-Highlight limit!):
-- Holds crisp high brightness across close/mid range and tapers smoothly near max range.
-- ============================================================
local XRAY_BLOCK_SIZE = GameConfig.BLOCK_SIZE - 0.04
local XRAY_CORE_SIZE  = GameConfig.BLOCK_SIZE * 0.52
local XRAY_STYLES = {
	Diamond = {
		Fill = Color3.fromRGB(55, 250, 255),
		Core = Color3.fromRGB(215, 255, 255),
		NearTrans = 0.06, FarTrans = 0.54,
		CoreNear  = 0.02, CoreFar  = 0.42,
		ZIndex = 7,
	},
	Emerald = {
		Fill = Color3.fromRGB(50, 255, 130),
		Core = Color3.fromRGB(210, 255, 228),
		NearTrans = 0.06, FarTrans = 0.54,
		CoreNear  = 0.02, CoreFar  = 0.42,
		ZIndex = 7,
	},
	Gold = {
		Fill = Color3.fromRGB(255, 222, 48),
		Core = Color3.fromRGB(255, 250, 192),
		NearTrans = 0.10, FarTrans = 0.58,
		CoreNear  = 0.04, CoreFar  = 0.46,
		ZIndex = 5,
	},
	Iron = {
		Fill = Color3.fromRGB(252, 210, 168),
		Core = Color3.fromRGB(255, 242, 226),
		NearTrans = 0.22, FarTrans = 0.68,
		CoreNear  = 0.12, CoreFar  = 0.56,
		ZIndex = 3,
	},
	Coal = {
		Fill = Color3.fromRGB(170, 186, 214),
		Core = Color3.fromRGB(224, 234, 250),
		NearTrans = 0.34, FarTrans = 0.76,
		CoreNear  = 0.22, CoreFar  = 0.64,
		ZIndex = 1,
	},
}

local wasXRayActive = false
local activeOreProxies: {[string]: {part: Part, adorn: BoxHandleAdornment, coreAdorn: BoxHandleAdornment?, oreType: string, pos: Vector3}} = {}

local function clearAllXRayProxies()
	for _, entry in pairs(activeOreProxies) do
		if entry.coreAdorn and entry.coreAdorn.Parent then
			entry.coreAdorn:Destroy()
		end
		if entry.adorn and entry.adorn.Parent then
			entry.adorn:Destroy()
		end
		if entry.part and entry.part.Parent then
			entry.part:Destroy()
		end
	end
	table.clear(activeOreProxies)
	xrayFolder:ClearAllChildren()
end

local function getXRayOriginAndMaxBlocks(): (Vector3?, number)
	local role = localPlayer:GetAttribute("GameRole")
	local maxBlocks = (role == "ADMIN")
		and (GameConfig.XRAY_FADE_BLOCKS_ADMIN or 15)
		or (GameConfig.XRAY_FADE_BLOCKS_CHEATER or 10)
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position, maxBlocks
	end
	local cam = Workspace.CurrentCamera
	if cam then
		return cam.CFrame.Position, maxBlocks
	end
	return nil, maxBlocks
end

local function applyXRayDistanceFade(entry: {adorn: BoxHandleAdornment, coreAdorn: BoxHandleAdornment?, oreType: string, pos: Vector3}, originPos: Vector3?, maxBlocks: number)
	local style = XRAY_STYLES[entry.oreType]
	if not style or not entry.adorn then return end
	if not originPos then
		entry.adorn.Transparency = style.NearTrans
		if entry.coreAdorn then
			entry.coreAdorn.Transparency = style.CoreNear
		end
		return
	end
	local distBlocks = (entry.pos - originPos).Magnitude / GameConfig.BLOCK_SIZE
	local lin = math.clamp((distBlocks - 2.4) / math.max(1, maxBlocks - 2.4), 0, 1)
	local t = lin ^ 1.45
	entry.adorn.Transparency = style.NearTrans + (style.FarTrans - style.NearTrans) * t
	if entry.coreAdorn then
		entry.coreAdorn.Transparency = style.CoreNear + (style.CoreFar - style.CoreNear) * t
	end
end

local function updateAllXRayDistanceFades()
	if next(activeOreProxies) == nil then return end
	local originPos, maxBlocks = getXRayOriginAndMaxBlocks()
	for _, entry in pairs(activeOreProxies) do
		applyXRayDistanceFade(entry, originPos, maxBlocks)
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
	ring.Color = Color3.fromRGB(65, 250, 255)
	ring.Transparency = 0.54
	ring.Size = Vector3.new(2, 2, 2)
	ring.Position = hrp.Position
	ring.Parent = Workspace

	task.spawn(function()
		for i = 1, 16 do
			if not ring.Parent then break end
			local t = i / 16
			local d = 2 + t * 84
			ring.Size = Vector3.new(d, d, d)
			ring.Transparency = 0.54 + t * 0.46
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

	if not wasXRayActive then
		wasXRayActive = true
		if localPlayer:GetAttribute("GameRole") == "CHEATER" then
			spawnXRayRadarPulse()
		end
	end

	local incoming: {[string]: {pos: Vector3, oreType: string}} = {}
	for _, o in ipairs(ores) do
		local t = XRAY_STYLES[o.oreType] and o.oreType or "Diamond"
		local k = o.key or string.format("%d_%d_%d", math.round(o.pos.X), math.round(o.pos.Y), math.round(o.pos.Z))
		incoming[k] = {pos = o.pos, oreType = t}
	end

	for k, existing in pairs(activeOreProxies) do
		local inc = incoming[k]
		if (not inc) or (inc.oreType ~= existing.oreType) then
			if existing.coreAdorn and existing.coreAdorn.Parent then
				existing.coreAdorn:Destroy()
			end
			if existing.adorn and existing.adorn.Parent then
				existing.adorn:Destroy()
			end
			if existing.part and existing.part.Parent then
				existing.part:Destroy()
			end
			activeOreProxies[k] = nil
		end
	end

	local originPos, maxBlocks = getXRayOriginAndMaxBlocks()

	for k, inc in pairs(incoming) do
		if not activeOreProxies[k] then
			local oreType = inc.oreType
			local style = XRAY_STYLES[oreType]

			local proxy = Instance.new("Part")
			proxy.Name = "Ore_" .. oreType .. "_" .. k
			proxy.Anchored = true
			proxy.CanCollide = false
			proxy.CanQuery = false
			proxy.CanTouch = false
			proxy.CastShadow = false
			proxy.Transparency = 1
			proxy.Size = Vector3.new(XRAY_BLOCK_SIZE, XRAY_BLOCK_SIZE, XRAY_BLOCK_SIZE)
			proxy.Position = inc.pos
			proxy.Parent = xrayFolder

			local adorn = Instance.new("BoxHandleAdornment")
			adorn.Name = "XRayBox"
			adorn.Adornee = proxy
			adorn.Size = Vector3.new(XRAY_BLOCK_SIZE, XRAY_BLOCK_SIZE, XRAY_BLOCK_SIZE)
			adorn.Color3 = style.Fill
			adorn.Shading = Enum.AdornShading.XRay
			adorn.AdornCullingMode = Enum.AdornCullingMode.Never
			adorn.ZIndex = style.ZIndex
			adorn.Transparency = style.FarTrans
			adorn.Parent = proxy

			local coreAdorn = Instance.new("BoxHandleAdornment")
			coreAdorn.Name = "XRayCore"
			coreAdorn.Adornee = proxy
			coreAdorn.Size = Vector3.new(XRAY_CORE_SIZE, XRAY_CORE_SIZE, XRAY_CORE_SIZE)
			coreAdorn.Color3 = style.Core or Color3.new(1, 1, 1)
			coreAdorn.Shading = Enum.AdornShading.XRay
			coreAdorn.AdornCullingMode = Enum.AdornCullingMode.Never
			coreAdorn.ZIndex = style.ZIndex + 1
			coreAdorn.Transparency = style.CoreFar or 0.45
			coreAdorn.Parent = proxy

			local entry = {part = proxy, adorn = adorn, coreAdorn = coreAdorn, oreType = oreType, pos = inc.pos}
			applyXRayDistanceFade(entry, originPos, maxBlocks)
			activeOreProxies[k] = entry
		end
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

-- Track bait-flagged and player-reported suspect IDs so Admin's through-wall silhouettes & red aura highlight them!
local baitFlaggedActors: {[string]: boolean} = {}
local reportedActors: {[string]: number} = {}
local adminEspHighlights: {[Model]: Highlight} = {}
local adminReportAuras: {[Model]: BasePart} = {}

local function clearAdminPlayerESP()
	for model, hl in pairs(adminEspHighlights) do
		if hl and hl.Parent then hl:Destroy() end
		adminEspHighlights[model] = nil
	end
	for model, aura in pairs(adminReportAuras) do
		if aura and aura.Parent then aura:Destroy() end
		adminReportAuras[model] = nil
	end
end

local function updateAdminPlayerESP(activeHoverModel: Model?)
	local phase = localPlayer:GetAttribute("GamePhase")
	local role = localPlayer:GetAttribute("GameRole")
	if phase ~= "MINING" or role ~= "ADMIN" then
		clearAdminPlayerESP()
		return
	end

	local validModels: {[Model]: {id: string, isBaitFlagged: boolean, isReported: boolean, root: BasePart}} = {}

	for _, botModel in botsFolder:GetChildren() do
		local root = botModel:IsA("Model") and botModel:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local aid = tostring(botModel:GetAttribute("ActorId") or "")
			validModels[botModel] = {
				id = aid,
				isBaitFlagged = (baitFlaggedActors[aid] == true),
				isReported = ((reportedActors[aid] or 0) > 0),
				root = root,
			}
		end
	end

	for _, p in ipairs(Players:GetPlayers()) do
		local root = (p ~= localPlayer and p.Character) and p.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local aid = "P_" .. p.UserId
			validModels[p.Character] = {
				id = aid,
				isBaitFlagged = (baitFlaggedActors[aid] == true),
				isReported = ((reportedActors[aid] or 0) > 0),
				root = root,
			}
		end
	end

	for model, hl in pairs(adminEspHighlights) do
		if not validModels[model] or not model.Parent then
			if hl and hl.Parent then hl:Destroy() end
			adminEspHighlights[model] = nil
		end
	end
	for model, aura in pairs(adminReportAuras) do
		local info = validModels[model]
		if not info or not info.isReported or not model.Parent then
			if aura and aura.Parent then aura:Destroy() end
			adminReportAuras[model] = nil
		end
	end

	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 5.5)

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

		if model == activeHoverModel then
			hl.Enabled = false
		else
			hl.Enabled = true
			if info.isReported then
				hl.FillColor = Color3.fromRGB(255, 24, 34)
				hl.OutlineColor = Color3.fromRGB(255, 110, 115)
				hl.FillTransparency = 0.34 + pulse * 0.14
				hl.OutlineTransparency = 0
			elseif info.isBaitFlagged then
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

		if info.isReported then
			local aura = adminReportAuras[model]
			if not aura or not aura.Parent then
				aura = Instance.new("Part")
				aura.Name = "AdminReportedRedAura"
				aura.Shape = Enum.PartType.Ball
				aura.Anchored = true
				aura.CanCollide = false
				aura.CanQuery = false
				aura.CanTouch = false
				aura.CastShadow = false
				aura.Material = Enum.Material.Neon
				aura.Color = Color3.fromRGB(255, 28, 38)
				aura.Transparency = 0.72
				aura.Size = Vector3.new(6.8, 6.8, 6.8)
				local pl = Instance.new("PointLight")
				pl.Color = Color3.fromRGB(255, 38, 45)
				pl.Brightness = 1.4
				pl.Range = 14
				pl.Parent = aura
				aura.Parent = Workspace
				adminReportAuras[model] = aura
			end
			local sz = 6.4 + pulse * 0.9
			aura.Size = Vector3.new(sz, sz, sz)
			aura.Transparency = 0.72 + pulse * 0.12
			aura.Position = info.root.Position
		end
	end
end

AdminTelemetrySync.OnClientEvent:Connect(function(data)
	adminVisualsFolder:ClearAllChildren()
	clearAdminBillboards()
	table.clear(baitFlaggedActors)
	table.clear(reportedActors)
	if localPlayer:GetAttribute("GameRole") ~= "ADMIN" or localPlayer:GetAttribute("GamePhase") ~= "MINING" then
		return
	end

	local showTrails = localPlayer:GetAttribute("AdminTrailsEnabled") ~= false

	for idx, a in ipairs(data.actors or {}) do
		local tCol = TRAIL_COLORS[((idx - 1) % #TRAIL_COLORS) + 1]
		local isReported = (a.reportedActive == true) and ((a.reportedLeft or 0) > 0)
		if isReported then
			reportedActors[a.id] = a.reportedLeft
			tCol = Color3.fromRGB(255, 32, 42)
		end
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
			bb.Size = UDim2.fromOffset(162, 42)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 140
			bb.Parent = playerGui
			table.insert(adminBillboards, bb)

			local bg = Instance.new("Frame")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = (a.baitOres > 0 or isReported) and Color3.fromRGB(96, 14, 22) or Color3.fromRGB(16, 12, 24)
			bg.BackgroundTransparency = 0.08
			bg.BorderSizePixel = 0
			bg.Parent = bb
			local blkSt = Instance.new("UIStroke") blkSt.Color = Color3.fromRGB(10, 10, 14) blkSt.Thickness = 2 blkSt.LineJoinMode = Enum.LineJoinMode.Miter blkSt.ApplyStrokeMode = Enum.ApplyStrokeMode.Border blkSt.Parent = bg
			local rimF = Instance.new("Frame") rimF.Size = UDim2.new(1, -4, 1, -4) rimF.Position = UDim2.new(0, 2, 0, 2) rimF.BackgroundTransparency = 1 rimF.Parent = bg
			local st = Instance.new("UIStroke") st.Color = tCol st.Thickness = 1.8 st.LineJoinMode = Enum.LineJoinMode.Miter st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border st.Parent = rimF

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -12, 0.48, 0)
			nameLbl.Position = UDim2.new(0, 6, 0.05, 0)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Text = a.name
			nameLbl.TextColor3 = Color3.fromRGB(248, 248, 252)
			nameLbl.TextStrokeTransparency = 0.1
			nameLbl.Font = Enum.Font.Arcade
			nameLbl.TextScaled = true
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.Parent = bg

			local statLbl = Instance.new("TextLabel")
			statLbl.Size = UDim2.new(1, -12, 0.38, 0)
			statLbl.Position = UDim2.new(0, 6, 0.56, 0)
			statLbl.BackgroundTransparency = 1
			statLbl.Text = string.format("RARE:%d | %.1f/s | BAIT:%d", a.rareOres, a.peakBpm, a.baitOres)
			statLbl.TextColor3 = (a.baitOres > 0 or isReported) and Color3.fromRGB(255, 255, 160) or Color3.fromRGB(182, 192, 214)
			statLbl.TextStrokeTransparency = 0.15
			statLbl.Font = Enum.Font.Code
			statLbl.TextScaled = true
			statLbl.Parent = bg

			if isReported then
				local flagAnchor = Instance.new("Part")
				flagAnchor.Anchored = true
				flagAnchor.CanCollide = false
				flagAnchor.CanQuery = false
				flagAnchor.Transparency = 1
				flagAnchor.Size = Vector3.new(1, 1, 1)
				flagAnchor.Position = a.pos + Vector3.new(0, 9.2, 0)
				flagAnchor.Parent = adminVisualsFolder

				local flagBb = Instance.new("BillboardGui")
				flagBb.Name = "AdminReportFlag"
				flagBb.Adornee = flagAnchor
				flagBb.Size = UDim2.fromOffset(144, 28)
				flagBb.AlwaysOnTop = true
				flagBb.MaxDistance = 180
				flagBb.Parent = playerGui
				table.insert(adminBillboards, flagBb)

				local flagBg = Instance.new("Frame")
				flagBg.Size = UDim2.fromScale(1, 1)
				flagBg.BackgroundColor3 = Color3.fromRGB(168, 20, 28)
				flagBg.BackgroundTransparency = 0.06
				flagBg.BorderSizePixel = 0
				flagBg.Parent = flagBb
				local fBlk = Instance.new("UIStroke") fBlk.Color = Color3.fromRGB(10, 10, 14) fBlk.Thickness = 2 fBlk.LineJoinMode = Enum.LineJoinMode.Miter fBlk.ApplyStrokeMode = Enum.ApplyStrokeMode.Border fBlk.Parent = flagBg
				local fRim = Instance.new("Frame") fRim.Size = UDim2.new(1, -4, 1, -4) fRim.Position = UDim2.new(0, 2, 0, 2) fRim.BackgroundTransparency = 1 fRim.Parent = flagBg
				local fst = Instance.new("UIStroke") fst.Color = Color3.fromRGB(255, 214, 58) fst.Thickness = 2 fst.LineJoinMode = Enum.LineJoinMode.Miter fst.ApplyStrokeMode = Enum.ApplyStrokeMode.Border fst.Parent = fRim

				local flagLbl = Instance.new("TextLabel")
				flagLbl.Size = UDim2.fromScale(0.90, 0.80)
				flagLbl.Position = UDim2.fromScale(0.05, 0.10)
				flagLbl.BackgroundTransparency = 1
				flagLbl.Text = string.format("[!] REPORTED %dS", a.reportedLeft or 0)
				flagLbl.TextColor3 = Color3.fromRGB(255, 255, 160)
				flagLbl.TextStrokeTransparency = 0.08
				flagLbl.Font = Enum.Font.Arcade
				flagLbl.TextScaled = true
				flagLbl.Parent = flagBg
			end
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
				bp.Size = Vector3.new(XRAY_BLOCK_SIZE, XRAY_BLOCK_SIZE, XRAY_BLOCK_SIZE)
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

				local bg = Instance.new("Frame")
				bg.Size = UDim2.fromScale(1, 1)
				bg.BackgroundColor3 = Color3.fromRGB(24, 12, 34)
				bg.BackgroundTransparency = 0.08
				bg.BorderSizePixel = 0
				bg.Parent = bb
				local bBlk = Instance.new("UIStroke") bBlk.Color = Color3.fromRGB(10, 10, 14) bBlk.Thickness = 2 bBlk.LineJoinMode = Enum.LineJoinMode.Miter bBlk.ApplyStrokeMode = Enum.ApplyStrokeMode.Border bBlk.Parent = bg
				local bRim = Instance.new("Frame") bRim.Size = UDim2.new(1, -4, 1, -4) bRim.Position = UDim2.new(0, 2, 0, 2) bRim.BackgroundTransparency = 1 bRim.Parent = bg
				local bSt = Instance.new("UIStroke") bSt.Color = Color3.fromRGB(255, 86, 238) bSt.Thickness = 1.8 bSt.LineJoinMode = Enum.LineJoinMode.Miter bSt.ApplyStrokeMode = Enum.ApplyStrokeMode.Border bSt.Parent = bRim

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromScale(0.90, 0.78)
				lbl.Position = UDim2.fromScale(0.05, 0.11)
				lbl.BackgroundTransparency = 1
				lbl.Text = "BAIT VEIN [" .. tostring(vein.count or #positions) .. "X]"
				lbl.TextColor3 = Color3.fromRGB(255, 150, 252)
				lbl.TextStrokeTransparency = 0.08
				lbl.Font = Enum.Font.Arcade
				lbl.TextScaled = true
				lbl.Parent = bg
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
	bb.Size = UDim2.fromOffset(172, 46)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.Parent = targetPart

	local bg = Instance.new("Frame")
	bg.AnchorPoint = Vector2.new(0.5, 0.5)
	bg.Position = UDim2.fromScale(0.5, 0.5)
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
	bg.BackgroundTransparency = 0.06
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local blk = Instance.new("UIStroke") blk.Color = Color3.fromRGB(10, 10, 14) blk.Thickness = 2 blk.LineJoinMode = Enum.LineJoinMode.Miter blk.ApplyStrokeMode = Enum.ApplyStrokeMode.Border blk.Parent = bg
	local rim = Instance.new("Frame") rim.Size = UDim2.new(1, -4, 1, -4) rim.Position = UDim2.new(0, 2, 0, 2) rim.BackgroundTransparency = 1 rim.Parent = bg
	local st = Instance.new("UIStroke") st.Color = emoteDef.Color st.Thickness = 2 st.LineJoinMode = Enum.LineJoinMode.Miter st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border st.Parent = rim
	local sc = Instance.new("UIScale") sc.Scale = 0.42 sc.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.88, 0.78)
	lbl.Position = UDim2.fromScale(0.06, 0.11)
	lbl.BackgroundTransparency = 1
	lbl.Text = emoteDef.Text
	lbl.TextColor3 = emoteDef.Color
	lbl.TextStrokeTransparency = 0.08
	lbl.Font = Enum.Font.Arcade
	lbl.TextScaled = true
	lbl.Parent = bg

	TweenService:Create(sc, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	TweenService:Create(bb, TweenInfo.new(0.30, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		StudsOffset = Vector3.new(0, 3.8, 0),
	}):Play()

	task.delay(2.5, function()
		if bg.Parent then
			TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Scale = 0.75}):Play()
			TweenService:Create(bg, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
			TweenService:Create(lbl, TweenInfo.new(0.22), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
			TweenService:Create(st, TweenInfo.new(0.22), {Transparency = 1}):Play()
			TweenService:Create(blk, TweenInfo.new(0.22), {Transparency = 1}):Play()
		end
	end)

	Debris:AddItem(bb, 2.85)
end)

-- ============================================================
-- PER-FRAME LOOP: ADMIN HOVER HIGHLIGHT + FLY + MINING + COURTROOM CAMERA
-- ============================================================
local wasFlying = false
local lastPhaseSeen = ""
local isUndergroundLighting = false
local isSpectatorLighting = false

-- Capture baseline surface (Lobby / Courtroom) Lighting & Atmosphere so we can toggle rich subterranean cave ambiance underground!
local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
local surfaceLighting = {
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	AtmoDensity = atmo and atmo.Density or 0.3,
	AtmoColor = atmo and atmo.Color or Color3.fromRGB(199, 218, 245),
	AtmoDecay = atmo and atmo.Decay or Color3.fromRGB(106, 132, 175),
	AtmoHaze = atmo and atmo.Haze or 0,
	AtmoGlare = atmo and atmo.Glare or 0,
}

local function setUndergroundAmbiance(underground: boolean, spectatorMode: boolean?)
	local spec = (spectatorMode == true)
	if isUndergroundLighting == underground and isSpectatorLighting == spec then return end
	isUndergroundLighting = underground
	isSpectatorLighting = spec
	local curAtmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if spec then
		-- Minecraft Spectator Mode lighting: crisp evenly-lit stone caves suspended in a jet-black void
		Lighting.ClockTime = 0
		Lighting.Ambient = Color3.fromRGB(178, 184, 196)
		Lighting.OutdoorAmbient = Color3.fromRGB(115, 122, 138)
		Lighting.Brightness = 0.45
		if curAtmo then
			curAtmo.Density = 0.14
			curAtmo.Color = Color3.fromRGB(22, 26, 36)
			curAtmo.Decay = Color3.fromRGB(2, 3, 5)
			curAtmo.Haze = 0.45
			curAtmo.Glare = 0
		end
	elseif underground then
		Lighting.ClockTime = surfaceLighting.ClockTime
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
		Lighting.ClockTime = surfaceLighting.ClockTime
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

local cachedRotorA: Model? = nil
local cachedRotorB: Model? = nil
local rotorBaseA: CFrame? = nil
local rotorBaseB: CFrame? = nil
local rotorAngle = 0

local function updateShredderRotors(dt: number)
	if not cachedRotorA or not cachedRotorA.Parent or not cachedRotorB or not cachedRotorB.Parent then
		cachedRotorA = nil
		cachedRotorB = nil
		rotorBaseA = nil
		rotorBaseB = nil
		local arch = mineFolder:FindFirstChild("MineArchitecture")
		local shredder = arch and arch:FindFirstChild("OreShredder")
		if shredder then
			local ra = shredder:FindFirstChild("RotorA")
			local rb = shredder:FindFirstChild("RotorB")
			if ra and ra:IsA("Model") and ra.PrimaryPart and rb and rb:IsA("Model") and rb.PrimaryPart then
				cachedRotorA = ra
				cachedRotorB = rb
				rotorBaseA = ra:GetPivot()
				rotorBaseB = rb:GetPivot()
			end
		end
	end
	if cachedRotorA and cachedRotorB and rotorBaseA and rotorBaseB then
		rotorAngle = (rotorAngle + dt * 2.2) % (math.pi * 2)
		cachedRotorA:PivotTo(rotorBaseA * CFrame.Angles(rotorAngle, 0, 0))
		cachedRotorB:PivotTo(rotorBaseB * CFrame.Angles(-rotorAngle, 0, 0))
	end
end

-- ============================================================
-- THROUGH-WALL ORE SHREDDER ESP + FULL-BAG 3D FLOATING GUIDE ARROW!
-- ============================================================
local shredderEspHighlight = Instance.new("Highlight")
shredderEspHighlight.Name = "ShredderThroughWallESP"
shredderEspHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
shredderEspHighlight.FillColor = Color3.fromRGB(255, 196, 48)
shredderEspHighlight.OutlineColor = Color3.fromRGB(255, 224, 82)
shredderEspHighlight.FillTransparency = 0.84
shredderEspHighlight.OutlineTransparency = 0.12
shredderEspHighlight.Enabled = false
shredderEspHighlight.Parent = Workspace

local shredderBeaconAnchor = Instance.new("Part")
shredderBeaconAnchor.Name = "ShredderBeaconAnchorClient"
shredderBeaconAnchor.Anchored = true
shredderBeaconAnchor.CanCollide = false
shredderBeaconAnchor.CanQuery = false
shredderBeaconAnchor.CanTouch = false
shredderBeaconAnchor.Transparency = 1
shredderBeaconAnchor.Size = Vector3.new(0.5, 0.5, 0.5)
shredderBeaconAnchor.Parent = Workspace

local shredderBeaconGui = Instance.new("BillboardGui")
shredderBeaconGui.Name = "ShredderThroughWallBeacon"
shredderBeaconGui.Adornee = shredderBeaconAnchor
shredderBeaconGui.Size = UDim2.fromOffset(132, 36)
shredderBeaconGui.AlwaysOnTop = true
shredderBeaconGui.MaxDistance = 420
shredderBeaconGui.Enabled = false
shredderBeaconGui.Parent = playerGui

local sbBg = Instance.new("Frame")
sbBg.AnchorPoint = Vector2.new(0.5, 0.5)
sbBg.Position = UDim2.fromScale(0.5, 0.5)
sbBg.Size = UDim2.fromScale(1, 1)
sbBg.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
sbBg.BackgroundTransparency = 0.08
sbBg.BorderSizePixel = 0
sbBg.Parent = shredderBeaconGui
local sbOuterBlk = Instance.new("UIStroke") sbOuterBlk.Color = Color3.fromRGB(10, 10, 14) sbOuterBlk.Thickness = 2 sbOuterBlk.LineJoinMode = Enum.LineJoinMode.Miter sbOuterBlk.ApplyStrokeMode = Enum.ApplyStrokeMode.Border sbOuterBlk.Parent = sbBg
local sbInnerRim = Instance.new("Frame") sbInnerRim.Size = UDim2.new(1, -4, 1, -4) sbInnerRim.Position = UDim2.new(0, 2, 0, 2) sbInnerRim.BackgroundTransparency = 1 sbInnerRim.Parent = sbBg
local sbStroke = Instance.new("UIStroke") sbStroke.Color = Color3.fromRGB(255, 206, 48) sbStroke.Thickness = 2 sbStroke.LineJoinMode = Enum.LineJoinMode.Miter sbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border sbStroke.Parent = sbInnerRim
local sbScale = Instance.new("UIScale") sbScale.Parent = sbBg
local wasBeaconBagFull = false

local sbTitle = Instance.new("TextLabel")
sbTitle.Size = UDim2.new(1, -14, 0.50, 0)
sbTitle.Position = UDim2.new(0, 7, 0.07, 0)
sbTitle.BackgroundTransparency = 1
sbTitle.Text = "SHREDDER"
sbTitle.TextColor3 = Color3.fromRGB(255, 218, 68)
sbTitle.TextStrokeTransparency = 0.08
sbTitle.Font = Enum.Font.Arcade
sbTitle.TextScaled = true
sbTitle.Parent = sbBg

local sbDist = Instance.new("TextLabel")
sbDist.Size = UDim2.new(1, -14, 0.36, 0)
sbDist.Position = UDim2.new(0, 7, 0.58, 0)
sbDist.BackgroundTransparency = 1
sbDist.Text = "0m"
sbDist.TextColor3 = Color3.fromRGB(228, 236, 250)
sbDist.TextStrokeTransparency = 0.12
sbDist.Font = Enum.Font.Code
sbDist.TextScaled = true
sbDist.Parent = sbBg

-- 3D Diegetic Floating GPS Arrow (hovers gently in lower-center sightline and points in full 3D toward Shredder when Ore Bag is full!)
local guideArrowModel = Instance.new("Model")
guideArrowModel.Name = "ShredderGuideArrow3D"
local arrowParts: {BasePart} = {}

local function makeArrowPart(name: string, size: Vector3, relCF: CFrame, col: Color3)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = col
	p.Size = size
	p.CFrame = relCF
	p.Transparency = 1
	p.Parent = guideArrowModel
	table.insert(arrowParts, p)
	return p
end

local arrowGold = Color3.fromRGB(255, 214, 54)
local arrowCore = makeArrowPart("ArrowShaft", Vector3.new(0.10, 0.07, 0.56), CFrame.new(0, 0, 0.18), arrowGold)
makeArrowPart("ArrowWingL", Vector3.new(0.10, 0.08, 0.48), CFrame.new(-0.16, 0, -0.18) * CFrame.Angles(0, math.rad(-40), 0), arrowGold)
makeArrowPart("ArrowWingR", Vector3.new(0.10, 0.08, 0.48), CFrame.new( 0.16, 0, -0.18) * CFrame.Angles(0, math.rad( 40), 0), arrowGold)
makeArrowPart("ArrowTip",   Vector3.new(0.11, 0.08, 0.16), CFrame.new(0, 0, -0.35), arrowGold)
guideArrowModel.PrimaryPart = arrowCore

local guideArrowHL = Instance.new("Highlight")
guideArrowHL.Name = "GuideArrowAlwaysOnTop"
guideArrowHL.Adornee = guideArrowModel
guideArrowHL.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
guideArrowHL.FillColor = Color3.fromRGB(255, 212, 48)
guideArrowHL.OutlineColor = Color3.fromRGB(255, 250, 210)
guideArrowHL.FillTransparency = 0.32
guideArrowHL.OutlineTransparency = 0.05
guideArrowHL.Enabled = false
guideArrowHL.Parent = guideArrowModel
guideArrowModel.Parent = Workspace

local guideArrowVisible = false
local function setGuideArrowVisible(vis: boolean)
	if guideArrowVisible == vis then return end
	guideArrowVisible = vis
	local tr = vis and 0.08 or 1
	for _, p in ipairs(arrowParts) do
		p.Transparency = tr
	end
	guideArrowHL.Enabled = vis
end

local function updateShredderESPAndGuide(phase: string?, role: string?, hrp: BasePart?)
	local inMining = (phase == "MINING") and (role == "DIGGER" or role == "CHEATER" or role == "ADMIN")
	if not inMining or not hrp then
		shredderEspHighlight.Enabled = false
		shredderEspHighlight.Adornee = nil
		shredderBeaconGui.Enabled = false
		setGuideArrowVisible(false)
		return
	end

	local arch = mineFolder:FindFirstChild("MineArchitecture")
	local shredder = arch and arch:FindFirstChild("OreShredder")
	local shredPos: Vector3? = nil
	if shredder and shredder:IsA("Model") then
		local core = shredder:FindFirstChild("ShredderCore")
		shredPos = (core and core:IsA("BasePart")) and core.Position or shredder:GetPivot().Position
	else
		local attrPos = localPlayer:GetAttribute("ShredderPos")
		if typeof(attrPos) == "Vector3" then
			shredPos = attrPos
		end
	end
	if not shredPos then
		shredderEspHighlight.Enabled = false
		shredderBeaconGui.Enabled = false
		setGuideArrowVisible(false)
		return
	end

	local isMiner = (role == "DIGGER" or role == "CHEATER")
	local bagFull = isMiner and (localPlayer:GetAttribute("OreBagFull") == true)
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 6.0)
	local distStuds = (shredPos - hrp.Position).Magnitude
	local distMeters = math.max(1, math.round(distStuds / (GameConfig.BLOCK_SIZE or 4)))

	-- 1. Through-Wall Shredder Model Highlight (visible through every wall in the mine!)
	if shredder and shredder:IsA("Model") then
		shredderEspHighlight.Adornee = shredder
		shredderEspHighlight.Enabled = true
		if bagFull then
			shredderEspHighlight.FillColor = Color3.fromRGB(255, 206, 48):Lerp(Color3.fromRGB(64, 255, 148), pulse)
			shredderEspHighlight.OutlineColor = Color3.fromRGB(255, 240, 120)
			shredderEspHighlight.FillTransparency = 0.54 + pulse * 0.14
			shredderEspHighlight.OutlineTransparency = 0
		elseif isMiner then
			shredderEspHighlight.FillColor = Color3.fromRGB(255, 186, 42)
			shredderEspHighlight.OutlineColor = Color3.fromRGB(255, 224, 86)
			shredderEspHighlight.FillTransparency = 0.84
			shredderEspHighlight.OutlineTransparency = 0.12
		else
			-- Subtle center-room landmark for Admin so it never competes with player silhouettes or rare ores
			shredderEspHighlight.FillColor = Color3.fromRGB(255, 196, 68)
			shredderEspHighlight.OutlineColor = Color3.fromRGB(255, 214, 96)
			shredderEspHighlight.FillTransparency = 0.92
			shredderEspHighlight.OutlineTransparency = 0.42
		end
	else
		shredderEspHighlight.Enabled = false
	end

	-- 2. Through-Wall Floating Beacon Pin (shown when outside immediate Shredder radius so it never doubles the in-room sign!)
	local showBeacon = (bagFull and distStuds > 10) or ((not bagFull) and distStuds > 16)
	shredderBeaconGui.Enabled = showBeacon
	if showBeacon then
		if bagFull ~= wasBeaconBagFull then
			wasBeaconBagFull = bagFull
			sbScale.Scale = 0.82
			TweenService:Create(sbScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
		end
		local bob = bagFull and (math.sin(os.clock() * 5.2) * 0.55) or 0
		shredderBeaconAnchor.Position = shredPos + Vector3.new(0, 6.0 + bob, 0)
		if bagFull then
			shredderBeaconGui.Size = UDim2.fromOffset(172, 44)
			sbBg.BackgroundColor3 = Color3.fromRGB(22, 16, 10)
			sbStroke.Color = Color3.fromRGB(255, 212, 48):Lerp(Color3.fromRGB(72, 255, 150), pulse)
			sbStroke.Thickness = 2
			sbTitle.Text = ">> DEPOSIT <<"
			sbTitle.TextColor3 = Color3.fromRGB(128, 255, 32)
			sbDist.Text = string.format("SHREDDER [%dm]", distMeters)
		else
			shredderBeaconGui.Size = UDim2.fromOffset(132, 36)
			sbBg.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
			sbStroke.Color = Color3.fromRGB(255, 206, 48)
			sbStroke.Thickness = 2
			sbTitle.Text = "SHREDDER"
			sbTitle.TextColor3 = Color3.fromRGB(255, 218, 68)
			sbDist.Text = string.format("[%dm]", distMeters)
		end
	else
		wasBeaconBagFull = false
	end

	-- 3. 3D Floating GPS Pointer Arrow in Full 3D Space when Ore Bag is Full!
	local cam = Workspace.CurrentCamera
	local show3DArrow = bagFull and (distStuds > 12) and (not cutsceneActive) and (localPlayer:GetAttribute("TraderModalOpen") ~= true) and (cam ~= nil)
	if show3DArrow and cam then
		setGuideArrowVisible(true)
		local bobY = math.sin(os.clock() * 5.5) * 0.045
		local arrowPos = cam.CFrame.Position + cam.CFrame.LookVector * 3.8 - cam.CFrame.UpVector * (1.26 + bobY)
		local targetPt = shredPos + Vector3.new(0, 1.5, 0)
		if (targetPt - arrowPos).Magnitude > 0.25 then
			guideArrowModel:PivotTo(CFrame.lookAt(arrowPos, targetPt))
		end
		guideArrowHL.FillColor = Color3.fromRGB(255, 208, 46):Lerp(Color3.fromRGB(95, 255, 165), pulse * 0.65)
	else
		setGuideArrowVisible(false)
	end
end

-- ============================================================
-- ROUND START INTRO CUTSCENE (3rd-Person Side Character Shot -> Role Reveal -> Smooth Evaporation -> Fly Into 1st Person!)
-- ============================================================
local cutsceneActive = false
local cutsceneSeq = 0
local cutsceneStartClock = 0
local cutsceneFlyStartCF: CFrame? = nil
local cutsceneGui: ScreenGui? = nil
local cutsceneRoleShown = false
local cutsceneEvapStarted = false
local cutsceneRoleName = "DIGGER"
local adminFirstPersonHoldUntil = 0
local trialThirdPersonPullOutUntil = 0

local ROLE_INTRO_META: {[string]: {title: string, subtitle: string, color: Color3, sfx: string}} = {
	ADMIN = {
		title = "ADMIN",
		subtitle = "WATCH THE MINERS  |  CATCH THE CHEATER!",
		color = Color3.fromRGB(255, 78, 86),
		sfx = "RareBell",
	},
	CHEATER = {
		title = "CHEATER",
		subtitle = "USE CHEATS SECRETLY  |  FILL TEAM QUOTA!",
		color = Color3.fromRGB(205, 105, 255),
		sfx = "AlertBeep",
	},
	DIGGER = {
		title = "DIGGER",
		subtitle = "MINE ORES  |  SHRED FOR TEAM QUOTA  |  REPORT!",
		color = Color3.fromRGB(65, 225, 255),
		sfx = "RareBell",
	},
}

local CUTSCENE_SIDE_END = 1.15
local CUTSCENE_ROLE_END = 2.60
local CUTSCENE_TOTAL    = 3.70
local cutsceneRefs: any = nil

local function setCharLocalFade(char: Model?, alpha: number)
	if not char then return end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and not d:FindFirstAncestorOfClass("Tool") then
			if d.Name ~= "HumanoidRootPart" then
				d.LocalTransparencyModifier = alpha
			end
		end
	end
end

local function cleanupCutscene(restoreCamera: boolean)
	cutsceneActive = false
	cutsceneFlyStartCF = nil
	cutsceneRoleShown = false
	cutsceneEvapStarted = false
	cutsceneRefs = nil
	localPlayer:SetAttribute("CutsceneActive", false)
	if cutsceneGui and cutsceneGui.Parent then
		cutsceneGui:Destroy()
	end
	cutsceneGui = nil
	setCharLocalFade(localPlayer.Character, 0)
	if restoreCamera then
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Custom
		end
	end
end

local function startRoundIntroCutscene(role: string)
	cleanupCutscene(false)
	cutsceneSeq += 1
	cutsceneActive = true
	cutsceneStartClock = os.clock()
	cutsceneFlyStartCF = nil
	cutsceneRoleShown = false
	cutsceneEvapStarted = false
	cutsceneRoleName = role
	isMiningHeld = false
	localPlayer:SetAttribute("CutsceneActive", true)

	local meta = ROLE_INTRO_META[role] or ROLE_INTRO_META.DIGGER

	local sg = Instance.new("ScreenGui")
	sg.Name = "RoundIntroCutscene"
	sg.IgnoreGuiInset = true
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 30
	sg.Parent = playerGui
	cutsceneGui = sg

	local topLetter = Instance.new("Frame")
	topLetter.Size = UDim2.new(1, 0, 0, 48)
	topLetter.Position = UDim2.new(0, 0, 0, -48)
	topLetter.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	topLetter.BackgroundTransparency = 0.15
	topLetter.BorderSizePixel = 0
	topLetter.Parent = sg

	local botLetter = Instance.new("Frame")
	botLetter.AnchorPoint = Vector2.new(0, 1)
	botLetter.Size = UDim2.new(1, 0, 0, 48)
	botLetter.Position = UDim2.new(0, 0, 1, 48)
	botLetter.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	botLetter.BackgroundTransparency = 0.15
	botLetter.BorderSizePixel = 0
	botLetter.Parent = sg

	TweenService:Create(topLetter, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0, 0, 0, 0),
	}):Play()
	TweenService:Create(botLetter, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0, 0, 1, 0),
	}):Play()

	local card = Instance.new("Frame")
	card.Name = "RoleRevealCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.new(0.5, 0, 0.44, 0)
	card.Size = UDim2.new(0, 548, 0, 146)
	card.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = sg
	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = meta.color
	cardStroke.Thickness = 3
	cardStroke.LineJoinMode = Enum.LineJoinMode.Miter
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Transparency = 1
	cardStroke.Parent = card
	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 0.78
	cardScale.Parent = card

	local roleHeader = Instance.new("TextLabel")
	roleHeader.Size = UDim2.new(1, -24, 0, 20)
	roleHeader.Position = UDim2.new(0, 12, 0, 12)
	roleHeader.BackgroundTransparency = 1
	roleHeader.Text = "[ YOUR ROLE ]"
	roleHeader.TextColor3 = Color3.fromRGB(255, 255, 160)
	roleHeader.TextTransparency = 1
	roleHeader.Font = Enum.Font.Arcade
	roleHeader.TextScaled = true
	roleHeader.Parent = card

	local roleTitle = Instance.new("TextLabel")
	roleTitle.Size = UDim2.new(1, -24, 0, 62)
	roleTitle.Position = UDim2.new(0, 12, 0, 36)
	roleTitle.BackgroundTransparency = 1
	roleTitle.Text = meta.title
	roleTitle.TextColor3 = meta.color
	roleTitle.TextTransparency = 1
	roleTitle.TextStrokeColor3 = Color3.fromRGB(10, 10, 14)
	roleTitle.TextStrokeTransparency = 1
	roleTitle.Font = Enum.Font.Arcade
	roleTitle.TextScaled = true
	roleTitle.Parent = card

	local accentLine = Instance.new("Frame")
	accentLine.AnchorPoint = Vector2.new(0.5, 0)
	accentLine.Size = UDim2.new(0.05, 0, 0, 3)
	accentLine.Position = UDim2.new(0.5, 0, 0, 104)
	accentLine.BackgroundColor3 = meta.color
	accentLine.BackgroundTransparency = 1
	accentLine.BorderSizePixel = 0
	accentLine.Parent = card

	local roleSub = Instance.new("TextLabel")
	roleSub.Size = UDim2.new(1, -30, 0, 22)
	roleSub.Position = UDim2.new(0, 15, 0, 114)
	roleSub.BackgroundTransparency = 1
	roleSub.Text = meta.subtitle
	roleSub.TextColor3 = Color3.fromRGB(238, 244, 255)
	roleSub.TextTransparency = 1
	roleSub.TextStrokeTransparency = 1
	roleSub.Font = Enum.Font.Code
	roleSub.TextScaled = true
	roleSub.Parent = card

	cutsceneRefs = {
		topLetter = topLetter,
		botLetter = botLetter,
		card = card,
		cardStroke = cardStroke,
		cardScale = cardScale,
		roleHeader = roleHeader,
		roleTitle = roleTitle,
		accentLine = accentLine,
		roleSub = roleSub,
		meta = meta,
	}

	localPlayer.CameraMode = Enum.CameraMode.Classic
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
end

local function computeSideOrbitCF(char: Model, hrp: BasePart, elapsed: number): CFrame
	local lookTarget = hrp.Position + Vector3.new(0, 1.35, 0)
	local p = math.clamp(elapsed / CUTSCENE_ROLE_END, 0, 1)
	local ease = 1 - (1 - p) * (1 - p)
	local angleRad = math.rad(54 - 74 * ease)
	local dist = 8.0 - 1.9 * ease
	local height = 1.45 - 0.25 * ease

	local fwd = hrp.CFrame.LookVector
	local flatFwd = Vector3.new(fwd.X, 0, fwd.Z)
	if flatFwd.Magnitude < 0.05 then flatFwd = Vector3.new(0, 0, -1) else flatFwd = flatFwd.Unit end
	local flatRight = flatFwd:Cross(Vector3.new(0, 1, 0)).Unit

	local offsetDir = (flatFwd * math.cos(angleRad) + flatRight * math.sin(angleRad)).Unit
	local desiredPos = lookTarget + offsetDir * dist + Vector3.new(0, height, 0)

	local rayVec = desiredPos - lookTarget
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {char, xrayFolder, mineVfxFolder, adminVisualsFolder}
	local hit = Workspace:Raycast(lookTarget, rayVec, params)
	if hit then
		desiredPos = hit.Position - rayVec.Unit * 0.75
	end

	return CFrame.lookAt(desiredPos, lookTarget)
end

local function stepRoundIntroCutscene(phase: string?, role: string?, char: Model?, hrp: BasePart?)
	if not cutsceneActive then return end
	if phase ~= "MINING" or not char or not hrp then
		cleanupCutscene(true)
		return
	end

	local cam = Workspace.CurrentCamera
	if not cam then return end
	cam.CameraType = Enum.CameraType.Scriptable

	local elapsed = os.clock() - cutsceneStartClock

	if not cutsceneRoleShown and elapsed >= CUTSCENE_SIDE_END and cutsceneRefs then
		cutsceneRoleShown = true
		local r = cutsceneRefs
		r.card.Visible = true
		pcall(function() AudioHelper.Play2D(r.meta.sfx, 0.65) end)

		local inInfo = TweenInfo.new(0.40, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local fadeInfo = TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(r.cardScale, inInfo, {Scale = 1}):Play()
		TweenService:Create(r.card, fadeInfo, {BackgroundTransparency = 0.22}):Play()
		TweenService:Create(r.cardStroke, fadeInfo, {Transparency = 0.08}):Play()
		TweenService:Create(r.roleHeader, fadeInfo, {TextTransparency = 0.1}):Play()
		TweenService:Create(r.roleTitle, fadeInfo, {TextTransparency = 0, TextStrokeTransparency = 0.15}):Play()
		TweenService:Create(r.roleSub, fadeInfo, {TextTransparency = 0.05, TextStrokeTransparency = 0.45}):Play()
		TweenService:Create(r.accentLine, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 0.1,
			Size = UDim2.new(0.68, 0, 0, 3),
		}):Play()
	end

	if not cutsceneEvapStarted and elapsed >= CUTSCENE_ROLE_END and cutsceneRefs then
		cutsceneEvapStarted = true
		cutsceneFlyStartCF = cam.CFrame
		local r = cutsceneRefs
		local evapInfo = TweenInfo.new(0.88, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(r.card, evapInfo, {
			BackgroundTransparency = 1,
			Position = UDim2.new(0.5, 0, 0.44, -36),
		}):Play()
		TweenService:Create(r.cardScale, evapInfo, {Scale = 1.14}):Play()
		TweenService:Create(r.cardStroke, evapInfo, {Transparency = 1}):Play()
		TweenService:Create(r.roleHeader, evapInfo, {TextTransparency = 1}):Play()
		TweenService:Create(r.roleTitle, evapInfo, {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		TweenService:Create(r.roleSub, evapInfo, {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		TweenService:Create(r.accentLine, evapInfo, {BackgroundTransparency = 1, Size = UDim2.new(0.92, 0, 0, 2)}):Play()

		local barOut = TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(r.topLetter, barOut, {Position = UDim2.new(0, 0, 0, -48), BackgroundTransparency = 1}):Play()
		TweenService:Create(r.botLetter, barOut, {Position = UDim2.new(0, 0, 1, 48), BackgroundTransparency = 1}):Play()
	end

	local head = char:FindFirstChild("Head")
	local eyePos = (head and head:IsA("BasePart")) and head.Position or (hrp.Position + Vector3.new(0, 1.5, 0))
	local flatLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if flatLook.Magnitude < 0.05 then flatLook = Vector3.new(0, 0, -1) else flatLook = flatLook.Unit end
	local firstPersonCF = CFrame.lookAt(eyePos, eyePos + flatLook * 12)

	if elapsed < CUTSCENE_ROLE_END then
		cam.CFrame = computeSideOrbitCF(char, hrp, elapsed)
	elseif elapsed < CUTSCENE_TOTAL then
		local t = math.clamp((elapsed - CUTSCENE_ROLE_END) / (CUTSCENE_TOTAL - CUTSCENE_ROLE_END), 0, 1)
		local ease = (t < 0.5) and (4 * t * t * t) or (1 - math.pow(-2 * t + 2, 3) / 2)
		local startCF = cutsceneFlyStartCF or computeSideOrbitCF(char, hrp, CUTSCENE_ROLE_END)
		cam.CFrame = startCF:Lerp(firstPersonCF, ease)
		if t > 0.68 then
			setCharLocalFade(char, math.clamp((t - 0.68) / 0.25, 0, 1))
		end
	else
		cam.CFrame = firstPersonCF
		cleanupCutscene(true)
		if role ~= "ADMIN" then
			localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
			localPlayer.CameraMinZoomDistance = 0.5
			localPlayer.CameraMaxZoomDistance = 0.5
		else
			localPlayer.CameraMode = Enum.CameraMode.Classic
			localPlayer.CameraMinZoomDistance = 0.5
			localPlayer.CameraMaxZoomDistance = 0.5
			adminFirstPersonHoldUntil = os.clock() + 0.15
		end
	end
end

-- ============================================================
-- ADMIN GHOST / SPECTATOR MODE CAVE SHELL VISION (Minecraft Spectator Style!)
-- Hides 6-sided solid voxel blocks client-side & renders ONLY air-facing interior cave faces
-- using greedy-merged slabs with the EXACT original Roblox block Materials (Slate/Basalt/WoodPlanks/CrackedLava)
-- and exact per-slice camera backface culling (228 slices total -> ~0.02ms/frame!), in a jet-black void!
-- ============================================================
local ghostVisionActive = false
local spectatorShellFolder: Folder? = nil
local spectatorSlices: {{axis: string, sign: number, plane: number, vis: boolean, parts: {BasePart}}} = {}
local spectatorBuildSeq = 0
local spectatorRebuildPending = false
local lastSpectatorRebuild = 0
local savedVaultStyles: {[BasePart]: {color: Color3, mat: Enum.Material, shadow: boolean}} = {}

local SPECTATOR_SLAB_THICK = 0.06
local SPECTATOR_BS = GameConfig.BLOCK_SIZE
local SPECTATOR_ORIGIN = GameConfig.MINE_ORIGIN

-- Axis, sign, and gentle directional shading for each of the 6 AirMask bits
local SPECTATOR_FACE_CFG = {
	[1]  = {shade = 0.90, axis = "X", sign =  1, uMax = GameConfig.GRID_Y, vMax = GameConfig.GRID_Z},
	[2]  = {shade = 0.90, axis = "X", sign = -1, uMax = GameConfig.GRID_Y, vMax = GameConfig.GRID_Z},
	[4]  = {shade = 1.00, axis = "Y", sign =  1, uMax = GameConfig.GRID_X, vMax = GameConfig.GRID_Z},
	[8]  = {shade = 0.68, axis = "Y", sign = -1, uMax = GameConfig.GRID_X, vMax = GameConfig.GRID_Z},
	[16] = {shade = 0.80, axis = "Z", sign =  1, uMax = GameConfig.GRID_X, vMax = GameConfig.GRID_Y},
	[32] = {shade = 0.80, axis = "Z", sign = -1, uMax = GameConfig.GRID_X, vMax = GameConfig.GRID_Y},
}

local function isSliceFrontFacing(axis: string, sign: number, plane: number, camPos: Vector3): boolean
	local c = (axis == "X") and camPos.X or ((axis == "Y") and camPos.Y or camPos.Z)
	if sign > 0 then
		return c > (plane - 0.04)
	else
		return c < (plane + 0.04)
	end
end

local function isGhostVoxelPart(inst: Instance): boolean
	if not inst:IsA("BasePart") then return false end
	if inst:GetAttribute("GX") ~= nil then return true end
	if inst.Name == "OreDetail" then return true end
	return false
end

local function isVaultWallPart(inst: Instance): boolean
	return inst:IsA("BasePart") and string.sub(inst.Name, 1, 5) == "Vault"
end

local function clearSpectatorShell()
	spectatorBuildSeq += 1
	spectatorRebuildPending = false
	table.clear(spectatorSlices)
	if spectatorShellFolder and spectatorShellFolder.Parent then
		spectatorShellFolder:Destroy()
	end
	spectatorShellFolder = nil
end

local function applyVaultVoidMode(enabled: boolean)
	if enabled then
		for _, desc in mineFolder:GetDescendants() do
			if isVaultWallPart(desc) then
				local p = desc :: BasePart
				if not savedVaultStyles[p] then
					savedVaultStyles[p] = {color = p.Color, mat = p.Material, shadow = p.CastShadow}
				end
				p.Color = Color3.fromRGB(0, 0, 0)
				p.Material = Enum.Material.SmoothPlastic
				p.CastShadow = false
			end
		end
	else
		for p, st in pairs(savedVaultStyles) do
			if p and p.Parent then
				p.Color = st.color
				p.Material = st.mat
				p.CastShadow = st.shadow
			end
		end
		table.clear(savedVaultStyles)
	end
end

local function rebuildSpectatorShellAsync()
	if not ghostVisionActive then return end
	spectatorBuildSeq += 1
	local mySeq = spectatorBuildSeq
	lastSpectatorRebuild = os.clock()

	task.spawn(function()
		local slices: {[number]: {[number]: {[number]: string}}} = {
			[1] = {}, [2] = {}, [4] = {}, [8] = {}, [16] = {}, [32] = {},
		}

		local children = mineFolder:GetChildren()
		for idx, child in ipairs(children) do
			if mySeq ~= spectatorBuildSeq or not ghostVisionActive then return end
			if child:IsA("BasePart") then
				local gx = child:GetAttribute("GX")
				local mask = child:GetAttribute("AirMask")
				if gx and type(mask) == "number" and mask > 0 then
					local gy = child:GetAttribute("GY") :: number
					local gz = child:GetAttribute("GZ") :: number
					local bt = tostring(child:GetAttribute("BlockType") or "Stone")

					local SLICE_STRIDE = 256
					if bit32.band(mask, 1) ~= 0 then
						local s = slices[1][gx]; if not s then s = {}; slices[1][gx] = s end
						s[gy * SLICE_STRIDE + gz] = bt
					end
					if bit32.band(mask, 2) ~= 0 then
						local s = slices[2][gx]; if not s then s = {}; slices[2][gx] = s end
						s[gy * SLICE_STRIDE + gz] = bt
					end
					if bit32.band(mask, 4) ~= 0 then
						local s = slices[4][gy]; if not s then s = {}; slices[4][gy] = s end
						s[gx * SLICE_STRIDE + gz] = bt
					end
					if bit32.band(mask, 8) ~= 0 then
						local s = slices[8][gy]; if not s then s = {}; slices[8][gy] = s end
						s[gx * SLICE_STRIDE + gz] = bt
					end
					if bit32.band(mask, 16) ~= 0 then
						local s = slices[16][gz]; if not s then s = {}; slices[16][gz] = s end
						s[gx * SLICE_STRIDE + gy] = bt
					end
					if bit32.band(mask, 32) ~= 0 then
						local s = slices[32][gz]; if not s then s = {}; slices[32][gz] = s end
						s[gx * SLICE_STRIDE + gy] = bt
					end
				end
			end
			if idx % 2000 == 0 then
				task.wait()
			end
		end

		if mySeq ~= spectatorBuildSeq or not ghostVisionActive then return end

		local newFolder = Instance.new("Folder")
		newFolder.Name = "AdminSpectatorCaveShell"
		local newSliceList = {}

		local cam = Workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or Vector3.zero

		local BS = SPECTATOR_BS
		local orig = SPECTATOR_ORIGIN
		local T = SPECTATOR_SLAB_THICK
		local halfBS = BS * 0.5
		local halfT = T * 0.5
		local created = 0

		for _, bit in ipairs({4, 8, 1, 2, 16, 32}) do
			local cfg = SPECTATOR_FACE_CFG[bit]
			local bySlice = slices[bit]
			local uMax, vMax = cfg.uMax, cfg.vMax
			local shade = cfg.shade
			local axis = cfg.axis
			local sign = cfg.sign
			local axisOrig = (axis == "X") and orig.X or ((axis == "Y") and orig.Y or orig.Z)

			for sliceCoord, grid2d in pairs(bySlice) do
				local planeWorld = axisOrig + (sliceCoord - 0.5) * BS + sign * halfBS
				local initVis = isSliceFrontFacing(axis, sign, planeWorld, camPos)
				local sliceParts: {BasePart} = {}
				local visited: {[number]: boolean} = {}

				local SLICE_STRIDE = 256
				for u = 1, uMax do
					for v = 1, vMax do
						local key = u * SLICE_STRIDE + v
						local bt = grid2d[key]
						if bt and not visited[key] then
							local dv = 1
							while v + dv <= vMax and grid2d[u * SLICE_STRIDE + (v + dv)] == bt and not visited[u * SLICE_STRIDE + (v + dv)] do
								dv += 1
							end
							local du = 1
							while u + du <= uMax do
								local canExpand = true
								for j = 0, dv - 1 do
									local k2 = (u + du) * SLICE_STRIDE + (v + j)
									if grid2d[k2] ~= bt or visited[k2] then
										canExpand = false
										break
									end
								end
								if canExpand then du += 1 else break end
							end
							for i = 0, du - 1 do
								for j = 0, dv - 1 do
									visited[(u + i) * SLICE_STRIDE + (v + j)] = true
								end
							end

							local uCenter = (u - 1 + du * 0.5) * BS
							local vCenter = (v - 1 + dv * 0.5) * BS
							local sCenter = (sliceCoord - 0.5) * BS + sign * (halfBS - halfT)
							local sz: Vector3
							local pos: Vector3
							if axis == "X" then
								sz = Vector3.new(T, du * BS, dv * BS)
								pos = orig + Vector3.new(sCenter, uCenter, vCenter)
							elseif axis == "Y" then
								sz = Vector3.new(du * BS, T, dv * BS)
								pos = orig + Vector3.new(uCenter, sCenter, vCenter)
							else
								sz = Vector3.new(du * BS, dv * BS, T)
								pos = orig + Vector3.new(uCenter, vCenter, sCenter)
							end

							local def = GameConfig.BLOCKS[bt] or GameConfig.BLOCKS.Stone
							local baseCol = def.Color
							local mat = def.Material or Enum.Material.Slate

							local part = Instance.new("Part")
							part.Name = "CaveFace"
							part.Anchored = true
							part.CanCollide = false
							part.CanQuery = false
							part.CanTouch = false
							part.CastShadow = false
							part.TopSurface = Enum.SurfaceType.Smooth
							part.BottomSurface = Enum.SurfaceType.Smooth
							part.Material = mat
							if bt == "MagmaRock" then
								part.Color = Color3.fromRGB(245, 96, 22)
							elseif def.IsOre and (bt == "Coal" or bt == "Iron" or bt == "Gold" or bt == "Diamond" or bt == "Emerald") then
								part.MaterialVariant = "ToonyOre" .. bt
								part.Color = Color3.new(shade, shade, shade)
							else
								part.Color = Color3.new(
									math.clamp(baseCol.R * shade, 0, 1),
									math.clamp(baseCol.G * shade, 0, 1),
									math.clamp(baseCol.B * shade, 0, 1)
								)
							end
							part.Transparency = 0
							part.LocalTransparencyModifier = initVis and 0 or 1
							part.Size = sz
							part.CFrame = CFrame.new(pos)
							part.Parent = newFolder

							table.insert(sliceParts, part)
							created += 1
							if created % 450 == 0 then
								task.wait()
								if mySeq ~= spectatorBuildSeq or not ghostVisionActive then
									newFolder:Destroy()
									return
								end
							end
						end
					end
				end

				if #sliceParts > 0 then
					table.insert(newSliceList, {
						axis = axis,
						sign = sign,
						plane = planeWorld,
						vis = initVis,
						parts = sliceParts,
					})
				end
			end
		end

		if mySeq ~= spectatorBuildSeq or not ghostVisionActive then
			newFolder:Destroy()
			return
		end

		local oldFolder = spectatorShellFolder
		spectatorShellFolder = newFolder
		spectatorSlices = newSliceList
		newFolder.Parent = Workspace
		if oldFolder and oldFolder.Parent then
			oldFolder:Destroy()
		end
	end)
end

local function scheduleSpectatorRebuild()
	if not ghostVisionActive or spectatorRebuildPending then return end
	spectatorRebuildPending = true
	local delaySec = math.max(0.45, 1.5 - (os.clock() - lastSpectatorRebuild))
	task.delay(delaySec, function()
		spectatorRebuildPending = false
		if ghostVisionActive then
			rebuildSpectatorShellAsync()
		end
	end)
end

mineFolder.DescendantAdded:Connect(function(desc)
	if not ghostVisionActive then return end
	if isGhostVoxelPart(desc) then
		(desc :: BasePart).LocalTransparencyModifier = 1
		if desc:GetAttribute("GX") ~= nil then
			scheduleSpectatorRebuild()
		end
	elseif isVaultWallPart(desc) then
		applyVaultVoidMode(true)
	end
end)

mineFolder.ChildRemoved:Connect(function(child)
	if ghostVisionActive and child:IsA("BasePart") and child:GetAttribute("GX") ~= nil then
		scheduleSpectatorRebuild()
	end
end)

local function setAdminGhostVision(enabled: boolean)
	if ghostVisionActive == enabled then return end
	ghostVisionActive = enabled

	if enabled then
		applyVaultVoidMode(true)
		for _, desc in mineFolder:GetDescendants() do
			if isGhostVoxelPart(desc) then
				(desc :: BasePart).LocalTransparencyModifier = 1
			end
		end
		rebuildSpectatorShellAsync()
	else
		clearSpectatorShell()
		applyVaultVoidMode(false)
		for _, desc in mineFolder:GetDescendants() do
			if desc:IsA("BasePart") and desc.LocalTransparencyModifier ~= 0 then
				desc.LocalTransparencyModifier = 0
			end
		end
	end
end

local function updateAdminGhostNearCamera()
	if not ghostVisionActive or #spectatorSlices == 0 then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position

	-- Exact O(slices) camera-plane backface culling: flips only when camera crosses a voxel plane!
	for _, sl in ipairs(spectatorSlices) do
		local nowVis = isSliceFrontFacing(sl.axis, sl.sign, sl.plane, camPos)
		if nowVis ~= sl.vis then
			sl.vis = nowVis
			local mod = nowVis and 0 or 1
			for _, p in ipairs(sl.parts) do
				if p.Parent then
					p.LocalTransparencyModifier = mod
				end
			end
		end
	end
end

-- ============================================================
-- FIRST-PERSON BLOCKY ARM + PICKAXE VIEWMODEL & WEIGHTED SWING ENGINE
-- Shows the player clearly holding their equipped pickaxe in 1st-person,
-- winds up on LMB press/hold, and slams forward with synchronized impact VFX & hit-stop!
-- ============================================================
local vmModel: Model? = nil
local vmToolName: string = ""
local vmParts: {{part: BasePart, rel: CFrame}} = {}
local vmArmParts: {hand: BasePart?, sleeve: BasePart?} = {}

local vmSwingActive = false
local vmSwingElapsed = 0
local vmSwingDuration = 0.28
local vmSwingStruck = false
local vmSwingHitSolid = false
local vmWalkPhase = 0
local vmIdleTime = 0
local vmLastCamLook: Vector3? = nil
local vmSwayX = 0
local vmSwayY = 0

local VM_SCALE = 0.34
-- Clean Minecraft-proportioned poses relative to Camera CFrame (forearm anchored bottom-right, pickaxe head always crisp & visible on strike!)
local VM_IDLE_CF   = CFrame.new(0.84, -0.66, -1.36) * CFrame.Angles(math.rad(-10), math.rad(18), math.rad(6))
local VM_WINDUP_CF = CFrame.new(1.02, -0.20, -1.10) * CFrame.Angles(math.rad(44),  math.rad(10), math.rad(18))
local VM_IMPACT_CF = CFrame.new(0.44, -0.54, -1.68) * CFrame.Angles(math.rad(-56), math.rad(30), math.rad(-16))
local VM_RECOIL_CF = CFrame.new(0.62, -0.56, -1.50) * CFrame.Angles(math.rad(-34), math.rad(24), math.rad(-4))

local hiddenRealTool: Tool? = nil

local function setRealToolLocalHidden(tool: Tool?, hidden: boolean)
	if hiddenRealTool and hiddenRealTool ~= tool then
		if hiddenRealTool.Parent then
			for _, d in ipairs(hiddenRealTool:GetDescendants()) do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 0
				end
			end
		end
		hiddenRealTool = nil
	end
	if tool and tool.Parent then
		local mod = hidden and 1 or 0
		for _, d in ipairs(tool:GetDescendants()) do
			if d:IsA("BasePart") and d.LocalTransparencyModifier ~= mod then
				d.LocalTransparencyModifier = mod
			end
		end
		hiddenRealTool = hidden and tool or nil
	end
end

local function destroyPickaxeViewModel()
	setRealToolLocalHidden(nil, false)
	if vmModel then
		vmModel:Destroy()
		vmModel = nil
	end
	vmToolName = ""
	table.clear(vmParts)
	vmArmParts.hand = nil
	vmArmParts.sleeve = nil
end

local function getEquippedPickaxeTool(char: Model?): Tool?
	if not char then return nil end
	for _, ch in ipairs(char:GetChildren()) do
		if ch:IsA("Tool") and string.find(ch.Name, "Pickaxe", 1, true) then
			return ch
		end
	end
	local bp = localPlayer:FindFirstChildOfClass("Backpack")
	if bp then
		for _, ch in ipairs(bp:GetChildren()) do
			if ch:IsA("Tool") and string.find(ch.Name, "Pickaxe", 1, true) then
				return ch
			end
		end
	end
	return nil
end

local function buildPickaxeViewModel(toolTemplate: Tool, char: Model?)
	destroyPickaxeViewModel()
	local cam = Workspace.CurrentCamera
	if not cam then return end

	local srcHandle = toolTemplate:FindFirstChild("Handle")
	if not srcHandle or not srcHandle:IsA("BasePart") then return end

	local model = Instance.new("Model")
	model.Name = "PickaxeViewModel"
	model.Parent = cam
	vmModel = model
	vmToolName = toolTemplate.Name

	-- Pivot around lower-mid handle grip point (Y = -0.68 in source Handle local space)
	local gripLocalCF = srcHandle.CFrame * CFrame.new(0, -0.68, 0)

	for _, d in ipairs(toolTemplate:GetDescendants()) do
		if d:IsA("BasePart") then
			if d == srcHandle and d.Transparency >= 0.99 then
				continue
			end
			local srcWeld = d:FindFirstChildOfClass("Weld")
			local rawRel: CFrame
			if srcWeld and srcWeld.Part0 == srcHandle then
				rawRel = CFrame.new(0, 0.68, 0) * srcWeld.C0 * srcWeld.C1:Inverse()
			else
				rawRel = gripLocalCF:ToObjectSpace(d.CFrame)
			end
			local clone = d:Clone()
			for _, sub in ipairs(clone:GetChildren()) do
				if sub:IsA("JointInstance") or sub:IsA("WeldConstraint") or sub:IsA("Script") or sub:IsA("LocalScript") or sub:IsA("TouchTransmitter") then
					sub:Destroy()
				end
			end
			clone.Anchored = true
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.CastShadow = false
			clone.Massless = true
			clone.LocalTransparencyModifier = 0
			clone.Size = d.Size * VM_SCALE
			local scaledRel = CFrame.new(rawRel.Position * VM_SCALE) * rawRel.Rotation
			clone.Parent = model
			table.insert(vmParts, {part = clone, rel = scaledRel})
		end
	end

	-- Classic blocky Minecraft/Roblox right forearm & hand gripping the pickaxe handle!
	local skinCol = Color3.fromRGB(238, 198, 158)
	local sleeveCol = Color3.fromRGB(48, 156, 192)
	if char then
		local rHand = char:FindFirstChild("RightHand") or char:FindFirstChild("RightLowerArm") or char:FindFirstChild("Right Arm")
		if rHand and rHand:IsA("BasePart") then skinCol = rHand.Color end
		local uTorso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if uTorso and uTorso:IsA("BasePart") then sleeveCol = uTorso.Color end
	end

	local handPart = Instance.new("Part")
	handPart.Name = "BlockyHand"
	handPart.Anchored = true
	handPart.CanCollide = false
	handPart.CanQuery = false
	handPart.CanTouch = false
	handPart.CastShadow = false
	handPart.Material = Enum.Material.SmoothPlastic
	handPart.TopSurface = Enum.SurfaceType.Smooth
	handPart.BottomSurface = Enum.SurfaceType.Smooth
	handPart.Color = skinCol
	handPart.Size = Vector3.new(0.21, 0.21, 0.42)
	handPart.Parent = model
	local handRel = CFrame.new(0.06, -0.10, 0.16) * CFrame.Angles(math.rad(26), math.rad(16), math.rad(-8))
	table.insert(vmParts, {part = handPart, rel = handRel})
	vmArmParts.hand = handPart

	local sleevePart = Instance.new("Part")
	sleevePart.Name = "BlockySleeve"
	sleevePart.Anchored = true
	sleevePart.CanCollide = false
	sleevePart.CanQuery = false
	sleevePart.CanTouch = false
	sleevePart.CastShadow = false
	sleevePart.Material = Enum.Material.SmoothPlastic
	sleevePart.TopSurface = Enum.SurfaceType.Smooth
	sleevePart.BottomSurface = Enum.SurfaceType.Smooth
	sleevePart.Color = sleeveCol
	sleevePart.Size = Vector3.new(0.24, 0.24, 0.66)
	sleevePart.Parent = model
	local sleeveRel = handRel * CFrame.new(0, 0, 0.55)
	table.insert(vmParts, {part = sleevePart, rel = sleeveRel})
	vmArmParts.sleeve = sleevePart
end

local function updateFirstPersonPickaxeViewModel(dt: number, showVM: boolean, char: Model?, hum: Humanoid?, hrp: BasePart?, canMine: boolean)
	local cam = Workspace.CurrentCamera
	if not showVM or not cam then
		destroyPickaxeViewModel()
		vmSwingActive = false
		swingPendingClick = false
		return
	end

	local equippedTool = getEquippedPickaxeTool(char)
	if not equippedTool then
		destroyPickaxeViewModel()
		vmSwingActive = false
		return
	end

	-- Hide the real 3rd-person Tool parts locally so ONLY our clean 1st-person ViewModel renders (zero double pickaxe!)
	setRealToolLocalHidden(equippedTool, true)

	-- Rebuild ViewModel automatically if tool upgraded (Wood -> Stone -> Iron -> Gold -> Diamond) or camera reset
	if not vmModel or vmModel.Parent ~= cam or vmToolName ~= equippedTool.Name then
		buildPickaxeViewModel(equippedTool, char)
		setRealToolLocalHidden(equippedTool, true)
	end
	if not vmModel then return end

	-- Trigger new full swing cycle (Windup -> BAM Strike -> Recoil -> Recovery) on click or hold!
	if canMine and (not vmSwingActive) and (isMiningHeld or swingPendingClick) then
		vmSwingActive = true
		vmSwingElapsed = 0
		vmSwingStruck = false
		vmSwingHitSolid = false
		swingPendingClick = false
		if localPlayer:GetAttribute("CheatFastMine") == true then
			vmSwingDuration = 0.15
		elseif localPlayer:GetAttribute("HasHasteGloves") == true then
			vmSwingDuration = 0.23
		else
			vmSwingDuration = 0.32
		end
	end

	-- Compute smooth camera inertia sway + gentle Minecraft walk bob & idle breathing
	vmIdleTime += dt
	local curLook = cam.CFrame.LookVector
	if vmLastCamLook then
		local delta = curLook - vmLastCamLook
		local rightDelta = delta:Dot(cam.CFrame.RightVector)
		local upDelta = delta:Dot(cam.CFrame.UpVector)
		vmSwayX = vmSwayX + (math.clamp(-rightDelta * 0.45, -0.09, 0.09) - vmSwayX) * math.min(1, dt * 14)
		vmSwayY = vmSwayY + (math.clamp(-upDelta * 0.45, -0.07, 0.07) - vmSwayY) * math.min(1, dt * 14)
	end
	vmLastCamLook = curLook

	local moveMag = (hum and hum.MoveDirection.Magnitude or 0)
	if moveMag > 0.08 then
		vmWalkPhase += dt * (8.5 + math.min(6, (hum and hum.WalkSpeed or 16) * 0.22))
	end
	local bobX = (moveMag > 0.08) and (math.cos(vmWalkPhase) * 0.042) or (math.sin(vmIdleTime * 1.8) * 0.008)
	local bobY = (moveMag > 0.08) and (math.abs(math.sin(vmWalkPhase)) * -0.048) or (math.cos(vmIdleTime * 2.4) * 0.012)
	local motionCF = CFrame.new(bobX + vmSwayX, bobY + vmSwayY, 0)

	local poseCF = VM_IDLE_CF

	if vmSwingActive then
		vmSwingElapsed += dt
		local u = math.clamp(vmSwingElapsed / math.max(0.08, vmSwingDuration), 0, 1)

		if u < 0.38 then
			-- Phase 1: Expressive Windup (pulls pickaxe clearly back & up before slamming!)
			local t = u / 0.38
			local ease = 1 - (1 - t) * (1 - t)
			poseCF = VM_IDLE_CF:Lerp(VM_WINDUP_CF, ease)
		elseif u < 0.54 then
			-- Phase 2: Snappy Accelerated Downward Slam ("BAM!")
			local t = (u - 0.38) / 0.16
			local ease = t * t * t
			poseCF = VM_WINDUP_CF:Lerp(VM_IMPACT_CF, ease)
		else
			-- Exact Contact Moment ("BAM!"): fire server mine hit & instant local impact sparks/chips!
			if not vmSwingStruck then
				vmSwingStruck = true
				if canMine and hrp then
					local target, hitPos, hitNormal = getAimedMineBlock()
					if target and hitPos and hitNormal then
						local maxRange = (localPlayer:GetAttribute("CheatSpeedReach") == true)
							and GameConfig.REACH_MINING_RANGE or GameConfig.BASE_MINING_RANGE
						if (hrp.Position - target.Position).Magnitude <= maxRange then
							local gx = target:GetAttribute("GX")
							local gy = target:GetAttribute("GY")
							local gz = target:GetAttribute("GZ")
							if gx and gy and gz then
								vmSwingHitSolid = true
								lastSendTime = os.clock()
								lastLocalImpactKey = string.format("%d_%d_%d", gx, gy, gz)
								lastLocalImpactTime = lastSendTime
								local dispType = tostring(target:GetAttribute("BlockType") or "Stone")
								-- Instant zero-latency impact feedback synced right to the pickaxe slam!
								triggerMineCameraPunch(1.02)
								pulseStruckBlock(gx, gy, gz, hitNormal)
								spawnHitChipAndSparkVFX(hitPos, hitNormal, dispType)
								MineBlockRequest:FireServer(gx, gy, gz, hitPos, hitNormal)
							end
						end
					end
				end
			end

			if u < 0.64 then
				-- Phase 3a: Tactile Hit-Stop Crunch on solid rock contact!
				if vmSwingHitSolid then
					local vib = math.sin(u * 190) * 0.018
					poseCF = VM_IMPACT_CF * CFrame.new(vib, -math.abs(vib), 0)
				else
					local t = (u - 0.54) / 0.10
					poseCF = VM_IMPACT_CF:Lerp(VM_RECOIL_CF, t)
				end
			elseif u < 0.76 then
				-- Phase 3b: Crisp Stone Recoil Bounce
				local t = (u - 0.64) / 0.12
				local ease = 1 - (1 - t) * (1 - t)
				poseCF = VM_IMPACT_CF:Lerp(VM_RECOIL_CF, ease)
			else
				-- Phase 4: Smooth Return to Ready Hold Stance
				local t = (u - 0.76) / 0.24
				local ease = 1 - (1 - t) * (1 - t) * (1 - t)
				poseCF = VM_RECOIL_CF:Lerp(VM_IDLE_CF, ease)
			end
		end

		if vmSwingElapsed >= vmSwingDuration then
			vmSwingActive = false
			vmSwingStruck = false
			vmSwingHitSolid = false
		end
	end

	local worldRootCF = cam.CFrame * motionCF * poseCF
	for _, entry in ipairs(vmParts) do
		if entry.part.Parent then
			entry.part.CFrame = worldRootCF * entry.rel
		end
	end
end

-- ============================================================
-- LIVING MINECRAFT VILLAGER PROCEDURAL ANIMATION ENGINE
-- Animates Lobby Armorer & Underground Mine Trader NPCs at 60 FPS:
-- breathing, folded-arm sway, periodic eyelid blinking, curious idle look-around,
-- smooth player eye-contact tracking, friendly greeting nods, & emerald purchase sparkles!
-- ============================================================
type VillagerPartRef = {part: BasePart, rel: CFrame, baseSize: Vector3}
type VillagerRig = {
	model: Model,
	baseCF: CFrame,
	scale: number,
	phase: number,
	torsoParts: {VillagerPartRef},
	armParts: {VillagerPartRef},
	headParts: {VillagerPartRef},
	eyelidL: VillagerPartRef?,
	eyelidR: VillagerPartRef?,
	unibrow: VillagerPartRef?,
	emerald: VillagerPartRef?,
	-- Smoothed state
	curHeadYaw: number,
	curHeadPitch: number,
	curHeadRoll: number,
	curTorsoYaw: number,
	curTorsoLean: number,
	curArmLift: number,
	curBrowLift: number,
	-- Event timers
	blinkCooldown: number,
	blinkElapsed: number,
	blinkDouble: boolean,
	greetTimer: number,
	greetCooldown: number,
	celebrateTimer: number,
	wasNear: boolean,
}

local villagerRigs: {[Model]: VillagerRig} = {}

local function spawnVillagerHappySparkles(headCenter: Vector3)
	local host = Instance.new("Part")
	host.Name = "VillagerSparkleHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(2.2, 2.2, 2.2)
	host.Position = headCenter
	host.Parent = mineVfxFolder
	Debris:AddItem(host, 2.2)

	local pe = Instance.new("ParticleEmitter")
	pe.Name = "HappyVillagerEmerald"
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(115, 255, 148)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(48, 224, 108)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 255, 180)),
	})
	pe.LightEmission = 0.75
	pe.LightInfluence = 0.2
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.45, 0.30),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(0.75, 1.35)
	pe.Speed = NumberRange.new(1.8, 4.2)
	pe.SpreadAngle = Vector2.new(75, 75)
	pe.Acceleration = Vector3.new(0, 2.6, 0)
	pe.Drag = 2.4
	pe.RotSpeed = NumberRange.new(-90, 90)
	pe.Rate = 0
	pe.Parent = host
	pe:Emit(16)
end

local function registerVillagerNPC(npc: Model)
	if villagerRigs[npc] then return end
	if npc:GetAttribute("IsVillagerNPC") ~= true then return end

	local root = npc:FindFirstChild("VillagerRoot")
	local torsoGrp = npc:FindFirstChild("TorsoGroup")
	local armsGrp  = npc:FindFirstChild("ArmsGroup")
	local headGrp  = npc:FindFirstChild("HeadGroup")
	if not (root and root:IsA("BasePart") and torsoGrp and armsGrp and headGrp) then return end

	local s = tonumber(npc:GetAttribute("VillagerScale")) or 1.0
	local baseCF = root.CFrame * CFrame.new(0, -0.2 * s, 0)
	local baseTorsoPivot = baseCF * CFrame.new(0, 2.12 * s, 0)
	local baseArmPivot   = baseCF * CFrame.new(0, 3.68 * s, -0.25 * s)
	local baseHeadPivot  = baseCF * CFrame.new(0, 4.56 * s, 0)

	local rig: VillagerRig = {
		model = npc,
		baseCF = baseCF,
		scale = s,
		phase = (math.abs(baseCF.Position.X * 1.7 + baseCF.Position.Z * 2.3) % 6.28),
		torsoParts = {},
		armParts = {},
		headParts = {},
		eyelidL = nil,
		eyelidR = nil,
		unibrow = nil,
		emerald = nil,
		curHeadYaw = 0,
		curHeadPitch = 0,
		curHeadRoll = 0,
		curTorsoYaw = 0,
		curTorsoLean = 0,
		curArmLift = 0,
		curBrowLift = 0,
		blinkCooldown = 2.0 + math.random() * 2.5,
		blinkElapsed = -1,
		blinkDouble = false,
		greetTimer = 0,
		greetCooldown = 0,
		celebrateTimer = 0,
		wasNear = false,
	}

	for _, d in ipairs(torsoGrp:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			table.insert(rig.torsoParts, {part = d, rel = baseTorsoPivot:ToObjectSpace(d.CFrame), baseSize = d.Size})
		end
	end
	for _, d in ipairs(armsGrp:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local ref: VillagerPartRef = {part = d, rel = baseArmPivot:ToObjectSpace(d.CFrame), baseSize = d.Size}
			if d.Name == "OfferedEmerald" then
				rig.emerald = ref
			else
				table.insert(rig.armParts, ref)
			end
		end
	end
	for _, d in ipairs(headGrp:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local ref: VillagerPartRef = {part = d, rel = baseHeadPivot:ToObjectSpace(d.CFrame), baseSize = d.Size}
			if d.Name == "EyelidL" then
				rig.eyelidL = ref
			elseif d.Name == "EyelidR" then
				rig.eyelidR = ref
			elseif d.Name == "Unibrow" then
				rig.unibrow = ref
			else
				table.insert(rig.headParts, ref)
			end
		end
	end

	if #rig.torsoParts == 0 or #rig.armParts == 0 or #rig.headParts == 0 then
		-- StreamingEnabled may still be streaming child parts in; retry automatically on next discovery tick!
		return
	end

	villagerRigs[npc] = rig
end

local function scanForVillagerNPCs()
	for _, tagged in ipairs(CollectionService:GetTagged("VillagerNPC")) do
		if tagged:IsA("Model") and not villagerRigs[tagged] then
			registerVillagerNPC(tagged)
		end
	end
	local lobbyF = Workspace:FindFirstChild("Lobby")
	if lobbyF then
		local shop = lobbyF:FindFirstChild("ShopStall")
		local v = shop and shop:FindFirstChild("VillagerNPC")
		if v and v:IsA("Model") and not villagerRigs[v] then
			registerVillagerNPC(v)
		end
	end
	local arch = mineFolder and mineFolder:FindFirstChild("MineArchitecture")
	local trader = arch and arch:FindFirstChild("MineTrader")
	local tv = trader and trader:FindFirstChild("VillagerNPC")
	if tv and tv:IsA("Model") and not villagerRigs[tv] then
		registerVillagerNPC(tv)
	end
end

local function triggerNearestVillagerReaction(kind: string)
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local bestRig: VillagerRig? = nil
	local bestDist = 26
	for npc, rig in pairs(villagerRigs) do
		if npc.Parent then
			local d = (rig.baseCF.Position - hrp.Position).Magnitude
			if d < bestDist then
				bestDist = d
				bestRig = rig
			end
		end
	end
	if not bestRig then return end

	if kind == "CELEBRATE" then
		bestRig.celebrateTimer = 1.45
		bestRig.greetTimer = 0
		spawnVillagerHappySparkles((bestRig.baseCF * CFrame.new(0, 6.2 * bestRig.scale, -0.4 * bestRig.scale)).Position)
	elseif kind == "GREET" then
		bestRig.greetTimer = 0.95
	end
end

-- Initial scan + CollectionService + Streaming-safe automatic registration for Lobby Armorer & Mine Trader NPCs
scanForVillagerNPCs()
CollectionService:GetInstanceAddedSignal("VillagerNPC"):Connect(function(inst)
	if inst:IsA("Model") then
		task.defer(function()
			if inst.Parent then registerVillagerNPC(inst) end
		end)
	end
end)
Workspace.DescendantAdded:Connect(function(desc)
	if desc:IsA("Model") and desc:GetAttribute("IsVillagerNPC") == true then
		task.defer(function()
			task.wait(0.15)
			if desc.Parent then registerVillagerNPC(desc) end
		end)
	end
end)
Workspace.DescendantRemoving:Connect(function(desc)
	if villagerRigs[desc :: any] then
		villagerRigs[desc :: any] = nil
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
	if player == localPlayer and (prompt.Name == "OpenShopPrompt" or prompt.Name == "TraderOpenPrompt") then
		triggerNearestVillagerReaction("GREET")
	end
end)

local lastKnownOwnedCount: number? = nil
if ProfileSyncRemote and ProfileSyncRemote:IsA("RemoteEvent") then
	ProfileSyncRemote.OnClientEvent:Connect(function(data)
		if type(data) == "table" and type(data.Owned) == "table" then
			local cnt = 0
			for _, v in pairs(data.Owned) do if v then cnt += 1 end end
			if lastKnownOwnedCount ~= nil and cnt > lastKnownOwnedCount then
				triggerNearestVillagerReaction("CELEBRATE")
			end
			lastKnownOwnedCount = cnt
		end
	end)
end

local lastKnownRoundUpgCount: number? = nil
if GameStateRemote and GameStateRemote:IsA("RemoteEvent") then
	GameStateRemote.OnClientEvent:Connect(function(state)
		if type(state) == "table" then
			if type(state.roundUpgrades) == "table" then
				local cnt = 0
				for _, v in pairs(state.roundUpgrades) do if v then cnt += 1 end end
				if lastKnownRoundUpgCount ~= nil and cnt > lastKnownRoundUpgCount then
					triggerNearestVillagerReaction("CELEBRATE")
				end
				lastKnownRoundUpgCount = cnt
			else
				lastKnownRoundUpgCount = 0
			end
		end
	end)
end

local villagerAnimTime = 0
local villagerScanAccum = 0
local function updateVillagerNPCAnimations(dt: number)
	villagerAnimTime += dt
	villagerScanAccum += dt
	if villagerScanAccum >= 0.75 then
		villagerScanAccum = 0
		scanForVillagerNPCs()
	end
	local cam = Workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position
	local myChar = localPlayer.Character
	local myHead = myChar and (myChar:FindFirstChild("Head") or myChar:FindFirstChild("HumanoidRootPart"))
	local myPos = (myHead and myHead:IsA("BasePart")) and myHead.Position or camPos

	for npc, rig in pairs(villagerRigs) do
		if not npc.Parent or not rig.headParts[1] or not rig.headParts[1].part.Parent then
			villagerRigs[npc] = nil
			continue
		end

		local s = rig.scale
		local rootPos = rig.baseCF.Position
		-- Skip animation math if player is in a completely different zone (> 85 studs away)
		if camPos and (rootPos - camPos).Magnitude > 85 then
			continue
		end

		local t = villagerAnimTime + rig.phase
		if rig.greetCooldown > 0 then rig.greetCooldown -= dt end

		-- 1. Check nearby player eye-contact tracking (checks localPlayer first, then any other visible player)
		local targetEyePos: Vector3? = nil
		local targetDist = 18.0
		if myPos then
			local d = (myPos - rootPos).Magnitude
			if d < targetDist then
				targetDist = d
				targetEyePos = myPos
			end
		end
		if not targetEyePos then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= localPlayer and p.Character then
					local ph = p.Character:FindFirstChild("Head") or p.Character:FindFirstChild("HumanoidRootPart")
					if ph and ph:IsA("BasePart") then
						local d = (ph.Position - rootPos).Magnitude
						if d < targetDist then
							targetDist = d
							targetEyePos = ph.Position
						end
					end
				end
			end
		end

		-- Friendly automatic greeting nod when player first walks up to the counter!
		local isClose = (targetEyePos ~= nil and targetDist <= 11.5)
		if isClose and not rig.wasNear and rig.greetCooldown <= 0 and rig.celebrateTimer <= 0 then
			rig.greetTimer = 0.90
			rig.greetCooldown = 8.5
		end
		rig.wasNear = isClose

		-- 2. Target Head & Torso angles (smooth player tracking OR curious Minecraft idle look-around!)
		local goalHeadYaw = math.sin(t * 0.62) * 16 + math.sin(t * 1.17) * 5
		local goalHeadPitch = math.sin(t * 0.88) * 3.5
		local goalHeadRoll = math.sin(t * 0.72) * 3.0
		local goalTorsoYaw = goalHeadYaw * 0.25
		local goalTorsoLean = 0
		local goalArmLift = 0
		local goalBrowLift = 0

		if targetEyePos then
			local neckWorld = (rig.baseCF * CFrame.new(0, 5.55 * s, 0)).Position
			local relVec = rig.baseCF:VectorToObjectSpace(targetEyePos - neckWorld)
			-- Only look when player is roughly in front/side hemisphere of the stall
			if relVec.Z < 3.5 then
				local horiz = math.max(0.5, math.sqrt(relVec.X * relVec.X + relVec.Z * relVec.Z))
				local yawDeg = math.clamp(math.deg(math.atan2(-relVec.X, math.max(0.2, -relVec.Z))), -54, 54)
				local pitchDeg = math.clamp(math.deg(math.atan2(relVec.Y, horiz)), -18, 22)
				goalHeadYaw = yawDeg
				goalHeadPitch = pitchDeg
				goalHeadRoll = math.clamp(yawDeg * -0.07, -4.5, 4.5)
				goalTorsoYaw = math.clamp(yawDeg * 0.30, -16, 16)
				goalTorsoLean = isClose and -3.5 or -1.5
				goalArmLift = isClose and 6.5 or 2.5
				goalBrowLift = isClose and 0.032 or 0.012
			end
		end

		-- 3. Overlay Greeting ("Hrmm!") and Trade Celebration ("Hrmm-hmm!" hop + double-nod!)
		local hopY = 0
		if rig.celebrateTimer > 0 then
			rig.celebrateTimer = math.max(0, rig.celebrateTimer - dt)
			local prog = 1 - (rig.celebrateTimer / 1.45)
			local env = math.sin(prog * math.pi)
			hopY = math.abs(math.sin(prog * math.pi * 2)) * 0.34 * s * (0.4 + 0.6 * env)
			goalHeadPitch += math.sin(prog * math.pi * 4) * -14 * env
			goalHeadRoll += math.sin(prog * math.pi * 2) * 8 * env
			goalArmLift += 22 * env + math.sin(prog * math.pi * 4) * 7 * env
			goalBrowLift += 0.065 * env
		elseif rig.greetTimer > 0 then
			rig.greetTimer = math.max(0, rig.greetTimer - dt)
			local prog = 1 - (rig.greetTimer / 0.90)
			local nodEnv = math.sin(prog * math.pi)
			goalHeadPitch += -13 * math.sin(prog * math.pi * 2) * nodEnv
			goalArmLift += 11 * nodEnv
			goalBrowLift += 0.055 * nodEnv
		end

		-- Smooth exponential damping for silky lifelike motion
		local kHead = math.min(1, dt * 8.5)
		local kBody = math.min(1, dt * 5.5)
		rig.curHeadYaw   += (goalHeadYaw   - rig.curHeadYaw)   * kHead
		rig.curHeadPitch += (goalHeadPitch - rig.curHeadPitch) * kHead
		rig.curHeadRoll  += (goalHeadRoll  - rig.curHeadRoll)  * kHead
		rig.curTorsoYaw  += (goalTorsoYaw  - rig.curTorsoYaw)  * kBody
		rig.curTorsoLean += (goalTorsoLean - rig.curTorsoLean) * kBody
		rig.curArmLift   += (goalArmLift   - rig.curArmLift)   * kHead
		rig.curBrowLift  += (goalBrowLift  - rig.curBrowLift)  * math.min(1, dt * 11)

		-- 4. Natural Periodic Eyelid Blinking (with occasional double-blink!)
		local blinkFrac = 0
		if rig.blinkElapsed >= 0 then
			rig.blinkElapsed += dt
			local blinkDur = 0.13
			if rig.blinkElapsed >= blinkDur then
				if rig.blinkDouble then
					rig.blinkDouble = false
					rig.blinkElapsed = -0.09 -- tiny open gap before second blink
				else
					rig.blinkElapsed = -1
					rig.blinkCooldown = 2.6 + math.random() * 3.0
				end
			else
				blinkFrac = math.sin((rig.blinkElapsed / blinkDur) * math.pi)
			end
		elseif rig.blinkElapsed > -0.5 then
			-- Gap between double-blink
			rig.blinkElapsed += dt
			if rig.blinkElapsed >= 0 then rig.blinkElapsed = 0 end
		else
			rig.blinkCooldown -= dt
			if rig.blinkCooldown <= 0 then
				rig.blinkElapsed = 0
				rig.blinkDouble = (math.random() < 0.22)
			end
		end

		-- 5. Apply Hierarchical Transforms: Base -> Torso (breath + hop + turn) -> Arms & Head!
		local breathY = math.sin(t * 2.15) * 0.052 * s
		local torsoPivotCF = rig.baseCF
			* CFrame.new(0, 2.12 * s + breathY + hopY, 0)
			* CFrame.Angles(math.rad(rig.curTorsoLean), math.rad(rig.curTorsoYaw), 0)

		for _, ref in ipairs(rig.torsoParts) do
			if ref.part.Parent then
				ref.part.CFrame = torsoPivotCF * ref.rel
			end
		end

		local armBreathPitch = math.sin(t * 2.15 - 0.65) * 2.4 + rig.curArmLift
		local armPivotCF = torsoPivotCF
			* CFrame.new(0, (3.68 - 2.12) * s, -0.25 * s)
			* CFrame.Angles(math.rad(armBreathPitch), 0, 0)

		for _, ref in ipairs(rig.armParts) do
			if ref.part.Parent then
				ref.part.CFrame = armPivotCF * ref.rel
			end
		end
		if rig.emerald and rig.emerald.part.Parent then
			local gemBob = math.sin(t * 3.2) * (isClose and 0.09 or 0.04) * s
			local gemSpin = CFrame.Angles(0, t * (isClose and 1.8 or 0.7), 0)
			rig.emerald.part.CFrame = armPivotCF * (rig.emerald.rel * CFrame.new(0, gemBob, 0) * gemSpin)
		end

		local headLocalYaw = rig.curHeadYaw - rig.curTorsoYaw
		local headPivotCF = torsoPivotCF
			* CFrame.new(0, (4.56 - 2.12) * s, 0)
			* CFrame.Angles(math.rad(rig.curHeadPitch - rig.curTorsoLean * 0.6), math.rad(headLocalYaw), math.rad(rig.curHeadRoll))

		for _, ref in ipairs(rig.headParts) do
			if ref.part.Parent then
				ref.part.CFrame = headPivotCF * ref.rel
			end
		end

		if rig.unibrow and rig.unibrow.part.Parent then
			rig.unibrow.part.CFrame = headPivotCF * (rig.unibrow.rel * CFrame.new(0, rig.curBrowLift * s, 0))
		end

		-- Scale & slide upper eyelids cleanly downward over sclera/iris during blink!
		for _, lidRef in ipairs({rig.eyelidL, rig.eyelidR}) do
			if lidRef and lidRef.part.Parent then
				local extraH = blinkFrac * 0.28 * s
				lidRef.part.Size = Vector3.new(lidRef.baseSize.X, lidRef.baseSize.Y + extraH, lidRef.baseSize.Z)
				lidRef.part.CFrame = headPivotCF * (lidRef.rel * CFrame.new(0, -extraH * 0.5, 0))
			end
		end
	end
end

RunService.RenderStepped:Connect(function(dt)
	updateShredderRotors(dt)

	local phase = localPlayer:GetAttribute("GamePhase")
	local role  = localPlayer:GetAttribute("GameRole")
	local vanished = localPlayer:GetAttribute("AdminVanished") == true
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	-- Trigger Round Start Intro Cutscene when entering a brand new round (NOT returning from Trial!)
	if phase == "MINING" and lastPhaseSeen ~= "MINING" and lastPhaseSeen ~= "TRIAL" then
		if role == "ADMIN" or role == "CHEATER" or role == "DIGGER" then
			startRoundIntroCutscene(role)
		end
	elseif phase ~= "MINING" and cutsceneActive then
		cleanupCutscene(true)
	end

	if cutsceneActive then
		stepRoundIntroCutscene(phase, role, char, hrp)
	end

	-- Zero-drift pickaxe impact shake via Humanoid.CameraOffset (always returns to exact Vector3.zero, never tilts camera!)
	if hum then
		if cameraShakeElapsed < cameraShakeDuration and cameraShakeAmp > 0.001 then
			cameraShakeElapsed += dt
			local t = math.clamp(cameraShakeElapsed / cameraShakeDuration, 0, 1)
			local env = (1 - t) * (1 - t)
			local sx = math.sin(cameraShakeElapsed * 72) * cameraShakeAmp * env * 0.65
			local sy = math.cos(cameraShakeElapsed * 58) * cameraShakeAmp * env
			hum.CameraOffset = Vector3.new(sx, sy, 0)
		elseif hum.CameraOffset ~= Vector3.zero then
			hum.CameraOffset = Vector3.zero
			cameraShakeAmp = 0
		end
	end

	-- Underground Cave Atmosphere & Camera Perspective Rules:
	-- Lobby / Trial / Round End -> 3rd person allowed; Active Mining -> strictly 1st person for everyone EXCEPT Admin!
	local undergroundNow = (phase == "MINING" and hrp ~= nil and hrp.Position.Y < 5)
	setUndergroundAmbiance(undergroundNow, ghostVisionActive)

	if phase == "TRIAL" and lastPhaseSeen ~= "TRIAL" then
		trialThirdPersonPullOutUntil = os.clock() + 0.16
	end

	local forceFirstPerson = (phase == "MINING") and (role == "CHEATER" or role == "DIGGER") and (not cutsceneActive)

	if forceFirstPerson then
		if localPlayer.CameraMode ~= Enum.CameraMode.LockFirstPerson then
			localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
		end
		if localPlayer.CameraMinZoomDistance ~= 0.5 then
			localPlayer.CameraMinZoomDistance = 0.5
		end
		if localPlayer.CameraMaxZoomDistance ~= 0.5 then
			localPlayer.CameraMaxZoomDistance = 0.5
		end
	elseif not cutsceneActive then
		if localPlayer.CameraMode ~= Enum.CameraMode.Classic then
			localPlayer.CameraMode = Enum.CameraMode.Classic
		end
		local desiredMinZoom = (phase == "TRIAL" and os.clock() < trialThirdPersonPullOutUntil) and 11 or 0.5
		if localPlayer.CameraMinZoomDistance ~= desiredMinZoom then
			localPlayer.CameraMinZoomDistance = desiredMinZoom
		end
		local desiredMaxZoom = undergroundNow and (vanished and 32 or 14) or 45
		if role == "ADMIN" and os.clock() < adminFirstPersonHoldUntil then
			desiredMaxZoom = 0.5
		end
		if localPlayer.CameraMaxZoomDistance ~= desiredMaxZoom then
			localPlayer.CameraMaxZoomDistance = desiredMaxZoom
		end
	end

	if phase == "TRIAL" and lastPhaseSeen ~= "TRIAL" then
		local cam = Workspace.CurrentCamera
		if cam and hrp then
			task.delay(0.12, function()
				if localPlayer:GetAttribute("GamePhase") == "TRIAL" and Workspace.CurrentCamera and hrp.Parent then
					local cc = GameConfig.COURT_CENTER
					local rawEye = hrp.Position + Vector3.new(0, 6.2, 8.6)
					-- Clamp camera inside the Grand Tribunal Hall walls & angle cleanly above Judge Throne onto Cage & Evidence Board!
					local safeEye = Vector3.new(
						math.clamp(rawEye.X, cc.X - 35.5, cc.X + 35.5),
						math.clamp(rawEye.Y, cc.Y + 4.0, cc.Y + 34.0),
						math.clamp(rawEye.Z, cc.Z - 35.0, cc.Z + 38.2)
					)
					Workspace.CurrentCamera.CFrame = CFrame.lookAt(safeEye, cc + Vector3.new(0, 4.5, -2))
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

	-- 1b-2. Smooth Per-Block Distance Fade on Active X-Ray / Resource Highlights
	updateAllXRayDistanceFades()

	-- 1b-3. Through-Wall Ore Shredder ESP + Full-Bag 3D Guiding Arrow
	updateShredderESPAndGuide(phase, role, hrp)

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

	-- 2. Admin Vanish Smooth 3D Noclip Flight + See-Through Ghost Vision!
	local shouldFly = (phase == "MINING" and role == "ADMIN" and vanished and hrp ~= nil and hum ~= nil)
	setAdminGhostVision(shouldFly)
	if shouldFly then
		updateAdminGhostNearCamera()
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

	-- 3. Mining Block Highlight, First-Person Pickaxe ViewModel & Synchronized Strike Mining!
	local uiModalOpen = (localPlayer:GetAttribute("TraderModalOpen") == true) or (localPlayer:GetAttribute("SettingsModalOpen") == true)
	if uiModalOpen then
		isMiningHeld = false
		swingPendingClick = false
	end
	local canMine = (phase == "MINING" and (role == "CHEATER" or role == "DIGGER") and hrp ~= nil and not cutsceneActive and not uiModalOpen)
	local camNow = Workspace.CurrentCamera
	local headPart = char and char:FindFirstChild("Head")
	local isZoomedFirstPersonHoldingPick = (not forceFirstPerson)
		and camNow ~= nil
		and headPart ~= nil
		and headPart:IsA("BasePart")
		and (camNow.CFrame.Position - headPart.Position).Magnitude < 1.25
		and char:FindFirstChildWhichIsA("Tool") ~= nil
	local showFirstPersonPickaxe = ((forceFirstPerson or isZoomedFirstPersonHoldingPick) and not uiModalOpen and hrp ~= nil)
	updateFirstPersonPickaxeViewModel(dt, showFirstPersonPickaxe, char, hum, hrp, canMine or isZoomedFirstPersonHoldingPick)

	-- Keep Camera FOV smoothly matched to user Settings (when not in intro cutscene)
	if not cutsceneActive then
		local desiredFov = tonumber(localPlayer:GetAttribute("SettingFOV")) or 70
		local cam = Workspace.CurrentCamera
		if cam and math.abs(cam.FieldOfView - desiredFov) > 0.2 then
			cam.FieldOfView = cam.FieldOfView + (desiredFov - cam.FieldOfView) * math.clamp(dt * 12, 0, 1)
		end
	end

	if canMine then
		local target = getAimedMineBlock()
		if target then
			local maxRange = (localPlayer:GetAttribute("CheatSpeedReach") == true)
				and GameConfig.REACH_MINING_RANGE or GameConfig.BASE_MINING_RANGE
			local inRange = (hrp.Position - target.Position).Magnitude <= maxRange
			selBox.Adornee = target
			selBox.Color3 = inRange and Color3.fromRGB(65, 235, 255) or Color3.fromRGB(255, 70, 75)
			selBox.SurfaceColor3 = selBox.Color3
		else
			selBox.Adornee = nil
		end
	else
		selBox.Adornee = nil
	end

	-- 4. Gentle Minecraft Voxel Cloud Drift over the Floating Village Lobby (+ Settings Visibility Toggle!)
	if hrp and hrp.Position.Y > 0 then
		local lobbyFolder = Workspace:FindFirstChild("Lobby")
		local cloudsFolder = lobbyFolder and lobbyFolder:FindFirstChild("MinecraftSkyClouds")
		if cloudsFolder then
			local showClouds = (localPlayer:GetAttribute("SettingSkyClouds") ~= false)
			local cloudMod = showClouds and 0 or 1
			for _, cm in ipairs(cloudsFolder:GetChildren()) do
				if cm:IsA("Model") then
					for _, cp in ipairs(cm:GetDescendants()) do
						if cp:IsA("BasePart") and cp.LocalTransparencyModifier ~= cloudMod then
							cp.LocalTransparencyModifier = cloudMod
						end
					end
					if showClouds then
						local spd = tonumber(cm:GetAttribute("DriftSpeed")) or 2.2
						local piv = cm:GetPivot()
						local nextX = piv.Position.X + spd * dt
						if nextX > 245 then
							cm:PivotTo(piv + Vector3.new(-490 + spd * dt, 0, 0))
						else
							cm:PivotTo(piv + Vector3.new(spd * dt, 0, 0))
						end
					end
				end
			end
		end
	end

	-- 5. Living Procedural Animations for Lobby Armorer & Underground Mine Trader Villagers!
	updateVillagerNPCAnimations(dt)

	-- 6. Randomized Phase-Aware Background Music (Lobby / Mining / Courtroom Trial Crossfade!)
	AudioHelper.SetMusicPhase(phase)
	AudioHelper.UpdateMusic(dt)
end)

