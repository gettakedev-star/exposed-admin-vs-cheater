-- Toony / Bare-Bones 16x16 Minecraft Texture Pack, Natural Lighting & Village Courtyard Lobby Builder
-- Installs crisp 16x16 nearest-neighbor MaterialVariants across the entire game (Lobby, Voxel Mine & Courtroom),
-- balances Lighting & post-processing so blocks look grounded and non-toxic, and builds an overlap-free Village Courtyard Lobby!

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MaterialService = game:GetService("MaterialService")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))

local ToonyVisualsService = {}

local LOBBY_VERSION = 8
local COURTROOM_VERSION = 2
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

function ToonyVisualsService.ConfigureLighting()
	-- 1. Replace any default/duplicate Skies with one crisp blocky MinecraftSky and deduplicate Atmosphere/PostFX
	local keptAtmo: Atmosphere? = nil
	local keptBloom: BloomEffect? = nil
	local keptCC: ColorCorrectionEffect? = nil

	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") then
			child:Destroy()
		elseif child:IsA("Atmosphere") then
			if not keptAtmo then
				keptAtmo = child
			else
				child:Destroy()
			end
		elseif child:IsA("BloomEffect") then
			if not keptBloom then
				keptBloom = child
			else
				child:Destroy()
			end
		elseif child:IsA("ColorCorrectionEffect") then
			if not keptCC then
				keptCC = child
			else
				child:Destroy()
			end
		elseif child:IsA("DepthOfFieldEffect") then
			child.Enabled = false
		elseif child:IsA("SunRaysEffect") then
			child.Intensity = 0.02
			child.Spread = 0.2
		end
	end

	-- Clean blocky Minecraft Skybox + Square Pixel Sun & Moon (no photorealistic wispy clouds!)
	local mcSky = Instance.new("Sky")
	mcSky.Name = "MinecraftSky"
	mcSky.CelestialBodiesShown = true
	mcSky.StarCount = 1200
	mcSky.SunAngularSize = 15
	mcSky.MoonAngularSize = 12
	if TEX and TEX.SkySide then
		mcSky.SkyboxBk = TEX.SkySide
		mcSky.SkyboxFt = TEX.SkySide
		mcSky.SkyboxLf = TEX.SkySide
		mcSky.SkyboxRt = TEX.SkySide
		mcSky.SkyboxUp = TEX.SkyUp
		mcSky.SkyboxDn = TEX.SkyDn
		mcSky.SunTextureId = TEX.SkySun
		mcSky.MoonTextureId = TEX.SkyMoon
	end
	mcSky.Parent = Lighting

	-- Remove any photorealistic Terrain Clouds so only our crisp 3D blocky Minecraft voxel clouds appear
	local terrainClouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if terrainClouds then
		terrainClouds:Destroy()
	end

	if not keptAtmo then
		keptAtmo = Instance.new("Atmosphere")
		keptAtmo.Name = "Atmosphere"
		keptAtmo.Parent = Lighting
	end
	keptAtmo.Density = 0.12
	keptAtmo.Offset = 0.22
	keptAtmo.Haze = 0
	keptAtmo.Glare = 0
	keptAtmo.Color = Color3.fromRGB(190, 218, 252)
	keptAtmo.Decay = Color3.fromRGB(148, 178, 224)

	if not keptBloom then
		keptBloom = Instance.new("BloomEffect")
		keptBloom.Name = "Bloom"
		keptBloom.Parent = Lighting
	end
	keptBloom.Enabled = true
	keptBloom.Intensity = 0.05
	keptBloom.Threshold = 3.0
	keptBloom.Size = 12

	if not keptCC then
		keptCC = Instance.new("ColorCorrectionEffect")
		keptCC.Name = "ColorCorrection"
		keptCC.Parent = Lighting
	end
	keptCC.Enabled = true
	keptCC.Brightness = -0.01
	keptCC.Contrast = 0.04
	keptCC.Saturation = -0.06
	keptCC.TintColor = Color3.fromRGB(255, 252, 248)

	-- 2. Bright, crisp Bare-Bones daylight (Brightness = 2.1) with the square Minecraft Sun framed cleanly above the Lobby horizon!
	Lighting.Brightness = 2.1
	Lighting.ExposureCompensation = -0.24
	Lighting.EnvironmentDiffuseScale = 0.36
	Lighting.EnvironmentSpecularScale = 0.18
	Lighting.OutdoorAmbient = Color3.fromRGB(116, 124, 136)
	Lighting.Ambient = Color3.fromRGB(46, 52, 64)
	Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.ClockTime = 10.2
	Lighting.GeographicLatitude = -25
	Lighting.GlobalShadows = true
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

	ToonyVisualsService.ConfigureLighting()
end

