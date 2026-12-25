-- Toony / Bare-Bones 16x16 Minecraft Texture Pack & Village Courtyard Lobby Builder
-- Installs crisp 16x16 nearest-neighbor MaterialVariants across the entire game (Lobby, Voxel Mine & Courtroom),
-- restyles OreTemplates into clean Bare-Bones pixel ore blocks, and builds the Toony Village Courtyard Lobby!

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MaterialService = game:GetService("MaterialService")
local Lighting = game:GetService("Lighting")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))

local ToonyVisualsService = {}

local LOBBY_VERSION = 2
local TEX = GameConfig.TOONY_TEXTURES

local function ensureMaterialVariant(name: string, baseMat: Enum.Material, colorMap: string, studsPerTile: number?)
	local mv = MaterialService:FindFirstChild(name)
	if not mv or not mv:IsA("MaterialVariant") then
		if mv then mv:Destroy() end
		mv = Instance.new("MaterialVariant")
		mv.Name = name
		mv.Parent = MaterialService
	end
	mv.BaseMaterial = baseMat
	mv.MaterialPattern = Enum.MaterialPattern.Regular
	mv.StudsPerTile = studsPerTile or 4
	mv.ColorMap = colorMap
	mv.NormalMap = TEX.FlatNormal
	mv.RoughnessMap = TEX.MatteRough
	return mv
end

function ToonyVisualsService.InstallMaterials()
	if not TEX then return end

	-- MaterialVariant properties have Plugin write capability (written in Studio Edit mode; gracefully skipped at live server runtime)
	pcall(function()
		ensureMaterialVariant("ToonyStone",      Enum.Material.Slate,         TEX.Stone,      4)
		ensureMaterialVariant("ToonyDeepslate",  Enum.Material.Basalt,        TEX.Deepslate,  4)
		ensureMaterialVariant("ToonyStoneBrick", Enum.Material.Cobblestone,   TEX.StoneBrick, 4)
		ensureMaterialVariant("ToonyMossyBrick", Enum.Material.Brick,         TEX.MossyBrick, 4)
		ensureMaterialVariant("ToonyPlanks",     Enum.Material.WoodPlanks,    TEX.Planks,     4)
		ensureMaterialVariant("ToonyLogBark",    Enum.Material.Wood,          TEX.LogBark,    4)
		ensureMaterialVariant("ToonyGrassTop",   Enum.Material.Grass,         TEX.GrassTop,   4)
		ensureMaterialVariant("ToonyLeaves",     Enum.Material.LeafyGrass,    TEX.Leaves,     4)
		ensureMaterialVariant("ToonyPlaza",      Enum.Material.Sandstone,     TEX.Plaza,      4)
		ensureMaterialVariant("ToonyDirt",       Enum.Material.Ground,        TEX.Dirt,       4)
		ensureMaterialVariant("ToonyGlowLamp",   Enum.Material.SmoothPlastic, TEX.GlowLamp,   2)

		-- Dedicated 16x16 Bare-Bones Ore Variants
		ensureMaterialVariant("ToonyOreCoal",    Enum.Material.Slate,  TEX.OreCoal,    4)
		ensureMaterialVariant("ToonyOreIron",    Enum.Material.Slate,  TEX.OreIron,    4)
		ensureMaterialVariant("ToonyOreGold",    Enum.Material.Slate,  TEX.OreGold,    4)
		ensureMaterialVariant("ToonyOreDiamond", Enum.Material.Basalt, TEX.OreDiamond, 4)
		ensureMaterialVariant("ToonyOreEmerald", Enum.Material.Basalt, TEX.OreEmerald, 4)

		-- Global base material overrides so every voxel block in VoxelMine, Lobby & Courtroom gets Toony textures automatically!
		MaterialService:SetBaseMaterialOverride(Enum.Material.Slate,       "ToonyStone")
		MaterialService:SetBaseMaterialOverride(Enum.Material.Basalt,      "ToonyDeepslate")
		MaterialService:SetBaseMaterialOverride(Enum.Material.Cobblestone, "ToonyStoneBrick")
		MaterialService:SetBaseMaterialOverride(Enum.Material.Brick,       "ToonyMossyBrick")
		MaterialService:SetBaseMaterialOverride(Enum.Material.WoodPlanks,  "ToonyPlanks")
		MaterialService:SetBaseMaterialOverride(Enum.Material.Wood,        "ToonyLogBark")
		MaterialService:SetBaseMaterialOverride(Enum.Material.Grass,       "ToonyGrassTop")
		MaterialService:SetBaseMaterialOverride(Enum.Material.LeafyGrass,  "ToonyLeaves")
		MaterialService:SetBaseMaterialOverride(Enum.Material.Sandstone,   "ToonyPlaza")
		MaterialService:SetBaseMaterialOverride(Enum.Material.Ground,      "ToonyDirt")
	end)

	-- Crisp sunny outdoor ambient for the floating Village Lobby (underground mine stays dark inside sealed Vault!)
	Lighting.OutdoorAmbient = Color3.fromRGB(148, 162, 182)
end

function ToonyVisualsService.InstallOreTemplates()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local ores = assets and assets:FindFirstChild("OreTemplates")
	if not ores then return end

	local specs = {
		Coal    = {baseMat = Enum.Material.Slate,  variant = "ToonyOreCoal",    glow = nil},
		Iron    = {baseMat = Enum.Material.Slate,  variant = "ToonyOreIron",    glow = nil},
		Gold    = {baseMat = Enum.Material.Slate,  variant = "ToonyOreGold",    glow = Color3.fromRGB(255, 206, 52)},
		Diamond = {baseMat = Enum.Material.Basalt, variant = "ToonyOreDiamond", glow = Color3.fromRGB(56, 238, 255)},
		Emerald = {baseMat = Enum.Material.Basalt, variant = "ToonyOreEmerald", glow = Color3.fromRGB(48, 245, 118)},
	}

	for oreName, sp in pairs(specs) do
		local tpl = ores:FindFirstChild(oreName)
		if not tpl or not tpl:IsA("Part") then
			if tpl then tpl:Destroy() end
			tpl = Instance.new("Part")
			tpl.Name = oreName
			tpl.Parent = ores
		end
		tpl.Anchored = true
		tpl.Size = Vector3.new(4, 4, 4)
		tpl.Color = Color3.fromRGB(255, 255, 255)
		tpl.Material = sp.baseMat
		tpl.MaterialVariant = sp.variant
		tpl.TopSurface = Enum.SurfaceType.Smooth
		tpl.BottomSurface = Enum.SurfaceType.Smooth

		for _, child in ipairs(tpl:GetChildren()) do
			if child:IsA("BasePart") or child:IsA("Decal") or child:IsA("Texture") then
				child:Destroy()
			end
		end

		if sp.glow then
			local pl = tpl:FindFirstChildOfClass("PointLight")
			if not pl then
				pl = Instance.new("PointLight")
				pl.Parent = tpl
			end
			pl.Color = sp.glow
			pl.Brightness = 0.75
			pl.Range = 10
		end
	end
end

