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

local LOBBY_VERSION = 6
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

local function refitQueueModels(queueBoard: Model?, queueZone: Model?, plazaTopY: number)
	-- 1. Refit QueueBoard cleanly above NorthPath (plazaTopY = 37.22) with zero corner overlaps and matte SmoothPlastic trims
	if queueBoard then
		local cz = -22.68
		local legZ = -23.00
		local screenCY = plazaTopY + 8.73 -- 45.95
		local partSpecs: {[string]: {sz: Vector3, pos: Vector3, mat: Enum.Material, col: Color3}} = {
			FootR        = {sz = Vector3.new(1.80, 0.48, 1.90),  pos = Vector3.new(-6.80, plazaTopY + 0.26, legZ), mat = Enum.Material.Cobblestone,   col = COL.StoneDark},
			FootL        = {sz = Vector3.new(1.80, 0.48, 1.90),  pos = Vector3.new( 6.80, plazaTopY + 0.26, legZ), mat = Enum.Material.Cobblestone,   col = COL.StoneDark},
			LegR         = {sz = Vector3.new(1.05, 2.32, 1.05),  pos = Vector3.new(-6.80, plazaTopY + 1.68, legZ), mat = Enum.Material.Metal,         col = COL.Deepslate},
			LegL         = {sz = Vector3.new(1.05, 2.32, 1.05),  pos = Vector3.new( 6.80, plazaTopY + 1.68, legZ), mat = Enum.Material.Metal,         col = COL.Deepslate},
			BoardTrimBot = {sz = Vector3.new(18.28, 0.34, 1.02), pos = Vector3.new( 0.00, screenCY - 5.70, cz),    mat = Enum.Material.SmoothPlastic, col = COL.Emerald},
			BoardTrimTop = {sz = Vector3.new(18.28, 0.34, 1.02), pos = Vector3.new( 0.00, screenCY + 5.70, cz),    mat = Enum.Material.SmoothPlastic, col = COL.Emerald},
			BoardTrimR   = {sz = Vector3.new(0.34, 11.02, 1.02), pos = Vector3.new(-8.97, screenCY, cz),           mat = Enum.Material.SmoothPlastic, col = COL.Emerald},
			BoardTrimL   = {sz = Vector3.new(0.34, 11.02, 1.02), pos = Vector3.new( 8.97, screenCY, cz),           mat = Enum.Material.SmoothPlastic, col = COL.Emerald},
			ScreenBody   = {sz = Vector3.new(17.56, 11.02, 0.90),pos = Vector3.new( 0.00, screenCY, cz),           mat = Enum.Material.SmoothPlastic, col = COL.Obsidian},
		}
		for name, sp in pairs(partSpecs) do
			local p = queueBoard:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				p.Size = sp.sz
				if name == "ScreenBody" then
					p.CFrame = CFrame.new(sp.pos) * CFrame.Angles(0, math.rad(180), 0)
				else
					p.CFrame = CFrame.new(sp.pos)
				end
				p.Material = sp.mat
				p.Color = sp.col
			end
		end
	end

	-- 2. Refit QueueZone cleanly onto CentralPlaza (plazaTopY = 37.22) with zero corner overlaps and matte SmoothPlastic accents
	if queueZone then
		local qzCenterZ = 2.00
		local baseY = plazaTopY + 0.02 -- 37.24
		for _, d in ipairs(queueZone:GetChildren()) do
			if d:IsA("BasePart") then
				local sx = (d.Position.X >= 0) and 1 or -1
				local sz = (d.Position.Z >= qzCenterZ) and 1 or -1
				if d.Name == "QueueFloor" then
					d.Size = Vector3.new(13.00, 0.20, 13.00)
					d.CFrame = CFrame.new(0, baseY + 0.10, qzCenterZ) * CFrame.Angles(0, math.rad(-90), 0)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = Color3.fromRGB(26, 62, 44)
					d.Transparency = 0.08
				elseif d.Name == "CornerPost" then
					d.Size = Vector3.new(0.76, 3.20, 0.76)
					d.CFrame = CFrame.new(sx * 7.00, baseY + 1.60, qzCenterZ + sz * 7.00)
					d.Material = Enum.Material.Metal
					d.Color = Color3.fromRGB(44, 50, 62)
				elseif d.Name == "CornerBeacon" then
					d.Size = Vector3.new(0.86, 0.56, 0.86)
					d.CFrame = CFrame.new(sx * 7.00, baseY + 3.50, qzCenterZ + sz * 7.00)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
				elseif d.Name == "ZoneRimN" then
					d.Size = Vector3.new(13.16, 0.32, 0.44)
					d.CFrame = CFrame.new(0, baseY + 0.16, qzCenterZ - 7.00)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
				elseif d.Name == "ZoneRimS" then
					d.Size = Vector3.new(13.16, 0.32, 0.44)
					d.CFrame = CFrame.new(0, baseY + 0.16, qzCenterZ + 7.00)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
				elseif d.Name == "ZoneRimW" then
					d.Size = Vector3.new(0.44, 0.32, 13.16)
					d.CFrame = CFrame.new(-7.00, baseY + 0.16, qzCenterZ)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
				elseif d.Name == "ZoneRimE" then
					d.Size = Vector3.new(0.44, 0.32, 13.16)
					d.CFrame = CFrame.new( 7.00, baseY + 0.16, qzCenterZ)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
				elseif d.Name == "ZoneWallN" then
					d.Size = Vector3.new(13.16, 2.84, 0.10)
					d.CFrame = CFrame.new(0, baseY + 1.76, qzCenterZ - 7.00)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
					d.Transparency = 0.88
				elseif d.Name == "ZoneWallS" then
					d.Size = Vector3.new(13.16, 2.84, 0.10)
					d.CFrame = CFrame.new(0, baseY + 1.76, qzCenterZ + 7.00)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
					d.Transparency = 0.88
				elseif d.Name == "ZoneWallW" then
					d.Size = Vector3.new(0.10, 2.84, 13.16)
					d.CFrame = CFrame.new(-7.00, baseY + 1.76, qzCenterZ)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
					d.Transparency = 0.88
				elseif d.Name == "ZoneWallE" then
					d.Size = Vector3.new(0.10, 2.84, 13.16)
					d.CFrame = CFrame.new( 7.00, baseY + 1.76, qzCenterZ)
					d.Material = Enum.Material.SmoothPlastic
					d.Color = COL.Emerald
					d.Transparency = 0.88
				end
			end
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

	-- Preserve tested QueueBoard & QueueZone models while refitting their geometry & materials cleanly!
	local queueBoard = lobby:FindFirstChild("QueueBoard")
	local queueZone = lobby:FindFirstChild("QueueZone")

	for _, child in ipairs(lobby:GetChildren()) do
		if child ~= queueBoard and child ~= queueZone then
			child:Destroy()
		end
	end

	local Y0 = 37.00       -- Top lawn surface elevation
	local Y_GROUND = 37.02 -- Base elevation for props resting on lawn (0.02 gap prevents lawn coplanar Z-fights)
	local Y_PLAZA  = 37.22 -- Top elevation of CourtyardPaths slabs

	refitQueueModels(
		(queueBoard and queueBoard:IsA("Model")) and queueBoard or nil,
		(queueZone and queueZone:IsA("Model")) and queueZone or nil,
		Y_PLAZA
	)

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

	-- Strictly disjoint X/Z Sandstone slabs separated by clean 0.04 expansion joints
	addSlabX("CentralPlaza", -14.00,  14.00, -12.00,  16.00)
	addSlabX("NorthPath",    -10.00,  10.00, -25.00, -12.04)
	addSlabX("SouthNeck",     -5.50,   5.50,  16.04,  22.96)
	addSlabX("SpawnTerrace",  -8.50,   8.50,  23.00,  35.00)
	addSlabX("WestPath",     -29.50, -14.04, -13.00,  17.00)
	addSlabX("EastPath",      14.04,  23.16,  -6.50,  10.50)

	-- Strictly disjoint outer Cobblestone curbs framing the walkways
	addCurbX("NorthCurbW",   -11.00, -10.04, -25.00, -13.00)
	addCurbX("NorthCurbE",    10.04,  11.00, -25.00, -13.00)
	addCurbX("NorthCurbEnd", -11.00,  11.00, -26.00, -25.04)

	addCurbX("WestCurbN",    -30.50, -14.04, -14.00, -13.04)
	addCurbX("WestCurbS",    -30.50, -14.04,  17.04,  18.00)
	addCurbX("WestCurbW",    -30.50, -29.54, -13.00,  17.00)

	addCurbX("EastCurbN",     14.04,  23.16,  -7.50,  -6.54)
	addCurbX("EastCurbS",     14.04,  23.16,  10.54,  11.50)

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
	-- 3. NORTH GRAND PORTAL ARCHWAY FRAMING QUEUEBOARD (30-STUD SPAN)
	-- ============================================================
	local arch = Instance.new("Model")
	arch.Name = "GrandPortalArch"
	arch.Parent = lobby

	for _, side in ipairs({-1, 1}) do
		local px = side * 15.0
		local pz = -23.0
		mkPart(arch, "PillarBase",  Vector3.new(5.4, 2.36, 5.4),  CFrame.new(px, Y_GROUND + 1.18, pz),  COL.MossyTint,  Enum.Material.Brick, true)
		mkPart(arch, "PillarShaft", Vector3.new(4.2, 15.96, 4.2), CFrame.new(px, Y_GROUND + 10.36, pz), COL.StoneBrick, Enum.Material.Cobblestone, true)
		mkPart(arch, "PillarCap",   Vector3.new(5.4, 1.76, 5.4),  CFrame.new(px, Y_GROUND + 19.24, pz), COL.StoneDark,  Enum.Material.Cobblestone, true)

		-- Disjoint Hanging Medieval Role Banner on each Grand Pillar
		local banCol = (side < 0) and COL.Redstone or COL.Emerald
		mkPart(arch, "BannerRod",   Vector3.new(2.8, 0.34, 0.34), CFrame.new(px, Y_GROUND + 14.30, pz + 2.32), COL.OakPlank, Enum.Material.WoodPlanks, false)
		mkPart(arch, "BannerCloth", Vector3.new(2.2, 6.20, 0.16), CFrame.new(px, Y_GROUND + 11.00, pz + 2.32), banCol, Enum.Material.SmoothPlastic, false)
		mkPart(arch, "BannerTrim",  Vector3.new(1.3, 1.30, 0.08), CFrame.new(px, Y_GROUND + 11.40, pz + 2.47), COL.Gold, Enum.Material.SmoothPlastic, false)
	end

	mkPart(arch, "ArchBeam", Vector3.new(36.0, 2.16, 4.6), CFrame.new(0, Y_GROUND + 21.22, -23.0), COL.SprucePlk, Enum.Material.WoodPlanks, true)
	local archSign = mkPart(arch, "ArchBanner", Vector3.new(33.0, 4.96, 2.6), CFrame.new(0, Y_GROUND + 24.80, -23.0), COL.Obsidian, Enum.Material.SmoothPlastic, true)
	makeSurfacePlaque(archSign, Enum.NormalId.Back,  "EXPOSED!  ADMIN VS. CHEATER", "MINE ORES  |  SPOT X-RAYERS  |  VOTE IN COURT", COL.Gold, 960, 150)
	makeSurfacePlaque(archSign, Enum.NormalId.Front, "EXPOSED!  ADMIN VS. CHEATER", "MINE ORES  |  SPOT X-RAYERS  |  VOTE IN COURT", COL.Gold, 960, 150)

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

	-- 4 Symmetrical Role Preference Walk-On Pads seated cleanly ABOVE WestPath (Workspace.Lobby.RolePads.<ID>)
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
		mkPart(pavilion, "PadFrame_" .. ps.Id, Vector3.new(6.6, 0.20, 6.0), CFrame.new(-22.0, Y_PLAZA + 0.12, ps.Z), COL.StoneDark, Enum.Material.Cobblestone, true)
		local pad = mkPart(rolePadsFolder, ps.Id, Vector3.new(5.8, 0.22, 5.4), CFrame.new(-22.0, Y_PLAZA + 0.35, ps.Z), COL.Obsidian, Enum.Material.SmoothPlastic, true)
		pad:SetAttribute("RolePref", ps.Id)
		makeSurfacePlaque(pad, Enum.NormalId.Top, ps.Title, nil, ps.Col, 260, 230)
	end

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
	makeSurfacePlaque(shopSign, Enum.NormalId.Front, "TRAILS & HAMMER SHOP", "[E] Cosmetic Auras & Ban Hammers", COL.Gold, 620, 150)
	makeSurfacePlaque(shopSign, Enum.NormalId.Back,  "TRAILS & HAMMER SHOP", "[E] Cosmetic Auras & Ban Hammers", COL.Gold, 620, 150)

	-- Disjoint Counter Display Props (SmoothPlastic gems & hammer so they don't emit harsh Neon bloom)
	mkPart(shop, "AnvilBase", Vector3.new(1.8, 0.46, 1.2), shopCF * CFrame.new(-3.6, 4.17, -2.5), COL.Deepslate, Enum.Material.Basalt, false)
	mkPart(shop, "AnvilTop",  Vector3.new(2.2, 0.64, 1.3), shopCF * CFrame.new(-3.6, 4.74, -2.5), COL.Deepslate, Enum.Material.Basalt, false)
	local hammerCF = shopCF * CFrame.new(-2.95, 5.95, -2.5) * CFrame.Angles(0, 0, math.rad(-32))
	mkPart(shop, "DispHammerHandle", Vector3.new(0.26, 1.70, 0.26), hammerCF, COL.OakPlank, Enum.Material.WoodPlanks, false)
	mkPart(shop, "DispHammerHead",   Vector3.new(1.40, 0.88, 0.88), hammerCF * CFrame.new(0, 1.31, 0), COL.Redstone, Enum.Material.SmoothPlastic, false)
	mkPart(shop, "DispCyanGem",      Vector3.new(0.92, 1.22, 0.92), shopCF * CFrame.new(2.2, 4.56, -2.5) * CFrame.Angles(0, math.rad(35), 0), COL.Diamond, Enum.Material.SmoothPlastic, false)
	mkPart(shop, "DispGoldGem",      Vector3.new(0.82, 1.04, 0.82), shopCF * CFrame.new(3.9, 4.48, -2.5) * CFrame.Angles(0, math.rad(15), 0), COL.Gold, Enum.Material.SmoothPlastic, false)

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
	shopPrompt.ObjectText = "COSMETIC SHOP"
	shopPrompt.ActionText = "Browse Trails & Hammers"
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
	spawnVillageLanternPost(decor, Vector3.new(-16.2, Y_GROUND, -15.6), Vector3.new( 1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new( 16.2, Y_GROUND, -15.6), Vector3.new(-1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new(-16.2, Y_GROUND,  19.6), Vector3.new( 1, 0, 0))
	spawnVillageLanternPost(decor, Vector3.new( 16.2, Y_GROUND,  19.6), Vector3.new(-1, 0, 0))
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
	spawnPlanterBox(gardens, Vector3.new(-21.5, Y_GROUND, -17.5), 5.2, 3.0, 1)
	spawnPlanterBox(gardens, Vector3.new( 21.5, Y_GROUND, -17.5), 5.2, 3.0, 7)
	spawnPlanterBox(gardens, Vector3.new(-13.5, Y_GROUND,  27.5), 3.2, 6.0, 13)
	spawnPlanterBox(gardens, Vector3.new( 13.5, Y_GROUND,  27.5), 3.2, 6.0, 19)

	-- Low Leafy Bush Hedges cleanly placed on open lawn
	local bushSpots = {
		Vector3.new(-27.0, Y_GROUND + 1.25, -16.5),
		Vector3.new( 24.0, Y_GROUND + 1.25, -10.5),
		Vector3.new(-20.5, Y_GROUND + 1.25,  19.8),
		Vector3.new( 20.5, Y_GROUND + 1.25,  20.5),
		Vector3.new(-36.5, Y_GROUND + 1.25,  20.5),
		Vector3.new( 26.5, Y_GROUND + 1.25,  24.0),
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

function ToonyVisualsService.ApplyAll()
	ToonyVisualsService.InstallMaterials()
	ToonyVisualsService.InstallOreTemplates()
	ToonyVisualsService.RebuildLobby()
end

function ToonyVisualsService.EnsureInstalled()
	ToonyVisualsService.InstallMaterials()
	ToonyVisualsService.InstallOreTemplates()
	ToonyVisualsService.PurgeStaleSafetyBarriers()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby or lobby:GetAttribute("ToonyVillageVersion") ~= LOBBY_VERSION then
		ToonyVisualsService.RebuildLobby()
	end
end

return ToonyVisualsService