function ToonyVisualsService.InstallOreTemplates()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local ores = assets and assets:FindFirstChild("OreTemplates")
	if not ores then return end

	local specs = {
		Coal    = {baseMat = Enum.Material.Slate,  variant = "ToonyOreCoal",    glow = nil},
		Iron    = {baseMat = Enum.Material.Slate,  variant = "ToonyOreIron",    glow = nil},
		Gold    = {baseMat = Enum.Material.Slate,  variant = "ToonyOreGold",    glow = Color3.fromRGB(238, 194, 72)},
		Diamond = {baseMat = Enum.Material.Basalt, variant = "ToonyOreDiamond", glow = Color3.fromRGB(82, 214, 238)},
		Emerald = {baseMat = Enum.Material.Basalt, variant = "ToonyOreEmerald", glow = Color3.fromRGB(72, 218, 122)},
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
		tpl.Color = Color3.fromRGB(232, 234, 240)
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
			pl.Brightness = 0.42
			pl.Range = 8
		end
	end
end

-- ============================================================
-- TOONY MINECRAFT VILLAGE COURTYARD LOBBY BUILDER (ZERO OVERLAPS)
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

local function addSideTextures(part: Part, texId: string, tileU: number, tileV: number, tint: Color3?)
	for _, face in ipairs({Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right}) do
		local t = Instance.new("Texture")
		t.Name = "SideTex_" .. face.Name
		t.Face = face
		t.Texture = texId
		t.StudsPerTileU = tileU
		t.StudsPerTileV = tileV
		t.Color3 = tint or Color3.new(1, 1, 1)
		t.Parent = part
	end
end

local function addAllFaceTextures(part: Part, texId: string, tile: number, tint: Color3?)
	for _, face in ipairs({Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top, Enum.NormalId.Bottom}) do
		local t = Instance.new("Texture")
		t.Name = "Tex_" .. face.Name
		t.Face = face
		t.Texture = texId
		t.StudsPerTileU = tile
		t.StudsPerTileV = tile
		t.Color3 = tint or Color3.new(1, 1, 1)
		t.Parent = part
	end
end

-- Grounded, natural Bare-Bones Minecraft palette (no radioactive greens or blinding whites!)
local COL = {
	Grass         = Color3.fromRGB(92, 156, 62),
	GrassSideTint = Color3.fromRGB(204, 192, 198),
	LeavesOak     = Color3.fromRGB(76, 142, 52),
	LeavesBirch   = Color3.fromRGB(94, 154, 62),
	LeavesPink    = Color3.fromRGB(214, 146, 170),
	Dirt          = Color3.fromRGB(132, 88, 56),
	Stone         = Color3.fromRGB(126, 132, 142),
	Deepslate     = Color3.fromRGB(72, 78, 90),
	StoneBrick    = Color3.fromRGB(138, 144, 154),
	MossyTint     = Color3.fromRGB(216, 220, 212),
	StoneDark     = Color3.fromRGB(102, 108, 120),
	Plaza         = Color3.fromRGB(194, 182, 156),
	PlazaMosaic   = Color3.fromRGB(206, 192, 162),
	PlazaTrim     = Color3.fromRGB(136, 142, 154),
	OakPlank      = Color3.fromRGB(158, 116, 72),
	SprucePlk     = Color3.fromRGB(106, 72, 42),
	OakBark       = Color3.fromRGB(104, 70, 42),
	BirchBark     = Color3.fromRGB(212, 208, 198),
	Water         = Color3.fromRGB(64, 152, 208),
	Gold          = Color3.fromRGB(232, 186, 54),
	Emerald       = Color3.fromRGB(58, 178, 104),
	Redstone      = Color3.fromRGB(198, 58, 62),
	Diamond       = Color3.fromRGB(68, 192, 216),
	Amethyst      = Color3.fromRGB(164, 92, 218),
	Obsidian      = Color3.fromRGB(18, 16, 26),
}

local FLOWER_TYPES = {
	{Name = "Poppy",       Petal = Color3.fromRGB(208, 56, 60),   Center = Color3.fromRGB(42, 30, 26),    Tall = 1.12},
	{Name = "Dandelion",   Petal = Color3.fromRGB(232, 196, 54),  Center = Color3.fromRGB(212, 148, 32),  Tall = 0.98},
	{Name = "BlueOrchid",  Petal = Color3.fromRGB(72, 178, 218),  Center = Color3.fromRGB(214, 236, 245), Tall = 1.18},
	{Name = "Allium",      Petal = Color3.fromRGB(174, 98, 218),  Center = Color3.fromRGB(224, 188, 240), Tall = 1.30},
	{Name = "PinkTulip",   Petal = Color3.fromRGB(222, 122, 162), Center = Color3.fromRGB(234, 212, 128), Tall = 1.12},
	{Name = "OrangeTulip", Petal = Color3.fromRGB(224, 128, 48),  Center = Color3.fromRGB(234, 204, 86),  Tall = 1.12},
}

-- Disjoint 7-part voxel flower (zero intersecting or coplanar petals/leaves!)
local function spawnVoxelFlower(parent: Instance, basePos: Vector3, kindIdx: number, yawDeg: number)
	local f = FLOWER_TYPES[((kindIdx - 1) % #FLOWER_TYPES) + 1]
	local stemCol = Color3.fromRGB(74, 138, 50)
	local cf = CFrame.new(basePos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local stemH = f.Tall - 0.04
	mkPart(parent, "FlowerStem", Vector3.new(0.20, stemH, 0.20), cf * CFrame.new(0, 0.02 + stemH * 0.5, 0), stemCol, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerLeafL", Vector3.new(0.18, 0.12, 0.20), cf * CFrame.new(-0.21, f.Tall * 0.45, 0), stemCol, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerLeafR", Vector3.new(0.18, 0.12, 0.20), cf * CFrame.new( 0.21, f.Tall * 0.45, 0), stemCol, Enum.Material.SmoothPlastic, false)

	local headY = f.Tall + 0.18
	mkPart(parent, "FlowerCore",   Vector3.new(0.26, 0.32, 0.26), cf * CFrame.new(0, headY, 0), f.Center, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerPetalW", Vector3.new(0.22, 0.24, 0.26), cf * CFrame.new(-0.26, headY - 0.02, 0), f.Petal, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerPetalE", Vector3.new(0.22, 0.24, 0.26), cf * CFrame.new( 0.26, headY - 0.02, 0), f.Petal, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerPetalN", Vector3.new(0.26, 0.24, 0.22), cf * CFrame.new(0, headY - 0.02, -0.26), f.Petal, Enum.Material.SmoothPlastic, false)
	mkPart(parent, "FlowerPetalS", Vector3.new(0.26, 0.24, 0.22), cf * CFrame.new(0, headY - 0.02,  0.26), f.Petal, Enum.Material.SmoothPlastic, false)
end

local function spawnVoxelTree(parent: Instance, basePos: Vector3, style: string, scaleH: number)
	local tree = Instance.new("Model")
	tree.Name = "ToonyTree_" .. style
	tree.Parent = parent

	local barkCol = (style == "Birch") and COL.BirchBark or COL.OakBark
	local leafCol = (style == "Cherry") and COL.LeavesPink or ((style == "Birch") and COL.LeavesBirch or COL.LeavesOak)
	local trunkH = math.floor(6.8 * scaleH + 0.5)

	mkPart(tree, "Trunk", Vector3.new(3.0, trunkH, 3.0), CFrame.new(basePos + Vector3.new(0, 0.02 + trunkH * 0.5, 0)), barkCol, Enum.Material.Wood, true)
	if style == "Birch" then
		-- Surface bark patches placed cleanly outside the 3.0x3.0 trunk (zero internal penetration!)
		mkPart(tree, "BirchMarkF", Vector3.new(1.3, 0.48, 0.06), CFrame.new(basePos + Vector3.new( 0.2, 2.2, -1.55)), Color3.fromRGB(54, 56, 62), Enum.Material.SmoothPlastic, false)
		mkPart(tree, "BirchMarkB", Vector3.new(1.3, 0.48, 0.06), CFrame.new(basePos + Vector3.new(-0.3, 4.1,  1.55)), Color3.fromRGB(54, 56, 62), Enum.Material.SmoothPlastic, false)
		mkPart(tree, "BirchMarkL", Vector3.new(0.06, 0.48, 1.3), CFrame.new(basePos + Vector3.new(-1.55, 3.1, 0.2)), Color3.fromRGB(54, 56, 62), Enum.Material.SmoothPlastic, false)
		mkPart(tree, "BirchMarkR", Vector3.new(0.06, 0.48, 1.3), CFrame.new(basePos + Vector3.new( 1.55, 4.9, -0.2)), Color3.fromRGB(54, 56, 62), Enum.Material.SmoothPlastic, false)
	end

	-- Stepped 3-tier Minecraft blocky leaf canopy with clean 0.02 vertical separation
	local cY0 = basePos.Y + 0.04 + trunkH
	mkPart(tree, "CanopyLow", Vector3.new(11.4, 3.6, 11.4), CFrame.new(basePos.X, cY0 + 1.80, basePos.Z), leafCol, Enum.Material.LeafyGrass, true)
	mkPart(tree, "CanopyMid", Vector3.new(8.6,  3.4, 8.6),  CFrame.new(basePos.X, cY0 + 5.32, basePos.Z), leafCol, Enum.Material.LeafyGrass, true)
	mkPart(tree, "CanopyTop", Vector3.new(5.2,  2.6, 5.2),  CFrame.new(basePos.X, cY0 + 8.34, basePos.Z), leafCol, Enum.Material.LeafyGrass, true)
end

local function spawnVillageLanternPost(parent: Instance, basePos: Vector3, armDir: Vector3)
	local post = Instance.new("Model")
	post.Name = "VillageLanternPost"
	post.Parent = parent

	mkPart(post, "Plinth", Vector3.new(2.4, 1.58, 2.4), CFrame.new(basePos + Vector3.new(0, 0.79, 0)), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(post, "Shaft",  Vector3.new(1.0, 9.00, 1.0), CFrame.new(basePos + Vector3.new(0, 6.10, 0)), COL.SprucePlk, Enum.Material.Wood, true)

	local armCenter = basePos + Vector3.new(0, 10.10, 0) + armDir * 1.52
	local armSize = (math.abs(armDir.X) > 0.5) and Vector3.new(2.0, 0.76, 0.76) or Vector3.new(0.76, 0.76, 2.0)
	mkPart(post, "Arm", armSize, CFrame.new(armCenter), COL.OakPlank, Enum.Material.WoodPlanks, false)

	local lampXZ = basePos + armDir * 1.95
	mkPart(post, "Chain", Vector3.new(0.22, 0.88, 0.22), CFrame.new(lampXZ + Vector3.new(0, 9.26, 0)), COL.Deepslate, Enum.Material.Metal, false)

	-- SmoothPlastic WITHOUT ToonyGlowLamp MaterialVariant so ONLY the 6 local face Textures render (zero double-texture!)
	local lamp = mkPart(post, "GlowLamp", Vector3.new(1.76, 1.76, 1.76), CFrame.new(lampXZ + Vector3.new(0, 7.92, 0)), Color3.fromRGB(238, 224, 196), Enum.Material.SmoothPlastic, false)
	if TEX then
		addAllFaceTextures(lamp, TEX.GlowLamp, 1.76, Color3.fromRGB(238, 224, 196))
	end
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(246, 230, 196)
	pl.Brightness = 0.48
	pl.Range = 16
	pl.Parent = lamp
end

local function spawnPlanterBox(parent: Instance, centerPos: Vector3, lenX: number, lenZ: number, seedBase: number)
	local box = Instance.new("Model")
	box.Name = "FlowerPlanter"
	box.Parent = parent

	-- Soil sits cleanly inside the 4 wooden rims (no SideTex needed because sides are enclosed by rims -> zero double-texture!)
	mkPart(box, "PlanterSoil", Vector3.new(lenX - 0.04, 1.56, lenZ - 0.04), CFrame.new(centerPos + Vector3.new(0, 0.78, 0)), COL.Grass, Enum.Material.Grass, true)
	local rimT = 0.35
	mkPart(box, "RimN", Vector3.new(lenX + rimT * 2, 1.68, rimT), CFrame.new(centerPos + Vector3.new(0, 0.84, -lenZ * 0.5 - rimT * 0.5)), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	mkPart(box, "RimS", Vector3.new(lenX + rimT * 2, 1.68, rimT), CFrame.new(centerPos + Vector3.new(0, 0.84,  lenZ * 0.5 + rimT * 0.5)), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	mkPart(box, "RimW", Vector3.new(rimT, 1.68, lenZ - 0.04), CFrame.new(centerPos + Vector3.new(-lenX * 0.5 - rimT * 0.5, 0.84, 0)), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	mkPart(box, "RimE", Vector3.new(rimT, 1.68, lenZ - 0.04), CFrame.new(centerPos + Vector3.new( lenX * 0.5 + rimT * 0.5, 0.84, 0)), COL.SprucePlk, Enum.Material.WoodPlanks, true)

	local cols = math.max(2, math.floor(lenX / 2.0))
	local rows = math.max(1, math.floor(lenZ / 2.0))
	local idx = seedBase
	for ix = 1, cols do
		for iz = 1, rows do
			idx += 1
			local fx = centerPos.X - lenX * 0.5 + (ix - 0.5) * (lenX / cols)
			local fz = centerPos.Z - lenZ * 0.5 + (iz - 0.5) * (lenZ / rows)
			spawnVoxelFlower(box, Vector3.new(fx, centerPos.Y + 1.56, fz), idx, (idx * 47) % 360)
		end
	end
end

local function spawnParkBench(parent: Instance, pos: Vector3, yawDeg: number)
	local b = Instance.new("Model")
	b.Name = "VillageBench"
	b.Parent = parent
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	mkPart(b, "LegL", Vector3.new(0.8, 1.44, 1.9), cf * CFrame.new(-2.4, 0.72, 0), COL.StoneDark, Enum.Material.Cobblestone, true)
	mkPart(b, "LegR", Vector3.new(0.8, 1.44, 1.9), cf * CFrame.new( 2.4, 0.72, 0), COL.StoneDark, Enum.Material.Cobblestone, true)
	mkPart(b, "Seat", Vector3.new(6.2, 0.44, 2.0), cf * CFrame.new(0, 1.68, 0.05), COL.OakPlank, Enum.Material.WoodPlanks, true)
	mkPart(b, "Back", Vector3.new(6.2, 1.50, 0.40), cf * CFrame.new(0, 2.67, -0.75), COL.OakPlank, Enum.Material.WoodPlanks, true)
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
		sLbl.TextColor3 = Color3.fromRGB(224, 230, 240)
		sLbl.TextStrokeColor3 = Color3.fromRGB(8, 8, 12)
		sLbl.TextStrokeTransparency = 0.12
		sLbl.Font = Enum.Font.Code
		sLbl.TextScaled = true
		sLbl.Parent = bg
	end
end

-- ============================================================
-- DETAILED ARTICULATED MINECRAFT VILLAGER NPC BUILDER (ZERO OVERLAPS)
-- Supports "ARMORER" (Lobby Blacksmith/Cosmetics) & "MINE_TRADER" (Underground Master Merchant).
-- Structured into LegsGroup, TorsoGroup, ArmsGroup, and HeadGroup (with blinking Eyelids & Brows)
-- so GameplayWorldController can animate smooth eye-contact tracking, blinking, breathing, nods & trade hops!
-- ============================================================
function ToonyVisualsService.BuildVillagerNPC(parent: Instance, baseCF: CFrame, style: string, scale: number?): Model
	local s = scale or 1.0
	local isTrader = (style == "MINE_TRADER")

	local npc = Instance.new("Model")
	npc.Name = "VillagerNPC"
	npc.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	npc:SetAttribute("IsVillagerNPC", true)
	npc:SetAttribute("VillagerStyle", style)
	npc:SetAttribute("VillagerScale", s)
	CollectionService:AddTag(npc, "VillagerNPC")

	local function vPart(grp: Instance, name: string, sz: Vector3, relCF: CFrame, col: Color3, mat: Enum.Material, collide: boolean?): Part
		local scaledCF = CFrame.new(relCF.Position * s) * relCF.Rotation
		return mkPart(grp, name, sz * s, baseCF * scaledCF, col, mat, collide == true)
	end

	-- Invisible root anchor storing exact ground origin & forward direction (-Z) for client procedural animation!
	local rootAnchor = mkPart(npc, "VillagerRoot", Vector3.new(0.4, 0.4, 0.4) * s, baseCF * CFrame.new(0, 0.2 * s, 0), COL.Obsidian, Enum.Material.SmoothPlastic, false)
	rootAnchor.Transparency = 1
	rootAnchor.CastShadow = false
	npc.PrimaryPart = rootAnchor

	-- Palette per profession
	local skinTone   = Color3.fromRGB(218, 174, 134)
	local noseTone   = Color3.fromRGB(198, 152, 114)
	local nostrilCol = Color3.fromRGB(164, 120, 86)
	local browCol    = Color3.fromRGB(62, 42, 26)
	local scleraCol  = Color3.fromRGB(238, 240, 244)
	local irisCol    = isTrader and Color3.fromRGB(46, 194, 102) or Color3.fromRGB(58, 174, 112)
	local bootCol    = Color3.fromRGB(48, 36, 28)
	local beltCol    = Color3.fromRGB(82, 52, 30)
	local buckleCol  = isTrader and Color3.fromRGB(238, 192, 52) or Color3.fromRGB(212, 168, 62)

	local robeLowCol = isTrader and Color3.fromRGB(22, 92, 54)   or Color3.fromRGB(58, 62, 72)
	local robeTopCol = isTrader and Color3.fromRGB(30, 126, 74)  or Color3.fromRGB(78, 84, 96)
	local sleeveCol  = isTrader and Color3.fromRGB(26, 114, 66)  or Color3.fromRGB(68, 74, 86)
	local trimCol    = isTrader and Color3.fromRGB(232, 186, 54) or Color3.fromRGB(110, 116, 128)
	local cuffCol    = isTrader and Color3.fromRGB(218, 172, 46) or Color3.fromRGB(102, 68, 42)
	local pouchCol   = Color3.fromRGB(108, 70, 42)

	-- 1. LEGS GROUP (Planted boots & lower villager robe)
	local legsGrp = Instance.new("Model")
	legsGrp.Name = "LegsGroup"
	legsGrp.Parent = npc

	vPart(legsGrp, "BootL",      Vector3.new(0.74, 0.50, 0.94), CFrame.new(-0.44, 0.27, -0.04), bootCol, Enum.Material.SmoothPlastic, true)
	vPart(legsGrp, "BootR",      Vector3.new(0.74, 0.50, 0.94), CFrame.new( 0.44, 0.27, -0.04), bootCol, Enum.Material.SmoothPlastic, true)
	vPart(legsGrp, "RobeSkirt",  Vector3.new(1.92, 1.56, 1.12), CFrame.new(0, 1.32, 0),         robeLowCol, Enum.Material.SmoothPlastic, true)
	-- Disjoint hem trim strips wrapping lower robe border
	vPart(legsGrp, "HemTrimF",   Vector3.new(1.92, 0.22, 0.06), CFrame.new(0, 0.67, -0.61),     trimCol, Enum.Material.SmoothPlastic, false)
	vPart(legsGrp, "HemTrimB",   Vector3.new(1.92, 0.22, 0.06), CFrame.new(0, 0.67,  0.61),     trimCol, Enum.Material.SmoothPlastic, false)
	vPart(legsGrp, "HemTrimL",   Vector3.new(0.06, 0.22, 1.12), CFrame.new(-1.01, 0.67, 0),     trimCol, Enum.Material.SmoothPlastic, false)
	vPart(legsGrp, "HemTrimR",   Vector3.new(0.06, 0.22, 1.12), CFrame.new( 1.01, 0.67, 0),     trimCol, Enum.Material.SmoothPlastic, false)

	-- 2. TORSO GROUP (Breathes, leans toward customer, hops joyfully on purchase!)
	local torsoGrp = Instance.new("Model")
	torsoGrp.Name = "TorsoGroup"
	torsoGrp.Parent = npc

	local torsoCore = vPart(torsoGrp, "TorsoCore", Vector3.new(2.04, 2.24, 1.20), CFrame.new(0, 3.24, 0), robeTopCol, Enum.Material.SmoothPlastic, true)
	torsoGrp.PrimaryPart = torsoCore
	vPart(torsoGrp, "NeckCollar", Vector3.new(1.62, 0.14, 1.16), CFrame.new(0, 4.45, 0), trimCol, Enum.Material.SmoothPlastic, false)

	-- Disjoint leather waist belt + brass buckle + side hip pouches
	vPart(torsoGrp, "BeltF",      Vector3.new(2.04, 0.30, 0.08), CFrame.new(0, 2.36, -0.66),    beltCol, Enum.Material.SmoothPlastic, false)
	vPart(torsoGrp, "BeltB",      Vector3.new(2.04, 0.30, 0.08), CFrame.new(0, 2.36,  0.66),    beltCol, Enum.Material.SmoothPlastic, false)
	vPart(torsoGrp, "BeltL",      Vector3.new(0.08, 0.30, 1.18), CFrame.new(-1.08, 2.36, 0),    beltCol, Enum.Material.SmoothPlastic, false)
	vPart(torsoGrp, "BeltR",      Vector3.new(0.08, 0.30, 1.18), CFrame.new( 1.08, 2.36, 0),    beltCol, Enum.Material.SmoothPlastic, false)
	vPart(torsoGrp, "BeltBuckle", Vector3.new(0.46, 0.36, 0.08), CFrame.new(0, 2.36, -0.76),    buckleCol, Enum.Material.Metal, false)
	vPart(torsoGrp, "HipPouchL",  Vector3.new(0.24, 0.54, 0.44), CFrame.new(-1.26, 2.32, -0.06), pouchCol, Enum.Material.SmoothPlastic, false)
	vPart(torsoGrp, "HipPouchR",  Vector3.new(0.24, 0.54, 0.44), CFrame.new( 1.26, 2.32, -0.06), pouchCol, Enum.Material.SmoothPlastic, false)
	vPart(torsoGrp, "RankBadge",  Vector3.new(0.06, 0.24, 0.24), CFrame.new( 1.41, 2.34, -0.06), isTrader and COL.Emerald or COL.Gold, Enum.Material.SmoothPlastic, false)

	if isTrader then
		-- Emerald Master Merchant gold-trimmed shoulder stole, pendant & mantle caps
		vPart(torsoGrp, "StoleL",     Vector3.new(0.36, 1.72, 0.08), CFrame.new(-0.50, 3.44, -0.66), trimCol, Enum.Material.SmoothPlastic, false)
		vPart(torsoGrp, "StoleR",     Vector3.new(0.36, 1.72, 0.08), CFrame.new( 0.50, 3.44, -0.66), trimCol, Enum.Material.SmoothPlastic, false)
		vPart(torsoGrp, "Medallion",  Vector3.new(0.38, 0.38, 0.08), CFrame.new(0, 3.84, -0.66) * CFrame.Angles(0, 0, math.rad(45)), COL.Emerald, Enum.Material.SmoothPlastic, false)
		vPart(torsoGrp, "MantleL",    Vector3.new(0.42, 0.28, 1.14), CFrame.new(-1.26, 4.18, 0),     trimCol, Enum.Material.SmoothPlastic, false)
		vPart(torsoGrp, "MantleR",    Vector3.new(0.42, 0.28, 1.14), CFrame.new( 1.26, 4.18, 0),     trimCol, Enum.Material.SmoothPlastic, false)
	else
		-- Blacksmith Armorer oiled leather apron, shoulder straps, tool pocket & iron pauldrons
		local apronCol = Color3.fromRGB(108, 70, 42)
		vPart(torsoGrp, "ApronBody",  Vector3.new(1.52, 1.62, 0.08), CFrame.new(0, 3.36, -0.66),    apronCol, Enum.Material.SmoothPlastic, false)
		vPart(torsoGrp, "ApronStrapL",Vector3.new(0.24, 0.14, 0.08), CFrame.new(-0.54, 4.26, -0.66), beltCol, Enum.Material.SmoothPlastic, false)
		vPart(torsoGrp, "ApronStrapR",Vector3.new(0.24, 0.14, 0.08), CFrame.new( 0.54, 4.26, -0.66), beltCol, Enum.Material.SmoothPlastic, false)
		vPart(torsoGrp, "ApronPocket",Vector3.new(0.66, 0.40, 0.06), CFrame.new(0, 2.92, -0.75),    beltCol, Enum.Material.SmoothPlastic, false)
		vPart(torsoGrp, "PauldronL",  Vector3.new(0.44, 0.32, 1.14), CFrame.new(-1.27, 4.18, 0),    COL.Deepslate, Enum.Material.Metal, false)
		vPart(torsoGrp, "PauldronR",  Vector3.new(0.44, 0.32, 1.14), CFrame.new( 1.27, 4.18, 0),    COL.Deepslate, Enum.Material.Metal, false)
	end

	-- 3. ARMS GROUP (Iconic folded crossed Minecraft Villager sleeves that breathe & gesture warmly!)
	local armsGrp = Instance.new("Model")
	armsGrp.Name = "ArmsGroup"
	armsGrp.Parent = npc

	local armPivot = vPart(armsGrp, "ArmsPivot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 3.68, -0.25), COL.Obsidian, Enum.Material.SmoothPlastic, false)
	armPivot.Transparency = 1
	armPivot.CastShadow = false
	armsGrp.PrimaryPart = armPivot

	vPart(armsGrp, "UpperSleeveL", Vector3.new(0.60, 1.14, 0.60), CFrame.new(-1.46, 3.30, -0.32) * CFrame.Angles(math.rad(34), 0, 0), sleeveCol, Enum.Material.SmoothPlastic, false)
	vPart(armsGrp, "UpperSleeveR", Vector3.new(0.60, 1.14, 0.60), CFrame.new( 1.46, 3.30, -0.32) * CFrame.Angles(math.rad(34), 0, 0), sleeveCol, Enum.Material.SmoothPlastic, false)
	-- Disjoint 3-part crossed forearms + central tucked cuff seam
	vPart(armsGrp, "FoldedArmL",   Vector3.new(0.96, 0.62, 0.62), CFrame.new(-0.62, 2.86, -1.16), sleeveCol, Enum.Material.SmoothPlastic, false)
	vPart(armsGrp, "FoldedSeam",   Vector3.new(0.22, 0.66, 0.66), CFrame.new( 0.00, 2.86, -1.16), cuffCol,   Enum.Material.SmoothPlastic, false)
	vPart(armsGrp, "FoldedArmR",   Vector3.new(0.96, 0.62, 0.62), CFrame.new( 0.62, 2.86, -1.16), sleeveCol, Enum.Material.SmoothPlastic, false)
	if isTrader then
		-- Master Merchant offers a sparkling emerald gem resting cleanly atop his folded sleeves!
		vPart(armsGrp, "OfferedEmerald", Vector3.new(0.34, 0.42, 0.34), CFrame.new(0, 3.44, -1.18) * CFrame.Angles(0, math.rad(45), 0), COL.Emerald, Enum.Material.SmoothPlastic, false)
	end

	-- 4. HEAD GROUP (Tall classic Villager head, big dangling nose, 2-tone blinking eyes, expressive brow & headgear!)
	local headGrp = Instance.new("Model")
	headGrp.Name = "HeadGroup"
	headGrp.Parent = npc

	local neckPivot = vPart(headGrp, "NeckPivot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 4.56, 0), COL.Obsidian, Enum.Material.SmoothPlastic, false)
	neckPivot.Transparency = 1
	neckPivot.CastShadow = false
	headGrp.PrimaryPart = neckPivot

	vPart(headGrp, "HeadMain", Vector3.new(1.72, 2.16, 1.72), CFrame.new(0, 5.64, 0), skinTone, Enum.Material.SmoothPlastic, false)

	-- Iconic big dangling Minecraft Villager nose + underside nostril tone
	vPart(headGrp, "NoseMain", Vector3.new(0.42, 0.78, 0.42), CFrame.new(0, 5.14, -1.09), noseTone,   Enum.Material.SmoothPlastic, false)
	vPart(headGrp, "NoseTip",  Vector3.new(0.38, 0.10, 0.36), CFrame.new(0, 4.68, -1.09), nostrilCol, Enum.Material.SmoothPlastic, false)

	-- Classic 2-tone Minecraft Villager eyes (outer white sclera + inner emerald iris + blinking skin eyelids!)
	vPart(headGrp, "ScleraL",  Vector3.new(0.20, 0.26, 0.05), CFrame.new(-0.52, 5.68, -0.905), scleraCol, Enum.Material.SmoothPlastic, false)
	vPart(headGrp, "IrisL",    Vector3.new(0.20, 0.26, 0.05), CFrame.new(-0.30, 5.68, -0.905), irisCol,   Enum.Material.SmoothPlastic, false)
	vPart(headGrp, "ScleraR",  Vector3.new(0.20, 0.26, 0.05), CFrame.new( 0.52, 5.68, -0.905), scleraCol, Enum.Material.SmoothPlastic, false)
	vPart(headGrp, "IrisR",    Vector3.new(0.20, 0.26, 0.05), CFrame.new( 0.30, 5.68, -0.905), irisCol,   Enum.Material.SmoothPlastic, false)

	-- Upper eyelids positioned cleanly in front of the eyes (client scales/slides them down during blinks with zero Z-fighting!)
	vPart(headGrp, "EyelidL",  Vector3.new(0.44, 0.05, 0.03), CFrame.new(-0.41, 5.85, -0.955), skinTone, Enum.Material.SmoothPlastic, false)
	vPart(headGrp, "EyelidR",  Vector3.new(0.44, 0.05, 0.03), CFrame.new( 0.41, 5.85, -0.955), skinTone, Enum.Material.SmoothPlastic, false)

	-- Expressive iconic Villager unibrow (client raises slightly when greeting or pondering!)
	vPart(headGrp, "Unibrow",  Vector3.new(1.42, 0.20, 0.09), CFrame.new(0, 6.02, -0.935), browCol, Enum.Material.SmoothPlastic, false)

	if isTrader then
		-- Master Miner-Merchant Wide-Brimmed Hat + Leather Band + Emerald Brass Headlamp!
		vPart(headGrp, "HatBrim",      Vector3.new(2.42, 0.20, 2.42), CFrame.new(0, 6.84, 0),     trimCol, Enum.Material.Metal, false)
		vPart(headGrp, "HatBand",      Vector3.new(1.94, 0.18, 1.94), CFrame.new(0, 7.05, 0),     beltCol, Enum.Material.SmoothPlastic, false)
		vPart(headGrp, "HatCrown",     Vector3.new(1.84, 0.54, 1.84), CFrame.new(0, 7.43, 0),     robeLowCol, Enum.Material.SmoothPlastic, false)
		vPart(headGrp, "HatLampMount", Vector3.new(0.56, 0.44, 0.18), CFrame.new(0, 7.36, -1.03), buckleCol, Enum.Material.Metal, false)
		vPart(headGrp, "HatLampLens",  Vector3.new(0.36, 0.28, 0.06), CFrame.new(0, 7.36, -1.17), COL.Emerald, Enum.Material.SmoothPlastic, false)
	else
		-- Blacksmith Armorer Forged Iron Helmet + Crest + Iconic Flipped-Up Welding Mask!
		vPart(headGrp, "HelmDome",     Vector3.new(1.92, 0.54, 1.92), CFrame.new(0, 7.01, 0),     COL.StoneDark, Enum.Material.Metal, false)
		vPart(headGrp, "HelmCrest",    Vector3.new(0.42, 0.20, 1.96), CFrame.new(0, 7.40, 0),     COL.Deepslate, Enum.Material.Metal, false)
		vPart(headGrp, "WelderVisor",  Vector3.new(1.84, 0.42, 0.18), CFrame.new(0, 6.54, -1.08), COL.Deepslate, Enum.Material.Metal, false)
		vPart(headGrp, "VisorSlit",    Vector3.new(1.12, 0.12, 0.05), CFrame.new(0, 6.54, -1.22), COL.Obsidian,  Enum.Material.SmoothPlastic, false)
		vPart(headGrp, "VisorRivetL",  Vector3.new(0.14, 0.14, 0.05), CFrame.new(-0.74, 6.54, -1.22), buckleCol, Enum.Material.Metal, false)
		vPart(headGrp, "VisorRivetR",  Vector3.new(0.14, 0.14, 0.05), CFrame.new( 0.74, 6.54, -1.22), buckleCol, Enum.Material.Metal, false)
	end

	-- Parent atomically AFTER every group & part is built so clients receive the complete rig in one snapshot!
	npc.Parent = parent
	return npc
end

local function buildHubMatchPortals(lobby: Instance, plazaTopY: number)
	local portalsFolder = Instance.new("Folder")
	portalsFolder.Name = "HubPortals"
	portalsFolder.Parent = lobby

	local portalConfigs = GameConfig.HUB_PORTALS or {}
	for _, pCfg in ipairs(portalConfigs) do
		local pModel = Instance.new("Model")
		pModel.Name = "Portal_" .. tostring(pCfg.Id)
		pModel.Parent = portalsFolder

		local accent = pCfg.Accent or COL.Emerald
		local cx = pCfg.Center.X
		local cz = pCfg.Center.Z
		local baseY = plazaTopY + 0.02

		-- 1. Walk-On Match Portal Pad (10.2 x 10.2 studs, zero corner overlap!)
		local qz = Instance.new("Model")
		qz.Name = "QueueZone"
		qz.Parent = pModel

		local floorPad = mkPart(qz, "QueueFloor", Vector3.new(9.64, 0.20, 9.64), CFrame.new(cx, baseY + 0.10, cz) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(22, 42, 44), Enum.Material.SmoothPlastic, true)
		floorPad.Transparency = 0.06

		local fGui = Instance.new("SurfaceGui")
		fGui.Name = "QueueFloorGui"
		fGui.Face = Enum.NormalId.Top
		fGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		fGui.CanvasSize = Vector2.new(420, 420)
		fGui.LightInfluence = 0
		fGui.Parent = floorPad

		local fRoot = Instance.new("Frame")
		fRoot.Name = "Frame"
		fRoot.Size = UDim2.fromScale(1, 1)
		fRoot.BackgroundTransparency = 1
		fRoot.Parent = fGui

		local fTitle = Instance.new("TextLabel")
		fTitle.Name = "FloorTitle"
		fTitle.Size = UDim2.new(0.92, 0, 0.24, 0)
		fTitle.Position = UDim2.new(0.04, 0, 0.18, 0)
		fTitle.BackgroundTransparency = 1
		fTitle.Font = Enum.Font.Arcade
		fTitle.Text = pCfg.Title or ("MATCH PORTAL #" .. tostring(pCfg.Id))
		fTitle.TextColor3 = accent
		fTitle.TextScaled = true
		fTitle.Parent = fRoot

		local fSub = Instance.new("TextLabel")
		fSub.Name = "FloorSub"
		fSub.Size = UDim2.new(0.92, 0, 0.36, 0)
		fSub.Position = UDim2.new(0.04, 0, 0.48, 0)
		fSub.BackgroundTransparency = 1
		fSub.Font = Enum.Font.Arcade
		fSub.Text = "NEED 3+ PLAYERS\n0 / 10 READY"
		fSub.TextColor3 = Color3.fromRGB(238, 244, 255)
		fSub.TextScaled = true
		fSub.Parent = fRoot

		local halfSpan = 5.00
		for _, sx in ipairs({-1, 1}) do
			for _, sz in ipairs({-1, 1}) do
				mkPart(qz, "CornerPost",   Vector3.new(0.68, 2.90, 0.68), CFrame.new(cx + sx * halfSpan, baseY + 1.45, cz + sz * halfSpan), Color3.fromRGB(44, 50, 62), Enum.Material.Metal, true)
				mkPart(qz, "CornerBeacon", Vector3.new(0.80, 0.50, 0.80), CFrame.new(cx + sx * halfSpan, baseY + 3.17, cz + sz * halfSpan), accent, Enum.Material.SmoothPlastic, true)
			end
		end
		mkPart(qz, "ZoneRimN",  Vector3.new(9.24, 0.30, 0.38), CFrame.new(cx, baseY + 0.15, cz - halfSpan), accent, Enum.Material.SmoothPlastic, true)
		mkPart(qz, "ZoneRimS",  Vector3.new(9.24, 0.30, 0.38), CFrame.new(cx, baseY + 0.15, cz + halfSpan), accent, Enum.Material.SmoothPlastic, true)
		mkPart(qz, "ZoneRimW",  Vector3.new(0.38, 0.30, 9.24), CFrame.new(cx - halfSpan, baseY + 0.15, cz), accent, Enum.Material.SmoothPlastic, true)
		mkPart(qz, "ZoneRimE",  Vector3.new(0.38, 0.30, 9.24), CFrame.new(cx + halfSpan, baseY + 0.15, cz), accent, Enum.Material.SmoothPlastic, true)

		local wN = mkPart(qz, "ZoneWallN", Vector3.new(9.24, 2.40, 0.08), CFrame.new(cx, baseY + 1.54, cz - halfSpan), accent, Enum.Material.SmoothPlastic, false)
		local wS = mkPart(qz, "ZoneWallS", Vector3.new(9.24, 2.40, 0.08), CFrame.new(cx, baseY + 1.54, cz + halfSpan), accent, Enum.Material.SmoothPlastic, false)
		local wW = mkPart(qz, "ZoneWallW", Vector3.new(0.08, 2.40, 9.24), CFrame.new(cx - halfSpan, baseY + 1.54, cz), accent, Enum.Material.SmoothPlastic, false)
		local wE = mkPart(qz, "ZoneWallE", Vector3.new(0.08, 2.40, 9.24), CFrame.new(cx + halfSpan, baseY + 1.54, cz), accent, Enum.Material.SmoothPlastic, false)
		wN.Transparency, wS.Transparency, wW.Transparency, wE.Transparency = 0.86, 0.86, 0.86, 0.86

		-- 2. Overhead 10-Player Roster Queue Screen Behind Portal (facing South +Z!)
		local qb = Instance.new("Model")
		qb.Name = "QueueBoard"
		qb.Parent = pModel

		local bx = pCfg.BoardX or cx
		local bz = pCfg.BoardZ or -21.8
		local legZ = bz - 0.28
		local screenCY = plazaTopY + 7.20
		local boardW = 11.40
		local boardH = 8.80

		mkPart(qb, "FootL", Vector3.new(1.50, 0.46, 1.70), CFrame.new(bx - 4.00, plazaTopY + 0.25, legZ), COL.StoneDark, Enum.Material.Cobblestone, true)
		mkPart(qb, "FootR", Vector3.new(1.50, 0.46, 1.70), CFrame.new(bx + 4.00, plazaTopY + 0.25, legZ), COL.StoneDark, Enum.Material.Cobblestone, true)
		mkPart(qb, "LegL",  Vector3.new(0.92, 2.24, 0.92), CFrame.new(bx - 4.00, plazaTopY + 1.62, legZ), COL.Deepslate, Enum.Material.Metal, true)
		mkPart(qb, "LegR",  Vector3.new(0.92, 2.24, 0.92), CFrame.new(bx + 4.00, plazaTopY + 1.62, legZ), COL.Deepslate, Enum.Material.Metal, true)

		mkPart(qb, "BoardTrimTop", Vector3.new(boardW + 0.68, 0.30, 0.92), CFrame.new(bx, screenCY + boardH * 0.5 + 0.17, bz), accent, Enum.Material.SmoothPlastic, true)
		mkPart(qb, "BoardTrimBot", Vector3.new(boardW + 0.68, 0.30, 0.92), CFrame.new(bx, screenCY - boardH * 0.5 - 0.17, bz), accent, Enum.Material.SmoothPlastic, true)
		mkPart(qb, "BoardTrimL",   Vector3.new(0.30, boardH, 0.92),        CFrame.new(bx - boardW * 0.5 - 0.17, screenCY, bz), accent, Enum.Material.SmoothPlastic, true)
		mkPart(qb, "BoardTrimR",   Vector3.new(0.30, boardH, 0.92),        CFrame.new(bx + boardW * 0.5 + 0.17, screenCY, bz), accent, Enum.Material.SmoothPlastic, true)

		local screenBody = mkPart(qb, "ScreenBody", Vector3.new(boardW, boardH, 0.80), CFrame.new(bx, screenCY, bz) * CFrame.Angles(0, math.rad(180), 0), COL.Obsidian, Enum.Material.SmoothPlastic, true)

		local sGui = Instance.new("SurfaceGui")
		sGui.Name = "QueueScreenGui"
		sGui.Face = Enum.NormalId.Front
		sGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sGui.CanvasSize = Vector2.new(680, 524)
		sGui.LightInfluence = 0
		sGui.Parent = screenBody

		local root = Instance.new("Frame")
		root.Name = "Root"
		root.Size = UDim2.fromScale(1, 1)
		root.BackgroundColor3 = Color3.fromRGB(13, 16, 24)
		root.BorderSizePixel = 0
		root.Parent = sGui

		local hdr = Instance.new("Frame")
		hdr.Name = "Header"
		hdr.Size = UDim2.new(1, -24, 0, 64)
		hdr.Position = UDim2.new(0, 12, 0, 10)
		hdr.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
		hdr.BorderSizePixel = 0
		hdr.Parent = root
		local hdrSt = Instance.new("UIStroke")
		hdrSt.Color = accent
		hdrSt.Thickness = 3
		hdrSt.LineJoinMode = Enum.LineJoinMode.Miter
		hdrSt.Parent = hdr

		local hTitle = Instance.new("TextLabel")
		hTitle.Name = "Title"
		hTitle.Size = UDim2.new(0.72, -16, 1, -12)
		hTitle.Position = UDim2.new(0, 14, 0, 6)
		hTitle.BackgroundTransparency = 1
		hTitle.Font = Enum.Font.Arcade
		hTitle.Text = pCfg.Title or ("MATCH PORTAL #" .. tostring(pCfg.Id))
		hTitle.TextColor3 = accent
		hTitle.TextXAlignment = Enum.TextXAlignment.Left
		hTitle.TextScaled = true
		hTitle.Parent = hdr

		local cBadge = Instance.new("TextLabel")
		cBadge.Name = "CountBadge"
		cBadge.Size = UDim2.new(0.26, -12, 1, -16)
		cBadge.Position = UDim2.new(0.74, 0, 0, 8)
		cBadge.BackgroundColor3 = Color3.fromRGB(12, 16, 22)
		cBadge.BorderSizePixel = 0
		cBadge.Font = Enum.Font.Arcade
		cBadge.Text = "0 / 10"
		cBadge.TextColor3 = Color3.fromRGB(255, 224, 82)
		cBadge.TextScaled = true
		cBadge.Parent = hdr

		local stLbl = Instance.new("TextLabel")
		stLbl.Name = "StatusLabel"
		stLbl.Size = UDim2.new(1, -28, 0, 36)
		stLbl.Position = UDim2.new(0, 14, 0, 80)
		stLbl.BackgroundTransparency = 1
		stLbl.Font = Enum.Font.Arcade
		stLbl.Text = "STEP INTO PORTAL! (MIN 3 PLAYERS)"
		stLbl.TextColor3 = Color3.fromRGB(218, 236, 250)
		stLbl.TextScaled = true
		stLbl.Parent = root

		local grid = Instance.new("Frame")
		grid.Name = "SlotsGrid"
		grid.Size = UDim2.new(1, -24, 1, -134)
		grid.Position = UDim2.new(0, 12, 0, 122)
		grid.BackgroundTransparency = 1
		grid.Parent = root

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0.488, 0, 0, 68)
		gl.CellPadding = UDim2.new(0.024, 0, 0, 8)
		gl.FillDirection = Enum.FillDirection.Vertical
		gl.FillDirectionMaxCells = 5
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = grid

		for slotIdx = 1, 10 do
			local slot = Instance.new("Frame")
			slot.Name = "Slot_" .. tostring(slotIdx)
			slot.LayoutOrder = slotIdx
			slot.BackgroundColor3 = Color3.fromRGB(20, 25, 38)
			slot.BorderSizePixel = 0
			slot.Parent = grid

			local sst = Instance.new("UIStroke")
			sst.Name = "SlotStroke"
			sst.Color = Color3.fromRGB(52, 62, 84)
			sst.Thickness = 2
			sst.LineJoinMode = Enum.LineJoinMode.Miter
			sst.Parent = slot

			local numLbl = Instance.new("TextLabel")
			numLbl.Name = "Num"
			numLbl.Size = UDim2.new(0, 56, 1, -12)
			numLbl.Position = UDim2.new(0, 6, 0, 6)
			numLbl.BackgroundColor3 = Color3.fromRGB(30, 38, 56)
			numLbl.BorderSizePixel = 0
			numLbl.Font = Enum.Font.Arcade
			numLbl.Text = "#" .. tostring(slotIdx)
			numLbl.TextColor3 = Color3.fromRGB(130, 146, 176)
			numLbl.TextScaled = true
			numLbl.Parent = slot

			local pName = Instance.new("TextLabel")
			pName.Name = "PlayerName"
			pName.Size = UDim2.new(1, -74, 0.54, 0)
			pName.Position = UDim2.new(0, 68, 0.08, 0)
			pName.BackgroundTransparency = 1
			pName.Font = Enum.Font.Arcade
			pName.Text = "-- EMPTY --"
			pName.TextColor3 = Color3.fromRGB(98, 110, 134)
			pName.TextXAlignment = Enum.TextXAlignment.Left
			pName.TextScaled = true
			pName.Parent = slot

			local rTag = Instance.new("TextLabel")
			rTag.Name = "RoleTag"
			rTag.Size = UDim2.new(1, -74, 0.34, 0)
			rTag.Position = UDim2.new(0, 68, 0.60, 0)
			rTag.BackgroundTransparency = 1
			rTag.Font = Enum.Font.Arcade
			rTag.Text = "[?] RANDOM"
			rTag.TextColor3 = Color3.fromRGB(165, 228, 255)
			rTag.TextXAlignment = Enum.TextXAlignment.Left
			rTag.TextScaled = true
			rTag.Visible = false
			rTag.Parent = slot
		end
	end
end

function ToonyVisualsService.PurgeStaleSafetyBarriers()
	-- Remove legacy hardcoded small-mine / small-lobby invisible walls from MapSafetyBarriers
	-- (Mine bounds are enforced dynamically by VoxelMineService's 6-wall Outer Vault + Bedrock shell;
	--  Lobby perimeter bounds are enforced by IslandTerrain.SafetyBarrier_1..4 at +-52.2!)
	local msb = Workspace:FindFirstChild("MapSafetyBarriers")
	if not msb then return end
	for _, child in ipairs(msb:GetChildren()) do
		if child.Name ~= "CourtLavaFloor" then
			child:Destroy()
		end
	end
end

function ToonyVisualsService.RebuildLobby()
	ToonyVisualsService.PurgeStaleSafetyBarriers()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then
		lobby = Instance.new("Folder")
		lobby.Name = "Lobby"
		lobby.Parent = Workspace
	end

	local maSpawn = Workspace:FindFirstChild("MatchArrivalSpawn")
	if maSpawn then
		maSpawn:Destroy()
	end

	for _, child in ipairs(lobby:GetChildren()) do
		child:Destroy()
	end

	local Y0 = 37.00       -- Top lawn surface elevation
	local Y_GROUND = 37.02 -- Base elevation for props resting on lawn (0.02 gap prevents lawn coplanar Z-fights)
	local Y_PLAZA  = 37.22 -- Top elevation of CourtyardPaths slabs

	buildHubMatchPortals(lobby, Y_PLAZA)

	-- ============================================================
	-- 1. LAYERED TOONY FLOATING SKY-ISLAND & SEGMENTED PERIMETER FENCE
	-- ============================================================
	local terrainModel = Instance.new("Model")
	terrainModel.Name = "IslandTerrain"
	terrainModel.Parent = lobby

	-- Split top turf cap (Grass MaterialVariant, NO Textures) from side grass cliff (SmoothPlastic + SideTex) so sides NEVER double-texture!
	mkPart(terrainModel, "IslandTurfCap", Vector3.new(104.00, 0.40, 104.00), CFrame.new(0, Y0 - 0.20, 0), COL.Grass, Enum.Material.Grass, true)
	local grassCliff = mkPart(terrainModel, "IslandGrassCliff", Vector3.new(103.92, 3.58, 103.92), CFrame.new(0, Y0 - 2.21, 0), COL.Dirt, Enum.Material.SmoothPlastic, true)
	if TEX then
		addSideTextures(grassCliff, TEX.GrassSide, 4, 3.58, COL.GrassSideTint)
	end
	mkPart(terrainModel, "IslandDirt",  Vector3.new(96, 5.96, 96), CFrame.new(0, Y0 - 7.00, 0),  COL.Dirt,      Enum.Material.Ground, true)
	mkPart(terrainModel, "IslandRock1", Vector3.new(84, 7.96, 84), CFrame.new(0, Y0 - 13.98, 0), COL.Stone,     Enum.Material.Slate,  false)
	mkPart(terrainModel, "IslandRock2", Vector3.new(64, 7.96, 64), CFrame.new(0, Y0 - 21.96, 0), COL.Deepslate, Enum.Material.Basalt, false)

	-- Invisible high safety barriers around the 104x104 perimeter
	local fenceR = 50.0
	local invWalls = {
		{sz = Vector3.new(106, 12, 2), pos = Vector3.new(0, Y0 + 6, -fenceR - 2.2)},
		{sz = Vector3.new(106, 12, 2), pos = Vector3.new(0, Y0 + 6,  fenceR + 2.2)},
		{sz = Vector3.new(2, 12, 102), pos = Vector3.new(-fenceR - 2.2, Y0 + 6, 0)},
		{sz = Vector3.new(2, 12, 102), pos = Vector3.new( fenceR + 2.2, Y0 + 6, 0)},
	}
	for i, iw in ipairs(invWalls) do
		local b = mkPart(terrainModel, "SafetyBarrier_" .. i, iw.sz, CFrame.new(iw.pos), COL.Stone, Enum.Material.SmoothPlastic, true)
		b.Transparency = 1
		b.CastShadow = false
	end

	-- Stone-brick pillars at 10-stud intervals + disjoint bay curbs & oak fence rails strictly between pillars!
	for step = -50, 50, 10 do
		local isCorner = (math.abs(step) == 50)
		local pSz = isCorner and Vector3.new(3.0, 4.8, 3.0) or Vector3.new(2.0, 3.8, 2.0)
		local pMat = (step % 20 == 0) and Enum.Material.Brick or Enum.Material.Cobblestone
		local pCol = (pMat == Enum.Material.Brick) and COL.MossyTint or COL.StoneBrick
		mkPart(terrainModel, "FencePillarN_" .. step, pSz, CFrame.new(step, Y_GROUND + pSz.Y * 0.5, -fenceR), pCol, pMat, true)
		mkPart(terrainModel, "FencePillarS_" .. step, pSz, CFrame.new(step, Y_GROUND + pSz.Y * 0.5,  fenceR), pCol, pMat, true)
		if not isCorner then
			mkPart(terrainModel, "FencePillarW_" .. step, pSz, CFrame.new(-fenceR, Y_GROUND + pSz.Y * 0.5, step), pCol, pMat, true)
			mkPart(terrainModel, "FencePillarE_" .. step, pSz, CFrame.new( fenceR, Y_GROUND + pSz.Y * 0.5, step), pCol, pMat, true)
		end
	end

	for bay = 0, 9 do
		local s1 = -50 + bay * 10
		local s2 = s1 + 10
		local segMin = s1 + ((s1 == -50) and 1.53 or 1.03)
		local segMax = s2 - ((s2 ==  50) and 1.53 or 1.03)
		local segLen = segMax - segMin
		local segMid = (segMin + segMax) * 0.5

		mkPart(terrainModel, "CurbN_" .. bay, Vector3.new(segLen, 1.18, 1.60), CFrame.new(segMid, Y_GROUND + 0.59, -fenceR), COL.StoneBrick, Enum.Material.Cobblestone, true)
		mkPart(terrainModel, "CurbS_" .. bay, Vector3.new(segLen, 1.18, 1.60), CFrame.new(segMid, Y_GROUND + 0.59,  fenceR), COL.StoneBrick, Enum.Material.Cobblestone, true)
		mkPart(terrainModel, "CurbW_" .. bay, Vector3.new(1.60, 1.18, segLen), CFrame.new(-fenceR, Y_GROUND + 0.59, segMid), COL.StoneBrick, Enum.Material.Cobblestone, true)
		mkPart(terrainModel, "CurbE_" .. bay, Vector3.new(1.60, 1.18, segLen), CFrame.new( fenceR, Y_GROUND + 0.59, segMid), COL.StoneBrick, Enum.Material.Cobblestone, true)

		for rIdx, yRail in ipairs({Y_GROUND + 1.98, Y_GROUND + 3.08}) do
			mkPart(terrainModel, "FenceRailN_" .. bay .. "_" .. rIdx, Vector3.new(segLen, 0.42, 0.42), CFrame.new(segMid, yRail, -fenceR), COL.OakPlank, Enum.Material.WoodPlanks, true)
			mkPart(terrainModel, "FenceRailS_" .. bay .. "_" .. rIdx, Vector3.new(segLen, 0.42, 0.42), CFrame.new(segMid, yRail,  fenceR), COL.OakPlank, Enum.Material.WoodPlanks, true)
			mkPart(terrainModel, "FenceRailW_" .. bay .. "_" .. rIdx, Vector3.new(0.42, 0.42, segLen), CFrame.new(-fenceR, yRail, segMid), COL.OakPlank, Enum.Material.WoodPlanks, true)
			mkPart(terrainModel, "FenceRailE_" .. bay .. "_" .. rIdx, Vector3.new(0.42, 0.42, segLen), CFrame.new( fenceR, yRail, segMid), COL.OakPlank, Enum.Material.WoodPlanks, true)
		end
	end

	-- ============================================================
	-- 2. DISJOINT COURTYARD PLAZA SLABS & BORDER CURBS (ZERO Z-FIGHTS!)
	-- ============================================================
	local pathsModel = Instance.new("Model")
	pathsModel.Name = "CourtyardPaths"
	pathsModel.Parent = lobby

	local slabH = 0.20
	local slabY = Y_GROUND + slabH * 0.5 -- 37.12 (Y: 37.02 .. 37.22)
	local curbH = 0.24
	local curbY = Y_GROUND + curbH * 0.5 -- 37.14 (Y: 37.02 .. 37.26)

	local function addSlabX(name: string, xMin: number, xMax: number, zMin: number, zMax: number)
		mkPart(pathsModel, name, Vector3.new(xMax - xMin, slabH, zMax - zMin), CFrame.new((xMin + xMax) * 0.5, slabY, (zMin + zMax) * 0.5), COL.Plaza, Enum.Material.Sandstone, true)
	end
	local function addCurbX(name: string, xMin: number, xMax: number, zMin: number, zMax: number)
		mkPart(pathsModel, name, Vector3.new(xMax - xMin, curbH, zMax - zMin), CFrame.new((xMin + xMax) * 0.5, curbY, (zMin + zMax) * 0.5), COL.PlazaTrim, Enum.Material.Cobblestone, true)
	end

	-- Strictly disjoint X/Z Sandstone slabs separated by clean 0.04 expansion joints (expanded for 3-Portal Hub!)
	addSlabX("CentralPlaza", -20.00,  20.00, -12.00,  16.00)
	addSlabX("NorthPath",    -20.00,  20.00, -24.60, -12.04)
	addSlabX("SouthNeck",     -5.50,   5.50,  16.04,  22.96)
	addSlabX("SpawnTerrace",  -8.50,   8.50,  23.00,  35.00)
	addSlabX("WestPath",     -29.50, -20.04, -13.00,  17.00)
	addSlabX("EastPath",      20.04,  23.16,  -6.50,  10.50)

	-- Strictly disjoint outer Cobblestone curbs framing the walkways
	addCurbX("NorthCurbW",   -21.00, -20.04, -24.60, -13.00)
	addCurbX("NorthCurbE",    20.04,  21.00, -24.60, -13.00)
	addCurbX("NorthCurbEnd", -21.00,  21.00, -25.60, -24.64)

	addCurbX("WestCurbN",    -30.50, -20.04, -14.00, -13.04)
	addCurbX("WestCurbS",    -30.50, -20.04,  17.04,  18.00)
	addCurbX("WestCurbW",    -30.50, -29.54, -13.00,  17.00)

	addCurbX("EastCurbN",     20.04,  23.16,  -7.50,  -6.54)
	addCurbX("EastCurbS",     20.04,  23.16,  10.54,  11.50)

	addCurbX("SouthNeckCurbW",-6.50,  -5.54,  17.00,  22.96)
	addCurbX("SouthNeckCurbE", 5.54,   6.50,  17.00,  22.96)
	addCurbX("SpawnCurbW",    -9.50,  -8.54,  23.00,  35.00)
	addCurbX("SpawnCurbE",     8.54,   9.50,  23.00,  35.00)
	addCurbX("SpawnCurbS",    -9.50,   9.50,  35.04,  36.00)

	-- Disjoint Spawn Mosaic inlay seated cleanly 0.02 ABOVE SpawnTerrace (Y: 37.24 .. 37.32)
	local mosY = Y_PLAZA + 0.06
	mkPart(pathsModel, "SpawnMosaicCore", Vector3.new(7.20, 0.08, 7.20), CFrame.new(0, mosY, 28.50), COL.PlazaMosaic, Enum.Material.Sandstone, true)
	mkPart(pathsModel, "SpawnMosaicRimN", Vector3.new(8.56, 0.08, 0.64), CFrame.new(0, mosY, 28.50 - 3.96), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "SpawnMosaicRimS", Vector3.new(8.56, 0.08, 0.64), CFrame.new(0, mosY, 28.50 + 3.96), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "SpawnMosaicRimW", Vector3.new(0.64, 0.08, 7.20), CFrame.new(-3.96, mosY, 28.50), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(pathsModel, "SpawnMosaicRimE", Vector3.new(0.64, 0.08, 7.20), CFrame.new( 3.96, mosY, 28.50), COL.StoneBrick, Enum.Material.Cobblestone, true)

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "LobbySpawn"
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.CanCollide = false
	spawnLoc.CanQuery = false
	spawnLoc.CanTouch = false
	spawnLoc.Transparency = 1
	spawnLoc.Size = Vector3.new(8, 0.4, 8)
	spawnLoc.CFrame = CFrame.new(0, Y_PLAZA + 0.35, 28.50)
	for _, d in ipairs(spawnLoc:GetChildren()) do
		if d:IsA("Decal") then d:Destroy() end
	end
	spawnLoc.Parent = lobby

	-- ============================================================
	-- 3. NORTH GRAND PORTAL ARCHWAY FRAMING ALL 3 MATCH PORTAL BOARDS
	-- ============================================================
	local arch = Instance.new("Model")
	arch.Name = "GrandPortalArch"
	arch.Parent = lobby

	for _, side in ipairs({-1, 1}) do
		local px = side * 22.8
		local pz = -22.2
		mkPart(arch, "PillarBase",  Vector3.new(5.0, 2.36, 5.0),  CFrame.new(px, Y_GROUND + 1.18, pz),  COL.MossyTint,  Enum.Material.Brick, true)
		mkPart(arch, "PillarShaft", Vector3.new(4.0, 15.96, 4.0), CFrame.new(px, Y_GROUND + 10.36, pz), COL.StoneBrick, Enum.Material.Cobblestone, true)
		mkPart(arch, "PillarCap",   Vector3.new(5.0, 1.76, 5.0),  CFrame.new(px, Y_GROUND + 19.24, pz), COL.StoneDark,  Enum.Material.Cobblestone, true)

		-- Disjoint Hanging Medieval Role Banner on each Grand Pillar
		local banCol = (side < 0) and COL.Redstone or COL.Emerald
		mkPart(arch, "BannerRod",   Vector3.new(2.8, 0.34, 0.34), CFrame.new(px, Y_GROUND + 14.30, pz + 2.22), COL.OakPlank, Enum.Material.WoodPlanks, false)
		mkPart(arch, "BannerCloth", Vector3.new(2.2, 6.20, 0.16), CFrame.new(px, Y_GROUND + 11.00, pz + 2.22), banCol, Enum.Material.SmoothPlastic, false)
		mkPart(arch, "BannerTrim",  Vector3.new(1.3, 1.30, 0.08), CFrame.new(px, Y_GROUND + 11.40, pz + 2.37), COL.Gold, Enum.Material.SmoothPlastic, false)
	end

	mkPart(arch, "ArchBeam", Vector3.new(51.2, 2.16, 4.4), CFrame.new(0, Y_GROUND + 21.22, -22.2), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	local archSign = mkPart(arch, "ArchBanner", Vector3.new(44.0, 4.96, 2.6), CFrame.new(0, Y_GROUND + 24.80, -22.2), COL.Obsidian, Enum.Material.SmoothPlastic, true)
	makeSurfacePlaque(archSign, Enum.NormalId.Back,  "EXPOSED!  ADMIN VS. CHEATER  —  HUB", "ENTER ANY MATCH PORTAL (#1 - #3)  ->  ISOLATED MATCH SERVER!", COL.Gold, 1180, 150)
	makeSurfacePlaque(archSign, Enum.NormalId.Front, "EXPOSED!  ADMIN VS. CHEATER  —  HUB", "ENTER ANY MATCH PORTAL (#1 - #3)  ->  ISOLATED MATCH SERVER!", COL.Gold, 1180, 150)

	-- ============================================================
	-- 4. WEST COVERED ROLE PAVILION + HOW-TO-PLAY BOARD + 4 ROLE PADS
	-- ============================================================
	local pavilion = Instance.new("Model")
	pavilion.Name = "RolePavilion"
	pavilion.Parent = lobby

	local htpBoard = mkPart(lobby, "HowToPlayBoard", Vector3.new(1.6, 11.0, 27.0), CFrame.new(-32.4, Y_GROUND + 7.52, 2.0), COL.Obsidian, Enum.Material.SmoothPlastic, true)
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
	local htpOut = Instance.new("UIStroke")
	htpOut.Color = Color3.fromRGB(8, 8, 12)
	htpOut.Thickness = 4
	htpOut.LineJoinMode = Enum.LineJoinMode.Miter
	htpOut.Parent = htpRoot

	local roleCards = {
		{Title = "ADMIN",   Col = COL.Redstone, Body = "Vanish & Fly [V]\nPlant Bait Veins [B]\nSmash Suspects [LMB]\n2 False Bans = Demoted!"},
		{Title = "CHEATER", Col = COL.Amethyst, Body = "X-Ray Vision [X]\nFastMine [F] & Speed [G]\nFill Cheater Team Quota!\nAvoid Admin Bait Veins!"},
		{Title = "DIGGER",  Col = COL.Diamond,  Body = "Fill Shared Digger Quota!\nTrade Gold for Pickaxes\nShredder Visible Thru Walls\nReport Sus Miners [R]!"},
	}
	for idx, rc in ipairs(roleCards) do
		local card = Instance.new("Frame")
		card.Size = UDim2.new(0.31, 0, 0.88, 0)
		card.Position = UDim2.new(0.02 + (idx - 1) * 0.33, 0, 0.06, 0)
		card.BackgroundColor3 = Color3.fromRGB(22, 20, 34)
		card.BorderSizePixel = 0
		card.Parent = htpRoot
		local cst = Instance.new("UIStroke")
		cst.Color = rc.Col
		cst.Thickness = 3
		cst.LineJoinMode = Enum.LineJoinMode.Miter
		cst.Parent = card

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
		cb.TextColor3 = Color3.fromRGB(226, 232, 244)
		cb.Font = Enum.Font.Code
		cb.TextScaled = true
		cb.Parent = card
	end

	-- Disjoint Timber & Stone-Brick Pavilion Framing HowToPlayBoard
	for _, zOff in ipairs({-15.4, 15.4}) do
		mkPart(pavilion, "PavBase", Vector3.new(3.2, 1.96, 3.2),  CFrame.new(-32.4, Y_GROUND + 0.98, 2.0 + zOff), COL.MossyTint, Enum.Material.Brick, true)
		mkPart(pavilion, "PavPost", Vector3.new(2.0, 11.80, 2.0), CFrame.new(-32.4, Y_GROUND + 7.88, 2.0 + zOff), COL.OakBark,   Enum.Material.Wood, true)
	end
	mkPart(pavilion, "PavRoof", Vector3.new(6.4, 1.30, 34.0), CFrame.new(-31.2, Y_GROUND + 15.10, 2.0) * CFrame.Angles(0, 0, math.rad(-10)), COL.OakPlank, Enum.Material.WoodPlanks, true)

	-- Role Preference Walk-On Pads removed: roles are assigned purely randomly at round start (1 Admin, 1 Cheater, rest Diggers)!

	-- ============================================================
	-- 5. EAST VILLAGE BLACKSMITH & COSMETICS SHOP STALL + ARMORER NPC
	-- ============================================================
	local shop = Instance.new("Model")
	shop.Name = "ShopStall"
	shop.Parent = lobby

	local shopCF = CFrame.lookAt(Vector3.new(27.5, Y_GROUND, 2.0), Vector3.new(0, Y_GROUND, 2.0))
	mkPart(shop, "ShopPlinth",  Vector3.new(15.2, 0.48, 8.6),  shopCF * CFrame.new(0, 0.24, 0),    COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(shop, "CounterBody", Vector3.new(11.2, 2.96, 2.0),  shopCF * CFrame.new(0, 1.98, -2.5), COL.SprucePlk,  Enum.Material.WoodPlanks, true)
	mkPart(shop, "CounterTop",  Vector3.new(11.6, 0.44, 2.4),  shopCF * CFrame.new(0, 3.70, -2.5), COL.OakPlank,   Enum.Material.WoodPlanks, true)

	for _, px in ipairs({-6.4, 6.4}) do
		for _, pz in ipairs({-3.2, 3.0}) do
			mkPart(shop, "StallPost", Vector3.new(1.0, 9.60, 1.0), shopCF * CFrame.new(px, 5.30, pz), COL.OakBark, Enum.Material.Wood, true)
		end
	end
	-- Striped awning sloping forward (-10 deg) with clean 0.06 gaps between redstone & cream stripes (zero coplanar stripe overlap!)
	for sIdx = -5, 5 do
		local stripeCol = (sIdx % 2 == 0) and COL.Redstone or Color3.fromRGB(224, 216, 198)
		mkPart(shop, "AwningStripe_" .. sIdx, Vector3.new(1.18, 0.42, 7.8), shopCF * CFrame.new(sIdx * 1.24, 11.15, -0.1) * CFrame.Angles(math.rad(-10), 0, 0), stripeCol, Enum.Material.SmoothPlastic, true)
	end

	local shopSign = mkPart(shop, "ShopSign", Vector3.new(13.6, 3.0, 0.85), shopCF * CFrame.new(0, 13.40, -3.0), COL.Obsidian, Enum.Material.SmoothPlastic, true)
	makeSurfacePlaque(shopSign, Enum.NormalId.Front, "SHOP, CASES & DONATE", "[E] 100% Roles, Crates & Cosmetics", COL.Gold, 640, 150)
	makeSurfacePlaque(shopSign, Enum.NormalId.Back,  "SHOP, CASES & DONATE", "[E] 100% Roles, Crates & Cosmetics", COL.Gold, 640, 150)

	-- Disjoint Counter Display Props (Hammer on Anvil, Glowing Mystery Case Chest & Gems — zero overlap!)
	mkPart(shop, "AnvilBase", Vector3.new(1.8, 0.46, 1.2), shopCF * CFrame.new(-3.8, 4.17, -2.5), COL.Deepslate, Enum.Material.Basalt, false)
	mkPart(shop, "AnvilTop",  Vector3.new(2.2, 0.64, 1.3), shopCF * CFrame.new(-3.8, 4.74, -2.5), COL.Deepslate, Enum.Material.Basalt, false)
	local hammerCF = shopCF * CFrame.new(-3.15, 5.95, -2.5) * CFrame.Angles(0, 0, math.rad(-32))
	mkPart(shop, "DispHammerHandle", Vector3.new(0.26, 1.70, 0.26), hammerCF, COL.OakPlank, Enum.Material.WoodPlanks, false)
	mkPart(shop, "DispHammerHead",   Vector3.new(1.40, 0.88, 0.88), hammerCF * CFrame.new(0, 1.31, 0), COL.Redstone, Enum.Material.SmoothPlastic, false)
	-- Blocky Minecraft Mystery Crate Prop on Counter Center-Right
	mkPart(shop, "DispCaseBox",   Vector3.new(1.36, 1.12, 1.26), shopCF * CFrame.new(0.2, 4.50, -2.5) * CFrame.Angles(0, math.rad(-12), 0), COL.Obsidian, Enum.Material.SmoothPlastic, false)
	mkPart(shop, "DispCaseLatch", Vector3.new(0.32, 0.36, 0.14), shopCF * CFrame.new(0.2, 4.58, -2.5) * CFrame.Angles(0, math.rad(-12), 0) * CFrame.new(0, 0, -0.71), COL.Gold, Enum.Material.Metal, false)
	mkPart(shop, "DispCaseTrim",  Vector3.new(1.42, 0.18, 1.32), shopCF * CFrame.new(0.2, 5.16, -2.5) * CFrame.Angles(0, math.rad(-12), 0), COL.Gold, Enum.Material.Metal, false)
	mkPart(shop, "DispCyanGem",   Vector3.new(0.92, 1.22, 0.92), shopCF * CFrame.new(2.5, 4.56, -2.5) * CFrame.Angles(0, math.rad(35), 0), COL.Diamond, Enum.Material.SmoothPlastic, false)
	mkPart(shop, "DispGoldGem",   Vector3.new(0.82, 1.04, 0.82), shopCF * CFrame.new(4.1, 4.48, -2.5) * CFrame.Angles(0, math.rad(15), 0), COL.Gold, Enum.Material.SmoothPlastic, false)

	-- Detailed Articulated Minecraft Armorer Villager Shopkeeper NPC standing on a sturdy wooden riser behind the counter!
	mkPart(shop, "ArmorerStep", Vector3.new(3.4, 0.78, 2.4), shopCF * CFrame.new(0, 0.89, 0.40), COL.OakPlank, Enum.Material.WoodPlanks, true)
	local npcCF = shopCF * CFrame.new(0, 1.30, 0.40)
	ToonyVisualsService.BuildVillagerNPC(shop, npcCF, "ARMORER", 1.0)

	-- Disjoint Stacked Oak Crates beside ShopStall
	mkPart(shop, "Crate1", Vector3.new(3.2, 3.2, 3.2), shopCF * CFrame.new(-9.6, 1.60, 0.5), COL.OakPlank, Enum.Material.WoodPlanks, true)
	mkPart(shop, "Crate2", Vector3.new(2.8, 2.8, 2.8), shopCF * CFrame.new(-9.4, 4.62, 0.6) * CFrame.Angles(0, math.rad(18), 0), COL.SprucePlk, Enum.Material.WoodPlanks, true)

	-- Invisible ShopPromptPart preserving exact contract: Workspace.Lobby.ShopStall.ShopPromptPart.OpenShopPrompt
	local promptPart = mkPart(shop, "ShopPromptPart", Vector3.new(2, 2, 2), shopCF * CFrame.new(0, 4.4, -2.8), COL.Diamond, Enum.Material.SmoothPlastic, false)
	promptPart.Transparency = 1
	promptPart.CastShadow = false
	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.Name = "OpenShopPrompt"
	shopPrompt.ObjectText = "SHOP, CASES & DONATE"
	shopPrompt.ActionText = "Roles, Crates & Cosmetics"
	shopPrompt.KeyboardKeyCode = Enum.KeyCode.E
	shopPrompt.HoldDuration = 0
	shopPrompt.MaxActivationDistance = 13
	shopPrompt.RequiresLineOfSight = false
	shopPrompt.Style = Enum.ProximityPromptStyle.Custom
	shopPrompt.Parent = promptPart

	-- ============================================================
	-- 6. SCENIC VILLAGE PROPS: WISHING WELL, BENCHES, MINI MINESHAFT & LANTERNS
	-- ============================================================
	local decor = Instance.new("Model")
	decor.Name = "VillageDecorations"
	decor.Parent = lobby

	-- A) South-West Minecraft Cobblestone Wishing Well (X = -24, Z = 28)
	local wellPos = Vector3.new(-24.0, Y_GROUND, 28.0)
	mkPart(decor, "WellStep",  Vector3.new(8.8, 0.56, 8.8),  CFrame.new(wellPos + Vector3.new(0, 0.28, 0)),     COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(decor, "WellWallN", Vector3.new(6.8, 2.76, 1.16), CFrame.new(wellPos + Vector3.new(0, 1.96, -2.82)), COL.MossyTint,  Enum.Material.Brick, true)
	mkPart(decor, "WellWallS", Vector3.new(6.8, 2.76, 1.16), CFrame.new(wellPos + Vector3.new(0, 1.96,  2.82)), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(decor, "WellWallW", Vector3.new(1.16, 2.76, 4.44),CFrame.new(wellPos + Vector3.new(-2.82, 1.96, 0)), COL.StoneBrick, Enum.Material.Cobblestone, true)
	mkPart(decor, "WellWallE", Vector3.new(1.16, 2.76, 4.44),CFrame.new(wellPos + Vector3.new( 2.82, 1.96, 0)), COL.MossyTint,  Enum.Material.Brick, true)
	local water = mkPart(decor, "WellWater", Vector3.new(4.40, 1.70, 4.40), CFrame.new(wellPos + Vector3.new(0, 1.45, 0)), COL.Water, Enum.Material.Glass, true)
	water.Transparency = 0.24
	for _, wx in ipairs({-2.82, 2.82}) do
		for _, wz in ipairs({-2.82, 2.82}) do
			mkPart(decor, "WellPost", Vector3.new(0.82, 6.00, 0.82), CFrame.new(wellPos + Vector3.new(wx, 6.36, wz)), COL.OakBark, Enum.Material.Wood, true)
		end
	end
	mkPart(decor, "WellRoofLow", Vector3.new(8.2, 0.96, 8.2), CFrame.new(wellPos + Vector3.new(0, 9.86, 0)),  COL.OakPlank,  Enum.Material.WoodPlanks, true)
	mkPart(decor, "WellRoofTop", Vector3.new(5.4, 0.96, 5.4), CFrame.new(wellPos + Vector3.new(0, 10.84, 0)), COL.SprucePlk, Enum.Material.WoodPlanks, true)

	-- B) North-East Disjoint Decorative Mini Mineshaft Hillside & Ore Minecart (X = 31, Z = -23)
	local msPos = Vector3.new(31.0, Y_GROUND, -23.0)
	mkPart(decor, "HillRockL", Vector3.new(4.96, 5.96, 11.96), CFrame.new(msPos + Vector3.new(-2.50, 2.98, -1.00)), COL.Stone,     Enum.Material.Slate,  true)
	mkPart(decor, "HillRockR", Vector3.new(5.96, 5.96, 11.96), CFrame.new(msPos + Vector3.new( 8.00, 2.98, -1.00)), COL.Stone,     Enum.Material.Slate,  true)
	mkPart(decor, "HillRockB", Vector3.new(5.00, 5.96, 3.96),  CFrame.new(msPos + Vector3.new( 2.50, 2.98, -5.00)), COL.Deepslate, Enum.Material.Basalt, true)

	-- Split HillGrassCliff (SmoothPlastic + SideTex) and HillTurfCap (Grass, no SideTex) strictly above rocks (Y >= 5.98)!
	local hillCliff = mkPart(decor, "HillGrassCliff", Vector3.new(15.92, 3.46, 13.92), CFrame.new(msPos + Vector3.new(3.00, 7.71, -2.00)), COL.Dirt, Enum.Material.SmoothPlastic, true)
	if TEX then
		addSideTextures(hillCliff, TEX.GrassSide, 4, 3.46, COL.GrassSideTint)
	end
	mkPart(decor, "HillTurfCap", Vector3.new(16.00, 0.44, 14.00), CFrame.new(msPos + Vector3.new(3.00, 9.68, -2.00)), COL.Grass, Enum.Material.Grass, true)

	mkPart(decor, "TunnelDark", Vector3.new(4.96, 5.40, 1.10), CFrame.new(msPos + Vector3.new(2.50, 2.70, -2.40)), COL.Obsidian,  Enum.Material.SmoothPlastic, true)
	mkPart(decor, "TimberL",    Vector3.new(0.96, 4.80, 1.00), CFrame.new(msPos + Vector3.new(0.50, 2.40,  2.20)), COL.OakBark,   Enum.Material.Wood, true)
	mkPart(decor, "TimberR",    Vector3.new(0.96, 4.80, 1.00), CFrame.new(msPos + Vector3.new(4.50, 2.40,  2.20)), COL.OakBark,   Enum.Material.Wood, true)
	mkPart(decor, "TimberT",    Vector3.new(4.96, 0.96, 1.16), CFrame.new(msPos + Vector3.new(2.50, 5.30,  2.20)), COL.SprucePlk, Enum.Material.WoodPlanks, true)

	-- Disjoint Tracks & Ore Minecart rolling out of the mini portal
	for t = 0, 2 do
		mkPart(decor, "TrackTie_" .. t, Vector3.new(3.2, 0.14, 0.56), CFrame.new(msPos + Vector3.new(2.50, 0.07, 3.6 + t * 2.2)), COL.SprucePlk, Enum.Material.WoodPlanks, false)
	end
	mkPart(decor, "TrackRailL",   Vector3.new(0.24, 0.20, 6.2), CFrame.new(msPos + Vector3.new(1.50, 0.26, 5.8)), COL.StoneBrick, Enum.Material.Metal, false)
	mkPart(decor, "TrackRailR",   Vector3.new(0.24, 0.20, 6.2), CFrame.new(msPos + Vector3.new(3.50, 0.26, 5.8)), COL.StoneBrick, Enum.Material.Metal, false)
	mkPart(decor, "MinecartBody", Vector3.new(2.8, 1.76, 3.6),  CFrame.new(msPos + Vector3.new(2.50, 1.26, 6.2)), COL.Deepslate,  Enum.Material.Metal, true)
	mkPart(decor, "CartDiamond",  Vector3.new(1.2, 1.2, 1.2),   CFrame.new(msPos + Vector3.new(2.50 - 0.65, 2.95, 6.2 - 0.65)) * CFrame.Angles(0.18, 0.45, 0.10), Color3.fromRGB(232, 234, 240), Enum.Material.Basalt, false, "ToonyOreDiamond")
	mkPart(decor, "CartGold",     Vector3.new(1.2, 1.2, 1.2),   CFrame.new(msPos + Vector3.new(2.50 + 0.65, 2.95, 6.2 + 0.65)) * CFrame.Angles(-0.18, 0.30, 0.16), Color3.fromRGB(232, 234, 240), Enum.Material.Slate,  false, "ToonyOreGold")

	-- C) Park Benches cleanly positioned on lawn outside walkways
	spawnParkBench(decor, Vector3.new(-9.0, Y_GROUND, 19.5),  90)
	spawnParkBench(decor, Vector3.new( 9.0, Y_GROUND, 19.5), -90)
	spawnParkBench(decor, Vector3.new(21.0, Y_GROUND, 15.5), 180)

	-- D) 6 Toony Village Lantern Posts framing the courtyard
	spawnVillageLanternPost(decor, Vector3.new(-21.8, Y_GROUND, -14.8), Vector3.new( 1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new( 21.8, Y_GROUND, -14.8), Vector3.new(-1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new(-20.6, Y_GROUND,  19.6), Vector3.new( 1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new( 18.2, Y_GROUND,  19.6), Vector3.new(-1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new(-11.2, Y_GROUND,  34.0), Vector3.new( 1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new( 11.2, Y_GROUND,  34.0), Vector3.new(-1, 0, 0))

	-- ============================================================
	-- 7. TREES, HEDGES, RAISED PLANTER BEDS & WILDFLOWER MEADOWS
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

	-- 4 Raised Spruce Flower Planters flanking North Promenade & South Arrival Terrace
	spawnPlanterBox(gardens, Vector3.new(-25.8, Y_GROUND, -20.5), 3.2, 4.6, 1)
	spawnPlanterBox(gardens, Vector3.new( 25.0, Y_GROUND,  20.5), 4.6, 3.0, 7)
	spawnPlanterBox(gardens, Vector3.new(-13.5, Y_GROUND,  27.5), 3.2, 6.0, 13)
	spawnPlanterBox(gardens, Vector3.new( 13.5, Y_GROUND,  27.5), 3.2, 6.0, 19)

	-- Low Leafy Bush Hedges cleanly placed on open lawn
	local bushSpots = {
		Vector3.new(-29.5, Y_GROUND + 1.25, -18.5),
		Vector3.new( 25.2, Y_GROUND + 1.25, -11.5),
		Vector3.new(-23.5, Y_GROUND + 1.25,  21.5),
		Vector3.new( 21.5, Y_GROUND + 1.25,  24.5),
		Vector3.new(-36.5, Y_GROUND + 1.25,  20.5),
		Vector3.new( 29.5, Y_GROUND + 1.25,  24.0),
	}
	for bIdx, bp in ipairs(bushSpots) do
		mkPart(gardens, "HedgeBush_" .. bIdx, Vector3.new(3.2, 2.5, 3.2), CFrame.new(bp), COL.LeavesOak, Enum.Material.LeafyGrass, true)
	end

	-- Wildflower Meadow Clusters scattered across open grassy quadrants (zero overlap with paths or props!)
	local meadowCenters = {
		Vector3.new(-28.0, Y0, -26.0),
		Vector3.new(-15.0, Y0, -35.0),
		Vector3.new( 15.0, Y0, -35.0),
		Vector3.new(-37.0, Y0,  28.0),
		Vector3.new(-17.0, Y0,  40.0),
		Vector3.new( 18.0, Y0,  40.0),
		Vector3.new( 31.0, Y0,  30.0),
		Vector3.new( 40.0, Y0,  -8.0),
		Vector3.new( 35.5, Y0,   5.0),
		Vector3.new(-38.0, Y0,  -4.0),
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

	-- ============================================================
	-- 8. BLOCKY 3D MINECRAFT VOXEL CLOUD CANOPY OVERHEAD (ZERO OVERLAPS!)
	-- ============================================================
	local skyClouds = Instance.new("Folder")
	skyClouds.Name = "MinecraftSkyClouds"
	skyClouds.Parent = lobby

	-- 6 classic Minecraft stepped cloud silhouettes built from strictly disjoint 12-stud Z-rows (0.04 seam -> zero Z-fighting!)
	local CLOUD_SHAPES: {{{xMin: number, xMax: number, zRow: number}}} = {
		-- 1: Long Stepped Cruiser
		{
			{xMin = -12, xMax = 24, zRow = -1},
			{xMin = -30, xMax = 30, zRow =  0},
			{xMin = -24, xMax = 12, zRow =  1},
		},
		-- 2: Classic Minecraft L-Cloud
		{
			{xMin = -24, xMax = 24, zRow = -1},
			{xMin = -24, xMax = 12, zRow =  0},
			{xMin = -12, xMax =  6, zRow =  1},
		},
		-- 3: Broad Mesa Plateau
		{
			{xMin = -18, xMax = 18, zRow = -1},
			{xMin = -36, xMax = 30, zRow =  0},
			{xMin = -30, xMax = 36, zRow =  1},
			{xMin = -12, xMax = 18, zRow =  2},
		},
		-- 4: Blocky Plus Cloud
		{
			{xMin = -12, xMax = 12, zRow = -1},
			{xMin = -24, xMax = 24, zRow =  0},
			{xMin = -12, xMax = 12, zRow =  1},
		},
		-- 5: Slender Drift Bar
		{
			{xMin = -24, xMax = 24, zRow =  0},
			{xMin =  -6, xMax = 18, zRow =  1},
		},
		-- 6: Compact Voxel Cloudlet
		{
			{xMin = -12, xMax = 12, zRow =  0},
			{xMin =  -6, xMax = 12, zRow =  1},
		},
	}

	local function spawnMinecraftCloud(idx: number, cx: number, cy: number, cz: number, shapeIdx: number, thickness: number, trans: number, speed: number)
		local cm = Instance.new("Model")
		cm.Name = "Cloud_" .. tostring(idx)
		cm:SetAttribute("DriftSpeed", speed)
		cm.Parent = skyClouds

		local rows = CLOUD_SHAPES[((shapeIdx - 1) % #CLOUD_SHAPES) + 1]
		local rowDepth = 11.96 -- 0.04 gap between adjacent Z rows (step = 12.00) guarantees zero coplanar overlap!
		local isUpper = (trans > 0.12)
		local col = isUpper and Color3.fromRGB(246, 250, 255) or Color3.fromRGB(255, 255, 255)
		local bottomCol = isUpper and Color3.fromRGB(214, 228, 248) or Color3.fromRGB(226, 237, 252)
		for rIdx, r in ipairs(rows) do
			local w = r.xMax - r.xMin
			local px = cx + (r.xMin + r.xMax) * 0.5
			local pz = cz + r.zRow * 12.0
			local slab = mkPart(cm, "VoxelBar_" .. rIdx, Vector3.new(w, thickness, rowDepth), CFrame.new(px, cy, pz), col, Enum.Material.SmoothPlastic, false)
			slab.CastShadow = false
			slab.Transparency = 0
			-- Classic Minecraft bright pale-sky underside shading (prevents shadowy dark grey cloud bellies without using Neon!)
			local bGui = Instance.new("SurfaceGui")
			bGui.Name = "CloudUnderside"
			bGui.Face = Enum.NormalId.Bottom
			bGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			bGui.CanvasSize = Vector2.new(4, 4)
			bGui.LightInfluence = 0.30
			bGui.Brightness = 1
			bGui.MaxDistance = 550
			bGui.Parent = slab
			local bFrame = Instance.new("Frame")
			bFrame.Size = UDim2.fromScale(1, 1)
			bFrame.BackgroundColor3 = bottomCol
			bFrame.BorderSizePixel = 0
			bFrame.Parent = bGui
			if rIdx == 1 then
				cm.PrimaryPart = slab
			end
		end
	end

	-- Main Minecraft Cloud Sheet at Y = 108 (staggered well-spaced grid, framing an open sightline around the Square Sun!)
	local mainClouds = {
		-- Far North skyline framing the Grand Portal Arch & Square Sun
		{x = -165, z = -165, sh = 1}, {x =  -68, z = -155, sh = 2}, {x =  115, z = -160, sh = 3}, {x =  198, z = -140, sh = 5},
		-- Mid-North sky directly visible above the Village Courtyard!
		{x = -135, z =  -88, sh = 3}, {x =  -38, z =  -86, sh = 4}, {x =  142, z =  -82, sh = 1},
		-- Overhead Center Canopy
		{x = -185, z =  -12, sh = 5}, {x =  -88, z =  -18, sh = 2}, {x =   14, z =  -24, sh = 6}, {x =  102, z =  -14, sh = 4}, {x =  195, z =   -6, sh = 6},
		-- Mid-South sky over the Arrival Terrace & Wishing Well
		{x = -142, z =   64, sh = 1}, {x =  -42, z =   58, sh = 3}, {x =   58, z =   66, sh = 2}, {x =  158, z =   62, sh = 5},
		-- Far South & Horizon flanks
		{x = -170, z =  145, sh = 4}, {x =  -72, z =  142, sh = 5}, {x =   32, z =  148, sh = 1}, {x =  136, z =  144, sh = 3},
	}
	local cIdx = 0
	for _, mc in ipairs(mainClouds) do
		cIdx += 1
		spawnMinecraftCloud(cIdx, mc.x, 108.0, mc.z, mc.sh, 4.6, 0.08, 2.4)
	end

	-- Subtle Upper Minecraft Cloud Layer at Y = 128 for crisp multi-tier voxel sky depth!
	local upperClouds = {
		{x = -110, z = -125, sh = 5}, {x =   62, z = -128, sh = 6},
		{x =  -12, z =  -56, sh = 5}, {x =  152, z =  -44, sh = 6},
		{x = -112, z =   24, sh = 6}, {x =   92, z =   26, sh = 5},
		{x =  -22, z =  106, sh = 6}, {x =  172, z =  110, sh = 6},
	}
	for _, uc in ipairs(upperClouds) do
		cIdx += 1
		spawnMinecraftCloud(cIdx, uc.x, 128.0, uc.z, uc.sh, 3.2, 0.16, 1.5)
	end

	lobby:SetAttribute("ToonyVillageVersion", LOBBY_VERSION)
end

-- ============================================================
-- GRAND MINECRAFT SUPREME TRIBUNAL COURTROOM BUILDER (ZERO OVERLAPS)
-- Preserves all gameplay contracts: EvidenceBoard.EvidenceGui, InterrogationCage.Trapdoor (+ hinged TrapLeafW/E),
-- GiantBanHammer (PrimaryPart = HammerPivot at CX+13, CY+13, CZ), GuiltyPad & InnocentPad, plus 3D Vote Totems!
-- ============================================================
function ToonyVisualsService.RebuildCourtroom()
	local oldCourt = Workspace:FindFirstChild("Courtroom")
	if oldCourt then
		oldCourt:Destroy()
	end

	local court = Instance.new("Model")
	court.Name = "Courtroom"
	court.Parent = Workspace

	local CX = GameConfig.COURT_CENTER.X -- 220
	local CY = GameConfig.COURT_CENTER.Y -- 40 (Main floor top surface!)
	local CZ = GameConfig.COURT_CENTER.Z -- 0

	-- Ensure CourtLavaFloor safety catch exists below the molten pit
	local msb = Workspace:FindFirstChild("MapSafetyBarriers")
	if not msb then
		msb = Instance.new("Folder")
		msb.Name = "MapSafetyBarriers"
		msb.Parent = Workspace
	end
	local safetyLava = msb:FindFirstChild("CourtLavaFloor")
	if not safetyLava or not safetyLava:IsA("Part") then
		if safetyLava then safetyLava:Destroy() end
		safetyLava = Instance.new("Part")
		safetyLava.Name = "CourtLavaFloor"
		safetyLava.Anchored = true
		safetyLava.Parent = msb
	end
	safetyLava.Size = Vector3.new(26, 4, 26)
	safetyLava.CFrame = CFrame.new(CX, CY - 20.0, CZ)
	safetyLava.Color = Color3.fromRGB(235, 72, 18)
	safetyLava.Material = Enum.Material.CrackedLava

	local C_PAL = {
		DeepWall    = Color3.fromRGB(52, 56, 68),
		DeepDark    = Color3.fromRGB(36, 39, 48),
		Brick       = Color3.fromRGB(118, 124, 136),
		BrickLight  = Color3.fromRGB(146, 152, 164),
		FloorStone  = Color3.fromRGB(78, 84, 96),
		FloorTile   = Color3.fromRGB(96, 102, 116),
		Obsidian    = Color3.fromRGB(20, 18, 30),
		Iron        = Color3.fromRGB(54, 58, 68),
		IronLight   = Color3.fromRGB(92, 98, 112),
		Spruce      = Color3.fromRGB(96, 64, 38),
		DarkOak     = Color3.fromRGB(68, 44, 26),
		Oak         = Color3.fromRGB(152, 110, 66),
		Gold        = Color3.fromRGB(236, 188, 52),
		GoldDark    = Color3.fromRGB(172, 126, 28),
		Crimson     = Color3.fromRGB(176, 36, 44),
		CrimsonGlow = Color3.fromRGB(238, 64, 72),
		Emerald     = Color3.fromRGB(36, 158, 76),
		EmeraldGlow = Color3.fromRGB(62, 228, 114),
		CyanGlow    = Color3.fromRGB(74, 218, 242),
		AmberGlow   = Color3.fromRGB(246, 164, 48),
		Parchment   = Color3.fromRGB(236, 226, 198),
	}

	local Y_FLR  = CY         -- 40.00
	local Y_PROP = CY + 0.02  -- 40.02 (0.02 gap above floor -> zero coplanar Z-fights!)

	-- ------------------------------------------------------------
	-- 1. DISJOINT 4-SLAB HALL FLOOR AROUND 16x16 LAVA ABYSS
	-- Interior X: [CX-39 .. CX+39] (78w), Z: [CZ-39 .. CZ+39] (78d)
	-- Pit opening X: [CX-8 .. CX+8], Z: [CZ-8 .. CZ+8]
	-- ------------------------------------------------------------
	mkPart(court, "FloorNorth", Vector3.new(78.0, 2.0, 31.0),  CFrame.new(CX, Y_FLR - 1.0, CZ - 23.5), C_PAL.FloorStone, Enum.Material.Cobblestone, true)
	mkPart(court, "FloorSouth", Vector3.new(78.0, 2.0, 31.0),  CFrame.new(CX, Y_FLR - 1.0, CZ + 23.5), C_PAL.FloorStone, Enum.Material.Cobblestone, true)
	mkPart(court, "FloorWest",  Vector3.new(31.0, 2.0, 15.96), CFrame.new(CX - 23.5, Y_FLR - 1.0, CZ), C_PAL.FloorStone, Enum.Material.Cobblestone, true)
	mkPart(court, "FloorEast",  Vector3.new(31.0, 2.0, 15.96), CFrame.new(CX + 23.5, Y_FLR - 1.0, CZ), C_PAL.FloorStone, Enum.Material.Cobblestone, true)

	-- Royal Crimson & Gold Processional Carpet from Judge Dais to Accused Pit (disjoint between GuiltyPad & InnocentPad!)
	local carpetGrp = Instance.new("Model")
	carpetGrp.Name = "RoyalProcessionalCarpet"
	carpetGrp.Parent = court
	mkPart(carpetGrp, "CarpetRunnerS",  Vector3.new(4.56, 0.06, 18.40), CFrame.new(CX, Y_PROP + 0.03, CZ + 17.95), C_PAL.Crimson, Enum.Material.SmoothPlastic, false)
	mkPart(carpetGrp, "CarpetGoldRimW", Vector3.new(0.36, 0.06, 18.40), CFrame.new(CX - 2.48, Y_PROP + 0.03, CZ + 17.95), C_PAL.Gold, Enum.Material.SmoothPlastic, false)
	mkPart(carpetGrp, "CarpetGoldRimE", Vector3.new(0.36, 0.06, 18.40), CFrame.new(CX + 2.48, Y_PROP + 0.03, CZ + 17.95), C_PAL.Gold, Enum.Material.SmoothPlastic, false)
	mkPart(carpetGrp, "CarpetRunnerN",  Vector3.new(4.56, 0.06, 21.80), CFrame.new(CX, Y_PROP + 0.03, CZ - 19.75), C_PAL.Crimson, Enum.Material.SmoothPlastic, false)
	mkPart(carpetGrp, "CarpetNorthRimW",Vector3.new(0.36, 0.06, 21.80), CFrame.new(CX - 2.48, Y_PROP + 0.03, CZ - 19.75), C_PAL.Gold, Enum.Material.SmoothPlastic, false)
	mkPart(carpetGrp, "CarpetNorthRimE",Vector3.new(0.36, 0.06, 21.80), CFrame.new(CX + 2.48, Y_PROP + 0.03, CZ - 19.75), C_PAL.Gold, Enum.Material.SmoothPlastic, false)

	-- Pit Hazard Coping Frame (disjoint 4-piece gold & dark-iron curb framing the 16x16 abyss)
	mkPart(carpetGrp, "PitCurbN", Vector3.new(17.36, 0.30, 0.64), CFrame.new(CX, Y_PROP + 0.15, CZ - 8.36), C_PAL.GoldDark, Enum.Material.Metal, true)
	mkPart(carpetGrp, "PitCurbS", Vector3.new(17.36, 0.30, 0.64), CFrame.new(CX, Y_PROP + 0.15, CZ + 8.36), C_PAL.GoldDark, Enum.Material.Metal, true)
	mkPart(carpetGrp, "PitCurbW", Vector3.new(0.64, 0.30, 15.96), CFrame.new(CX - 8.36, Y_PROP + 0.15, CZ), C_PAL.GoldDark, Enum.Material.Metal, true)
	mkPart(carpetGrp, "PitCurbE", Vector3.new(0.64, 0.30, 15.96), CFrame.new(CX + 8.36, Y_PROP + 0.15, CZ), C_PAL.GoldDark, Enum.Material.Metal, true)

	-- ------------------------------------------------------------
	-- 2. BUBBLING MAGMA & LAVA EXECUTION ABYSS (Y = 22 .. 38)
	-- ------------------------------------------------------------
	local pitGrp = Instance.new("Model")
	pitGrp.Name = "LavaExecutionAbyss"
	pitGrp.Parent = court

	mkPart(pitGrp, "LavaPitWallN", Vector3.new(18.0, 16.0, 1.0), CFrame.new(CX, CY - 10.0, CZ - 8.5), C_PAL.DeepDark, Enum.Material.Basalt, true)
	mkPart(pitGrp, "LavaPitWallS", Vector3.new(18.0, 16.0, 1.0), CFrame.new(CX, CY - 10.0, CZ + 8.5), C_PAL.DeepDark, Enum.Material.Basalt, true)
	mkPart(pitGrp, "LavaPitWallW", Vector3.new(1.0, 16.0, 16.0), CFrame.new(CX - 8.5, CY - 10.0, CZ), C_PAL.DeepDark, Enum.Material.Basalt, true)
	mkPart(pitGrp, "LavaPitWallE", Vector3.new(1.0, 16.0, 16.0), CFrame.new(CX + 8.5, CY - 10.0, CZ), C_PAL.DeepDark, Enum.Material.Basalt, true)

	-- Glowing Magma veins lining the inner abyss walls
	mkPart(pitGrp, "MagmaVeinN", Vector3.new(15.8, 1.4, 0.14), CFrame.new(CX, CY - 6.5, CZ - 7.91), Color3.fromRGB(235, 92, 24), Enum.Material.CrackedLava, false)
	mkPart(pitGrp, "MagmaVeinS", Vector3.new(15.8, 1.4, 0.14), CFrame.new(CX, CY - 6.5, CZ + 7.91), Color3.fromRGB(235, 92, 24), Enum.Material.CrackedLava, false)
	mkPart(pitGrp, "MagmaVeinW", Vector3.new(0.14, 1.4, 15.4), CFrame.new(CX - 7.91, CY - 6.5, CZ), Color3.fromRGB(235, 92, 24), Enum.Material.CrackedLava, false)
	mkPart(pitGrp, "MagmaVeinE", Vector3.new(0.14, 1.4, 15.4), CFrame.new(CX + 7.91, CY - 6.5, CZ), Color3.fromRGB(235, 92, 24), Enum.Material.CrackedLava, false)

	local lavaSurf = mkPart(court, "LavaSurface", Vector3.new(15.8, 1.8, 15.8), CFrame.new(CX, CY - 15.8, CZ), Color3.fromRGB(255, 96, 18), Enum.Material.CrackedLava, false)
	local lavaGlow = Instance.new("PointLight")
	lavaGlow.Color = Color3.fromRGB(255, 108, 32)
	lavaGlow.Brightness = 1.35
	lavaGlow.Range = 28
	lavaGlow.Parent = lavaSurf

	local lavaEmbers = Instance.new("ParticleEmitter")
	lavaEmbers.Name = "AbyssEmbers"
	lavaEmbers.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 120)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 112, 28)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 32, 12)),
	})
	lavaEmbers.LightEmission = 1
	lavaEmbers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.7, 0.16),
		NumberSequenceKeypoint.new(1, 0),
	})
	lavaEmbers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	lavaEmbers.Lifetime = NumberRange.new(2.2, 3.6)
	lavaEmbers.Rate = 14
	lavaEmbers.Speed = NumberRange.new(4.5, 8.5)
	lavaEmbers.SpreadAngle = Vector2.new(18, 18)
	lavaEmbers.Parent = lavaSurf

	-- ------------------------------------------------------------
	-- 3. GRAND CATHEDRAL WALLS, FLUTED COLUMNS, ARCHED STAINED-GLASS WINDOWS & VAULTED CEILING
	-- ------------------------------------------------------------
	mkPart(court, "WallNorth", Vector3.new(82.0, 44.0, 2.0), CFrame.new(CX, CY + 20.0, CZ - 40.0), C_PAL.DeepWall, Enum.Material.Basalt, true)
	mkPart(court, "WallSouth", Vector3.new(82.0, 44.0, 2.0), CFrame.new(CX, CY + 20.0, CZ + 40.0), C_PAL.DeepWall, Enum.Material.Basalt, true)
	mkPart(court, "WallWest",  Vector3.new(2.0, 44.0, 78.0), CFrame.new(CX - 40.0, CY + 20.0, CZ), C_PAL.DeepWall, Enum.Material.Basalt, true)
	mkPart(court, "WallEast",  Vector3.new(2.0, 44.0, 78.0), CFrame.new(CX + 40.0, CY + 20.0, CZ), C_PAL.DeepWall, Enum.Material.Basalt, true)
	mkPart(court, "Ceiling",   Vector3.new(82.0, 2.0, 82.0), CFrame.new(CX, CY + 43.02, CZ),        C_PAL.DeepDark, Enum.Material.Basalt, true)

	local archGrp = Instance.new("Model")
	archGrp.Name = "CathedralArchitecture"
	archGrp.Parent = court

	-- Perimeter Stone-Brick Lower Wainscoting Baseboard (Y = 40.02 .. 43.62, strictly disjoint at corners!)
	mkPart(archGrp, "DadoWest",  Vector3.new(0.76, 3.60, 77.6), CFrame.new(CX - 38.60, Y_PROP + 1.80, CZ), C_PAL.Brick, Enum.Material.Cobblestone, true)
	mkPart(archGrp, "DadoEast",  Vector3.new(0.76, 3.60, 77.6), CFrame.new(CX + 38.60, Y_PROP + 1.80, CZ), C_PAL.Brick, Enum.Material.Cobblestone, true)
	mkPart(archGrp, "DadoNorth", Vector3.new(76.3, 3.60, 0.76), CFrame.new(CX, Y_PROP + 1.80, CZ - 38.60), C_PAL.Brick, Enum.Material.Cobblestone, true)
	mkPart(archGrp, "DadoSouth", Vector3.new(76.3, 3.60, 0.76), CFrame.new(CX, Y_PROP + 1.80, CZ + 38.60), C_PAL.Brick, Enum.Material.Cobblestone, true)

	-- 8 Fluted Stone-Brick & Gold Columns + 4 Transverse Vaulted Spruce/Gold Ceiling Ribs
	local pillarZs = {-27.0, -9.0, 9.0, 27.0}
	for idx, pzOff in ipairs(pillarZs) do
		local pz = CZ + pzOff
		for sideIdx, sgn in ipairs({-1, 1}) do
			local px = CX + sgn * 36.2
			local pModel = Instance.new("Model")
			pModel.Name = string.format("TribunalColumn_%d_%d", idx, sideIdx)
			pModel.Parent = archGrp

			mkPart(pModel, "BasePlinth", Vector3.new(3.6, 3.20, 3.6),  CFrame.new(px, Y_PROP + 1.60, pz), C_PAL.BrickLight, Enum.Material.Cobblestone, true)
			mkPart(pModel, "GoldCollar1",Vector3.new(3.3, 0.56, 3.3),  CFrame.new(px, Y_PROP + 3.50, pz), C_PAL.GoldDark,   Enum.Material.Metal, false)
			mkPart(pModel, "MainShaft",  Vector3.new(2.7, 31.60, 2.7), CFrame.new(px, Y_PROP + 19.60, pz), C_PAL.Brick,     Enum.Material.Cobblestone, true)
			mkPart(pModel, "GoldCollar2",Vector3.new(3.3, 0.56, 3.3),  CFrame.new(px, Y_PROP + 35.70, pz), C_PAL.GoldDark,  Enum.Material.Metal, false)
			mkPart(pModel, "Capital",    Vector3.new(3.8, 2.72, 3.8),  CFrame.new(px, Y_PROP + 37.38, pz), C_PAL.BrickLight, Enum.Material.Cobblestone, true)

			-- Hanging Tribunal Banner on inner face of column (West = Crimson/Gold, East = Emerald/Gold)
			local inwardX = px - sgn * 1.50
			local bCol = (sgn < 0) and C_PAL.Crimson or C_PAL.Emerald
			local bGlow = (sgn < 0) and C_PAL.CrimsonGlow or C_PAL.EmeraldGlow
			mkPart(pModel, "BannerRod",   Vector3.new(0.20, 0.24, 2.30), CFrame.new(inwardX, CY + 25.4, pz), C_PAL.Gold, Enum.Material.Metal, false)
			mkPart(pModel, "BannerCloth", Vector3.new(0.12, 9.40, 1.96), CFrame.new(inwardX - sgn * 0.18, CY + 20.4, pz), bCol, Enum.Material.SmoothPlastic, false)
			mkPart(pModel, "BannerCrest", Vector3.new(0.08, 2.40, 0.88), CFrame.new(inwardX - sgn * 0.30, CY + 21.2, pz), C_PAL.Gold, Enum.Material.SmoothPlastic, false)
			mkPart(pModel, "BannerGem",   Vector3.new(0.08, 0.88, 0.88), CFrame.new(inwardX - sgn * 0.40, CY + 21.2, pz) * CFrame.Angles(math.rad(45), 0, 0), bGlow, Enum.Material.SmoothPlastic, false)
		end

		-- Vaulted Ceiling Timber & Gold Rib resting cleanly above Column Capitals (Y = 78.82 .. 80.98)
		mkPart(archGrp, "CeilingBeam_" .. idx, Vector3.new(66.0, 2.16, 2.20), CFrame.new(CX, CY + 39.90, pz), C_PAL.Spruce, Enum.Material.Wood, false)
		mkPart(archGrp, "BeamGoldKey_" .. idx, Vector3.new(3.2, 2.16, 2.44), CFrame.new(CX - 34.64, CY + 39.90, pz), C_PAL.GoldDark, Enum.Material.Metal, false)
		mkPart(archGrp, "BeamGoldKeyE_" .. idx,Vector3.new(3.2, 2.16, 2.44), CFrame.new(CX + 34.64, CY + 39.90, pz), C_PAL.GoldDark, Enum.Material.Metal, false)
	end

	-- Longitudinal Spine Beam along Ceiling Center (disjoint segments between transverse beams!)
	for _, segZ in ipairs({-33.15, -18.0, 0.0, 18.0, 33.15}) do
		local segLen = (math.abs(segZ) > 30) and 9.9 or 15.6
		mkPart(archGrp, "SpineBeam", Vector3.new(2.0, 1.80, segLen), CFrame.new(CX, CY + 39.90, CZ + segZ), C_PAL.DarkOak, Enum.Material.Wood, false)
	end

	-- 6 Towering Arched Stained-Glass Cathedral Windows (West = Crimson/Amber Guilty side; East = Emerald/Cyan Innocent side!)
	local winZs = {-18.0, 0.0, 18.0}
	for wIdx, wzOff in ipairs(winZs) do
		local wz = CZ + wzOff
		for _, sgn in ipairs({-1, 1}) do
			local wx = CX + sgn * 38.58
			local isWest = (sgn < 0)
			local cPrimary = isWest and C_PAL.CrimsonGlow or C_PAL.EmeraldGlow
			local cAccent  = isWest and C_PAL.AmberGlow   or C_PAL.CyanGlow

			local win = Instance.new("Model")
			win.Name = (isWest and "StainedWindowW_" or "StainedWindowE_") .. wIdx
			win.Parent = archGrp

			-- Stone Sill, Jambs & Stepped Gothic Arch Crown
			mkPart(win, "WinSill",  Vector3.new(0.80, 0.90, 10.6), CFrame.new(wx, CY + 8.45, wz), C_PAL.BrickLight, Enum.Material.Cobblestone, false)
			mkPart(win, "JambN",    Vector3.new(0.76, 19.6, 1.00), CFrame.new(wx, CY + 18.72, wz - 4.70), C_PAL.Brick, Enum.Material.Cobblestone, false)
			mkPart(win, "JambS",    Vector3.new(0.76, 19.6, 1.00), CFrame.new(wx, CY + 18.72, wz + 4.70), C_PAL.Brick, Enum.Material.Cobblestone, false)
			mkPart(win, "ArchLow",  Vector3.new(0.80, 1.40, 10.4), CFrame.new(wx, CY + 29.24, wz), C_PAL.BrickLight, Enum.Material.Cobblestone, false)
			mkPart(win, "ArchMid",  Vector3.new(0.80, 1.30, 7.60), CFrame.new(wx, CY + 30.62, wz), C_PAL.BrickLight, Enum.Material.Cobblestone, false)
			mkPart(win, "ArchApex", Vector3.new(0.84, 1.20, 4.20), CFrame.new(wx, CY + 31.90, wz), C_PAL.GoldDark,   Enum.Material.Metal, false)

			-- 3x2 Stained-Glass Mosaic Panes separated by dark spruce mullions (zero overlap!)
			local glassX = wx + sgn * 0.22
			local paneRows = {12.0, 18.4, 24.8}
			local paneCols = {-2.15, 2.15}
			for rIdx, pyOff in ipairs(paneRows) do
				for cIdx, pzPane in ipairs(paneCols) do
					local useAccent = ((rIdx + cIdx) % 2 == 1)
					local pane = mkPart(win, string.format("Glass_%d_%d", rIdx, cIdx),
						Vector3.new(0.20, 5.70, 3.80),
						CFrame.new(glassX, CY + pyOff, wz + pzPane),
						useAccent and cAccent or cPrimary,
						Enum.Material.SmoothPlastic,
						false
					)
					pane.Transparency = 0.14
					if rIdx == 2 and cIdx == 1 then
						local wLight = Instance.new("PointLight")
						wLight.Color = cPrimary
						wLight.Brightness = 0.42
						wLight.Range = 20
						wLight.Parent = pane
					end
				end
			end
			-- Disjoint vertical & split horizontal mullions cleanly in front of panes
			local mulX = wx - sgn * 0.06
			mkPart(win, "MullionV",   Vector3.new(0.18, 19.2, 0.34), CFrame.new(mulX, CY + 18.6, wz), C_PAL.DarkOak, Enum.Material.Wood, false)
			mkPart(win, "MullionH1L", Vector3.new(0.18, 0.34, 3.96), CFrame.new(mulX, CY + 15.2, wz - 2.18), C_PAL.DarkOak, Enum.Material.Wood, false)
			mkPart(win, "MullionH1R", Vector3.new(0.18, 0.34, 3.96), CFrame.new(mulX, CY + 15.2, wz + 2.18), C_PAL.DarkOak, Enum.Material.Wood, false)
			mkPart(win, "MullionH2L", Vector3.new(0.18, 0.34, 3.96), CFrame.new(mulX, CY + 21.6, wz - 2.18), C_PAL.DarkOak, Enum.Material.Wood, false)
			mkPart(win, "MullionH2R", Vector3.new(0.18, 0.34, 3.96), CFrame.new(mulX, CY + 21.6, wz + 2.18), C_PAL.DarkOak, Enum.Material.Wood, false)
		end
	end

	-- 4 Hanging Blocky Wrought-Iron & GlowLamp Chandeliers
	local chandelierCoords = {
		Vector3.new(CX - 19.0, CY + 31.5, CZ - 14.0),
		Vector3.new(CX + 19.0, CY + 31.5, CZ - 14.0),
		Vector3.new(CX - 19.0, CY + 31.5, CZ + 15.0),
		Vector3.new(CX + 19.0, CY + 31.5, CZ + 15.0),
	}
	for cIdx, cPos in ipairs(chandelierCoords) do
		local ch = Instance.new("Model")
		ch.Name = "TribunalChandelier_" .. cIdx
		ch.Parent = archGrp

		local chainTop = CY + 41.8
		local chainLen = chainTop - (cPos.Y + 1.45)
		mkPart(ch, "Chain", Vector3.new(0.36, chainLen, 0.36), CFrame.new(cPos.X, cPos.Y + 1.45 + chainLen * 0.5, cPos.Z), C_PAL.Iron, Enum.Material.Metal, false)
		mkPart(ch, "Hub",   Vector3.new(1.80, 1.10, 1.80), CFrame.new(cPos + Vector3.new(0, 0.85, 0)), C_PAL.GoldDark, Enum.Material.Metal, false)
		mkPart(ch, "ArmEW", Vector3.new(6.40, 0.46, 0.54), CFrame.new(cPos), C_PAL.Iron, Enum.Material.Metal, false)
		mkPart(ch, "ArmN",  Vector3.new(0.54, 0.46, 2.90), CFrame.new(cPos + Vector3.new(0, 0, -1.75)), C_PAL.Iron, Enum.Material.Metal, false)
		mkPart(ch, "ArmS",  Vector3.new(0.54, 0.46, 2.90), CFrame.new(cPos + Vector3.new(0, 0,  1.75)), C_PAL.Iron, Enum.Material.Metal, false)

		local lampOffsets = {
			Vector3.new(-2.85, -1.05, 0),
			Vector3.new( 2.85, -1.05, 0),
			Vector3.new(0, -1.05, -2.85),
			Vector3.new(0, -1.05,  2.85),
		}
		for lIdx, lOff in ipairs(lampOffsets) do
			local lamp = mkPart(ch, "GlowCube_" .. lIdx, Vector3.new(1.48, 1.48, 1.48), CFrame.new(cPos + lOff), Color3.fromRGB(244, 228, 196), Enum.Material.SmoothPlastic, false)
			if TEX then
				addAllFaceTextures(lamp, TEX.GlowLamp, 1.48, Color3.fromRGB(244, 228, 196))
			end
			if lIdx == 1 then
				local pl = Instance.new("PointLight")
				pl.Color = Color3.fromRGB(250, 228, 192)
				pl.Brightness = 0.85
				pl.Range = 36
				pl.Parent = lamp
			end
		end
	end

	-- ------------------------------------------------------------
	-- 4. SUSPENDED IRON-BAR & OBSIDIAN INTERROGATION CAGE + ARTICULATED TRAPDOOR
	-- ------------------------------------------------------------
	local cage = Instance.new("Model")
	cage.Name = "InterrogationCage"
	cage.Parent = court

	-- Invisible physics floor toggled by server setTrapdoorClosed(closed)
	local trapdoor = mkPart(cage, "Trapdoor", Vector3.new(12.6, 0.76, 12.6), CFrame.new(CX, CY - 0.38, CZ), C_PAL.Iron, Enum.Material.Metal, true)
	trapdoor.Transparency = 1
	trapdoor.CastShadow = false

	-- Articulated Twin Iron-Grate Trapdoor Leaves (visibly show glowing lava below & swing open 82 deg downward on GUILTY!)
	local function buildTrapLeaf(leafName: string, hingeX: number, dirSign: number)
		local leaf = Instance.new("Model")
		leaf.Name = leafName
		leaf.Parent = cage

		local hinge = mkPart(leaf, "HingePivot", Vector3.new(0.3, 0.3, 0.3), CFrame.new(hingeX, CY - 0.22, CZ), C_PAL.Obsidian, Enum.Material.Metal, false)
		hinge.Transparency = 1
		hinge.CastShadow = false
		leaf.PrimaryPart = hinge

		-- Outer frame rails (extending from hingeX inward by dirSign * 6.0)
		mkPart(leaf, "RailHinge", Vector3.new(0.46, 0.34, 12.0), CFrame.new(hingeX + dirSign * 0.26, CY - 0.22, CZ), C_PAL.Iron, Enum.Material.Metal, false)
		mkPart(leaf, "RailLip",   Vector3.new(0.46, 0.34, 12.0), CFrame.new(hingeX + dirSign * 5.72, CY - 0.22, CZ), C_PAL.GoldDark, Enum.Material.Metal, false)
		mkPart(leaf, "RailN",     Vector3.new(4.96, 0.34, 0.46), CFrame.new(hingeX + dirSign * 2.99, CY - 0.22, CZ - 5.77), C_PAL.Iron, Enum.Material.Metal, false)
		mkPart(leaf, "RailS",     Vector3.new(4.96, 0.34, 0.46), CFrame.new(hingeX + dirSign * 2.99, CY - 0.22, CZ + 5.77), C_PAL.Iron, Enum.Material.Metal, false)
		-- Open iron grate bars so the suspect sees molten lava glowing right beneath their boots!
		for _, gz in ipairs({-4.0, -2.0, 0.0, 2.0, 4.0}) do
			mkPart(leaf, "GrateBar", Vector3.new(4.92, 0.24, 0.36), CFrame.new(hingeX + dirSign * 2.99, CY - 0.22, CZ + gz), C_PAL.IronLight, Enum.Material.Metal, false)
		end
	end
	buildTrapLeaf("TrapLeafW", CX - 6.05,  1)
	buildTrapLeaf("TrapLeafE", CX + 6.05, -1)

	-- 4 Invisible Collision Walls keeping Suspect securely inside the cage (inset slightly inside the outer iron bars -> zero overlap!)
	local cwN = mkPart(cage, "CageWallN", Vector3.new(10.6, 10.6, 0.40), CFrame.new(CX, CY + 5.35, CZ - 5.75), C_PAL.CyanGlow, Enum.Material.SmoothPlastic, true)
	local cwS = mkPart(cage, "CageWallS", Vector3.new(10.6, 10.6, 0.40), CFrame.new(CX, CY + 5.35, CZ + 5.75), C_PAL.CyanGlow, Enum.Material.SmoothPlastic, true)
	local cwW = mkPart(cage, "CageWallW", Vector3.new(0.40, 10.6, 10.2), CFrame.new(CX - 5.75, CY + 5.35, CZ), C_PAL.CyanGlow, Enum.Material.SmoothPlastic, true)
	local cwE = mkPart(cage, "CageWallE", Vector3.new(0.40, 10.6, 10.2), CFrame.new(CX + 5.75, CY + 5.35, CZ), C_PAL.CyanGlow, Enum.Material.SmoothPlastic, true)
	for _, cw in ipairs({cwN, cwS, cwW, cwE}) do
		cw.Transparency = 1
		cw.CastShadow = false
	end

	-- 4 Corner Obsidian & Gold Bastion Posts + Pit-Edge Iron Bridge Girders & Roof Spire Finials (clear sightline to EvidenceBoard!)
	for _, sx in ipairs({-1, 1}) do
		for _, sz in ipairs({-1, 1}) do
			local cpx = CX + sx * 6.20
			local cpz = CZ + sz * 6.20
			mkPart(cage, "CornerPost",   Vector3.new(1.16, 11.16, 1.16), CFrame.new(cpx, CY + 5.60, cpz), C_PAL.Obsidian, Enum.Material.Basalt, true)
			mkPart(cage, "PostGoldCap",  Vector3.new(1.36, 0.56, 1.36),  CFrame.new(cpx, CY + 11.48, cpz), C_PAL.Gold, Enum.Material.Metal, false)
			mkPart(cage, "BridgeGirder", Vector3.new(1.16, 0.64, 1.10),  CFrame.new(CX + sx * 7.38, CY - 0.36, cpz), C_PAL.Iron, Enum.Material.Metal, true)
			mkPart(cage, "RoofFinial",   Vector3.new(0.66, 1.10, 0.66),  CFrame.new(cpx, CY + 13.32, cpz), C_PAL.Gold, Enum.Material.Metal, false)
		end
	end

	-- Physical Forged Iron Prison Bars on all 4 faces (CanCollide = false, wide spacing so Suspect is clearly visible!)
	local barOffsets = {-3.6, -1.2, 1.2, 3.6}
	for _, bo in ipairs(barOffsets) do
		mkPart(cage, "BarN", Vector3.new(0.28, 10.80, 0.28), CFrame.new(CX + bo, CY + 5.50, CZ - 6.20), C_PAL.Iron, Enum.Material.Metal, false)
		mkPart(cage, "BarS", Vector3.new(0.28, 10.80, 0.28), CFrame.new(CX + bo, CY + 5.50, CZ + 6.20), C_PAL.Iron, Enum.Material.Metal, false)
		mkPart(cage, "BarW", Vector3.new(0.28, 10.80, 0.28), CFrame.new(CX - 6.20, CY + 5.50, CZ + bo), C_PAL.Iron, Enum.Material.Metal, false)
		mkPart(cage, "BarE", Vector3.new(0.28, 10.80, 0.28), CFrame.new(CX + 6.20, CY + 5.50, CZ + bo), C_PAL.Iron, Enum.Material.Metal, false)
	end

	-- Stepped Obsidian & Gold Cage Crown Canopy + Dramatic Accused Spotlight
	mkPart(cage, "CageRoofBase",  Vector3.new(13.8, 0.90, 13.8), CFrame.new(CX, CY + 12.28, CZ), C_PAL.Obsidian, Enum.Material.Basalt, true)
	mkPart(cage, "CageRoofCrown", Vector3.new(10.6, 0.80, 10.6), CFrame.new(CX, CY + 13.16, CZ), C_PAL.GoldDark, Enum.Material.Metal, false)
	local spotRig = mkPart(cage, "CageSpotFixture", Vector3.new(2.2, 0.30, 2.2), CFrame.new(CX, CY + 11.65, CZ), C_PAL.Gold, Enum.Material.SmoothPlastic, false)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 62
	spot.Brightness = 2.2
	spot.Range = 22
	spot.Color = Color3.fromRGB(255, 244, 214)
	spot.Parent = spotRig

	-- ------------------------------------------------------------
	-- 5. TWIN CLOCKWORK EXECUTION GANTRY & LEGENDARY GIANT BAN HAMMER
	-- Pivot MUST stay at (CX + 13, CY + 13, CZ) so GameManager's CFrame.Angles(0,0,ang) slams dead-center onto the Cage!
	-- ------------------------------------------------------------
	local gantry = Instance.new("Model")
	gantry.Name = "ExecutionGantry"
	gantry.Parent = court

	local pivWorld = Vector3.new(CX + 13.0, CY + 13.0, CZ) -- (233, 53, 0)
	-- Twin A-frame towers at Z = -3.4 and Z = +3.4 leave a clear central slot for the swinging hammer shaft!
	for _, gzSign in ipairs({-1, 1}) do
		local gz = CZ + gzSign * 3.40
		mkPart(gantry, "GantryBase",   Vector3.new(4.4, 2.20, 2.2),  CFrame.new(pivWorld.X, Y_PROP + 1.10, gz), C_PAL.BrickLight, Enum.Material.Cobblestone, true)
		mkPart(gantry, "GantryPillar", Vector3.new(2.6, 11.40, 1.56),CFrame.new(pivWorld.X, Y_PROP + 7.92, gz), C_PAL.DeepDark, Enum.Material.Basalt, true)
		mkPart(gantry, "AxleBearing",  Vector3.new(3.2, 3.20, 0.52), CFrame.new(pivWorld.X, pivWorld.Y, CZ + gzSign * 2.30), C_PAL.Gold, Enum.Material.Metal, false)
	end
	mkPart(gantry, "AxlePin", Vector3.new(1.06, 1.06, 4.00), CFrame.new(pivWorld), C_PAL.IronLight, Enum.Material.Metal, false)

	local hammer = Instance.new("Model")
	hammer.Name = "GiantBanHammer"
	hammer.Parent = court

	local idlePivotCF = CFrame.new(pivWorld) * CFrame.Angles(0, 0, math.rad(-22))
	local hPivot = mkPart(hammer, "HammerPivot", Vector3.new(1.2, 1.2, 1.2), idlePivotCF, C_PAL.Iron, Enum.Material.Metal, false)
	hPivot.Transparency = 1
	hPivot.CastShadow = false
	hammer.PrimaryPart = hPivot

	local function hPart(name: string, sz: Vector3, localOffset: Vector3, col: Color3, mat: Enum.Material): Part
		return mkPart(hammer, name, sz, idlePivotCF * CFrame.new(localOffset), col, mat, false)
	end

	-- Forged Dark-Oak & Iron Haft + Gold Collars + Monumental Beveled Crimson/Obsidian Warhammer Head (disjoint around AxlePin!)
	hPart("Pommel",       Vector3.new(2.20, 1.00, 2.20), Vector3.new(0, -1.35, 0),  C_PAL.Gold,        Enum.Material.Metal)
	hPart("LowerGrip",    Vector3.new(1.56, 2.00, 1.56), Vector3.new(0,  1.65, 0),  C_PAL.DarkOak,     Enum.Material.Wood)
	hPart("Shaft",        Vector3.new(1.36, 8.06, 1.36), Vector3.new(0,  6.72, 0),  C_PAL.Iron,        Enum.Material.Metal)
	hPart("NeckCollar",   Vector3.new(2.30, 0.80, 2.30), Vector3.new(0, 11.18, 0),  C_PAL.Gold,        Enum.Material.Metal)
	hPart("HeadCore",     Vector3.new(5.80, 5.40, 8.20), Vector3.new(0, 14.32, 0),  C_PAL.Obsidian,    Enum.Material.Basalt)
	hPart("StrikeBandW",  Vector3.new(0.76, 5.80, 8.60), Vector3.new(-3.30, 14.32, 0), C_PAL.Gold,     Enum.Material.Metal)
	hPart("StrikeFaceW",  Vector3.new(0.44, 5.00, 7.60), Vector3.new(-3.92, 14.32, 0), C_PAL.Crimson,  Enum.Material.Metal)
	hPart("StrikeBandE",  Vector3.new(0.76, 5.80, 8.60), Vector3.new( 3.30, 14.32, 0), C_PAL.Gold,     Enum.Material.Metal)
	hPart("StrikeFaceE",  Vector3.new(0.44, 5.00, 7.60), Vector3.new( 3.92, 14.32, 0), C_PAL.Crimson,  Enum.Material.Metal)
	hPart("HeadCrestTop", Vector3.new(4.40, 0.72, 6.80), Vector3.new(0, 17.40, 0),  C_PAL.GoldDark,    Enum.Material.Metal)
	local runeS = hPart("RuneS", Vector3.new(3.60, 1.80, 0.16), Vector3.new(0, 14.32,  4.20), C_PAL.CrimsonGlow, Enum.Material.SmoothPlastic)
	hPart("RuneN", Vector3.new(3.60, 1.80, 0.16), Vector3.new(0, 14.32, -4.20), C_PAL.CrimsonGlow, Enum.Material.SmoothPlastic)
	local runeLight = Instance.new("PointLight")
	runeLight.Color = C_PAL.CrimsonGlow
	runeLight.Brightness = 0.9
	runeLight.Range = 16
	runeLight.Parent = runeS

	-- ------------------------------------------------------------
	-- 6. NORTH TRIBUNAL SHRINE, MINECRAFT EVIDENCE BOARD & 3D LIVE VOTE TOTEMS
	-- ------------------------------------------------------------
	local shrine = Instance.new("Model")
	shrine.Name = "TribunalEvidenceShrine"
	shrine.Parent = court

	-- North Sanctuary Step Plinth (disjoint from DadoNorth at Z = -38.22)
	mkPart(shrine, "SanctuaryStep", Vector3.new(62.0, 1.20, 7.00), CFrame.new(CX, Y_PROP + 0.60, CZ - 34.65), C_PAL.Brick, Enum.Material.Cobblestone, true)
	mkPart(shrine, "StepGoldTrim",  Vector3.new(62.0, 0.28, 0.34), CFrame.new(CX, Y_PROP + 1.06, CZ - 30.94), C_PAL.Gold, Enum.Material.Metal, false)

	-- Twin Pedestals & Chiseled Obsidian-Gold Frame around EvidenceBoard (42 x 17 at Y = 62.0, Z = -34.2 -> 100% clear above Cage!)
	local ebY = CY + 22.0 -- 62.0
	local ebZ = CZ - 34.2
	mkPart(shrine, "PedestalW",   Vector3.new(3.4, 11.10, 2.6), CFrame.new(CX - 17.5, Y_PROP + 6.77, ebZ), C_PAL.BrickLight, Enum.Material.Cobblestone, true)
	mkPart(shrine, "PedestalE",   Vector3.new(3.4, 11.10, 2.6), CFrame.new(CX + 17.5, Y_PROP + 6.77, ebZ), C_PAL.BrickLight, Enum.Material.Cobblestone, true)
	mkPart(shrine, "FrameBot",    Vector3.new(44.4, 1.10, 1.8), CFrame.new(CX, ebY - 9.07, ebZ), C_PAL.GoldDark, Enum.Material.Metal, false)
	mkPart(shrine, "FrameTop",    Vector3.new(44.4, 1.10, 1.8), CFrame.new(CX, ebY + 9.07, ebZ), C_PAL.GoldDark, Enum.Material.Metal, false)
	mkPart(shrine, "FrameLeft",   Vector3.new(1.10, 17.0, 1.8), CFrame.new(CX - 21.65, ebY, ebZ), C_PAL.GoldDark, Enum.Material.Metal, false)
	mkPart(shrine, "FrameRight",  Vector3.new(1.10, 17.0, 1.8), CFrame.new(CX + 21.65, ebY, ebZ), C_PAL.GoldDark, Enum.Material.Metal, false)

	-- 3D Voxel Golden Balance Scale Sculpture atop the Evidence Shrine!
	local scY = ebY + 9.65
	mkPart(shrine, "ScaleBase",   Vector3.new(6.8, 0.80, 1.6),  CFrame.new(CX, scY + 0.40, ebZ), C_PAL.Obsidian, Enum.Material.Basalt, false)
	mkPart(shrine, "ScaleMast",   Vector3.new(0.9, 5.20, 0.9),  CFrame.new(CX, scY + 3.42, ebZ), C_PAL.Gold, Enum.Material.Metal, false)
	mkPart(shrine, "ScaleBeam",   Vector3.new(11.6, 0.66, 0.7), CFrame.new(CX, scY + 5.60, ebZ), C_PAL.Gold, Enum.Material.Metal, false)
	mkPart(shrine, "ScaleChainW", Vector3.new(0.24, 2.40, 0.24),CFrame.new(CX - 5.1, scY + 4.05, ebZ), C_PAL.GoldDark, Enum.Material.Metal, false)
	mkPart(shrine, "ScaleChainE", Vector3.new(0.24, 2.40, 0.24),CFrame.new(CX + 5.1, scY + 4.05, ebZ), C_PAL.GoldDark, Enum.Material.Metal, false)
	mkPart(shrine, "ScalePanW",   Vector3.new(3.2, 0.46, 1.6),  CFrame.new(CX - 5.1, scY + 2.60, ebZ), C_PAL.CrimsonGlow, Enum.Material.SmoothPlastic, false)
	mkPart(shrine, "ScalePanE",   Vector3.new(3.2, 0.46, 1.6),  CFrame.new(CX + 5.1, scY + 2.60, ebZ), C_PAL.EmeraldGlow, Enum.Material.SmoothPlastic, false)

	-- Main EvidenceBoard Screen Part + Minecraft Pixel-Art SurfaceGui!
	local evBoard = mkPart(court, "EvidenceBoard", Vector3.new(42.0, 17.0, 1.2), CFrame.new(CX, ebY, ebZ), C_PAL.Obsidian, Enum.Material.SmoothPlastic, true)
	local evGui = Instance.new("SurfaceGui")
	evGui.Name = "EvidenceGui"
	evGui.Face = Enum.NormalId.Back -- Faces +Z (South) toward Cage, Jury & Judge!
	evGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	evGui.CanvasSize = Vector2.new(1260, 510)
	evGui.LightInfluence = 0
	evGui.Parent = evBoard

	local evRoot = Instance.new("Frame")
	evRoot.Name = "Root"
	evRoot.Size = UDim2.fromScale(1, 1)
	evRoot.BackgroundColor3 = Color3.fromRGB(16, 13, 24)
	evRoot.BorderSizePixel = 0
	evRoot.Parent = evGui

	local evOuterSt = Instance.new("UIStroke")
	evOuterSt.Color = Color3.fromRGB(8, 8, 12)
	evOuterSt.Thickness = 6
	evOuterSt.LineJoinMode = Enum.LineJoinMode.Miter
	evOuterSt.Parent = evRoot

	local evInnerRim = Instance.new("Frame")
	evInnerRim.Name = "InnerPixelRim"
	evInnerRim.Size = UDim2.new(1, -20, 1, -20)
	evInnerRim.Position = UDim2.new(0, 10, 0, 10)
	evInnerRim.BackgroundTransparency = 1
	evInnerRim.Parent = evRoot
	local evRimSt = Instance.new("UIStroke")
	evRimSt.Color = C_PAL.Gold
	evRimSt.Thickness = 4
	evRimSt.LineJoinMode = Enum.LineJoinMode.Miter
	evRimSt.Parent = evInnerRim

	local function mkEvLabel(parent: Instance, name: string, sz: UDim2, pos: UDim2, txt: string, col: Color3, font: Enum.Font, alignX: Enum.TextXAlignment?): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.Size = sz
		l.Position = pos
		l.BackgroundTransparency = 1
		l.Text = txt
		l.TextColor3 = col
		l.TextStrokeColor3 = Color3.fromRGB(8, 8, 12)
		l.TextStrokeTransparency = 0.08
		l.Font = font
		l.TextScaled = true
		if alignX then l.TextXAlignment = alignX end
		l.Parent = parent
		return l
	end

	mkEvLabel(evRoot, "TribunalHeader", UDim2.new(1, -60, 0, 26), UDim2.new(0, 30, 0, 22),
		"SUPREME ADMIN TRIBUNAL  //  LIVE CASE EVIDENCE", Color3.fromRGB(168, 174, 192), Enum.Font.Code, Enum.TextXAlignment.Center)

	mkEvLabel(evRoot, "SuspectTitle", UDim2.new(1, -60, 0, 58), UDim2.new(0, 30, 0, 52),
		"SUPREME COURT READY", C_PAL.Gold, Enum.Font.Arcade, Enum.TextXAlignment.Center)

	-- 4 Structured Minecraft Evidence Telemetry Cards!
	local cardDefs = {
		{Name = "CardRare",    Title = "RARE ORES",    DefaultVal = "0",       DefaultSub = "Lobby Avg: 0.0", Col = C_PAL.CyanGlow},
		{Name = "CardSpeed",   Title = "PEAK SPEED",   DefaultVal = "0.0/s",   DefaultSub = "Normal Cadence", Col = C_PAL.Gold},
		{Name = "CardBait",    Title = "ADMIN BAIT",   DefaultVal = "0 HIT",   DefaultSub = "No Bait Mined",  Col = C_PAL.EmeraldGlow},
		{Name = "CardReports", Title = "PLAYER FLAGS", DefaultVal = "0 FLAGS", DefaultSub = "0 Total Ores",   Col = C_PAL.AmberGlow},
	}
	for i, cd in ipairs(cardDefs) do
		local cw = 282
		local gap = 18
		local startX = 39 + (i - 1) * (cw + gap)
		local card = Instance.new("Frame")
		card.Name = cd.Name
		card.Size = UDim2.new(0, cw, 0, 222)
		card.Position = UDim2.new(0, startX, 0, 128)
		card.BackgroundColor3 = Color3.fromRGB(30, 32, 42)
		card.BorderSizePixel = 0
		card.Parent = evRoot

		local cst = Instance.new("UIStroke")
		cst.Name = "CardStroke"
		cst.Color = cd.Col
		cst.Thickness = 4
		cst.LineJoinMode = Enum.LineJoinMode.Miter
		cst.Parent = card

		local topBar = Instance.new("Frame")
		topBar.Name = "AccentBar"
		topBar.Size = UDim2.new(1, -16, 0, 8)
		topBar.Position = UDim2.new(0, 8, 0, 8)
		topBar.BackgroundColor3 = cd.Col
		topBar.BorderSizePixel = 0
		topBar.Parent = card

		mkEvLabel(card, "CardTitle", UDim2.new(1, -24, 0, 30), UDim2.new(0, 12, 0, 26), cd.Title, Color3.fromRGB(205, 210, 226), Enum.Font.Arcade)
		mkEvLabel(card, "CardValue", UDim2.new(1, -24, 0, 74), UDim2.new(0, 12, 0, 70), cd.DefaultVal, cd.Col, Enum.Font.Arcade)
		mkEvLabel(card, "CardSub",   UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 0, 162), cd.DefaultSub, Color3.fromRGB(232, 236, 246), Enum.Font.Code)
	end

	-- Hidden fallback EvidenceBody label preserved for compatibility
	local compatBody = mkEvLabel(evRoot, "EvidenceBody", UDim2.new(0, 10, 0, 10), UDim2.new(0, 0, 0, 0), "", Color3.new(1, 1, 1), Enum.Font.Code)
	compatBody.Visible = false

	-- Giant Wall Tug-of-War Verdict Bar & VoteTally!
	local wallBarTrack = Instance.new("Frame")
	wallBarTrack.Name = "VerdictBarTrack"
	wallBarTrack.Size = UDim2.new(1, -78, 0, 34)
	wallBarTrack.Position = UDim2.new(0, 39, 0, 372)
	wallBarTrack.BackgroundColor3 = Color3.fromRGB(36, 164, 78)
	wallBarTrack.BorderSizePixel = 0
	wallBarTrack.Parent = evRoot
	local wbSt = Instance.new("UIStroke")
	wbSt.Color = Color3.fromRGB(8, 8, 12)
	wbSt.Thickness = 4
	wbSt.LineJoinMode = Enum.LineJoinMode.Miter
	wbSt.Parent = wallBarTrack

	local wallRedFill = Instance.new("Frame")
	wallRedFill.Name = "VerdictFillRed"
	wallRedFill.Size = UDim2.fromScale(0.5, 1)
	wallRedFill.BackgroundColor3 = Color3.fromRGB(218, 44, 52)
	wallRedFill.BorderSizePixel = 0
	wallRedFill.Parent = wallBarTrack

	for nIdx = 1, 9 do
		local notch = Instance.new("Frame")
		notch.Size = UDim2.new(0, 4, 1, 0)
		notch.Position = UDim2.new(nIdx / 10, -2, 0, 0)
		notch.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
		notch.BackgroundTransparency = 0.35
		notch.BorderSizePixel = 0
		notch.ZIndex = 3
		notch.Parent = wallBarTrack
	end

	mkEvLabel(evRoot, "VoteTally", UDim2.new(1, -78, 0, 46), UDim2.new(0, 39, 0, 422),
		"GUILTY: 0   VS   INNOCENT: 0", Color3.fromRGB(255, 252, 235), Enum.Font.Arcade, Enum.TextXAlignment.Center)

	-- Flanking 3D Live Vote Totem Columns (GuiltyTotem on West, InnocentTotem on East!)
	local function buildVoteTotem(totemName: string, tx: number, labelTxt: string, glowCol: Color3)
		local tot = Instance.new("Model")
		tot.Name = totemName
		tot.Parent = court

		local baseTop = Y_PROP + 1.22 -- sits atop SanctuaryStep
		mkPart(tot, "TotemBase",  Vector3.new(4.8, 2.0, 3.2),  CFrame.new(tx, baseTop + 1.00, ebZ), C_PAL.BrickLight, Enum.Material.Cobblestone, true)
		mkPart(tot, "TotemBack",  Vector3.new(3.8, 21.0, 1.4), CFrame.new(tx, baseTop + 12.52, ebZ - 0.5), C_PAL.Obsidian, Enum.Material.Basalt, true)
		mkPart(tot, "TotemCrown", Vector3.new(5.0, 1.6, 3.2),  CFrame.new(tx, baseTop + 23.84, ebZ), C_PAL.GoldDark, Enum.Material.Metal, false)

		-- Rising 3D glowing vote meter bar inside the totem channel (Server scales MeterFill height dynamically!)
		local meter = mkPart(tot, "MeterFill", Vector3.new(2.2, 1.2, 0.8), CFrame.new(tx, baseTop + 2.8, ebZ + 0.65), glowCol, Enum.Material.SmoothPlastic, false)
		meter:SetAttribute("BaseBottomY", baseTop + 2.2)
		meter:SetAttribute("MaxHeight", 19.6)

		local signPart = mkPart(tot, "TotemPlaque", Vector3.new(4.6, 2.2, 0.3), CFrame.new(tx, baseTop + 26.0, ebZ + 0.8) * CFrame.Angles(0, math.rad(180), 0), C_PAL.Obsidian, Enum.Material.SmoothPlastic, false)
		makeSurfacePlaque(signPart, Enum.NormalId.Front, labelTxt, "0 VOTES", glowCol, 280, 130)
	end
	buildVoteTotem("GuiltyTotem",   CX - 27.2, "GUILTY",   C_PAL.CrimsonGlow)
	buildVoteTotem("InnocentTotem", CX + 27.2, "INNOCENT", C_PAL.EmeraldGlow)

	-- ------------------------------------------------------------
	-- 7. STEPPED MINECRAFT WALK-ON JURY VOTING STAGES (GuiltyPad & InnocentPad) + SIDE CHOIR PEWS
	-- Exact hitboxes preserved: GuiltyPad at (CX-14, CY+0.26, CZ+20) 22x14; InnocentPad at (CX+14, CY+0.26, CZ+20) 22x14
	-- ------------------------------------------------------------
	local function buildVotingStage(padName: string, px: number, pz: number, titleTxt: string, subTxt: string, baseCol: Color3, rimCol: Color3)
		local pad = mkPart(court, padName, Vector3.new(22.0, 0.52, 14.0), CFrame.new(px, Y_PROP + 0.26, pz) * CFrame.Angles(0, math.rad(180), 0), baseCol, Enum.Material.SmoothPlastic, true)

		local sg = Instance.new("SurfaceGui")
		sg.Name = "VotePadGui"
		sg.Face = Enum.NormalId.Top
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(660, 420)
		sg.LightInfluence = 0.15
		sg.Parent = pad

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = baseCol
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local rim = Instance.new("Frame")
		rim.Size = UDim2.new(1, -24, 1, -24)
		rim.Position = UDim2.new(0, 12, 0, 12)
		rim.BackgroundColor3 = Color3.fromRGB(18, 16, 26)
		rim.BackgroundTransparency = 0.25
		rim.BorderSizePixel = 0
		rim.Parent = bg

		local rst = Instance.new("UIStroke")
		rst.Color = rimCol
		rst.Thickness = 8
		rst.LineJoinMode = Enum.LineJoinMode.Miter
		rst.Parent = rim

		mkEvLabel(rim, "PadTitle", UDim2.new(1, -40, 0, 96), UDim2.new(0, 20, 0, 46), titleTxt, rimCol, Enum.Font.Arcade)
		mkEvLabel(rim, "PadSub",   UDim2.new(1, -40, 0, 48), UDim2.new(0, 20, 0, 156), subTxt, Color3.fromRGB(232, 236, 246), Enum.Font.Code)
		mkEvLabel(rim, "PadCount", UDim2.new(1, -40, 0, 88), UDim2.new(0, 20, 0, 236), "0 VOTES", Color3.fromRGB(255, 252, 232), Enum.Font.Arcade)

		-- Low Chiseled Stone Corner Bollards cleanly outside the 22x14 pad edges
		local trimGrp = Instance.new("Model")
		trimGrp.Name = padName .. "_Posts"
		trimGrp.Parent = court
		for _, sx in ipairs({-1, 1}) do
			for _, sz in ipairs({-1, 1}) do
				local bx = px + sx * 10.65
				local bz = pz + sz * 6.65
				mkPart(trimGrp, "Bollard",    Vector3.new(0.9, 1.30, 0.9), CFrame.new(bx, Y_PROP + 0.54 + 0.65, bz), C_PAL.DeepDark, Enum.Material.Basalt, false)
				mkPart(trimGrp, "BollardGem", Vector3.new(0.7, 0.34, 0.7), CFrame.new(bx, Y_PROP + 0.54 + 1.49, bz), rimCol, Enum.Material.SmoothPlastic, false)
			end
		end
	end

	buildVotingStage("GuiltyPad",   CX - 14.0, CZ + 20.0, "GUILTY [BAN]",    "STEP ON STAGE TO VOTE BAN",   Color3.fromRGB(64, 22, 28), C_PAL.CrimsonGlow)
	buildVotingStage("InnocentPad", CX + 14.0, CZ + 20.0, "INNOCENT [SPARE]", "STEP ON STAGE TO VOTE SPARE", Color3.fromRGB(20, 58, 36), C_PAL.EmeraldGlow)

	-- Side Courtroom Spectator / Jury Choir Pews facing the central Accused Cage
	for _, pewZ in ipairs({-4.5, 4.5}) do
		spawnParkBench(court, Vector3.new(CX - 31.0, Y_PROP, CZ + pewZ),  90)
		spawnParkBench(court, Vector3.new(CX + 31.0, Y_PROP, CZ + pewZ), -90)
	end

	-- ------------------------------------------------------------
	-- 8. SOUTH ELEVATED HIGH JUDGE THRONE DAIS, TWIN STAIRCASES & GAVEL LECTERN
	-- Admin spawns at COURT_JUDGE_POS = (220, 49.2, 30.6) -> stands cleanly behind JudgeDesk & in front of Royal Throne!
	-- ------------------------------------------------------------
	local judgeGrp = Instance.new("Model")
	judgeGrp.Name = "HighJudgeTribunalDais"
	judgeGrp.Parent = court

	-- Main Judge Dais Platform (X: CX-11 .. CX+11 = 22w, Z: CZ+27.25 .. CZ+38.05 = 10.8d, Y: 40.02 .. 46.02)
	local daisH = 5.82
	mkPart(judgeGrp, "DaisCore",     Vector3.new(22.0, daisH, 10.8), CFrame.new(CX, Y_PROP + daisH * 0.5, CZ + 32.65), C_PAL.Brick, Enum.Material.Cobblestone, true)
	mkPart(judgeGrp, "DaisWoodDeck", Vector3.new(21.6, 0.16, 10.4),  CFrame.new(CX, CY + 5.94, CZ + 32.65), C_PAL.Spruce, Enum.Material.WoodPlanks, false)

	-- Twin Walkable 6-Step Stone Staircases on West (X = CX-13.6) and East (X = CX+13.6) flanks!
	for _, sgn in ipairs({-1, 1}) do
		local stairX = CX + sgn * 13.6
		for step = 1, 6 do
			local stepH = step * 0.98
			local stepZ = CZ + 27.6 + (step - 0.5) * 1.45
			mkPart(judgeGrp, string.format("Stair_%d_%d", sgn, step),
				Vector3.new(4.8, stepH, 1.41),
				CFrame.new(stairX, Y_PROP + stepH * 0.5, stepZ),
				(step % 2 == 0) and C_PAL.BrickLight or C_PAL.Brick,
				Enum.Material.Cobblestone,
				true
			)
		end
	end

	-- Carved Dark-Oak & Gold Judge Desk / Balustrade at front edge of Dais (Z = CZ + 27.90, leaving Z = 28.8..33.0 open for Admin!)
	local Y_DAIS = CY + 6.04
	mkPart(judgeGrp, "JudgeDeskBody", Vector3.new(16.4, 2.50, 1.10), CFrame.new(CX, Y_DAIS + 1.25, CZ + 27.90), C_PAL.DarkOak, Enum.Material.Wood, true)
	mkPart(judgeGrp, "JudgeDeskTop",  Vector3.new(17.2, 0.34, 1.60), CFrame.new(CX, Y_DAIS + 2.69, CZ + 27.90), C_PAL.Oak, Enum.Material.WoodPlanks, true)
	local deskPlaque = mkPart(judgeGrp, "JudgePlaque", Vector3.new(9.2, 1.56, 0.14), CFrame.new(CX, Y_DAIS + 1.28, CZ + 27.24), C_PAL.Obsidian, Enum.Material.SmoothPlastic, false)
	makeSurfacePlaque(deskPlaque, Enum.NormalId.Front, "CHIEF ADMIN", "2X VOTE WEIGHT", C_PAL.Gold, 460, 110)

	-- 3D Blocky Judge Gavel + Sounding Block + Open Law Tome + Twin Brass Desk Lamps!
	local Y_DESK = Y_DAIS + 2.88
	mkPart(judgeGrp, "SoundingBlock", Vector3.new(1.20, 0.24, 1.10), CFrame.new(CX + 2.4, Y_DESK + 0.12, CZ + 27.90), C_PAL.DarkOak, Enum.Material.Wood, false)
	mkPart(judgeGrp, "GavelHandle",   Vector3.new(1.40, 0.20, 0.20), CFrame.new(CX + 1.45, Y_DESK + 0.40, CZ + 27.95) * CFrame.Angles(0, math.rad(-18), math.rad(12)), C_PAL.Oak, Enum.Material.Wood, false)
	mkPart(judgeGrp, "GavelHead",     Vector3.new(0.46, 0.46, 0.90), CFrame.new(CX + 2.25, Y_DESK + 0.54, CZ + 27.72) * CFrame.Angles(0, math.rad(-18), 0), C_PAL.Gold, Enum.Material.Metal, false)

	mkPart(judgeGrp, "LawTomeCover",  Vector3.new(2.10, 0.14, 1.30), CFrame.new(CX - 2.1, Y_DESK + 0.07, CZ + 27.90) * CFrame.Angles(0, math.rad(8), 0), C_PAL.Crimson, Enum.Material.SmoothPlastic, false)
	mkPart(judgeGrp, "LawTomePageL",  Vector3.new(0.92, 0.12, 1.14), CFrame.new(CX - 2.60, Y_DESK + 0.23, CZ + 27.96) * CFrame.Angles(0, math.rad(8), math.rad(-5)), C_PAL.Parchment, Enum.Material.SmoothPlastic, false)
	mkPart(judgeGrp, "LawTomePageR",  Vector3.new(0.92, 0.12, 1.14), CFrame.new(CX - 1.60, Y_DESK + 0.23, CZ + 27.84) * CFrame.Angles(0, math.rad(8), math.rad( 5)), C_PAL.Parchment, Enum.Material.SmoothPlastic, false)

	for _, lxSign in ipairs({-1, 1}) do
		local lx = CX + lxSign * 6.8
		mkPart(judgeGrp, "DeskLampBase", Vector3.new(0.84, 0.24, 0.84), CFrame.new(lx, Y_DESK + 0.12, CZ + 27.90), C_PAL.GoldDark, Enum.Material.Metal, false)
		local dl = mkPart(judgeGrp, "DeskLampCube", Vector3.new(0.90, 0.90, 0.90), CFrame.new(lx, Y_DESK + 0.72, CZ + 27.90), Color3.fromRGB(246, 232, 198), Enum.Material.SmoothPlastic, false)
		if TEX then
			addAllFaceTextures(dl, TEX.GlowLamp, 0.90, Color3.fromRGB(246, 232, 198))
		end
	end

	-- Regal Carved High Judge Throne flush at rear of Dais (low-profile backrest <= Y 51.03 so Judge 3rd-person camera never clips!)
	mkPart(judgeGrp, "ThroneSeat",   Vector3.new(4.4, 1.40, 2.60), CFrame.new(CX, Y_DAIS + 0.70, CZ + 35.80), C_PAL.Crimson, Enum.Material.SmoothPlastic, true)
	mkPart(judgeGrp, "ThroneArmW",   Vector3.new(0.76, 2.30, 2.60),CFrame.new(CX - 2.62, Y_DAIS + 1.15, CZ + 35.80), C_PAL.DarkOak, Enum.Material.Wood, true)
	mkPart(judgeGrp, "ThroneArmE",   Vector3.new(0.76, 2.30, 2.60),CFrame.new(CX + 2.62, Y_DAIS + 1.15, CZ + 35.80), C_PAL.DarkOak, Enum.Material.Wood, true)
	mkPart(judgeGrp, "ThroneBack",   Vector3.new(5.4, 4.10, 0.76), CFrame.new(CX, Y_DAIS + 2.05, CZ + 37.54), C_PAL.DarkOak, Enum.Material.Wood, true)
	mkPart(judgeGrp, "ThroneVelvet", Vector3.new(3.8, 2.50, 0.16), CFrame.new(CX, Y_DAIS + 2.72, CZ + 37.05), C_PAL.Crimson, Enum.Material.SmoothPlastic, true)
	mkPart(judgeGrp, "ThroneCrown",  Vector3.new(3.2, 0.86, 0.88), CFrame.new(CX, Y_DAIS + 4.56, CZ + 37.54), C_PAL.Gold, Enum.Material.Metal, true)

	-- Grand Royal Wall Tapestries & Illuminated Golden Tribunal Crest on WallSouth behind the High Judge!
	for _, tSign in ipairs({-1, 1}) do
		local tx = CX + tSign * 11.5
		mkPart(judgeGrp, "RoyalBannerRod",   Vector3.new(4.8, 0.34, 0.34),  CFrame.new(tx, CY + 28.4, CZ + 38.55), C_PAL.Gold, Enum.Material.Metal, false)
		mkPart(judgeGrp, "RoyalBannerCloth", Vector3.new(4.0, 15.6, 0.16),  CFrame.new(tx, CY + 20.2, CZ + 38.55), C_PAL.Crimson, Enum.Material.SmoothPlastic, false)
		mkPart(judgeGrp, "RoyalBannerTrim",  Vector3.new(2.2, 13.4, 0.12),  CFrame.new(tx, CY + 20.2, CZ + 38.36), C_PAL.GoldDark, Enum.Material.SmoothPlastic, false)
		mkPart(judgeGrp, "RoyalBannerCore",  Vector3.new(1.4, 12.6, 0.10),  CFrame.new(tx, CY + 20.2, CZ + 38.22), C_PAL.CrimsonGlow, Enum.Material.SmoothPlastic, false)
	end
	local crestHub = mkPart(judgeGrp, "SouthCrestDiamond", Vector3.new(4.2, 4.2, 0.36), CFrame.new(CX, CY + 25.5, CZ + 38.55) * CFrame.Angles(0, 0, math.rad(45)), C_PAL.Gold, Enum.Material.Metal, false)
	mkPart(judgeGrp, "SouthCrestGem", Vector3.new(2.2, 2.2, 0.24), CFrame.new(CX, CY + 25.5, CZ + 38.22) * CFrame.Angles(0, 0, math.rad(45)), C_PAL.CrimsonGlow, Enum.Material.SmoothPlastic, false)
	local judgeLight = Instance.new("PointLight")
	judgeLight.Color = Color3.fromRGB(255, 232, 188)
	judgeLight.Brightness = 1.05
	judgeLight.Range = 28
	judgeLight.Parent = crestHub

	court:SetAttribute("ToonyCourtVersion", COURTROOM_VERSION)
end

-- ============================================================
-- CUSTOM 3D COSMETIC BAN HAMMERS & 3D BLOCKY MINECRAFT HEADGEAR
-- ============================================================
function ToonyVisualsService.InstallCosmeticTools()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	local toolsFolder = assets:FindFirstChild("Tools")
	if not toolsFolder then
		toolsFolder = Instance.new("Folder")
		toolsFolder.Name = "Tools"
		toolsFolder.Parent = assets
	end

	local blenderVault = assets:FindFirstChild("BlenderMeshes")

	local function buildBlenderMeshTool(
		subFolderName: string,
		toolId: string,
		gripCF: CFrame,
		handleSize: Vector3,
		isPickaxe: boolean,
		lightCol: Color3?,
		particlePreset: {c1: Color3, c2: Color3, rate: number}?
	): boolean
		local catFolder = blenderVault and blenderVault:FindFirstChild(subFolderName)
		local tpl = catFolder and catFolder:FindFirstChild(toolId)
		local srcBody = tpl and tpl:FindFirstChild("Body")
		if not (tpl and srcBody and srcBody:IsA("BasePart")) then
			return false
		end

		local old = toolsFolder:FindFirstChild(toolId)
		if old then old:Destroy() end

		local tool = Instance.new("Tool")
		tool.Name = toolId
		tool.RequiresHandle = true
		tool.CanBeDropped = false
		tool.Grip = gripCF
		if isPickaxe then
			tool:SetAttribute("IsPickaxe", true)
		end

		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = handleSize
		handle.Transparency = 1
		handle.CanCollide = false
		handle.CanQuery = false
		handle.CanTouch = false
		handle.Massless = true
		handle.CastShadow = false
		handle:SetAttribute("OrigTrans", 1)
		handle.CFrame = CFrame.new(0, 0, 0)
		handle.Parent = tool

		local function attachMeshPart(srcPart: BasePart, partName: string): BasePart
			local m = srcPart:Clone()
			m.Name = partName
			m.Anchored = false
			m.CanCollide = false
			m.CanQuery = false
			m.CanTouch = false
			m.Massless = true
			m:SetAttribute("OrigTrans", m.Transparency)
			local relCF = srcPart.CFrame
			m.CFrame = handle.CFrame * relCF
			m.Parent = tool
			local w = Instance.new("Weld")
			w.Part0 = handle
			w.Part1 = m
			w.C0 = relCF
			w.Parent = m
			return m
		end

		local bodyClone = attachMeshPart(srcBody, "Body")
		local srcGlow = tpl:FindFirstChild("Glow")
		local fxHost: BasePart = bodyClone
		if srcGlow and srcGlow:IsA("BasePart") then
			fxHost = attachMeshPart(srcGlow, "Glow")
		end
		local srcGlowCore = tpl:FindFirstChild("GlowCore")
		if srcGlowCore and srcGlowCore:IsA("BasePart") then
			attachMeshPart(srcGlowCore, "GlowCore")
		end

		if lightCol then
			local pl = Instance.new("PointLight")
			pl.Color = lightCol
			pl.Brightness = 0.52
			pl.Range = isPickaxe and 7 or 8
			pl.Shadows = false
			pl.Parent = fxHost
		end

		if particlePreset then
			local em = Instance.new("ParticleEmitter")
			em.Name = "WeaponFX"
			em.Color = ColorSequence.new(particlePreset.c1, particlePreset.c2)
			em.LightEmission = 1
			em.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(1, 0)})
			em.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1)})
			em.Lifetime = NumberRange.new(0.45, 0.85)
			em.Rate = particlePreset.rate
			em.Speed = NumberRange.new(1.2, 2.8)
			em.SpreadAngle = Vector2.new(35, 35)
			em.Parent = fxHost
		end

		tool.Parent = toolsFolder
		return true
	end

	-- Install all 12 Blender 3D Pickaxes (5 upgraded progression tiers + 7 custom cosmetic skins!)
	local BLENDER_PICKAXES = {
		{Id = "WoodPickaxe",            Light = nil,                            FX = nil},
		{Id = "StonePickaxe",           Light = nil,                            FX = nil},
		{Id = "IronPickaxe",            Light = nil,                            FX = nil},
		{Id = "GoldPickaxe",            Light = Color3.fromRGB(255, 212, 82),   FX = nil},
		{Id = "DiamondPickaxe",         Light = Color3.fromRGB(72, 244, 255),   FX = nil},
		{Id = "RedstoneDrillPickaxe",   Light = Color3.fromRGB(255, 56, 68),    FX = {c1 = Color3.fromRGB(255, 96, 102), c2 = Color3.fromRGB(186, 22, 32), rate = 6}},
		{Id = "AmethystGeodePickaxe",   Light = Color3.fromRGB(212, 102, 255),  FX = {c1 = Color3.fromRGB(232, 158, 255), c2 = Color3.fromRGB(142, 48, 228), rate = 6}},
		{Id = "EmeraldMerchantPickaxe", Light = Color3.fromRGB(64, 248, 128),   FX = {c1 = Color3.fromRGB(152, 255, 184), c2 = Color3.fromRGB(36, 198, 86), rate = 6}},
		{Id = "XRayScannerPickaxe",     Light = Color3.fromRGB(44, 248, 88),    FX = {c1 = Color3.fromRGB(62, 252, 108), c2 = Color3.fromRGB(36, 198, 72), rate = 7}},
		{Id = "MoltenTribunalPickaxe",  Light = Color3.fromRGB(255, 112, 24),   FX = {c1 = Color3.fromRGB(255, 224, 96), c2 = Color3.fromRGB(255, 76, 18), rate = 8}},
		{Id = "WardenSculkPickaxe",     Light = Color3.fromRGB(44, 238, 248),   FX = {c1 = Color3.fromRGB(96, 252, 255), c2 = Color3.fromRGB(18, 132, 168), rate = 8}},
		{Id = "CommandBlockPickaxe",    Light = Color3.fromRGB(72, 246, 255),   FX = {c1 = Color3.fromRGB(255, 186, 72), c2 = Color3.fromRGB(72, 246, 255), rate = 9}},
	}
	for _, pSpec in ipairs(BLENDER_PICKAXES) do
		buildBlenderMeshTool("Pickaxes", pSpec.Id, CFrame.new(0, -1.0, 0), Vector3.new(0.32, 2.60, 0.32), true, pSpec.Light, pSpec.FX)
	end

	-- Install all 7 Upgraded Blender 3D Admin Ban Hammers (with automatic fallback if BlenderMeshes is absent)
	local BLENDER_HAMMERS = {
		{Id = "BanHammer",              Light = Color3.fromRGB(255, 62, 74),    FX = nil},
		{Id = "CyberBanHammer",         Light = Color3.fromRGB(224, 68, 255),   FX = nil},
		{Id = "GavelOfJustice",         Light = Color3.fromRGB(255, 216, 96),   FX = nil},
		{Id = "GlitchBreaker",          Light = Color3.fromRGB(78, 255, 142),   FX = {c1 = Color3.fromRGB(88, 255, 146), c2 = Color3.fromRGB(198, 78, 255), rate = 7}},
		{Id = "MagmaExecutioner",       Light = Color3.fromRGB(255, 112, 28),   FX = {c1 = Color3.fromRGB(255, 224, 96), c2 = Color3.fromRGB(255, 82, 18), rate = 8}},
		{Id = "EmeraldSovereignHammer", Light = Color3.fromRGB(64, 248, 126),   FX = {c1 = Color3.fromRGB(148, 255, 182), c2 = Color3.fromRGB(36, 198, 86), rate = 7}},
		{Id = "VoidScytheHammer",       Light = Color3.fromRGB(255, 62, 78),    FX = {c1 = Color3.fromRGB(255, 96, 108), c2 = Color3.fromRGB(255, 178, 58), rate = 9}},
	}
	local allHammersFromBlender = true
	for _, hSpec in ipairs(BLENDER_HAMMERS) do
		if not buildBlenderMeshTool("Hammers", hSpec.Id, CFrame.new(0, -1.2, 0), Vector3.new(0.40, 3.20, 0.40), false, hSpec.Light, hSpec.FX) then
			allHammersFromBlender = false
		end
	end
	if allHammersFromBlender then
		return
	end

	local function buildHammerTool(
		toolId: string,
		haftCol: Color3,
		haftMat: Enum.Material,
		pommelCol: Color3,
		headCol: Color3,
		headMat: Enum.Material,
		faceCol: Color3,
		coreCol: Color3,
		lightCol: Color3,
		extraBuilder: ((Tool, Part) -> ())?
	)
		local old = toolsFolder:FindFirstChild(toolId)
		if old then old:Destroy() end

		local tool = Instance.new("Tool")
		tool.Name = toolId
		tool.RequiresHandle = true
		tool.CanBeDropped = false
		tool.Grip = CFrame.new(0, -1.2, 0)

		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(0.40, 3.20, 0.40)
		handle.Color = haftCol
		handle.Material = haftMat
		handle.CanCollide = false
		handle.CanQuery = false
		handle.CanTouch = false
		handle.Massless = true
		handle.CFrame = CFrame.new(0, 0, 0)
		handle.Parent = tool

		local function addSubPart(pName: string, sz: Vector3, relCF: CFrame, col: Color3, mat: Enum.Material): Part
			local p = Instance.new("Part")
			p.Name = pName
			p.Size = sz
			p.Color = col
			p.Material = mat
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CFrame = handle.CFrame * relCF
			p.Parent = tool
			local w = Instance.new("WeldConstraint")
			w.Part0 = handle
			w.Part1 = p
			w.Parent = p
			return p
		end

		addSubPart("Pommel",      Vector3.new(0.58, 0.36, 0.58), CFrame.new(0, -1.56, 0), pommelCol, Enum.Material.Metal)
		addSubPart("NeckCollar",  Vector3.new(0.62, 0.28, 0.62), CFrame.new(0, 0.82, 0),  pommelCol, Enum.Material.Metal)
		local headPart = addSubPart("HeadCore", Vector3.new(1.52, 1.46, 2.68), CFrame.new(0, 1.66, 0), headCol, headMat)
		addSubPart("StrikeFaceF", Vector3.new(1.64, 1.56, 0.30), CFrame.new(0, 1.66, -1.18), faceCol, Enum.Material.Metal)
		addSubPart("StrikeFaceB", Vector3.new(1.64, 1.56, 0.30), CFrame.new(0, 1.66,  1.18), faceCol, Enum.Material.Metal)
		addSubPart("RuneBand",    Vector3.new(1.60, 0.44, 1.24), CFrame.new(0, 1.66, 0),     coreCol, Enum.Material.Neon)

		local pl = Instance.new("PointLight")
		pl.Color = lightCol
		pl.Brightness = 0.85
		pl.Range = 10
		pl.Shadows = false
		pl.Parent = headPart

		if extraBuilder then
			extraBuilder(tool, handle)
		end

		tool.Parent = toolsFolder
	end

	-- 1. Supreme Gold Gavel (Courtroom High Judge oak & solid-gold gavel!)
	buildHammerTool(
		"GavelOfJustice",
		Color3.fromRGB(108, 68, 36), Enum.Material.Wood,
		Color3.fromRGB(245, 198, 56),
		Color3.fromRGB(132, 84, 44), Enum.Material.Wood,
		Color3.fromRGB(250, 204, 62),
		Color3.fromRGB(255, 236, 140),
		Color3.fromRGB(255, 214, 96),
		function(tool, handle)
			local crest = Instance.new("Part")
			crest.Name = "JudgeCrest"
			crest.Size = Vector3.new(0.76, 0.32, 0.76)
			crest.Color = Color3.fromRGB(250, 204, 62)
			crest.Material = Enum.Material.Metal
			crest.CanCollide, crest.CanQuery, crest.CanTouch, crest.Massless = false, false, false, true
			crest.CFrame = handle.CFrame * CFrame.new(0, 2.54, 0) * CFrame.Angles(0, math.rad(45), 0)
			crest.Parent = tool
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = handle, crest, crest
		end
	)

	-- 2. 404 Glitch Mallet (Matrix-neon & amethyst corrupted exploit crusher with floating glitch cubes!)
	buildHammerTool(
		"GlitchBreaker",
		Color3.fromRGB(24, 22, 34), Enum.Material.Metal,
		Color3.fromRGB(68, 255, 126),
		Color3.fromRGB(28, 18, 46), Enum.Material.Basalt,
		Color3.fromRGB(62, 245, 118),
		Color3.fromRGB(198, 78, 255),
		Color3.fromRGB(82, 255, 146),
		function(tool, handle)
			local offsets = {
				{pos = Vector3.new( 0.98, 2.25, -0.75), col = Color3.fromRGB(72, 255, 136)},
				{pos = Vector3.new(-0.96, 1.10,  0.80), col = Color3.fromRGB(206, 84, 255)},
			}
			for i, inf in ipairs(offsets) do
				local bit = Instance.new("Part")
				bit.Name = "GlitchBit_" .. i
				bit.Size = Vector3.new(0.32, 0.32, 0.32)
				bit.Color = inf.col
				bit.Material = Enum.Material.Neon
				bit.CanCollide, bit.CanQuery, bit.CanTouch, bit.Massless = false, false, false, true
				bit.CFrame = handle.CFrame * CFrame.new(inf.pos) * CFrame.Angles(math.rad(25), math.rad(35), 0)
				bit.Parent = tool
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = handle, bit, bit
			end
		end
	)

	-- 3. Lava Executioner (Molten CrackedLava & Obsidian Courtroom Pit Warhammer with ember particles!)
	buildHammerTool(
		"MagmaExecutioner",
		Color3.fromRGB(34, 30, 38), Enum.Material.Basalt,
		Color3.fromRGB(218, 138, 28),
		Color3.fromRGB(244, 92, 20), Enum.Material.CrackedLava,
		Color3.fromRGB(26, 22, 34),
		Color3.fromRGB(255, 168, 38),
		Color3.fromRGB(255, 112, 28),
		function(tool, handle)
			local hc = tool:FindFirstChild("HeadCore")
			if hc then
				local em = Instance.new("ParticleEmitter")
				em.Name = "HammerEmbers"
				em.Color = ColorSequence.new(Color3.fromRGB(255, 224, 96), Color3.fromRGB(255, 82, 18))
				em.LightEmission = 1
				em.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0)})
				em.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1)})
				em.Lifetime = NumberRange.new(0.5, 0.9)
				em.Rate = 8
				em.Speed = NumberRange.new(1.5, 3.2)
				em.SpreadAngle = Vector2.new(35, 35)
				em.Parent = hc
			end
		end
	)

	-- 4. Villager Sovereign (Robux Direct: Faceted Emerald-Crystal & Gold Blacksmith Warhammer!)
	buildHammerTool(
		"EmeraldSovereignHammer",
		Color3.fromRGB(78, 52, 30), Enum.Material.Wood,
		Color3.fromRGB(246, 198, 54),
		Color3.fromRGB(34, 178, 82), Enum.Material.SmoothPlastic,
		Color3.fromRGB(246, 198, 54),
		Color3.fromRGB(118, 255, 162),
		Color3.fromRGB(64, 244, 122),
		function(tool, handle)
			local gem = Instance.new("Part")
			gem.Name = "CrownEmerald"
			gem.Size = Vector3.new(0.62, 0.62, 0.62)
			gem.Color = Color3.fromRGB(82, 255, 138)
			gem.Material = Enum.Material.Neon
			gem.CanCollide, gem.CanQuery, gem.CanTouch, gem.Massless = false, false, false, true
			gem.CFrame = handle.CFrame * CFrame.new(0, 2.58, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45))
			gem.Parent = tool
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = handle, gem, gem
		end
	)

	-- 5. Admin Banisher 9000 (Robux Direct Mythic: Dual-Core Command-Block Obsidian & Crimson Warhammer!)
	buildHammerTool(
		"VoidScytheHammer",
		Color3.fromRGB(18, 16, 26), Enum.Material.Metal,
		Color3.fromRGB(255, 62, 74),
		Color3.fromRGB(18, 16, 28), Enum.Material.Basalt,
		Color3.fromRGB(218, 36, 48),
		Color3.fromRGB(255, 174, 54),
		Color3.fromRGB(255, 64, 78),
		function(tool, handle)
			for _, zSign in ipairs({-1, 1}) do
				local horn = Instance.new("Part")
				horn.Name = "BanSpike"
				horn.Size = Vector3.new(0.42, 0.42, 0.78)
				horn.Color = Color3.fromRGB(255, 68, 82)
				horn.Material = Enum.Material.Neon
				horn.CanCollide, horn.CanQuery, horn.CanTouch, horn.Massless = false, false, false, true
				horn.CFrame = handle.CFrame * CFrame.new(0, 2.52, zSign * 0.92) * CFrame.Angles(math.rad(zSign * -18), 0, 0)
				horn.Parent = tool
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = handle, horn, horn
			end
		end
	)