-- ============================================================
-- TOONY MINECRAFT VILLAGE COURTYARD LOBBY BUILDER
-- ============================================================
local function mkPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, collide: boolean?, variant: string?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = (collide ~= false)
	p.CanQuery = (collide ~= false)
	p.CanTouch = (collide ~= false)
	p.CastShadow = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	if variant then
		p.MaterialVariant = variant
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addSideTextures(part: Part, texId: string, tileU: number, tileV: number)
	for _, face in ipairs({Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right}) do
		local t = Instance.new("Texture")
		t.Name = "SideTex_" .. face.Name
		t.Face = face
		t.Texture = texId
		t.StudsPerTileU = tileU
		t.StudsPerTileV = tileV
		t.Color3 = Color3.new(1, 1, 1)
		t.Parent = part
	end
end

local function addAllFaceTextures(part: Part, texId: string, tile: number)
	for _, face in ipairs({Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top, Enum.NormalId.Bottom}) do
		local t = Instance.new("Texture")
		t.Name = "Tex_" .. face.Name
		t.Face = face
		t.Texture = texId
		t.StudsPerTileU = tile
		t.StudsPerTileV = tile
		t.Color3 = Color3.new(1, 1, 1)
		t.Parent = part
	end
end

local function shiftDescendants(model: Instance, delta: Vector3)
	if delta.Magnitude < 0.01 then return end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = d.CFrame + delta
		end
	end
end

-- Palette matching vibrant Bare-Bones / Toony Minecraft reference!
local COL = {
	Grass      = Color3.fromRGB(104, 210, 62),
	LeavesOak  = Color3.fromRGB(88, 196, 54),
	LeavesDark = Color3.fromRGB(68, 168, 44),
	LeavesPink = Color3.fromRGB(246, 152, 192),
	Dirt       = Color3.fromRGB(146, 98, 62),
	Stone      = Color3.fromRGB(142, 148, 158),
	Deepslate  = Color3.fromRGB(76, 82, 96),
	StoneBrick = Color3.fromRGB(154, 160, 172),
	StoneDark  = Color3.fromRGB(112, 118, 130),
	Plaza      = Color3.fromRGB(238, 224, 188),
	PlazaTrim  = Color3.fromRGB(162, 168, 180),
	OakPlank   = Color3.fromRGB(186, 134, 78),
	SprucePlk  = Color3.fromRGB(122, 82, 46),
	OakBark    = Color3.fromRGB(114, 76, 44),
	BirchBark  = Color3.fromRGB(236, 234, 226),
	Water      = Color3.fromRGB(62, 182, 248),
	Gold       = Color3.fromRGB(255, 206, 48),
	Emerald    = Color3.fromRGB(46, 228, 112),
	Redstone   = Color3.fromRGB(224, 52, 58),
	Diamond    = Color3.fromRGB(56, 236, 255),
	Amethyst   = Color3.fromRGB(188, 86, 255),
	Obsidian   = Color3.fromRGB(16, 12, 24),
}

local FLOWER_TYPES = {
	{Name = "Poppy",      Petal = Color3.fromRGB(238, 48, 54),  Center = Color3.fromRGB(42, 28, 24),   Tall = 1.15},
	{Name = "Dandelion",  Petal = Color3.fromRGB(255, 222, 44), Center = Color3.fromRGB(245, 168, 24), Tall = 1.00},
	{Name = "BlueOrchid", Petal = Color3.fromRGB(58, 214, 255), Center = Color3.fromRGB(226, 250, 255),Tall = 1.20},
	{Name = "Allium",     Petal = Color3.fromRGB(204, 102, 255),Center = Color3.fromRGB(242, 198, 255),Tall = 1.35},
	{Name = "PinkTulip",  Petal = Color3.fromRGB(255, 126, 176),Center = Color3.fromRGB(255, 232, 132),Tall = 1.15},
	{Name = "OrangeTulip",Petal = Color3.fromRGB(255, 142, 42), Center = Color3.fromRGB(255, 226, 84), Tall = 1.15},
}

local function spawnVoxelFlower(parent: Instance, basePos: Vector3, kindIdx: number, yawDeg: number)
	local f = FLOWER_TYPES[((kindIdx - 1) % #FLOWER_TYPES) + 1]
	local stemCol = Color3.fromRGB(74, 176, 48)
	local cf = CFrame.new(basePos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	mkPart(parent, "FlowerStem", Vector3.new(0.22, f.Tall, 0.22), cf * CFrame.new(0, f.Tall * 0.5, 0), stemCol, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerLeaf", Vector3.new(0.56, 0.14, 0.24), cf * CFrame.new(0, f.Tall * 0.42, 0), stemCol, Enum.Material.SmoothPlastic, false)
	local headY = f.Tall + 0.18
	mkPart(parent, "FlowerPetalA", Vector3.new(0.74, 0.36, 0.42), cf * CFrame.new(0, headY, 0), f.Petal, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerPetalB", Vector3.new(0.42, 0.36, 0.74), cf * CFrame.new(0, headY, 0), f.Petal, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerCore",   Vector3.new(0.32, 0.42, 0.32), cf * CFrame.new(0, headY + 0.05, 0), f.Center, Enum.Material.SmoothPlastic, false)
end

local function spawnVoxelTree(parent: Instance, basePos: Vector3, style: string, scaleH: number)
	local tree = Instance.new("Model")
	tree.Name = "ToonyTree_" .. style
	tree.Parent = parent

	local barkCol = (style == "Birch") and COL.BirchBark or COL.OakBark
	local leafCol = (style == "Cherry") and COL.LeavesPink or ((style == "Birch") and Color3.fromRGB(116, 212, 68) or COL.LeavesOak)
	local trunkH = math.floor(8 * scaleH + 0.5)

	mkPart(tree, "Trunk", Vector3.new(3.2, trunkH, 3.2), CFrame.new(basePos + Vector3.new(0, trunkH * 0.5, 0)), barkCol, Enum.Material.Wood, true)
	if style == "Birch" then
		mkPart(tree, "BirchMark1", Vector3.new(3.26, 0.55, 1.4), CFrame.new(basePos + Vector3.new(0, 2.4, 0)), Color3.fromRGB(48, 50, 58), Enum.Material.SmoothPlastic, false)
		mkPart(tree, "BirchMark2", Vector3.new(1.4, 0.55, 3.26), CFrame.new(basePos + Vector3.new(0, 5.1, 0)), Color3.fromRGB(48, 50, 58), Enum.Material.SmoothPlastic, false)
	end

	-- Stepped 3-tier Minecraft blocky leaf canopy!
	local cY = basePos.Y + trunkH - 1.2
	mkPart(tree, "CanopyLow", Vector3.new(11.6, 3.8, 11.6), CFrame.new(basePos.X, cY + 1.9, basePos.Z), leafCol, Enum.Material.LeafyGrass, true)
	mkPart(tree, "CanopyMid", Vector3.new(8.8,  3.6, 8.8),  CFrame.new(basePos.X, cY + 5.2, basePos.Z), leafCol, Enum.Material.LeafyGrass, true)
	mkPart(tree, "CanopyTop", Vector3.new(5.2,  2.8, 5.2),  CFrame.new(basePos.X, cY + 8.0, basePos.Z), leafCol, Enum.Material.LeafyGrass, true)
end

local function spawnVillageLanternPost(parent: Instance, basePos: Vector3, armDir: Vector3)
	local post = Instance.new("Model")
	post.Name = "VillageLanternPost"
	post.Parent = parent

	mkPart(post, "Plinth", Vector3.new(2.6, 1.6, 2.6), CFrame.new(basePos + Vector3.new(0, 0.8, 0)), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(post, "Shaft",  Vector3.new(1.0, 9.2, 1.0), CFrame.new(basePos + Vector3.new(0, 6.2, 0)), COL.SprucePlk, Enum.Material.Wood, true)
	local armCenter = basePos + Vector3.new(0, 10.6, 0) + armDir * 1.1
	local armSize = (math.abs(armDir.X) > 0.5) and Vector3.new(3.2, 0.8, 0.8) or Vector3.new(0.8, 0.8, 3.2)
	mkPart(post, "Arm", armSize, CFrame.new(armCenter), COL.OakPlank, Enum.Material.WoodPlanks, false)

	local lampPos = basePos + Vector3.new(0, 9.1, 0) + armDir * 2.0
	mkPart(post, "Chain", Vector3.new(0.24, 0.9, 0.24), CFrame.new(lampPos + Vector3.new(0, 1.15, 0)), COL.Deepslate, Enum.Material.Metal, false)
	local lamp = mkPart(post, "GlowLamp", Vector3.new(1.8, 1.8, 1.8), CFrame.new(lampPos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, "ToonyGlowLamp")
	if TEX then
		addAllFaceTextures(lamp, TEX.GlowLamp, 1.8)
	end
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 214, 128)
	pl.Brightness = 1.15
	pl.Range = 28
	pl.Parent = lamp
end

local function spawnPlanterBox(parent: Instance, centerPos: Vector3, lenX: number, lenZ: number, seedBase: number)
	local box = Instance.new("Model")
	box.Name = "FlowerPlanter"
	box.Parent = parent

	local dirtBlock = mkPart(box, "PlanterSoil", Vector3.new(lenX, 1.6, lenZ), CFrame.new(centerPos + Vector3.new(0, 0.8, 0)), COL.Grass, Enum.Material.Grass, true)
	if TEX then
		addSideTextures(dirtBlock, TEX.GrassSide, 4, 1.6)
	end
	local rimT = 0.35
	mkPart(box, "RimN", Vector3.new(lenX + rimT * 2, 1.7, rimT), CFrame.new(centerPos + Vector3.new(0, 0.85, -lenZ * 0.5 - rimT * 0.5)), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	mkPart(box, "RimS", Vector3.new(lenX + rimT * 2, 1.7, rimT), CFrame.new(centerPos + Vector3.new(0, 0.85,  lenZ * 0.5 + rimT * 0.5)), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	mkPart(box, "RimW", Vector3.new(rimT, 1.7, lenZ), CFrame.new(centerPos + Vector3.new(-lenX * 0.5 - rimT * 0.5, 0.85, 0)), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	mkPart(box, "RimE", Vector3.new(rimT, 1.7, lenZ), CFrame.new(centerPos + Vector3.new( lenX * 0.5 + rimT * 0.5, 0.85, 0)), COL.SprucePlk, Enum.Material.WoodPlanks, true)

	local cols = math.max(2, math.floor(lenX / 2.0))
	local rows = math.max(1, math.floor(lenZ / 2.0))
	local idx = seedBase
	for ix = 1, cols do
		for iz = 1, rows do
			idx += 1
			local fx = centerPos.X - lenX * 0.5 + (ix - 0.5) * (lenX / cols)
			local fz = centerPos.Z - lenZ * 0.5 + (iz - 0.5) * (lenZ / rows)
			spawnVoxelFlower(box, Vector3.new(fx, centerPos.Y + 1.6, fz), idx, (idx * 47) % 360)
		end
	end
end

local function spawnParkBench(parent: Instance, pos: Vector3, yawDeg: number)
	local b = Instance.new("Model")
	b.Name = "VillageBench"
	b.Parent = parent
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	mkPart(b, "LegL", Vector3.new(0.8, 1.5, 2.0), cf * CFrame.new(-2.4, 0.75, 0), COL.StoneDark, Enum.Material.Cobblestone, true)
	mkPart(b, "LegR", Vector3.new(0.8, 1.5, 2.0), cf * CFrame.new( 2.4, 0.75, 0), COL.StoneDark, Enum.Material.Cobblestone, true)
	mkPart(b, "Seat", Vector3.new(6.2, 0.45, 2.1), cf * CFrame.new(0, 1.65, 0.05), COL.OakPlank, Enum.Material.WoodPlanks, true)
	mkPart(b, "Back", Vector3.new(6.2, 1.6, 0.42), cf * CFrame.new(0, 2.65, -0.82), COL.OakPlank, Enum.Material.WoodPlanks, true)
end

local function makeSurfacePlaque(part: BasePart, face: Enum.NormalId, titleTxt: string, subTxt: string?, rimCol: Color3, canvasW: number, canvasH: number)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "MinecraftSignGui"
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(canvasW, canvasH)
	sg.LightInfluence = 0
	sg.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = COL.Obsidian
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local ost = Instance.new("UIStroke")
	ost.Color = Color3.fromRGB(8, 8, 12)
	ost.Thickness = 4
	ost.LineJoinMode = Enum.LineJoinMode.Miter
	ost.Parent = bg

	local rim = Instance.new("Frame")
	rim.Size = UDim2.new(1, -14, 1, -14)
	rim.Position = UDim2.new(0, 7, 0, 7)
	rim.BackgroundTransparency = 1
	rim.Parent = bg

	local ist = Instance.new("UIStroke")
	ist.Color = rimCol
	ist.Thickness = 4
	ist.LineJoinMode = Enum.LineJoinMode.Miter
	ist.Parent = rim

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = subTxt and UDim2.new(1, -28, 0.56, 0) or UDim2.new(1, -28, 0.80, 0)
	tLbl.Position = subTxt and UDim2.new(0, 14, 0.08, 0) or UDim2.new(0, 14, 0.10, 0)
	tLbl.BackgroundTransparency = 1
	tLbl.Text = titleTxt
	tLbl.TextColor3 = rimCol
	tLbl.TextStrokeColor3 = Color3.fromRGB(8, 8, 12)
	tLbl.TextStrokeTransparency = 0.08
	tLbl.Font = Enum.Font.Arcade
	tLbl.TextScaled = true
	tLbl.Parent = bg

	if subTxt then
		local sLbl = Instance.new("TextLabel")
		sLbl.Size = UDim2.new(1, -28, 0.30, 0)
		sLbl.Position = UDim2.new(0, 14, 0.62, 0)
		sLbl.BackgroundTransparency = 1
		sLbl.Text = subTxt
		sLbl.TextColor3 = Color3.fromRGB(232, 236, 246)
		sLbl.TextStrokeColor3 = Color3.fromRGB(8, 8, 12)
		sLbl.TextStrokeTransparency = 0.12
		sLbl.Font = Enum.Font.Code
		sLbl.TextScaled = true
		sLbl.Parent = bg
	end
end

function ToonyVisualsService.RebuildLobby()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then
		lobby = Instance.new("Folder")
		lobby.Name = "Lobby"
		lobby.Parent = Workspace
	end

	-- Preserve tested QueueBoard & QueueZone models while repositioning them cleanly to X=0 symmetry!
	local queueBoard = lobby:FindFirstChild("QueueBoard")
	local queueZone = lobby:FindFirstChild("QueueZone")

	for _, child in ipairs(lobby:GetChildren()) do
		if child ~= queueBoard and child ~= queueZone then
			child:Destroy()
		end
	end

	if queueZone and queueZone:IsA("Model") then
		local cf = queueZone:GetBoundingBox()
		shiftDescendants(queueZone, Vector3.new(0 - cf.Position.X, 0, 2.0 - cf.Position.Z))
	end

	if queueBoard and queueBoard:IsA("Model") then
		local cf = queueBoard:GetBoundingBox()
		shiftDescendants(queueBoard, Vector3.new(0 - cf.Position.X, 44.8 - cf.Position.Y, -23.0 - cf.Position.Z))
	end

	local Y0 = 37.0 -- Top lawn surface elevation

	-- ============================================================
	-- 1. LAYERED TOONY FLOATING SKY-ISLAND & OAK/STONE-BRICK PERIMETER
	-- ============================================================
	local terrainModel = Instance.new("Model")
	terrainModel.Name = "IslandTerrain"
	terrainModel.Parent = lobby

	local grassTop = mkPart(terrainModel, "IslandGrass", Vector3.new(104, 4, 104), CFrame.new(0, Y0 - 2.0, 0), COL.Grass, Enum.Material.Grass, true)
	if TEX then
		addSideTextures(grassTop, TEX.GrassSide, 4, 4)
	end
	mkPart(terrainModel, "IslandDirt",  Vector3.new(96, 6, 96), CFrame.new(0, Y0 - 7.0, 0), COL.Dirt, Enum.Material.Ground, true)
	mkPart(terrainModel, "IslandRock1", Vector3.new(84, 8, 84), CFrame.new(0, Y0 - 14.0, 0), COL.Stone, Enum.Material.Slate, false)
	mkPart(terrainModel, "IslandRock2", Vector3.new(64, 8, 64), CFrame.new(0, Y0 - 22.0, 0), COL.Deepslate, Enum.Material.Basalt, false)

	-- Charming Village Perimeter Fence + Stone-Brick Pillars + Invisible High Safety Colliders
	local fenceR = 50.0
	local invWalls = {
		{sz = Vector3.new(106, 12, 2), pos = Vector3.new(0, Y0 + 6, -fenceR - 1)},
		{sz = Vector3.new(106, 12, 2), pos = Vector3.new(0, Y0 + 6,  fenceR + 1)},
		{sz = Vector3.new(2, 12, 106), pos = Vector3.new(-fenceR - 1, Y0 + 6, 0)},
		{sz = Vector3.new(2, 12, 106), pos = Vector3.new( fenceR + 1, Y0 + 6, 0)},
	}
	for i, iw in ipairs(invWalls) do
		local b = mkPart(terrainModel, "SafetyBarrier_" .. i, iw.sz, CFrame.new(iw.pos), COL.Stone, Enum.Material.SmoothPlastic, true)
		b.Transparency = 1
		b.CastShadow = false
	end

	-- Stone-brick low curb & oak fence rails along all 4 sides
	mkPart(terrainModel, "CurbN", Vector3.new(102, 1.2, 2.0), CFrame.new(0, Y0 + 0.6, -fenceR), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(terrainModel, "CurbS", Vector3.new(102, 1.2, 2.0), CFrame.new(0, Y0 + 0.6,  fenceR), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(terrainModel, "CurbW", Vector3.new(2.0, 1.2, 98),  CFrame.new(-fenceR, Y0 + 0.6, 0), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(terrainModel, "CurbE", Vector3.new(2.0, 1.2, 98),  CFrame.new( fenceR, Y0 + 0.6, 0), COL.StoneBrick, Enum.Material.Cobblestone, true)

	for _, yRail in ipairs({Y0 + 2.0, Y0 + 3.1}) do
		mkPart(terrainModel, "FenceRailN", Vector3.new(98, 0.42, 0.42), CFrame.new(0, yRail, -fenceR), COL.OakPlank, Enum.Material.WoodPlanks, true)
		mkPart(terrainModel, "FenceRailS", Vector3.new(98, 0.42, 0.42), CFrame.new(0, yRail,  fenceR), COL.OakPlank, Enum.Material.WoodPlanks, true)
		mkPart(terrainModel, "FenceRailW", Vector3.new(0.42, 0.42, 98), CFrame.new(-fenceR, yRail, 0), COL.OakPlank, Enum.Material.WoodPlanks, true)
		mkPart(terrainModel, "FenceRailE", Vector3.new(0.42, 0.42, 98), CFrame.new( fenceR, yRail, 0), COL.OakPlank, Enum.Material.WoodPlanks, true)
	end

	for step = -50, 50, 10 do
		local isCorner = (math.abs(step) == 50)
		local pSz = isCorner and Vector3.new(3.2, 4.8, 3.2) or Vector3.new(1.8, 3.8, 1.8)
		local pMat = (step % 20 == 0) and Enum.Material.Brick or Enum.Material.Cobblestone
		local pCol = (pMat == Enum.Material.Brick) and Color3.new(1, 1, 1) or COL.StoneBrick
		mkPart(terrainModel, "FencePillarN", pSz, CFrame.new(step, Y0 + pSz.Y * 0.5, -fenceR), pCol, pMat, true)
		mkPart(terrainModel, "FencePillarS", pSz, CFrame.new(step, Y0 + pSz.Y * 0.5,  fenceR), pCol, pMat, true)
		if not isCorner then
			mkPart(terrainModel, "FencePillarW", pSz, CFrame.new(-fenceR, Y0 + pSz.Y * 0.5, step), pCol, pMat, true)
			mkPart(terrainModel, "FencePillarE", pSz, CFrame.new( fenceR, Y0 + pSz.Y * 0.5, step), pCol, pMat, true)
		end
	end

	-- ============================================================
	-- 2. SYMMETRICAL VILLAGE COURTYARD PLAZA & WALKWAYS
	-- ============================================================
	local pathsModel = Instance.new("Model")
	pathsModel.Name = "CourtyardPaths"
	pathsModel.Parent = lobby

	-- Central Plaza framing QueueZone at (0, *, 2)
	mkPart(pathsModel, "CentralPlazaTrim", Vector3.new(32, 0.22, 32), CFrame.new(0, Y0 + 0.11, 2), COL.PlazaTrim, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "CentralPlaza",     Vector3.new(28, 0.30, 28), CFrame.new(0, Y0 + 0.15, 2), COL.Plaza, Enum.Material.Sandstone, true)

	-- South Arrival Boulevard & Spawn Terrace
	mkPart(pathsModel, "SouthPathTrim", Vector3.new(14, 0.22, 22), CFrame.new(0, Y0 + 0.11, 27), COL.PlazaTrim, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "SouthPath",     Vector3.new(11, 0.30, 22), CFrame.new(0, Y0 + 0.15, 27), COL.Plaza, Enum.Material.Sandstone, true)
	mkPart(pathsModel, "SpawnTerraceTrim", Vector3.new(20, 0.24, 14), CFrame.new(0, Y0 + 0.12, 29), COL.PlazaTrim, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "SpawnTerrace",     Vector3.new(17, 0.32, 11), CFrame.new(0, Y0 + 0.16, 29), COL.Plaza, Enum.Material.Sandstone, true)

	mkPart(pathsModel, "SpawnMosaicRim",  Vector3.new(8.6, 0.34, 8.6), CFrame.new(0, Y0 + 0.17, 28), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "SpawnMosaicCore", Vector3.new(7.4, 0.36, 7.4), CFrame.new(0, Y0 + 0.18, 28), Color3.fromRGB(246, 232, 194), Enum.Material.Sandstone, true)

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "LobbySpawn"
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.CanCollide = false
	spawnLoc.Transparency = 1
	spawnLoc.Size = Vector3.new(8, 0.4, 8)
	spawnLoc.CFrame = CFrame.new(0, Y0 + 0.22, 28)
	for _, d in ipairs(spawnLoc:GetChildren()) do
		if d:IsA("Decal") then d:Destroy() end
	end
	spawnLoc.Parent = lobby

	-- North Queue Promenade
	mkPart(pathsModel, "NorthPathTrim", Vector3.new(24, 0.22, 14), CFrame.new(0, Y0 + 0.11, -18.5), COL.PlazaTrim, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "NorthPath",     Vector3.new(20, 0.30, 13), CFrame.new(0, Y0 + 0.15, -18.5), COL.Plaza, Enum.Material.Sandstone, true)

	-- West Role Avenue
	mkPart(pathsModel, "WestPathTrim", Vector3.new(19, 0.22, 30), CFrame.new(-23.5, Y0 + 0.11, 2), COL.PlazaTrim, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "WestPath",     Vector3.new(16, 0.30, 27), CFrame.new(-23.5, Y0 + 0.15, 2), COL.Plaza, Enum.Material.Sandstone, true)

	-- East Market Avenue
	mkPart(pathsModel, "EastPathTrim", Vector3.new(16, 0.22, 20), CFrame.new(22, Y0 + 0.11, 2), COL.PlazaTrim, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "EastPath",     Vector3.new(13, 0.30, 17), CFrame.new(22, Y0 + 0.15, 2), COL.Plaza, Enum.Material.Sandstone, true)

	-- ============================================================
	-- 3. NORTH GRAND PORTAL ARCHWAY FRAMING QUEUEBOARD (WIDE 30-STUD SPAN!)
	-- ============================================================
	local arch = Instance.new("Model")
	arch.Name = "GrandPortalArch"
	arch.Parent = lobby

	for _, side in ipairs({-1, 1}) do
		local px = side * 15.0
		local pz = -23.0
		mkPart(arch, "PillarBase",  Vector3.new(5.6, 2.4, 5.6), CFrame.new(px, Y0 + 1.2, pz), Color3.new(1, 1, 1), Enum.Material.Brick, true)
		mkPart(arch, "PillarShaft", Vector3.new(4.2, 16.0, 4.2), CFrame.new(px, Y0 + 10.2, pz), COL.StoneBrick, Enum.Material.Cobblestone, true)
		mkPart(arch, "PillarCap",   Vector3.new(5.4, 1.8, 5.4), CFrame.new(px, Y0 + 18.8, pz), COL.StoneDark, Enum.Material.Cobblestone, true)
		-- Hanging Medieval Role Banner on each Grand Pillar!
		local banCol = (side < 0) and COL.Redstone or COL.Emerald
		mkPart(arch, "BannerRod",   Vector3.new(2.8, 0.35, 0.35), CFrame.new(px, Y0 + 14.2, pz + 2.35), COL.OakPlank, Enum.Material.WoodPlanks, false)
		mkPart(arch, "BannerCloth", Vector3.new(2.2, 6.4, 0.22),  CFrame.new(px, Y0 + 10.8, pz + 2.35), banCol, Enum.Material.SmoothPlastic, false)
		mkPart(arch, "BannerTrim",  Vector3.new(1.4, 1.4, 0.26),  CFrame.new(px, Y0 + 11.4, pz + 2.38), COL.Gold, Enum.Material.SmoothPlastic, false)
	end

	mkPart(arch, "ArchBeam", Vector3.new(36.0, 2.2, 4.6), CFrame.new(0, Y0 + 20.5, -23.0), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	local archSign = mkPart(arch, "ArchBanner", Vector3.new(33.0, 5.0, 2.6), CFrame.new(0, Y0 + 24.0, -23.0), COL.Obsidian, Enum.Material.SmoothPlastic, true)
	makeSurfacePlaque(archSign, Enum.NormalId.Back, "EXPOSED!  ADMIN VS. CHEATER", "MINE ORES  |  SPOT X-RAYERS  |  VOTE IN COURT", COL.Gold, 960, 150)
	makeSurfacePlaque(archSign, Enum.NormalId.Front, "EXPOSED!  ADMIN VS. CHEATER", "MINE ORES  |  SPOT X-RAYERS  |  VOTE IN COURT", COL.Gold, 960, 150)

	-- ============================================================
	-- 4. WEST COVERED ROLE PAVILION + HOW-TO-PLAY BOARD + 4 ALIGNED ROLE PADS
	-- ============================================================
	local pavilion = Instance.new("Model")
	pavilion.Name = "RolePavilion"
	pavilion.Parent = lobby

	local htpBoard = mkPart(lobby, "HowToPlayBoard", Vector3.new(1.6, 11.2, 27.6), CFrame.new(-32.4, Y0 + 7.2, 2.0), COL.Obsidian, Enum.Material.SmoothPlastic, true)
	local htpGui = Instance.new("SurfaceGui")
	htpGui.Name = "HowToPlayGui"
	htpGui.Face = Enum.NormalId.Right
	htpGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	htpGui.CanvasSize = Vector2.new(920, 380)
	htpGui.LightInfluence = 0
	htpGui.Parent = htpBoard

	local htpRoot = Instance.new("Frame")
	htpRoot.Size = UDim2.fromScale(1, 1)
	htpRoot.BackgroundColor3 = COL.Obsidian
	htpRoot.BorderSizePixel = 0
	htpRoot.Parent = htpGui
	local htpOut = Instance.new("UIStroke") htpOut.Color = Color3.fromRGB(8, 8, 12) htpOut.Thickness = 4 htpOut.LineJoinMode = Enum.LineJoinMode.Miter htpOut.Parent = htpRoot

	local roleCards = {
		{Title = "ADMIN",   Col = COL.Redstone, Body = "Vanish & Fly [V]\nPlant Bait Veins [B]\nSmash Suspects [LMB]\n2 False Bans = Demoted!"},
		{Title = "CHEATER", Col = COL.Amethyst, Body = "X-Ray Vision [X]\nFastMine [F] & Speed [G]\nFill Cheater Team Quota!\nAvoid Admin Bait Veins!"},
		{Title = "DIGGER",  Col = COL.Diamond,  Body = "Fill Shared Digger Quota!\nTrade Gold for Pickaxes\nShredder Visible Thru Walls\nReport Sus Miners [R]!"},
	}
	for idx, rc in ipairs(roleCards) do
		local card = Instance.new("Frame")
		card.Size = UDim2.new(0.31, 0, 0.88, 0)
		card.Position = UDim2.new(0.02 + (idx - 1) * 0.33, 0, 0.06, 0)
		card.BackgroundColor3 = Color3.fromRGB(22, 18, 34)
		card.BorderSizePixel = 0
		card.Parent = htpRoot
		local cst = Instance.new("UIStroke") cst.Color = rc.Col cst.Thickness = 3 cst.LineJoinMode = Enum.LineJoinMode.Miter cst.Parent = card

		local ct = Instance.new("TextLabel")
		ct.Size = UDim2.new(1, -16, 0.24, 0)
		ct.Position = UDim2.new(0, 8, 0.04, 0)
		ct.BackgroundTransparency = 1
		ct.Text = rc.Title
		ct.TextColor3 = rc.Col
		ct.Font = Enum.Font.Arcade
		ct.TextScaled = true
		ct.Parent = card

		local cb = Instance.new("TextLabel")
		cb.Size = UDim2.new(1, -20, 0.66, 0)
		cb.Position = UDim2.new(0, 10, 0.30, 0)
		cb.BackgroundTransparency = 1
		cb.Text = rc.Body
		cb.TextColor3 = Color3.fromRGB(232, 238, 248)
		cb.Font = Enum.Font.Code
		cb.TextScaled = true
		cb.Parent = card
	end

	-- Timber & Stone-Brick Pavilion Framing HowToPlayBoard
	for _, zOff in ipairs({-14.6, 14.6}) do
		mkPart(pavilion, "PavBase", Vector3.new(3.2, 2.0, 3.2), CFrame.new(-32.4, Y0 + 1.0, 2.0 + zOff), Color3.new(1, 1, 1), Enum.Material.Brick, true)
		mkPart(pavilion, "PavPost", Vector3.new(2.0, 13.0, 2.0), CFrame.new(-32.4, Y0 + 8.5, 2.0 + zOff), COL.OakBark, Enum.Material.Wood, true)
	end
	mkPart(pavilion, "PavRoof", Vector3.new(6.4, 1.4, 32.4), CFrame.new(-31.2, Y0 + 14.2, 2.0) * CFrame.Angles(0, 0, math.rad(-10)), COL.OakPlank, Enum.Material.WoodPlanks, true)

	-- 4 Symmetrical Role Preference Walk-On Pads (Workspace.Lobby.RolePads.<ID>)
	local rolePadsFolder = Instance.new("Folder")
	rolePadsFolder.Name = "RolePads"
	rolePadsFolder.Parent = lobby

	local padSpecs = {
		{Id = "ADMIN",   Title = "PREFER\nADMIN",   Col = COL.Redstone, Z = -9.0},
		{Id = "CHEATER", Title = "PREFER\nCHEATER", Col = COL.Amethyst, Z = -1.7},
		{Id = "DIGGER",  Title = "PREFER\nDIGGER",  Col = COL.Diamond,  Z =  5.6},
		{Id = "AUTO",    Title = "RANDOM\nAUTO",    Col = COL.Gold,     Z = 12.9},
	}
	for _, ps in ipairs(padSpecs) do
		mkPart(pavilion, "PadFrame_" .. ps.Id, Vector3.new(6.8, 0.36, 6.2), CFrame.new(-23.5, Y0 + 0.18, ps.Z), COL.StoneDark, Enum.Material.Cobblestone, true)
		local pad = mkPart(rolePadsFolder, ps.Id, Vector3.new(5.4, 0.50, 6.0), CFrame.new(-23.5, Y0 + 0.25, ps.Z) * CFrame.Angles(0, math.rad(90), 0), COL.Obsidian, Enum.Material.SmoothPlastic, true)
		pad:SetAttribute("RolePref", ps.Id)
		makeSurfacePlaque(pad, Enum.NormalId.Top, ps.Title, nil, ps.Col, 260, 230)
	end

	-- ============================================================
	-- 5. EAST VILLAGE BLACKSMITH & COSMETICS SHOP STALL + ARMORER NPC!
	-- ============================================================
	local shop = Instance.new("Model")
	shop.Name = "ShopStall"
	shop.Parent = lobby

	local shopCF = CFrame.lookAt(Vector3.new(27.5, Y0, 2.0), Vector3.new(0, Y0, 2.0))
	mkPart(shop, "ShopPlinth", Vector3.new(15.2, 0.5, 8.6), shopCF * CFrame.new(0, 0.25, 0), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(shop, "CounterBody", Vector3.new(12.6, 3.0, 2.0), shopCF * CFrame.new(0, 2.0, -2.5), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	mkPart(shop, "CounterTop",  Vector3.new(13.2, 0.45, 2.5), shopCF * CFrame.new(0, 3.65, -2.5), COL.OakPlank, Enum.Material.WoodPlanks, true)

	for _, px in ipairs({-6.4, 6.4}) do
		for _, pz in ipairs({-3.2, 3.0}) do
			mkPart(shop, "StallPost", Vector3.new(1.0, 10.2, 1.0), shopCF * CFrame.new(px, 5.6, pz), COL.OakBark, Enum.Material.Wood, true)
		end
	end
	for sIdx = -5, 5 do
		local stripeCol = (sIdx % 2 == 0) and COL.Redstone or Color3.fromRGB(246, 240, 224)
		mkPart(shop, "AwningStripe", Vector3.new(1.26, 0.45, 7.8), shopCF * CFrame.new(sIdx * 1.24, 10.8, -0.1) * CFrame.Angles(math.rad(10), 0, 0), stripeCol, Enum.Material.SmoothPlastic, true)
	end

	local shopSign = mkPart(shop, "ShopSign", Vector3.new(13.6, 3.2, 0.9), shopCF * CFrame.new(0, 13.7, -3.0), COL.Obsidian, Enum.Material.SmoothPlastic, true)
	makeSurfacePlaque(shopSign, Enum.NormalId.Front, "TRAILS & HAMMER SHOP", "[E] Cosmetic Auras & Ban Hammers", COL.Gold, 620, 150)
	makeSurfacePlaque(shopSign, Enum.NormalId.Back,  "TRAILS & HAMMER SHOP", "[E] Cosmetic Auras & Ban Hammers", COL.Gold, 620, 150)

	-- Counter Display Props: Mini Voxel Anvil, Glowing Redstone Ban Hammer & Trail Crystals!
	mkPart(shop, "AnvilBase", Vector3.new(1.8, 0.5, 1.2), shopCF * CFrame.new(-3.6, 4.12, -2.5), COL.Deepslate, Enum.Material.Basalt, false)
	mkPart(shop, "AnvilTop",  Vector3.new(2.2, 0.7, 1.3), shopCF * CFrame.new(-3.6, 4.75, -2.5), COL.Deepslate, Enum.Material.Basalt, false)
	mkPart(shop, "DispHammerHandle", Vector3.new(0.28, 2.2, 0.28), shopCF * CFrame.new(-3.1, 5.6, -2.5) * CFrame.Angles(0, 0, math.rad(-32)), COL.OakPlank, Enum.Material.WoodPlanks, false)
	mkPart(shop, "DispHammerHead",   Vector3.new(1.5, 0.95, 0.95), shopCF * CFrame.new(-3.6, 6.4, -2.5) * CFrame.Angles(0, 0, math.rad(-32)), COL.Redstone, Enum.Material.Neon, false)
	mkPart(shop, "DispCyanGem",      Vector3.new(0.95, 1.3, 0.95), shopCF * CFrame.new(2.2, 4.65, -2.5) * CFrame.Angles(0, math.rad(35), 0), COL.Diamond, Enum.Material.Neon, false)
	mkPart(shop, "DispGoldGem",      Vector3.new(0.85, 1.1, 0.85), shopCF * CFrame.new(3.9, 4.55, -2.5) * CFrame.Angles(0, math.rad(15), 0), COL.Gold, Enum.Material.Neon, false)

	-- Blocky Minecraft Armorer Shopkeeper NPC behind counter!
	local npcCF = shopCF * CFrame.new(0, 0.5, 0.2)
	mkPart(shop, "ArmorerLegs",  Vector3.new(2.0, 2.3, 1.1), npcCF * CFrame.new(0, 1.15, 0), COL.Deepslate, Enum.Material.SmoothPlastic, true)
	mkPart(shop, "ArmorerTorso", Vector3.new(2.2, 2.3, 1.3), npcCF * CFrame.new(0, 3.4, 0), COL.StoneBrick, Enum.Material.SmoothPlastic, true)
	mkPart(shop, "ArmorerApron", Vector3.new(1.7, 2.1, 1.36), npcCF * CFrame.new(0, 3.1, 0), COL.OakBark, Enum.Material.SmoothPlastic, false)
	mkPart(shop, "ArmorerArms",  Vector3.new(2.6, 0.8, 0.85), npcCF * CFrame.new(0, 3.05, -0.82), COL.StoneBrick, Enum.Material.SmoothPlastic, false)
	mkPart(shop, "ArmorerHead",  Vector3.new(1.8, 2.0, 1.8), npcCF * CFrame.new(0, 5.5, 0), Color3.fromRGB(226, 182, 142), Enum.Material.SmoothPlastic, false)
	mkPart(shop, "ArmorerNose",  Vector3.new(0.42, 0.72, 0.46), npcCF * CFrame.new(0, 5.25, -1.04), Color3.fromRGB(204, 158, 118), Enum.Material.SmoothPlastic, false)
	mkPart(shop, "ArmorerEyeL",  Vector3.new(0.32, 0.28, 0.12), npcCF * CFrame.new(-0.38, 5.6, -0.92), COL.Emerald, Enum.Material.Neon, false)
	mkPart(shop, "ArmorerEyeR",  Vector3.new(0.32, 0.28, 0.12), npcCF * CFrame.new( 0.38, 5.6, -0.92), COL.Emerald, Enum.Material.Neon, false)
	mkPart(shop, "ArmorerHelm",  Vector3.new(2.05, 0.85, 2.05), npcCF * CFrame.new(0, 6.45, 0), COL.StoneDark, Enum.Material.Metal, false)

	-- Stacked Oak Crates beside ShopStall
	mkPart(shop, "Crate1", Vector3.new(3.2, 3.2, 3.2), shopCF * CFrame.new(-9.2, 1.6, 0.5), COL.OakPlank, Enum.Material.WoodPlanks, true)
	mkPart(shop, "Crate2", Vector3.new(2.8, 2.8, 2.8), shopCF * CFrame.new(-9.0, 4.6, 0.6) * CFrame.Angles(0, math.rad(18), 0), COL.SprucePlk, Enum.Material.WoodPlanks, true)

	-- Invisible ShopPromptPart preserving exact contract: Workspace.Lobby.ShopStall.ShopPromptPart.OpenShopPrompt!
	local promptPart = mkPart(shop, "ShopPromptPart", Vector3.new(2, 2, 2), shopCF * CFrame.new(0, 4.4, -2.8), COL.Diamond, Enum.Material.SmoothPlastic, false)
	promptPart.Transparency = 1
	promptPart.CastShadow = false
	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.Name = "OpenShopPrompt"
	shopPrompt.ObjectText = "COSMETIC SHOP"
	shopPrompt.ActionText = "Browse Trails & Hammers"
	shopPrompt.KeyboardKeyCode = Enum.KeyCode.E
	shopPrompt.HoldDuration = 0
	shopPrompt.MaxActivationDistance = 13
	shopPrompt.RequiresLineOfSight = false
	shopPrompt.Style = Enum.ProximityPromptStyle.Custom
	shopPrompt.Parent = promptPart

	-- ============================================================
	-- 6. SCENIC VILLAGE PROPS: WISHING WELL, BENCHES, MINI MINESHAFT & LANTERNS!
	-- ============================================================
	local decor = Instance.new("Model")
	decor.Name = "VillageDecorations"
	decor.Parent = lobby

	-- A) South-West Minecraft Cobblestone Wishing Well (X = -22, Z = 26)
	local wellPos = Vector3.new(-22, Y0, 26)
	mkPart(decor, "WellStep",  Vector3.new(8.8, 0.6, 8.8), CFrame.new(wellPos + Vector3.new(0, 0.3, 0)), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(decor, "WellWallN", Vector3.new(6.8, 2.8, 1.2), CFrame.new(wellPos + Vector3.new(0, 2.0, -2.8)), Color3.new(1, 1, 1), Enum.Material.Brick, true)
	mkPart(decor, "WellWallS", Vector3.new(6.8, 2.8, 1.2), CFrame.new(wellPos + Vector3.new(0, 2.0,  2.8)), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(decor, "WellWallW", Vector3.new(1.2, 2.8, 4.4), CFrame.new(wellPos + Vector3.new(-2.8, 2.0, 0)), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(decor, "WellWallE", Vector3.new(1.2, 2.8, 4.4), CFrame.new(wellPos + Vector3.new( 2.8, 2.0, 0)), Color3.new(1, 1, 1), Enum.Material.Brick, true)
	local water = mkPart(decor, "WellWater", Vector3.new(4.4, 1.8, 4.4), CFrame.new(wellPos + Vector3.new(0, 1.5, 0)), COL.Water, Enum.Material.Glass, true)
	water.Transparency = 0.22
	for _, wx in ipairs({-2.7, 2.7}) do
		for _, wz in ipairs({-2.7, 2.7}) do
			mkPart(decor, "WellPost", Vector3.new(0.85, 6.2, 0.85), CFrame.new(wellPos + Vector3.new(wx, 6.4, wz)), COL.OakBark, Enum.Material.Wood, true)
		end
	end
	mkPart(decor, "WellRoofLow", Vector3.new(8.2, 1.0, 8.2), CFrame.new(wellPos + Vector3.new(0, 9.8, 0)), COL.OakPlank, Enum.Material.WoodPlanks, true)
	mkPart(decor, "WellRoofTop", Vector3.new(5.4, 1.0, 5.4), CFrame.new(wellPos + Vector3.new(0, 10.8, 0)), COL.SprucePlk, Enum.Material.WoodPlanks, true)

	-- B) North-East Decorative Mini Mineshaft Hillside & Ore Minecart (X = 31, Z = -23)
	local msPos = Vector3.new(31, Y0, -23)
	local hillGrass = mkPart(decor, "HillTop", Vector3.new(16, 4, 14), CFrame.new(msPos + Vector3.new(3, 7.0, -2)), COL.Grass, Enum.Material.Grass, true)
	if TEX then addSideTextures(hillGrass, TEX.GrassSide, 4, 4) end
	mkPart(decor, "HillRockL", Vector3.new(5.0, 6.0, 12.0), CFrame.new(msPos + Vector3.new(-2.5, 3.0, -1)), COL.Stone, Enum.Material.Slate, true)
	mkPart(decor, "HillRockR", Vector3.new(6.0, 6.0, 12.0), CFrame.new(msPos + Vector3.new( 7.5, 3.0, -1)), COL.Stone, Enum.Material.Slate, true)
	mkPart(decor, "HillRockB", Vector3.new(6.0, 6.0, 4.0),  CFrame.new(msPos + Vector3.new( 2.5, 3.0, -5)), COL.Deepslate, Enum.Material.Basalt, true)
	mkPart(decor, "TunnelDark", Vector3.new(5.0, 5.4, 1.2), CFrame.new(msPos + Vector3.new( 2.5, 2.7, -2.5)), COL.Obsidian, Enum.Material.SmoothPlastic, true)
	mkPart(decor, "TimberL", Vector3.new(1.1, 5.8, 1.1), CFrame.new(msPos + Vector3.new(0.2, 2.9, 2.2)), COL.OakBark, Enum.Material.Wood, true)
	mkPart(decor, "TimberR", Vector3.new(1.1, 5.8, 1.1), CFrame.new(msPos + Vector3.new(4.8, 2.9, 2.2)), COL.OakBark, Enum.Material.Wood, true)
	mkPart(decor, "TimberT", Vector3.new(6.4, 1.1, 1.3), CFrame.new(msPos + Vector3.new(2.5, 6.1, 2.2)), COL.SprucePlk, Enum.Material.WoodPlanks, true)

	-- Decorative Ore Minecart rolling out of the mini portal with Toony Diamond & Gold blocks!
	local cartPos = msPos + Vector3.new(2.5, 0, 5.5)
	for t = 0, 3 do
		mkPart(decor, "TrackTie", Vector3.new(3.2, 0.16, 0.6), CFrame.new(msPos + Vector3.new(2.5, 0.08, 1.0 + t * 2.2)), COL.SprucePlk, Enum.Material.WoodPlanks, false)
	end
	mkPart(decor, "TrackRailL", Vector3.new(0.25, 0.24, 8.2), CFrame.new(msPos + Vector3.new(1.5, 0.2, 4.2)), COL.StoneBrick, Enum.Material.Metal, false)
	mkPart(decor, "TrackRailR", Vector3.new(0.25, 0.24, 8.2), CFrame.new(msPos + Vector3.new(3.5, 0.2, 4.2)), COL.StoneBrick, Enum.Material.Metal, false)
	mkPart(decor, "MinecartBody", Vector3.new(2.8, 1.8, 3.6), CFrame.new(cartPos + Vector3.new(0, 1.3, 0)), COL.Deepslate, Enum.Material.Metal, true)
	mkPart(decor, "CartDiamond", Vector3.new(1.4, 1.4, 1.4), CFrame.new(cartPos + Vector3.new(-0.45, 2.3, -0.5)) * CFrame.Angles(0.2, 0.5, 0.1), Color3.new(1, 1, 1), Enum.Material.Basalt, false, "ToonyOreDiamond")
	mkPart(decor, "CartGold",    Vector3.new(1.3, 1.3, 1.3), CFrame.new(cartPos + Vector3.new( 0.55, 2.2,  0.6)) * CFrame.Angles(-0.2, 0.3, 0.2), Color3.new(1, 1, 1), Enum.Material.Slate, false, "ToonyOreGold")

	-- C) Park Benches along the South & Central Plaza
	spawnParkBench(decor, Vector3.new(-10.5, Y0, 23.0), 90)
	spawnParkBench(decor, Vector3.new( 10.5, Y0, 23.0), -90)
	spawnParkBench(decor, Vector3.new( 19.5, Y0, 17.5), 180)

	-- D) 6 Toony Village Lantern Posts framing the courtyard
	spawnVillageLanternPost(decor, Vector3.new(-15.5, Y0, -11.5), Vector3.new( 1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new( 15.5, Y0, -11.5), Vector3.new(-1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new(-15.5, Y0,  15.5), Vector3.new( 1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new( 15.5, Y0,  15.5), Vector3.new(-1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new(-11.0, Y0,  34.0), Vector3.new( 1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new( 11.0, Y0,  34.0), Vector3.new(-1, 0, 0))

	-- ============================================================
	-- 7. TREES, HEDGES, RAISED PLANTER BEDS & WILDFLOWER MEADOWS!
	-- ============================================================
	local treesFolder = Instance.new("Model")
	treesFolder.Name = "VoxelTrees"
	treesFolder.Parent = lobby

	spawnVoxelTree(treesFolder, Vector3.new(-40, Y0, -37), "Oak",    1.15)
	spawnVoxelTree(treesFolder, Vector3.new(-24, Y0, -39), "Cherry", 0.95)
	spawnVoxelTree(treesFolder, Vector3.new( 41, Y0, -39), "Birch",  1.10)
	spawnVoxelTree(treesFolder, Vector3.new(-41, Y0,  37), "Birch",  1.05)
	spawnVoxelTree(treesFolder, Vector3.new( 39, Y0,  36), "Oak",    1.20)
	spawnVoxelTree(treesFolder, Vector3.new( 41, Y0,  16), "Cherry", 0.95)
	spawnVoxelTree(treesFolder, Vector3.new(-42, Y0, -17), "Oak",    1.00)

	local gardens = Instance.new("Model")
	gardens.Name = "FlowerGardens"
	gardens.Parent = lobby

	-- 4 Raised Oak & Grass-Side Flower Planters flanking North Arch & South Arrival Terrace
	spawnPlanterBox(gardens, Vector3.new(-15.0, Y0, -17.0), 5.6, 3.2, 1)
	spawnPlanterBox(gardens, Vector3.new( 15.0, Y0, -17.0), 5.6, 3.2, 7)
	spawnPlanterBox(gardens, Vector3.new(-13.5, Y0,  29.0), 3.6, 6.4, 13)
	spawnPlanterBox(gardens, Vector3.new( 13.5, Y0,  29.0), 3.6, 6.4, 19)

	-- Low Leafy Bush Hedges accenting Plaza corners
	local bushSpots = {
		Vector3.new(-18, Y0 + 1.3, -15), Vector3.new(18, Y0 + 1.3, -15),
		Vector3.new(-18, Y0 + 1.3,  18), Vector3.new(18, Y0 + 1.3,  18),
		Vector3.new(-35, Y0 + 1.3,  20), Vector3.new(26, Y0 + 1.3,  24),
	}
	for bIdx, bp in ipairs(bushSpots) do
		mkPart(gardens, "HedgeBush_" .. bIdx, Vector3.new(3.4, 2.6, 3.4), CFrame.new(bp), COL.LeavesOak, Enum.Material.LeafyGrass, true)
	end

	-- Wildflower Meadow Clusters scattered across all 4 lush grassy quadrants!
	local meadowCenters = {
		Vector3.new(-28, Y0, -24),
		Vector3.new(-18, Y0, -32),
		Vector3.new( 18, Y0, -32),
		Vector3.new(-34, Y0,  28),
		Vector3.new(-18, Y0,  38),
		Vector3.new( 20, Y0,  36),
		Vector3.new( 30, Y0,  28),
		Vector3.new( 38, Y0,  -8),
		Vector3.new( 22, Y0, -12),
		Vector3.new(-19, Y0, -11),
	}
	local fSeed = 1
	for _, mc in ipairs(meadowCenters) do
		local offsets = {
			Vector3.new(0, 0, 0),
			Vector3.new(2.1, 0, 1.3),
			Vector3.new(-1.8, 0, 1.6),
			Vector3.new(1.4, 0, -1.9),
			Vector3.new(-2.2, 0, -1.2),
		}
		for _, off in ipairs(offsets) do
			fSeed += 1
			spawnVoxelFlower(gardens, mc + off, fSeed, (fSeed * 67) % 360)
		end
	end

	lobby:SetAttribute("ToonyVillageVersion", LOBBY_VERSION)
end

function ToonyVisualsService.ApplyAll()
	ToonyVisualsService.InstallMaterials()
	ToonyVisualsService.InstallOreTemplates()
	ToonyVisualsService.RebuildLobby()
end

function ToonyVisualsService.EnsureInstalled()
	ToonyVisualsService.InstallMaterials()
	ToonyVisualsService.InstallOreTemplates()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby or lobby:GetAttribute("ToonyVillageVersion") ~= LOBBY_VERSION then
		ToonyVisualsService.RebuildLobby()
	end
end

return ToonyVisualsService