end

-- Builds a 3D Blocky Minecraft Hat / Crown / Visor as a genuine Roblox Accessory
-- (Using Accessory guarantees Roblox's TransparencyController auto-hides it in 1st-person mining!)
function ToonyVisualsService.BuildCosmeticHatAccessory(hatId: string): Accessory?
	if type(hatId) ~= "string" or hatId == "" then
		return nil
	end

	local acc = Instance.new("Accessory")
	acc.Name = "EquippedCustomHat"
	acc.AccessoryType = Enum.AccessoryType.Hat

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 1, 1)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.CastShadow = false
	handle:SetAttribute("OrigTrans", 1)
	handle.Parent = acc

	-- Prefer sculpted Blender 3D Hat MeshParts from ReplicatedStorage.Assets.BlenderMeshes.Hats!
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	local blenderVault = assetsFolder and assetsFolder:FindFirstChild("BlenderMeshes")
	local hatsVault = blenderVault and blenderVault:FindFirstChild("Hats")
	local hatTpl = hatsVault and hatsVault:FindFirstChild(hatId)
	local tplBody = hatTpl and hatTpl:FindFirstChild("Body")
	if hatTpl and tplBody and tplBody:IsA("BasePart") then
		for _, partName in ipairs({"Body", "Glow", "GlowCore"}) do
			local srcP = hatTpl:FindFirstChild(partName)
			if srcP and srcP:IsA("BasePart") then
				local m = srcP:Clone()
				m.Name = partName
				m.Anchored = false
				m.CanCollide = false
				m.CanQuery = false
				m.CanTouch = false
				m.Massless = true
				m:SetAttribute("OrigTrans", m.Transparency)
				local relCF = srcP.CFrame
				m.CFrame = handle.CFrame * relCF
				m.Parent = handle
				local w = Instance.new("Weld")
				w.Part0 = handle
				w.Part1 = m
				w.C0 = relCF
				w.Parent = m
			end
		end
		return acc
	end

	local function hp(name: string, sz: Vector3, relCF: CFrame, col: Color3, mat: Enum.Material, trans: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = sz
		p.Color = col
		p.Material = mat
		p.Transparency = trans or 0
		p:SetAttribute("OrigTrans", trans or 0)
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = handle.CFrame * relCF
		p.Parent = handle
		local w = Instance.new("Weld")
		w.Part0 = handle
		w.Part1 = p
		w.C0 = relCF
		w.Parent = p
		return p
	end

	if hatId == "MinerHardhat" then
		local gold = Color3.fromRGB(246, 194, 42)
		local dark = Color3.fromRGB(62, 48, 22)
		hp("Dome",      Vector3.new(1.32, 0.52, 1.32), CFrame.new(0, 0.52, 0), gold, Enum.Material.SmoothPlastic)
		hp("Brim",      Vector3.new(1.44, 0.14, 1.54), CFrame.new(0, 0.28, -0.06), gold, Enum.Material.SmoothPlastic)
		hp("Strap",     Vector3.new(1.36, 0.14, 1.36), CFrame.new(0, 0.36, 0), dark, Enum.Material.SmoothPlastic)
		hp("LampMount", Vector3.new(0.42, 0.36, 0.18), CFrame.new(0, 0.52, -0.72), dark, Enum.Material.Metal)
		hp("LampLens",  Vector3.new(0.30, 0.24, 0.10), CFrame.new(0, 0.52, -0.84), Color3.fromRGB(255, 246, 172), Enum.Material.Neon)

	elseif hatId == "XRayVisor" then
		local frameCol = Color3.fromRGB(26, 28, 38)
		local lensCol  = Color3.fromRGB(58, 255, 152)
		hp("BandBack", Vector3.new(1.30, 0.22, 0.14), CFrame.new(0, 0.18,  0.62), frameCol, Enum.Material.Metal)
		hp("BandL",    Vector3.new(0.14, 0.22, 1.24), CFrame.new(-0.64, 0.18, 0), frameCol, Enum.Material.Metal)
		hp("BandR",    Vector3.new(0.14, 0.22, 1.24), CFrame.new( 0.64, 0.18, 0), frameCol, Enum.Material.Metal)
		hp("Bridge",   Vector3.new(1.34, 0.34, 0.16), CFrame.new(0, 0.18, -0.63), frameCol, Enum.Material.Metal)
		hp("LensL",    Vector3.new(0.46, 0.22, 0.10), CFrame.new(-0.32, 0.18, -0.73), lensCol, Enum.Material.Neon, 0.16)
		hp("LensR",    Vector3.new(0.46, 0.22, 0.10), CFrame.new( 0.32, 0.18, -0.73), lensCol, Enum.Material.Neon, 0.16)
		hp("Antenna",  Vector3.new(0.10, 0.54, 0.10), CFrame.new(0.72, 0.46, -0.20), lensCol, Enum.Material.Neon)

	elseif hatId == "DiamondHelmet" then
		local dia  = Color3.fromRGB(58, 234, 255)
		local trim = Color3.fromRGB(28, 148, 176)
		hp("TopPlate", Vector3.new(1.36, 0.46, 1.36), CFrame.new(0, 0.54, 0), dia, Enum.Material.SmoothPlastic)
		hp("BackGuard",Vector3.new(1.36, 0.56, 0.16), CFrame.new(0, 0.12, 0.62), dia, Enum.Material.SmoothPlastic)
		hp("SideL",    Vector3.new(0.16, 0.56, 1.20), CFrame.new(-0.62, 0.12, 0.04), dia, Enum.Material.SmoothPlastic)
		hp("SideR",    Vector3.new(0.16, 0.56, 1.20), CFrame.new( 0.62, 0.12, 0.04), dia, Enum.Material.SmoothPlastic)
		hp("Brow",     Vector3.new(1.38, 0.20, 0.18), CFrame.new(0, 0.34, -0.62), trim, Enum.Material.SmoothPlastic)
		hp("NoseBar",  Vector3.new(0.20, 0.28, 0.16), CFrame.new(0, 0.14, -0.63), trim, Enum.Material.SmoothPlastic)

	elseif hatId == "SuspectHalo" then
		local gold = Color3.fromRGB(255, 226, 86)
		hp("HaloN", Vector3.new(1.24, 0.16, 0.18), CFrame.new(0, 1.10, -0.53), gold, Enum.Material.Neon)
		hp("HaloS", Vector3.new(1.24, 0.16, 0.18), CFrame.new(0, 1.10,  0.53), gold, Enum.Material.Neon)
		hp("HaloW", Vector3.new(0.18, 0.16, 0.88), CFrame.new(-0.53, 1.10, 0), gold, Enum.Material.Neon)
		hp("HaloE", Vector3.new(0.18, 0.16, 0.88), CFrame.new( 0.53, 1.10, 0), gold, Enum.Material.Neon)

	elseif hatId == "GlitchHorns" then
		local obs = Color3.fromRGB(24, 18, 36)
		local pur = Color3.fromRGB(198, 76, 255)
		local cya = Color3.fromRGB(68, 248, 255)
		for _, sgn in ipairs({-1, 1}) do
			hp("HornBase", Vector3.new(0.28, 0.34, 0.28), CFrame.new(sgn * 0.58, 0.52, -0.12) * CFrame.Angles(0, 0, math.rad(sgn * -18)), obs, Enum.Material.Basalt)
			hp("HornMid",  Vector3.new(0.22, 0.40, 0.22), CFrame.new(sgn * 0.74, 0.84, -0.16) * CFrame.Angles(math.rad(12), 0, math.rad(sgn * -10)), pur, Enum.Material.Neon)
			hp("HornTip",  Vector3.new(0.16, 0.32, 0.16), CFrame.new(sgn * 0.78, 1.16, -0.24) * CFrame.Angles(math.rad(20), 0, math.rad(sgn * 8)), (sgn < 0) and pur or cya, Enum.Material.Neon)
		end
		hp("GlitchPixel", Vector3.new(0.22, 0.22, 0.22), CFrame.new(0, 1.06, -0.32) * CFrame.Angles(math.rad(35), math.rad(45), 0), cya, Enum.Material.Neon)

	elseif hatId == "AdminCrown" then
		local gold = Color3.fromRGB(252, 198, 44)
		local ruby = Color3.fromRGB(244, 42, 56)
		local dia  = Color3.fromRGB(62, 240, 255)
		hp("CrownN", Vector3.new(1.32, 0.34, 0.16), CFrame.new(0, 0.64, -0.58), gold, Enum.Material.Metal)
		hp("CrownS", Vector3.new(1.32, 0.34, 0.16), CFrame.new(0, 0.64,  0.58), gold, Enum.Material.Metal)
		hp("CrownW", Vector3.new(0.16, 0.34, 1.00), CFrame.new(-0.58, 0.64, 0), gold, Enum.Material.Metal)
		hp("CrownE", Vector3.new(0.16, 0.34, 1.00), CFrame.new( 0.58, 0.64, 0), gold, Enum.Material.Metal)
		for _, sx in ipairs({-1, 1}) do
			for _, sz in ipairs({-1, 1}) do
				hp("Spike", Vector3.new(0.24, 0.34, 0.24), CFrame.new(sx * 0.54, 0.96, sz * 0.54), gold, Enum.Material.Metal)
			end
		end
		hp("FrontPeak", Vector3.new(0.30, 0.44, 0.18), CFrame.new(0, 1.01, -0.58), gold, Enum.Material.Metal)
		hp("RubyGem",   Vector3.new(0.22, 0.22, 0.10), CFrame.new(0, 0.72, -0.69) * CFrame.Angles(0, 0, math.rad(45)), ruby, Enum.Material.Neon)
		hp("SideGemW",  Vector3.new(0.10, 0.18, 0.18), CFrame.new(-0.69, 0.66, 0), dia, Enum.Material.Neon)
		hp("SideGemE",  Vector3.new(0.10, 0.18, 0.18), CFrame.new( 0.69, 0.66, 0), dia, Enum.Material.Neon)

	elseif hatId == "VoidWardenHelm" then
		local sculk = Color3.fromRGB(16, 36, 48)
		local cyan  = Color3.fromRGB(44, 236, 246)
		hp("CircletN", Vector3.new(1.34, 0.28, 0.16), CFrame.new(0, 0.56, -0.59), sculk, Enum.Material.Basalt)
		hp("CircletS", Vector3.new(1.34, 0.28, 0.16), CFrame.new(0, 0.56,  0.59), sculk, Enum.Material.Basalt)
		hp("CircletW", Vector3.new(0.16, 0.28, 1.02), CFrame.new(-0.59, 0.56, 0), sculk, Enum.Material.Basalt)
		hp("CircletE", Vector3.new(0.16, 0.28, 1.02), CFrame.new( 0.59, 0.56, 0), sculk, Enum.Material.Basalt)
		hp("SoulCore", Vector3.new(0.26, 0.26, 0.12), CFrame.new(0, 0.60, -0.70) * CFrame.Angles(0, 0, math.rad(45)), cyan, Enum.Material.Neon)
		for _, sgn in ipairs({-1, 1}) do
			hp("Tendril1", Vector3.new(0.22, 0.48, 0.20), CFrame.new(sgn * 0.72, 0.74, 0) * CFrame.Angles(0, 0, math.rad(sgn * -32)), sculk, Enum.Material.Basalt)
			hp("Tendril2", Vector3.new(0.18, 0.46, 0.18), CFrame.new(sgn * 0.90, 1.12, 0) * CFrame.Angles(0, 0, math.rad(sgn * -8)), cyan, Enum.Material.Neon)
		end
	else
		acc:Destroy()
		return nil
	end

	return acc
end

-- Builds a diagonal back-holstered 3D Blender Pickaxe Model strapped cleanly across the player's back in the Lobby!
function ToonyVisualsService.BuildLobbyBackPickaxe(pickaxeId: string?): Model?
	local resolvedId = (type(pickaxeId) == "string" and pickaxeId ~= "") and pickaxeId or "WoodPickaxe"
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	local blenderVault = assetsFolder and assetsFolder:FindFirstChild("BlenderMeshes")
	local picksVault = blenderVault and blenderVault:FindFirstChild("Pickaxes")
	if not picksVault then
		return nil
	end
	local tpl = picksVault:FindFirstChild(resolvedId) or picksVault:FindFirstChild("WoodPickaxe")
	local tplBody = tpl and tpl:FindFirstChild("Body")
	if not (tpl and tplBody and tplBody:IsA("BasePart")) then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = "LobbyBackPickaxe"

	local mount = Instance.new("Part")
	mount.Name = "BackMount"
	mount.Size = Vector3.new(0.2, 0.2, 0.2)
	mount.Transparency = 1
	mount.Anchored = false
	mount.CanCollide = false
	mount.CanQuery = false
	mount.CanTouch = false
	mount.Massless = true
	mount.CastShadow = false
	mount:SetAttribute("OrigTrans", 1)
	mount.CFrame = CFrame.new(0, 0, 0)
	mount.Parent = model
	model.PrimaryPart = mount

	-- Lay flat against the back (+Z = +0.74) with blades diagonal over the right shoulder (+X, +Y) to lower-left hip!
	local holsterCF = CFrame.new(0.06, 0.14, 0.74)
		* CFrame.Angles(0, 0, math.rad(-38))
		* CFrame.Angles(0, math.rad(90), 0)

	for _, partName in ipairs({"Body", "Glow", "GlowCore"}) do
		local srcP = tpl:FindFirstChild(partName)
		if srcP and srcP:IsA("BasePart") then
			local m = srcP:Clone()
			m.Name = partName
			m.Anchored = false
			m.CanCollide = false
			m.CanQuery = false
			m.CanTouch = false
			m.Massless = true
			m:SetAttribute("OrigTrans", m.Transparency)
			local relCF = holsterCF * srcP.CFrame
			m.CFrame = mount.CFrame * relCF
			m.Parent = model
			local w = Instance.new("Weld")
			w.Part0 = mount
			w.Part1 = m
			w.C0 = relCF
			w.Parent = m
		end
	end

	return model
end

function ToonyVisualsService.ApplyAll()
	ToonyVisualsService.InstallMaterials()
	ToonyVisualsService.InstallOreTemplates()
	ToonyVisualsService.InstallCosmeticTools()
	ToonyVisualsService.RebuildLobby()
	ToonyVisualsService.RebuildCourtroom()
end

function ToonyVisualsService.PrepareMatchServerWorld()
	ToonyVisualsService.InstallMaterials()
	ToonyVisualsService.InstallOreTemplates()
	ToonyVisualsService.InstallCosmeticTools()
	ToonyVisualsService.PurgeStaleSafetyBarriers()

	-- Isolated Reserved Match Servers do not need the 30-player Hub Village Lobby!
	local lobby = Workspace:FindFirstChild("Lobby")
	if lobby then
		lobby:Destroy()
	end

	local court = Workspace:FindFirstChild("Courtroom")
	if not court or court:GetAttribute("ToonyCourtVersion") ~= COURTROOM_VERSION then
		ToonyVisualsService.RebuildCourtroom()
	end

	-- Invisible arrival SpawnLocation inside the Central Mine Hub so connecting squad members never spawn in mid-air
	local maSpawn = Workspace:FindFirstChild("MatchArrivalSpawn")
	if not maSpawn then
		local sp = Instance.new("SpawnLocation")
		sp.Name = "MatchArrivalSpawn"
		sp.Anchored = true
		sp.Neutral = true
		sp.CanCollide = false
		sp.CanQuery = false
		sp.CanTouch = false
		sp.Transparency = 1
		sp.Size = Vector3.new(8, 0.5, 8)
		sp.CFrame = CFrame.new(0, -106, 0)
		sp.Parent = Workspace
	end
end

function ToonyVisualsService.EnsureInstalledForMode(isMatchServer: boolean)
	if isMatchServer then
		ToonyVisualsService.PrepareMatchServerWorld()
		return
	end
	ToonyVisualsService.InstallMaterials()
	ToonyVisualsService.InstallOreTemplates()
	ToonyVisualsService.InstallCosmeticTools()
	ToonyVisualsService.PurgeStaleSafetyBarriers()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby or lobby:GetAttribute("ToonyVillageVersion") ~= LOBBY_VERSION or not lobby:FindFirstChild("HubPortals") then
		ToonyVisualsService.RebuildLobby()
	end
	local court = Workspace:FindFirstChild("Courtroom")
	if not court or court:GetAttribute("ToonyCourtVersion") ~= COURTROOM_VERSION then
		ToonyVisualsService.RebuildCourtroom()
	end
end

function ToonyVisualsService.EnsureInstalled()
	ToonyVisualsService.EnsureInstalledForMode(false)
end

return ToonyVisualsService
