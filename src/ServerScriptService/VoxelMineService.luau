-- True Procedural Multi-Tier Mineshaft & 3D Perlin Cavern Voxel Engine
-- Every round generates a unique seed: Vertical Timber Pit Shaft, Recursive Branching Mineshafts,
-- Sloped Ramps, Wooden Trestle Bridges over 3D Perlin Worm Caves, Rails, Voxel Minecarts,
-- Diagonal-Braced Timber Arches, Stalactites, Bioluminescent Vines, Crystal Geodes & Magma Rifts!

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))

local VoxelMineService = {}

local GX = GameConfig.GRID_X
local GY = GameConfig.GRID_Y
local GZ = GameConfig.GRID_Z
local BS = GameConfig.BLOCK_SIZE

local grid: {{{string}}} = {}
local hpGrid: {[string]: number} = {}
local partMap: {[string]: Part} = {}
local baitOres: {[string]: {gx: number, gy: number, gz: number, worldPos: Vector3, veinId: number}} = {}
local baitVeins: {[number]: {id: number, cells: {[string]: {gx: number, gy: number, gz: number, worldPos: Vector3}}}} = {}
local nextVeinId = 0
local spawnPoints: {Vector3} = {}
local startZoneSpawns: {Vector3} = {}
local shredderPos: Vector3 = Vector3.new(0, -64, 0)
local shredderPrompt: ProximityPrompt? = nil
local shredderLight: PointLight? = nil
local traderPos: Vector3 = Vector3.new(-10, -64, -10)
local traderPrompt: ProximityPrompt? = nil
local adminSpawnPos: Vector3 = Vector3.new(0, -64, 0)

local mineFolder: Folder = Workspace:WaitForChild("VoxelMine")
local oreTemplates: Folder? = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("OreTemplates")

local NEIGHBORS = {
	{1, 0, 0}, {-1, 0, 0},
	{0, 1, 0}, {0, -1, 0},
	{0, 0, 1}, {0, 0, -1},
}

local CARDINALS = {
	{1, 0}, {-1, 0}, {0, 1}, {0, -1},
}

local function cellKey(x: number, y: number, z: number): string
	return string.format("%d_%d_%d", x, y, z)
end

local function inBounds(x: number, y: number, z: number): boolean
	return x >= 1 and x <= GX and y >= 1 and y <= GY and z >= 1 and z <= GZ
end

local function isInner(x: number, y: number, z: number): boolean
	return x >= 2 and x <= GX - 1 and y >= 2 and y <= GY - 1 and z >= 2 and z <= GZ - 1
end

local function isSolid(x: number, y: number, z: number): boolean
	if not inBounds(x, y, z) then return true end
	return grid[x][y][z] ~= "Air"
end

local function isExposedToAir(x: number, y: number, z: number): boolean
	if not isSolid(x, y, z) then return false end
	for _, n in ipairs(NEIGHBORS) do
		local nx, ny, nz = x + n[1], y + n[2], z + n[3]
		if inBounds(nx, ny, nz) and grid[nx][ny][nz] == "Air" then
			return true
		end
	end
	return false
end

local function computeAirMask(x: number, y: number, z: number): number
	local mask = 0
	if inBounds(x + 1, y, z) and grid[x + 1][y][z] == "Air" then mask += 1 end
	if inBounds(x - 1, y, z) and grid[x - 1][y][z] == "Air" then mask += 2 end
	if inBounds(x, y + 1, z) and grid[x][y + 1][z] == "Air" then mask += 4 end
	if inBounds(x, y - 1, z) and grid[x][y - 1][z] == "Air" then mask += 8 end
	if inBounds(x, y, z + 1) and grid[x][y][z + 1] == "Air" then mask += 16 end
	if inBounds(x, y, z - 1) and grid[x][y][z - 1] == "Air" then mask += 32 end
	return mask
end

local function spawnBlockPart(x: number, y: number, z: number)
	local k = cellKey(x, y, z)
	if partMap[k] and partMap[k].Parent then return end

	local bType = grid[x][y][z]
	if bType == "Air" then return end
	local def = GameConfig.BLOCKS[bType]
	if not def then return end

	local displayType = def.DisplayAs or bType
	local worldPos = GameConfig.GridToWorld(x, y, z)

	local p: Part
	local template = oreTemplates and oreTemplates:FindFirstChild(displayType)
	if template and template:IsA("Part") then
		p = template:Clone()
		local rotSteps = (x * 7 + y * 13 + z * 19) % 4
		local baseCF = CFrame.new(worldPos) * CFrame.Angles(0, math.rad(rotSteps * 90), 0)
		p.CFrame = baseCF
		for _, child in p:GetChildren() do
			if child:IsA("BasePart") then
				child.CFrame = baseCF * child.CFrame
			end
		end
	else
		p = Instance.new("Part")
		p.Anchored = true
		p.Size = Vector3.new(BS, BS, BS)
		p.Position = worldPos
		p.Material = def.Material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth

		local h = ((x * 37 + y * 17 + z * 53) % 17) - 8
		local baseCol = def.Color
		if bType == "Stone" or bType == "Deepslate" or bType == "MossStone" then
			p.Color = Color3.fromRGB(
				math.clamp(math.floor(baseCol.R * 255) + h, 22, 225),
				math.clamp(math.floor(baseCol.G * 255) + h, 22, 225),
				math.clamp(math.floor(baseCol.B * 255) + h, 22, 225)
			)
		elseif bType == "MagmaRock" then
			p.Color = baseCol
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 95, 25)
			pl.Brightness = 0.65
			pl.Range = 12
			pl.Parent = p
		else
			p.Color = baseCol
		end
	end

	p.Name = "Block_" .. k
	p:SetAttribute("GX", x)
	p:SetAttribute("GY", y)
	p:SetAttribute("GZ", z)
	p:SetAttribute("BlockType", displayType)
	p:SetAttribute("MaxHP", def.Hardness)
	p:SetAttribute("HP", hpGrid[k] or def.Hardness)
	p:SetAttribute("AirMask", computeAirMask(x, y, z))

	p.Parent = mineFolder
	partMap[k] = p
end

-- ============================================================
-- MINECRAFT WORLD-SPACE PIXEL SIGN & CLEAN LIGHTING HELPERS
-- ============================================================
local function makeDecor(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, canCollide: boolean?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = (canCollide == true)
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Invisible zero-geometry cave light node (never creates unbreakable props or floating brackets when surrounding rock is mined!)
local lightAnchorPart: Part? = nil
local function spawnCavePointLight(parent: Instance, pos: Vector3, color: Color3?, brightness: number?, range: number?)
	if not lightAnchorPart or not lightAnchorPart.Parent then
		local lp = Instance.new("Part")
		lp.Name = "CaveLightHost"
		lp.Anchored = true
		lp.CanCollide = false
		lp.CanQuery = false
		lp.CanTouch = false
		lp.CastShadow = false
		lp.Transparency = 1
		lp.Size = Vector3.new(1, 1, 1)
		lp.CFrame = CFrame.new(0, 0, 0)
		lp.Parent = parent
		lightAnchorPart = lp
	end
	local att = Instance.new("Attachment")
	att.WorldPosition = pos
	att.Parent = lightAnchorPart

	local pl = Instance.new("PointLight")
	pl.Color = color or Color3.fromRGB(242, 235, 222)
	pl.Brightness = brightness or 0.60
	pl.Range = range or 26
	pl.Shadows = false
	pl.Parent = att
	return pl
end

local WORLD_PIXEL_SPRITES: {[string]: {rows: {string}, pal: {[string]: Color3}}} = {
	EMERALD = {
		rows = {
			"...GG...",
			"..GLLG..",
			".GLWWLG.",
			"GLWEEELG",
			"GLEEEEGG",
			".GEEEEG.",
			"..GEEG..",
			"...GG...",
		},
		pal = {
			G = Color3.fromRGB(16, 112, 54),
			E = Color3.fromRGB(46, 224, 114),
			L = Color3.fromRGB(122, 255, 168),
			W = Color3.fromRGB(232, 255, 240),
		},
	},
	COIN = {
		rows = {
			"..YYYY..",
			".YWWWWY.",
			"YWYYYYGY",
			"YWYGGYGY",
			"YWYGGYGY",
			"YYYYYYGY",
			".YGGGGY.",
			"..GGGG..",
		},
		pal = {
			Y = Color3.fromRGB(255, 212, 48),
			W = Color3.fromRGB(255, 248, 178),
			G = Color3.fromRGB(194, 126, 18),
		},
	},
	DIAMOND = {
		rows = {
			"..CCCC..",
			".CWWWWC.",
			"CWCCCCDC",
			"CWCCCCDC",
			".CCCCCC.",
			"..CDDC..",
			"...DD...",
			"........",
		},
		pal = {
			C = Color3.fromRGB(56, 234, 255),
			W = Color3.fromRGB(218, 252, 255),
			D = Color3.fromRGB(20, 142, 184),
		},
	},
}

local function drawWorldPixelSprite(parent: Instance, spriteName: string, size: UDim2, pos: UDim2)
	local def = WORLD_PIXEL_SPRITES[spriteName]
	if not def then return end
	local holder = Instance.new("Frame")
	holder.Name = "PixelIcon"
	holder.Size = size
	holder.Position = pos
	holder.BackgroundTransparency = 1
	holder.ZIndex = 5
	holder.Parent = parent

	for rIdx, rowStr in ipairs(def.rows) do
		local colIdx = 1
		while colIdx <= 8 do
			local ch = string.sub(rowStr, colIdx, colIdx)
			if ch ~= "." and def.pal[ch] then
				local runEnd = colIdx
				while runEnd < 8 and string.sub(rowStr, runEnd + 1, runEnd + 1) == ch do
					runEnd += 1
				end
				local px = Instance.new("Frame")
				px.BorderSizePixel = 0
				px.Position = UDim2.fromScale((colIdx - 1) / 8, (rIdx - 1) / 8)
				px.Size = UDim2.fromScale((runEnd - colIdx + 1) / 8, 1 / 8)
				px.BackgroundColor3 = def.pal[ch]
				px.ZIndex = 6
				px.Parent = holder
				colIdx = runEnd + 1
			else
				colIdx += 1
			end
		end
	end
end

local function buildMinecraftWorldSign(anchor: BasePart, guiName: string, widthPx: number, heightPx: number, maxDist: number, rimColor: Color3, spriteName: string, titleText: string, subText: string)
	local bb = Instance.new("BillboardGui")
	bb.Name = guiName
	bb.Adornee = anchor
	bb.Size = UDim2.fromOffset(widthPx, heightPx)
	bb.MaxDistance = maxDist
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.Parent = anchor

	local bg = Instance.new("Frame")
	bg.Name = "TooltipPlaque"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
	bg.BackgroundTransparency = 0.06
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local outerSt = Instance.new("UIStroke")
	outerSt.Color = Color3.fromRGB(8, 8, 12)
	outerSt.Thickness = 2
	outerSt.LineJoinMode = Enum.LineJoinMode.Miter
	outerSt.Parent = bg

	local innerRim = Instance.new("Frame")
	innerRim.Name = "InnerPixelRim"
	innerRim.Size = UDim2.new(1, -6, 1, -6)
	innerRim.Position = UDim2.new(0, 3, 0, 3)
	innerRim.BackgroundTransparency = 1
	innerRim.BorderSizePixel = 0
	innerRim.ZIndex = 3
	innerRim.Parent = bg

	local innerSt = Instance.new("UIStroke")
	innerSt.Color = rimColor
	innerSt.Thickness = 2
	innerSt.LineJoinMode = Enum.LineJoinMode.Miter
	innerSt.Parent = innerRim

	drawWorldPixelSprite(bg, spriteName, UDim2.fromOffset(22, 22), UDim2.new(0, 11, 0, 9))

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -46, 0, 22)
	title.Position = UDim2.new(0, 38, 0, 8)
	title.BackgroundTransparency = 1
	title.Text = titleText
	title.TextColor3 = rimColor
	title.TextStrokeColor3 = Color3.fromRGB(8, 8, 12)
	title.TextStrokeTransparency = 0.08
	title.Font = Enum.Font.Arcade
	title.TextScaled = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 5
	title.Parent = bg
	local tc1 = Instance.new("UITextSizeConstraint")
	tc1.MaxTextSize = 18
	tc1.MinTextSize = 10
	tc1.Parent = title

	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.Size = UDim2.new(1, -22, 0, 18)
	sub.Position = UDim2.new(0, 11, 1, -24)
	sub.BackgroundTransparency = 1
	sub.Text = subText
	sub.TextColor3 = Color3.fromRGB(228, 232, 244)
	sub.TextStrokeColor3 = Color3.fromRGB(8, 8, 12)
	sub.TextStrokeTransparency = 0.12
	sub.Font = Enum.Font.Code
	sub.TextScaled = true
	sub.TextXAlignment = Enum.TextXAlignment.Center
	sub.ZIndex = 5
	sub.Parent = bg
	local tc2 = Instance.new("UITextSizeConstraint")
	tc2.MaxTextSize = 14
	tc2.MinTextSize = 9
	tc2.Parent = sub

	return bb
end

local function hasAirWithinRadius1(x: number, y: number, z: number): boolean
	for dx = -1, 1 do
		for dy = -1, 1 do
			for dz = -1, 1 do
				local nx, ny, nz = x + dx, y + dy, z + dz
				if inBounds(nx, ny, nz) and grid[nx][ny][nz] == "Air" then
					return true
				end
			end
		end
	end
	return false
end

local function spawnDebrisBurst(worldPos: Vector3, color: Color3, isRare: boolean)
	local count = isRare and 6 or 4
	for _ = 1, count do
		local chip = Instance.new("Part")
		chip.Size = Vector3.new(0.65, 0.65, 0.65)
		chip.Color = color
		chip.Material = isRare and Enum.Material.Neon or Enum.Material.Slate
		chip.CanCollide = false
		chip.Position = worldPos + Vector3.new(math.random(-12, 12) / 10, math.random(-8, 12) / 10, math.random(-12, 12) / 10)
		chip.AssemblyLinearVelocity = Vector3.new(math.random(-14, 14), math.random(8, 18), math.random(-14, 14))
		chip.Parent = Workspace
		Debris:AddItem(chip, 0.45)
	end
end

local function placeOreVein(rng: Random, oreType: string, cx: number, cy: number, cz: number, veinSize: number, allowFn: ((number, number, number) -> boolean)?)
	local x, y, z = cx, cy, cz
	local placed = 0
	for _ = 1, veinSize * 2 do
		if placed >= veinSize then break end
		if isInner(x, y, z) and (not allowFn or allowFn(x, y, z)) then
			local cur = grid[x][y][z]
			if cur == "Stone" or cur == "Deepslate" or cur == "MossStone" then
				grid[x][y][z] = oreType
				placed += 1
			end
		end
		local dir = NEIGHBORS[rng:NextInteger(1, #NEIGHBORS)]
		x = math.clamp(x + dir[1], 2, GX - 1)
		y = math.clamp(y + dir[2], 2, GY - 1)
		z = math.clamp(z + dir[3], 2, GZ - 1)
	end
end

-- ============================================================
-- MAIN PROCEDURAL MINE GENERATOR (100% Unique Seed Every Round!)
-- ============================================================
function VoxelMineService.GenerateMine()
	mineFolder:ClearAllChildren()
	table.clear(hpGrid)
	table.clear(partMap)
	table.clear(baitOres)
	table.clear(baitVeins)
	table.clear(spawnPoints)
	table.clear(startZoneSpawns)
	shredderPrompt = nil
	shredderLight = nil
	traderPrompt = nil
	lightAnchorPart = nil
	nextVeinId = 0
	grid = {}

	local rng = Random.new()
	local seed = rng:NextNumber(10, 9999)

	-- 1. Fill 62x36x62 Geological Strata + 3D Noise Biome Zones
	for x = 1, GX do
		grid[x] = {}
		for y = 1, GY do
			grid[x][y] = {}
			for z = 1, GZ do
				if x == 1 or x == GX or y == 1 or y == GY or z == 1 or z == GZ then
					grid[x][y][z] = "Bedrock"
				else
					local deepWave = 13 + math.floor(math.noise(x * 0.08, z * 0.08, seed) * 2.8)
					local biomeN = math.noise(x * 0.075, y * 0.075, z * 0.075 + seed * 1.37)
					if y >= 15 and biomeN > 0.38 then
						grid[x][y][z] = "MossStone"
					elseif y <= 8 and biomeN < -0.42 then
						grid[x][y][z] = "MagmaRock"
					elseif y <= deepWave then
						grid[x][y][z] = "Deepslate"
					else
						grid[x][y][z] = "Stone"
					end
				end
			end
		end
	end

	-- 2. STAGE A: Carve ALL 3D Perlin Worm Caves & Subterranean Grottoes FIRST (before placing ores so rare Diamonds stay buried!)
	local grottoCenters: {{x: number, y: number, z: number, kind: string}} = {}

	local function carveEllipsoid(cx: number, cy: number, cz: number, rx: number, ry: number, rz: number, noisy: boolean)
		local x0, x1 = math.max(3, math.floor(cx - rx - 1)), math.min(GX - 2, math.ceil(cx + rx + 1))
		local y0, y1 = math.max(3, math.floor(cy - ry - 1)), math.min(GY - 3, math.ceil(cy + ry + 1))
		local z0, z1 = math.max(3, math.floor(cz - rz - 1)), math.min(GZ - 2, math.ceil(cz + rz + 1))
		for x = x0, x1 do
			for y = y0, y1 do
				for z = z0, z1 do
					local dx = (x - cx) / rx
					local dy = (y - cy) / ry
					local dz = (z - cz) / rz
					local d2 = dx * dx + dy * dy + dz * dz
					local thresh = noisy and (1.0 + math.noise(x * 0.20, y * 0.20, z * 0.20 + seed) * 0.38) or 1.0
					if d2 <= thresh then
						grid[x][y][z] = "Air"
					end
				end
			end
		end
	end

	-- 6 Expansive 3D Perlin Worm Caves winding across the 62x36x62 underground
	for w = 1, 6 do
		local wx = rng:NextNumber(8, GX - 7)
		local wy = rng:NextNumber(5, GY - 7)
		local wz = rng:NextNumber(8, GZ - 7)
		local yaw = rng:NextNumber(0, math.pi * 2)
		local steps = rng:NextInteger(26, 38)
		for s = 1, steps do
			local nYaw = math.noise(s * 0.13, w * 9.1, seed) * 1.15
			local nPitch = math.noise(w * 5.7, s * 0.15, seed + 41) * 0.55
			yaw += nYaw * 0.35
			local rad = 2.2 + math.abs(math.noise(s * 0.18, w * 3.3, seed + 99)) * 1.45
			carveEllipsoid(wx, wy, wz, rad, math.max(2.0, rad * 0.88), rad, true)
			wx = math.clamp(wx + math.cos(yaw) * 1.75, 5, GX - 4)
			wz = math.clamp(wz + math.sin(yaw) * 1.75, 5, GZ - 4)
			wy = math.clamp(wy + math.sin(nPitch) * 1.15, 4, GY - 5)
		end
	end

	-- 4 Organic Noise-Sculpted Grotto Chambers across the 4 distant quadrants!
	local quadrants = {{13, 13}, {GX - 12, 13}, {13, GZ - 12}, {GX - 12, GZ - 12}}
	for i = #quadrants, 2, -1 do
		local j = rng:NextInteger(1, i)
		quadrants[i], quadrants[j] = quadrants[j], quadrants[i]
	end
	local grottoDefs = {
		{kind = "CRYSTAL", yMin = 5,  yMax = 10, rx = 6.0, ry = 3.8},
		{kind = "LUSH",    yMin = 17, yMax = 24, rx = 5.8, ry = 3.8},
		{kind = "MAGMA",   yMin = 4,  yMax = 9,  rx = 6.2, ry = 3.6},
		{kind = "CAVERN",  yMin = 11, yMax = 17, rx = 5.8, ry = 3.6},
	}
	for i, gd in ipairs(grottoDefs) do
		local q = quadrants[i]
		local gx = math.clamp(q[1] + rng:NextInteger(-4, 4), 9, GX - 8)
		local gz = math.clamp(q[2] + rng:NextInteger(-4, 4), 9, GZ - 8)
		local gy = rng:NextInteger(gd.yMin, gd.yMax)
		carveEllipsoid(gx, gy, gz, gd.rx, gd.ry, gd.rx, true)
		table.insert(grottoCenters, {x = gx, y = gy, z = gz, kind = gd.kind})
	end

	-- 3. STAGE B: Bigger 10x10x5 Central Starting Chamber + 3x3 Deep Vertical Pit Shaft + Grand Branching Mineshaft Network!
	local hubX = math.floor(GX / 2) -- 31 (exact center of 62x62 mine)
	local hubZ = math.floor(GZ / 2) -- 31
	local TIERS = {28, 18, 6}
	local startY = TIERS[2] -- 18 (vertical center tier)
	local hubMinX, hubMaxX = hubX - 4, hubX + 5 -- 10x10 blocks (27..36) -> exact 2x2 center at (31..32, 31..32)!
	local hubMinZ, hubMaxZ = hubZ - 4, hubZ + 5
	local shaftMinX, shaftMinZ = hubMaxX - 2, hubMaxZ - 2 -- 3x3 vertical pit shaft (34..36, 34..36 = 12x12 studs!)

	-- Carve Upper (y=28..31) & Deep (y=6..9) 7x7 landing chambers around the 3x3 vertical shaft
	for x = hubX - 1, hubMaxX do
		for z = hubZ - 1, hubMaxZ do
			for y = TIERS[3], TIERS[3] + 3 do
				grid[x][y][z] = "Air"
			end
			for y = TIERS[1], TIERS[1] + 3 do
				grid[x][y][z] = "Air"
			end
			grid[x][TIERS[3] - 1][z] = "WoodPlank"
			if not (x >= shaftMinX and z >= shaftMinZ) then
				grid[x][TIERS[1] - 1][z] = "WoodPlank"
			end
		end
	end

	-- Carve spacious 3x3 Vertical Deep Pit Shaft connecting all 3 tiers (y = 6..31)
	for x = shaftMinX, hubMaxX do
		for z = shaftMinZ, hubMaxZ do
			for y = TIERS[3], TIERS[1] + 3 do
				grid[x][y][z] = "Air"
			end
		end
	end

	-- Carve Central 10x10x5 Starting Zone Chamber (y = 18..22)
	for x = hubMinX, hubMaxX do
		for z = hubMinZ, hubMaxZ do
			for y = startY, startY + 4 do
				grid[x][y][z] = "Air"
			end
			if not (x >= shaftMinX and z >= shaftMinZ) then
				grid[x][startY - 1][z] = "Bedrock"
			end
		end
	end

	-- Compute exact 2x2 Shredder center & Starting Zone spawns around the spacious 10x10 chamber
	local cA = GameConfig.GridToWorld(hubX, startY, hubZ)
	local cB = GameConfig.GridToWorld(hubX + 1, startY, hubZ + 1)
	local hubFloorY = cA.Y - BS * 0.5
	local hubFloorTopY = hubFloorY + 0.20
	local sx, sz = (cA.X + cB.X) * 0.5, (cA.Z + cB.Z) * 0.5
	shredderPos = Vector3.new(sx, hubFloorTopY + 2.3, sz)

	-- Build PERSISTENT L-Shaped Monolithic Starting Platform (exact 10x10 chamber minus 3x3 SE vertical shaft!)
	local startPlatform = Instance.new("Model")
	startPlatform.Name = "StartZonePlatform"
	startPlatform.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local function makePlatformPart(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, canCollide: boolean)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = canCollide
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = startPlatform
		return p
	end

	local slabThick = 4.2
	local slabCenterY = hubFloorTopY - slabThick * 0.5
	local deckCol = Color3.fromRGB(64, 70, 82)
	local mainSlab = makePlatformPart("StartZoneSlabMain", Vector3.new(10 * BS + 0.4, slabThick, 7 * BS + 0.4),
		CFrame.new(sx, slabCenterY, sz - 1.5 * BS), deckCol, Enum.Material.Concrete, true)
	makePlatformPart("StartZoneSlabSide", Vector3.new(7 * BS + 0.4, slabThick, 3 * BS + 0.4),
		CFrame.new(sx - 1.5 * BS, slabCenterY, sz + 3.5 * BS), deckCol, Enum.Material.Concrete, true)

	local shaftBottomY = GameConfig.GridToWorld(hubMaxX, TIERS[3], hubMaxZ).Y - BS * 0.5
	makePlatformPart("LadderShaftCatchFloor", Vector3.new(3 * BS + 1.0, 4.0, 3 * BS + 1.0),
		CFrame.new(sx + 3.5 * BS, shaftBottomY - 2.0, sz + 3.5 * BS), Color3.fromRGB(86, 62, 42), Enum.Material.WoodPlanks, true)

	startPlatform.PrimaryPart = mainSlab
	startPlatform.Parent = mineFolder

	local spawnY = hubFloorTopY + 3.8
	local ringCells = {
		{hubMinX + 3, hubMinZ + 1},
		{hubMaxX - 1, hubMinZ + 1},
		{hubMinX + 1, hubMaxZ - 1},
		{hubX,        hubMinZ + 1},
		{hubX + 1,    hubMaxZ - 3},
		{hubMinX + 1, hubZ},
		{hubMaxX - 3, hubZ},
		{hubX + 1,    hubMinZ + 1},
		{hubX - 1,    hubMaxZ - 1},
		{hubMinX + 1, hubZ + 1},
	}
	for _, rc in ipairs(ringCells) do
		local wp = GameConfig.GridToWorld(rc[1], startY, rc[2])
		table.insert(startZoneSpawns, Vector3.new(wp.X, spawnY, wp.Z))
	end
	local adminWp = GameConfig.GridToWorld(hubMinX + 1, startY, hubZ + 1)
	adminSpawnPos = Vector3.new(adminWp.X, spawnY, adminWp.Z)

	-- Carve grand branching mineshaft network (3-block wide main trunks + 2-block wide side branches!)
	local corridorCount = 0
	local MAX_SEGMENTS = 82

	local function carveShaftSlice(bx: number, by: number, bz: number, alongZ: boolean, width: number, headroom: number)
		local wStart = (width >= 3) and -1 or 0
		local wEnd = (width >= 3) and 1 or 1
		for w = wStart, wEnd do
			local tx = alongZ and (bx + w) or bx
			local tz = alongZ and bz or (bz + w)
			if tx >= 3 and tx <= GX - 2 and tz >= 3 and tz <= GZ - 2 and by >= 3 and by <= GY - 4 then
				for h = 0, headroom - 1 do
					if by + h <= GY - 2 then
						grid[tx][by + h][tz] = "Air"
					end
				end
				-- Breakable WoodPlank bridge floor whenever a carved tunnel crosses over an open cavern!
				if grid[tx][by - 1][tz] == "Air" then
					grid[tx][by - 1][tz] = "WoodPlank"
				end
			end
		end
	end

	local function growCorridor(sxCell: number, syCell: number, szCell: number, dx: number, dz: number, depth: number, forceSlope: number?)
		if depth > 4 or corridorCount >= MAX_SEGMENTS then return end

		local alongZ = (dz ~= 0)
		local width = (depth == 1) and 3 or 2
		local baseHeadroom = (depth == 1) and 4 or 3
		local len = rng:NextInteger(9, 17)
		local slopeDir = forceSlope or 0
		if forceSlope == nil and depth >= 1 and rng:NextNumber() < 0.30 then
			slopeDir = (syCell >= 22) and -1 or ((syCell <= 8) and 1 or (rng:NextNumber() < 0.62 and -1 or 1))
		end

		local cx, cy, cz = sxCell, syCell, szCell
		local actualSteps = 0
		local isSloped = (slopeDir ~= 0)

		for step = 1, len do
			local nx = cx + dx
			local nz = cz + dz
			if nx < 4 or nx > GX - 4 or nz < 4 or nz > GZ - 4 then
				break
			end
			cx, cz = nx, nz
			if isSloped and (step % 2 == 0) then
				local nextY = cy + slopeDir
				if nextY >= 4 and nextY <= GY - 5 then
					cy = nextY
				else
					isSloped = false
				end
			end
			carveShaftSlice(cx, cy, cz, alongZ, width, isSloped and math.max(4, baseHeadroom) or baseHeadroom)
			actualSteps += 1
		end

		if actualSteps < 4 then return end
		corridorCount += 1

		-- Optional breakable-rock junction chamber at branch end
		if rng:NextNumber() < 0.36 then
			carveEllipsoid(cx, cy + 1, cz, 2.7, 2.3, 2.7, false)
			for jx = cx - 2, cx + 2 do
				for jz = cz - 2, cz + 2 do
					if isInner(jx, cy - 1, jz) and grid[jx][cy - 1][jz] == "Air" then
						grid[jx][cy - 1][jz] = "WoodPlank"
					end
				end
			end
		end

		local perp1 = {-dz, dx}
		local perp2 = {dz, -dx}
		if rng:NextNumber() < 0.74 then
			growCorridor(cx, cy, cz, perp1[1], perp1[2], depth + 1, nil)
		end
		if rng:NextNumber() < 0.60 then
			growCorridor(cx, cy, cz, perp2[1], perp2[2], depth + 1, nil)
		end
		if depth <= 2 and rng:NextNumber() < 0.52 then
			growCorridor(cx, cy, cz, dx, dz, depth + 1, nil)
		end
	end

	-- Launch spacious trunk mineshafts from all 3 vertical tiers!
	for tIdx, ty in ipairs(TIERS) do
		for dIdx, dir in ipairs(CARDINALS) do
			if tIdx == 2 or rng:NextNumber() < 0.90 then
				local startX = hubX + dir[1] * 3
				local startZ = hubZ + dir[2] * 3
				if tIdx == 2 then
					if dir[1] > 0 then startX = hubMaxX end
					if dir[1] < 0 then startX = hubMinX end
					if dir[2] > 0 then startZ = hubMaxZ end
					if dir[2] < 0 then startZ = hubMinZ end
				end
				local forcedSlope = nil
				if tIdx == 1 and dIdx == 1 then forcedSlope = -1
				elseif tIdx == 2 and dIdx == 3 then forcedSlope = -1
				elseif tIdx == 3 and dIdx == 2 then forcedSlope = 1 end
				growCorridor(startX, ty, startZ, dir[1], dir[2], 1, forcedSlope)
			end
		end
	end

	-- Connect distant Grotto chambers into the shaft network
	for _, g in ipairs(grottoCenters) do
		local dx = (hubX > g.x) and 1 or -1
		local dz = (hubZ > g.z) and 1 or -1
		growCorridor(g.x, math.clamp(g.y, 4, GY - 5), g.z, dx, 0, 2, 0)
		growCorridor(g.x, math.clamp(g.y, 4, GY - 5), g.z, 0, dz, 2, 0)
	end

	-- Re-enforce clean 10x10x5 Central Starting Chamber & 3x3 Vertical Deep Shaft before scattering ores!
	for x = hubMinX, hubMaxX do
		for z = hubMinZ, hubMaxZ do
			for y = startY, startY + 4 do
				grid[x][y][z] = "Air"
			end
			if not (x >= shaftMinX and z >= shaftMinZ) then
				grid[x][startY - 1][z] = "Bedrock"
			else
				grid[x][startY - 1][z] = "Air"
			end
		end
	end
	for x = shaftMinX, hubMaxX do
		for z = shaftMinZ, hubMaxZ do
			for y = TIERS[3], TIERS[1] + 3 do
				grid[x][y][z] = "Air"
			end
		end
	end

	-- 4. STAGE C: Scatter Depth-Stratified Ores AFTER All Carving!
	--   * Coal & Iron: abundant in tunnels & walls so normal Diggers start mining immediately.
	--   * Gold: deeper & mostly buried inside rock (75% buried, 25% deep cave peeks).
	--   * Diamond & Emerald: GENUINELY RARE & 100% BURIED INSIDE SOLID ROCK (never exposed on open tunnel/cave walls!).
	local hubCenterX = hubX + 0.5
	local hubCenterZ = hubZ + 0.5
	local function hubDist(x: number, z: number): number
		local dx = x - hubCenterX
		local dz = z - hubCenterZ
		return math.sqrt(dx * dx + dz * dz)
	end

	local function notNearHubRoom(x: number, y: number, z: number): boolean
		return not (x >= hubMinX - 1 and x <= hubMaxX + 1 and z >= hubMinZ - 1 and z <= hubMaxZ + 1 and y >= startY - 2 and y <= startY + 5)
	end

	local function allowCoal(x: number, y: number, z: number): boolean
		return y >= 11 and y <= GY - 2 and hubDist(x, z) >= 8.0 and notNearHubRoom(x, y, z)
	end
	local function allowIron(x: number, y: number, z: number): boolean
		return y >= 4 and y <= GY - 3 and hubDist(x, z) >= 9.0 and notNearHubRoom(x, y, z)
	end
	local function allowGoldBuried(x: number, y: number, z: number): boolean
		local d = hubDist(x, z)
		return y >= 3 and y <= 20 and d >= 10.5 and (d >= 15.0 or y <= 13) and not isExposedToAir(x, y, z) and notNearHubRoom(x, y, z)
	end
	local function allowGoldDeepCave(x: number, y: number, z: number): boolean
		local d = hubDist(x, z)
		return y >= 3 and y <= 13 and d >= 14.0 and notNearHubRoom(x, y, z)
	end
	local function allowDiamondBuried(x: number, y: number, z: number): boolean
		-- 100% BURIED inside deep Deepslate rock (zero Air within 3x3x3 neighborhood -> never laying out in the open!)
		return y >= 2 and y <= 11 and hubDist(x, z) >= 11.5 and not hasAirWithinRadius1(x, y, z) and notNearHubRoom(x, y, z)
	end
	local function allowEmeraldBuried(x: number, y: number, z: number): boolean
		-- 100% BURIED jackpot ore in deep outer strata!
		return y >= 2 and y <= 10 and hubDist(x, z) >= 19.5 and not hasAirWithinRadius1(x, y, z) and notNearHubRoom(x, y, z)
	end

	local function scatterZonedVeins(oreType: string, targetVeins: number, yMin: number, yMax: number, sizeMin: number, sizeMax: number, allowFn: (number, number, number) -> boolean)
		local placed = 0
		local attempts = 0
		local maxAttempts = targetVeins * 28
		while placed < targetVeins and attempts < maxAttempts do
			attempts += 1
			local rx = rng:NextInteger(2, GX - 1)
			local ry = rng:NextInteger(yMin, yMax)
			local rz = rng:NextInteger(2, GZ - 1)
			if allowFn(rx, ry, rz) then
				placeOreVein(rng, oreType, rx, ry, rz, rng:NextInteger(sizeMin, sizeMax), allowFn)
				placed += 1
			end
		end
	end

	scatterZonedVeins("Coal",    215, 11, GY - 2, 3, 5, allowCoal)
	scatterZonedVeins("Iron",    190, 4,  GY - 3, 2, 4, allowIron)
	scatterZonedVeins("Gold",    52,  3,  20,     2, 3, allowGoldBuried)
	scatterZonedVeins("Gold",    18,  3,  13,     1, 2, allowGoldDeepCave)
	scatterZonedVeins("Diamond", 15,  2,  11,     1, 3, allowDiamondBuried)
	scatterZonedVeins("Emerald", 8,   2,  10,     1, 2, allowEmeraldBuried)

	-- 5. Instantiate ONLY surface-exposed voxel blocks (fast & lag-free; buried Diamonds stay hidden until mined into!)
	local created = 0
	for x = 1, GX do
		for y = 1, GY do
			for z = 1, GZ do
				if isExposedToAir(x, y, z) then
					spawnBlockPart(x, y, z)
					created += 1
					if created % 450 == 0 then
						task.wait()
					end
				end
			end
		end
	end

	-- 6. STAGE C: Procedural Props — Outer Subterranean Vault, Central Shaft Scaffolding & Ladders, Timber Arches, Trestle Legs, Rails, Minecarts & Biome Details!
	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "MineArchitecture"
	decorFolder.Parent = mineFolder

	-- 0) Remove any legacy stale MineWall/MineFloor/MineCeiling barriers that could block the expanded 62x36x62 shaft!
	local staleBarriers = Workspace:FindFirstChild("MapSafetyBarriers")
	if staleBarriers then
		for _, ch in ipairs(staleBarriers:GetChildren()) do
			if string.sub(ch.Name, 1, 4) == "Mine" then
				ch:Destroy()
			end
		end
	end

	-- 0b) Sealed 6-Wall Dark Subterranean Basalt Outer Vault (blocks 100% of outdoor sky/sunlight even during Admin Vanish Noclip Flight!)
	local vaultMin = GameConfig.MINE_ORIGIN
	local vaultSize = Vector3.new(GX * BS, GY * BS, GZ * BS)
	local vaultCenter = vaultMin + vaultSize * 0.5
	local wallT = 4
	local vaultCol = Color3.fromRGB(18, 20, 28)
	local vaultWalls = {
		{name = "VaultRoof",  sz = Vector3.new(vaultSize.X + wallT * 2, wallT, vaultSize.Z + wallT * 2), pos = Vector3.new(vaultCenter.X, vaultMin.Y + vaultSize.Y + wallT * 0.5, vaultCenter.Z)},
		{name = "VaultFloor", sz = Vector3.new(vaultSize.X + wallT * 2, wallT, vaultSize.Z + wallT * 2), pos = Vector3.new(vaultCenter.X, vaultMin.Y - wallT * 0.5, vaultCenter.Z)},
		{name = "VaultNorth", sz = Vector3.new(vaultSize.X + wallT * 2, vaultSize.Y + wallT * 2, wallT), pos = Vector3.new(vaultCenter.X, vaultCenter.Y, vaultMin.Z - wallT * 0.5)},
		{name = "VaultSouth", sz = Vector3.new(vaultSize.X + wallT * 2, vaultSize.Y + wallT * 2, wallT), pos = Vector3.new(vaultCenter.X, vaultCenter.Y, vaultMin.Z + vaultSize.Z + wallT * 0.5)},
		{name = "VaultWest",  sz = Vector3.new(wallT, vaultSize.Y + wallT * 2, vaultSize.Z + wallT * 2), pos = Vector3.new(vaultMin.X - wallT * 0.5, vaultCenter.Y, vaultCenter.Z)},
		{name = "VaultEast",  sz = Vector3.new(wallT, vaultSize.Y + wallT * 2, vaultSize.Z + wallT * 2), pos = Vector3.new(vaultMin.X + vaultSize.X + wallT * 0.5, vaultCenter.Y, vaultCenter.Z)},
	}
	for _, vw in ipairs(vaultWalls) do
		local vp = makeDecor(decorFolder, vw.name, vw.sz, CFrame.new(vw.pos), vaultCol, Enum.Material.Basalt, true)
		vp.CastShadow = true
	end

	-- A) Central Starting Zone Ladder, Clean Ambient Cave Lights & 2x2 Block Industrial Ore Shredder!
	local ladderTopY = GameConfig.GridToWorld(hubMaxX, TIERS[1] + 2, hubMaxZ).Y - BS * 0.5
	local ladderH = ladderTopY - shaftBottomY
	local ladderCellWorld = GameConfig.GridToWorld(hubMaxX, TIERS[3], hubMaxZ - 1)
	local truss = Instance.new("TrussPart")
	truss.Name = "CentralShaftLadder"
	truss.Anchored = true
	truss.CanCollide = true
	truss.CanQuery = false
	truss.Size = Vector3.new(2, math.max(4, math.floor(ladderH / 2) * 2), 2)
	truss.CFrame = CFrame.new(ladderCellWorld.X + 0.9, shaftBottomY + truss.Size.Y * 0.5, ladderCellWorld.Z)
	truss.Color = Color3.fromRGB(142, 98, 52)
	truss.Material = Enum.Material.Wood
	truss.Parent = decorFolder

	-- Minecraft-Style Obsidian Tooltip Guide Sign beside the 3x3 Deep Vertical Shaft!
	local depthAnchor = makeDecor(decorFolder, "DeepShaftSignAnchor", Vector3.new(0.4, 0.4, 0.4),
		CFrame.new(sx + 2 * BS, hubFloorTopY + 5.8, sz + 3.5 * BS), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, false)
	depthAnchor.Transparency = 1
	buildMinecraftWorldSign(depthAnchor, "OreDepthGuide", 244, 56, 85,
		Color3.fromRGB(56, 234, 255), "DIAMOND", "DEEP SHAFT [v]", "Rare Diamonds Buried Deep")

	-- Flush floor hazard lines around Shredder & 3x3 Deep Shaft opening (zero protruding unbreakable columns!)
	local roomH = 5 * BS
	local ringCol = Color3.fromRGB(232, 186, 36)
	makeDecor(decorFolder, "SafetyLineN", Vector3.new(9.8, 0.05, 0.35), CFrame.new(sx, hubFloorTopY + 0.025, sz - 4.8), ringCol, Enum.Material.SmoothPlastic, false)
	makeDecor(decorFolder, "SafetyLineS", Vector3.new(9.8, 0.05, 0.35), CFrame.new(sx, hubFloorTopY + 0.025, sz + 4.8), ringCol, Enum.Material.SmoothPlastic, false)
	makeDecor(decorFolder, "SafetyLineW", Vector3.new(0.35, 0.05, 9.8), CFrame.new(sx - 4.8, hubFloorTopY + 0.025, sz), ringCol, Enum.Material.SmoothPlastic, false)
	makeDecor(decorFolder, "SafetyLineE", Vector3.new(0.35, 0.05, 9.8), CFrame.new(sx + 4.8, hubFloorTopY + 0.025, sz), ringCol, Enum.Material.SmoothPlastic, false)
	makeDecor(decorFolder, "ShaftRimW",   Vector3.new(0.35, 0.05, 3 * BS), CFrame.new(sx + 2 * BS - 0.2, hubFloorTopY + 0.025, sz + 3.5 * BS), ringCol, Enum.Material.SmoothPlastic, false)
	makeDecor(decorFolder, "ShaftRimN",   Vector3.new(3 * BS, 0.05, 0.35), CFrame.new(sx + 3.5 * BS, hubFloorTopY + 0.025, sz + 2 * BS - 0.2), ringCol, Enum.Material.SmoothPlastic, false)

	local lightOff = 3.6 * BS
	for _, cxOff in ipairs({-lightOff, lightOff}) do
		for _, czOff in ipairs({-lightOff, lightOff}) do
			spawnCavePointLight(decorFolder, Vector3.new(sx + cxOff, hubFloorY + roomH - 2.5, sz + czOff), Color3.fromRGB(244, 236, 224), 0.72, 32)
		end
	end
	for _, ty in ipairs({TIERS[1], TIERS[3]}) do
		local lp = GameConfig.GridToWorld(hubX + 2, ty + 2, hubZ + 2)
		spawnCavePointLight(decorFolder, lp, Color3.fromRGB(242, 234, 220), 0.68, 30)
	end

	-- ============================================================
	-- 2x2 BLOCK (8x8 STUDS) INDUSTRIAL ORE SHREDDER AT EXACT CENTER
	-- ============================================================
	local shredderModel = Instance.new("Model")
	shredderModel.Name = "OreShredder"
	shredderModel.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	shredderModel.Parent = decorFolder

	local function makeShredderPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, canCollide: boolean?, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = (canCollide == true)
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = true
		if shape then p.Shape = shape end
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end

	local steelDark  = Color3.fromRGB(44, 48, 56)
	local steelBody  = Color3.fromRGB(74, 82, 94)
	local steelTrim  = Color3.fromRGB(110, 118, 132)
	local bladeSteel = Color3.fromRGB(168, 176, 190)
	local motorBlue  = Color3.fromRGB(52, 72, 92)
	local hazardYel  = Color3.fromRGB(242, 196, 28)
	local hazardBlk  = Color3.fromRGB(24, 26, 32)
	local baseCF     = CFrame.new(sx, hubFloorTopY, sz)

	makeShredderPart(shredderModel, "BasePlinth", Vector3.new(8.0, 0.65, 8.0), baseCF * CFrame.new(0, 0.325, 0), steelDark, Enum.Material.DiamondPlate, true)
	for _, fx in ipairs({-3.55, 3.55}) do
		for _, fz in ipairs({-3.55, 3.55}) do
			makeShredderPart(shredderModel, "CornerFoot", Vector3.new(0.9, 1.0, 0.9), baseCF * CFrame.new(fx, 0.5, fz), steelTrim, Enum.Material.Metal, true)
		end
	end

	local core = makeShredderPart(shredderModel, "ShredderCore", Vector3.new(7.4, 2.5, 7.4), baseCF * CFrame.new(0, 1.9, 0), steelBody, Enum.Material.Metal, true)
	shredderModel.PrimaryPart = core

	makeShredderPart(shredderModel, "CrusherPit", Vector3.new(5.6, 0.3, 5.6), baseCF * CFrame.new(0, 3.1, 0), Color3.fromRGB(14, 16, 20), Enum.Material.SmoothPlastic, false)

	for i = -3, 3 do
		local stripeCol = (i % 2 == 0) and hazardYel or hazardBlk
		local offset = i * 1.0
		makeShredderPart(shredderModel, "HazardN", Vector3.new(0.98, 0.45, 0.14), baseCF * CFrame.new(offset, 2.92, -3.74), stripeCol, Enum.Material.SmoothPlastic, false)
		makeShredderPart(shredderModel, "HazardS", Vector3.new(0.98, 0.45, 0.14), baseCF * CFrame.new(offset, 2.92,  3.74), stripeCol, Enum.Material.SmoothPlastic, false)
		makeShredderPart(shredderModel, "HazardW", Vector3.new(0.14, 0.45, 0.98), baseCF * CFrame.new(-3.74, 2.92, offset), stripeCol, Enum.Material.SmoothPlastic, false)
		makeShredderPart(shredderModel, "HazardE", Vector3.new(0.14, 0.45, 0.98), baseCF * CFrame.new( 3.74, 2.92, offset), stripeCol, Enum.Material.SmoothPlastic, false)
	end

	makeShredderPart(shredderModel, "DriveMotor", Vector3.new(1.1, 1.75, 1.75), baseCF * CFrame.new(-3.85, 1.75, 0), motorBlue, Enum.Material.Metal, false, Enum.PartType.Cylinder)
	for f = -2, 2 do
		makeShredderPart(shredderModel, "MotorFin", Vector3.new(0.85, 0.1, 1.88), baseCF * CFrame.new(-3.85, 1.75 + f * 0.3, 0), steelDark, Enum.Material.Metal, false)
	end
	makeShredderPart(shredderModel, "DischargePlate", Vector3.new(0.45, 1.4, 3.2), baseCF * CFrame.new(3.8, 1.45, 0), steelDark, Enum.Material.DiamondPlate, false)
	makeShredderPart(shredderModel, "ExhaustPipe", Vector3.new(2.8, 0.55, 0.55), baseCF * CFrame.new(3.45, 4.1, -3.45) * CFrame.Angles(0, 0, math.rad(90)), steelDark, Enum.Material.Metal, false, Enum.PartType.Cylinder)

	makeShredderPart(shredderModel, "ControlBox", Vector3.new(2.2, 1.45, 0.42), baseCF * CFrame.new(0, 1.85, 3.85), steelDark, Enum.Material.Metal, false)
	makeShredderPart(shredderModel, "ControlFace", Vector3.new(1.9, 1.15, 0.08), baseCF * CFrame.new(0, 1.85, 4.06), Color3.fromRGB(32, 36, 44), Enum.Material.SmoothPlastic, false)
	makeShredderPart(shredderModel, "LedGreen", Vector3.new(0.28, 0.28, 0.12), baseCF * CFrame.new(-0.55, 2.15, 4.10), Color3.fromRGB(60, 255, 120), Enum.Material.Neon, false)
	makeShredderPart(shredderModel, "LedAmber", Vector3.new(0.28, 0.28, 0.12), baseCF * CFrame.new(-0.1,  2.15, 4.10), Color3.fromRGB(255, 190, 42), Enum.Material.Neon, false)
	makeShredderPart(shredderModel, "EStopMount", Vector3.new(0.55, 0.55, 0.12), baseCF * CFrame.new(0.52, 1.85, 4.09), hazardYel, Enum.Material.SmoothPlastic, false)
	makeShredderPart(shredderModel, "EStopButton", Vector3.new(0.22, 0.38, 0.38), baseCF * CFrame.new(0.52, 1.85, 4.18) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(230, 35, 42), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)

	local hopperTilt = math.rad(22)
	makeShredderPart(shredderModel, "HopperN", Vector3.new(8.0, 2.05, 0.36), baseCF * CFrame.new(0, 4.1, -3.35) * CFrame.Angles(-hopperTilt, 0, 0), steelBody, Enum.Material.Metal, true)
	makeShredderPart(shredderModel, "HopperS", Vector3.new(8.0, 2.05, 0.36), baseCF * CFrame.new(0, 4.1,  3.35) * CFrame.Angles( hopperTilt, 0, 0), steelBody, Enum.Material.Metal, true)
	makeShredderPart(shredderModel, "HopperW", Vector3.new(0.36, 2.05, 8.0), baseCF * CFrame.new(-3.35, 4.1, 0) * CFrame.Angles(0, 0,  hopperTilt), steelBody, Enum.Material.Metal, true)
	makeShredderPart(shredderModel, "HopperE", Vector3.new(0.36, 2.05, 8.0), baseCF * CFrame.new( 3.35, 4.1, 0) * CFrame.Angles(0, 0, -hopperTilt), steelBody, Enum.Material.Metal, true)
	makeShredderPart(shredderModel, "RimN", Vector3.new(8.0, 0.28, 0.42), baseCF * CFrame.new(0, 5.05, -3.79), steelTrim, Enum.Material.Metal, true)
	makeShredderPart(shredderModel, "RimS", Vector3.new(8.0, 0.28, 0.42), baseCF * CFrame.new(0, 5.05,  3.79), steelTrim, Enum.Material.Metal, true)
	makeShredderPart(shredderModel, "RimW", Vector3.new(0.42, 0.28, 8.0), baseCF * CFrame.new(-3.79, 5.05, 0), steelTrim, Enum.Material.Metal, true)
	makeShredderPart(shredderModel, "RimE", Vector3.new(0.42, 0.28, 8.0), baseCF * CFrame.new( 3.79, 5.05, 0), steelTrim, Enum.Material.Metal, true)

	local function buildShredderRotor(rotorName: string, zOffset: number, toothShift: number)
		local rotor = Instance.new("Model")
		rotor.Name = rotorName
		rotor.Parent = shredderModel
		local shaftCF = baseCF * CFrame.new(0, 3.62, zOffset)
		local shaft = makeShredderPart(rotor, "Shaft", Vector3.new(5.6, 0.72, 0.72), shaftCF, steelTrim, Enum.Material.Metal, false, Enum.PartType.Cylinder)
		rotor.PrimaryPart = shaft
		for idx = -3, 3 do
			local xOff = idx * 0.72 + toothShift
			local baseRot = (idx * 35)
			makeShredderPart(rotor, "BladeA", Vector3.new(0.28, 1.72, 0.48), shaftCF * CFrame.new(xOff, 0, 0) * CFrame.Angles(math.rad(baseRot), 0, 0), bladeSteel, Enum.Material.Metal, false)
			makeShredderPart(rotor, "BladeB", Vector3.new(0.28, 1.72, 0.48), shaftCF * CFrame.new(xOff, 0, 0) * CFrame.Angles(math.rad(baseRot + 60), 0, 0), bladeSteel, Enum.Material.Metal, false)
			makeShredderPart(rotor, "BladeC", Vector3.new(0.28, 1.72, 0.48), shaftCF * CFrame.new(xOff, 0, 0) * CFrame.Angles(math.rad(baseRot + 120), 0, 0), bladeSteel, Enum.Material.Metal, false)
		end
	end
	buildShredderRotor("RotorA", -1.18, -0.18)
	buildShredderRotor("RotorB",  1.18,  0.18)

	local lightAnchor = makeShredderPart(shredderModel, "ShredderPromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 4.2, 0), steelDark, Enum.Material.SmoothPlastic, false)
	lightAnchor.Transparency = 1
	lightAnchor.CastShadow = false

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(246, 232, 204)
	pl.Brightness = 0.55
	pl.Range = 18
	pl.Parent = lightAnchor
	shredderLight = pl

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShredderDepositPrompt"
	prompt.ActionText = "Deposit Ores"
	prompt.ObjectText = "ORE SHREDDER"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = lightAnchor
	shredderPrompt = prompt

	local signAnchor = makeShredderPart(shredderModel, "ShredderSignAnchor", Vector3.new(0.5, 0.5, 0.5), baseCF * CFrame.new(0, 7.1, 0), steelDark, Enum.Material.SmoothPlastic, false)
	signAnchor.Transparency = 1
	signAnchor.CastShadow = false

	buildMinecraftWorldSign(signAnchor, "ShredderSign", 232, 56, 95,
		hazardYel, "COIN", "ORE SHREDDER", "[E] Shred Ores for Gold")

	-- ============================================================
	-- CENTRAL ROOM MINE TRADER NPC & STALL (Match-Only Pickaxe & Boost Upgrades!)
	-- Tucked cleanly in the North-West corner of the 10x10 chamber facing the central Ore Shredder!
	-- ============================================================
	local traderModel = Instance.new("Model")
	traderModel.Name = "MineTrader"
	traderModel.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	traderModel.Parent = decorFolder

	local traderOrigin = Vector3.new(sx - 13.6, hubFloorTopY, sz - 13.6)
	local traderCF = CFrame.lookAt(traderOrigin, Vector3.new(sx, hubFloorTopY, sz))
	traderPos = traderOrigin + Vector3.new(0, 2.8, 0)

	local oakDark   = Color3.fromRGB(88, 56, 30)
	local oakLight  = Color3.fromRGB(142, 98, 54)
	local emCloth   = Color3.fromRGB(26, 128, 76)
	local emBright  = Color3.fromRGB(48, 235, 132)
	local goldTrim  = Color3.fromRGB(244, 198, 46)
	local skinTone  = Color3.fromRGB(222, 178, 138)
	local slateBase = Color3.fromRGB(52, 58, 70)

	-- Base plinth & front trading counter
	local tBase = makeShredderPart(traderModel, "TraderBase", Vector3.new(6.2, 0.38, 3.6), traderCF * CFrame.new(0, 0.19, 0.1), slateBase, Enum.Material.Slate, true)
	traderModel.PrimaryPart = tBase
	makeShredderPart(traderModel, "CounterBody", Vector3.new(5.8, 2.65, 1.35), traderCF * CFrame.new(0, 1.7, -0.95), oakDark, Enum.Material.WoodPlanks, true)
	makeShredderPart(traderModel, "CounterTop",  Vector3.new(6.2, 0.32, 1.75), traderCF * CFrame.new(0, 3.12, -0.95), oakLight, Enum.Material.WoodPlanks, true)
	makeShredderPart(traderModel, "CounterTrim", Vector3.new(6.0, 0.22, 0.18), traderCF * CFrame.new(0, 2.85, -1.68), goldTrim, Enum.Material.Metal, false)
	makeShredderPart(traderModel, "CounterEmerald", Vector3.new(0.75, 0.75, 0.18), traderCF * CFrame.new(0, 1.85, -1.68) * CFrame.Angles(0, 0, math.rad(45)), emBright, Enum.Material.Neon, false)

	-- Corner booth posts + striped emerald/gold voxel awning
	for _, px in ipairs({-2.75, 2.75}) do
		for _, pz in ipairs({-1.55, 1.55}) do
			makeShredderPart(traderModel, "BoothPost", Vector3.new(0.42, 7.6, 0.42), traderCF * CFrame.new(px, 4.18, pz), oakDark, Enum.Material.Wood, true)
		end
	end
	makeShredderPart(traderModel, "AwningCrossF", Vector3.new(6.1, 0.38, 0.42), traderCF * CFrame.new(0, 7.8, -1.55), oakDark, Enum.Material.Wood, false)
	makeShredderPart(traderModel, "AwningCrossB", Vector3.new(6.1, 0.38, 0.42), traderCF * CFrame.new(0, 8.2,  1.55), oakDark, Enum.Material.Wood, false)
	for sIdx = -3, 3 do
		local slatCol = (sIdx % 2 == 0) and emCloth or goldTrim
		makeShredderPart(traderModel, "AwningSlat", Vector3.new(0.84, 0.24, 4.35),
			traderCF * CFrame.new(sIdx * 0.88, 8.05, -0.1) * CFrame.Angles(math.rad(11), 0, 0),
			slatCol, Enum.Material.Fabric, false)
	end

	-- Display props on counter: Mini Diamond Pickaxe, Coin Stack, Glowing Emerald & Swift Boots!
	makeShredderPart(traderModel, "DispPickShaft", Vector3.new(0.18, 1.65, 0.18), traderCF * CFrame.new(-1.95, 3.85, -0.95) * CFrame.Angles(math.rad(18), 0, math.rad(-25)), oakLight, Enum.Material.Wood, false)
	makeShredderPart(traderModel, "DispPickHead",  Vector3.new(1.35, 0.28, 0.24), traderCF * CFrame.new(-2.22, 4.52, -0.75) * CFrame.Angles(math.rad(18), 0, math.rad(-25)), Color3.fromRGB(58, 238, 255), Enum.Material.Neon, false)
	makeShredderPart(traderModel, "DispBootL",     Vector3.new(0.48, 0.56, 0.72), traderCF * CFrame.new(1.72, 3.55, -0.92) * CFrame.Angles(0, math.rad(18), 0), Color3.fromRGB(48, 235, 165), Enum.Material.SmoothPlastic, false)
	makeShredderPart(traderModel, "DispBootR",     Vector3.new(0.48, 0.56, 0.72), traderCF * CFrame.new(2.26, 3.55, -1.02) * CFrame.Angles(0, math.rad(-14), 0), Color3.fromRGB(48, 235, 165), Enum.Material.SmoothPlastic, false)
	makeShredderPart(traderModel, "DispGem",       Vector3.new(0.50, 0.68, 0.50), traderCF * CFrame.new(0.92, 3.60, -0.95) * CFrame.Angles(0, math.rad(45), 0), emBright, Enum.Material.Neon, false)
	makeShredderPart(traderModel, "DispCoins",     Vector3.new(0.55, 0.36, 0.55), traderCF * CFrame.new(-0.98, 3.45, -1.05), goldTrim, Enum.Material.Metal, false, Enum.PartType.Cylinder)

	-- Blocky Minecraft-Style Villager Merchant NPC standing behind the counter!
	local npcBaseCF = traderCF * CFrame.new(0, 0.38, 0.55)
	makeShredderPart(traderModel, "NpcRobeLow",   Vector3.new(1.95, 2.25, 1.15), npcBaseCF * CFrame.new(0, 1.12, 0), Color3.fromRGB(22, 92, 56), Enum.Material.SmoothPlastic, true)
	makeShredderPart(traderModel, "NpcRobeTorso", Vector3.new(2.15, 2.15, 1.25), npcBaseCF * CFrame.new(0, 3.25, 0), emCloth, Enum.Material.SmoothPlastic, true)
	makeShredderPart(traderModel, "NpcSash",      Vector3.new(0.55, 2.16, 1.30), npcBaseCF * CFrame.new(0, 3.25, 0), goldTrim, Enum.Material.SmoothPlastic, false)
	makeShredderPart(traderModel, "NpcBelt",      Vector3.new(2.22, 0.36, 1.32), npcBaseCF * CFrame.new(0, 2.38, 0), Color3.fromRGB(72, 46, 26), Enum.Material.Leather, false)
	makeShredderPart(traderModel, "NpcBuckle",    Vector3.new(0.48, 0.40, 0.14), npcBaseCF * CFrame.new(0, 2.38, -0.68), goldTrim, Enum.Material.Metal, false)
	-- Iconic folded merchant arms
	makeShredderPart(traderModel, "NpcArmL",      Vector3.new(0.72, 1.45, 0.72), npcBaseCF * CFrame.new(-1.38, 3.35, -0.25) * CFrame.Angles(math.rad(42), 0, 0), emCloth, Enum.Material.SmoothPlastic, false)
	makeShredderPart(traderModel, "NpcArmR",      Vector3.new(0.72, 1.45, 0.72), npcBaseCF * CFrame.new( 1.38, 3.35, -0.25) * CFrame.Angles(math.rad(42), 0, 0), emCloth, Enum.Material.SmoothPlastic, false)
	makeShredderPart(traderModel, "NpcArmsFold",  Vector3.new(2.55, 0.72, 0.72), npcBaseCF * CFrame.new(0, 2.88, -0.82), Color3.fromRGB(32, 146, 86), Enum.Material.SmoothPlastic, false)
	-- Blocky head, unibrow, emerald eyes, iconic nose & gold-trimmed merchant hat!
	makeShredderPart(traderModel, "NpcHead",      Vector3.new(1.75, 2.02, 1.75), npcBaseCF * CFrame.new(0, 5.25, 0), skinTone, Enum.Material.SmoothPlastic, false)
	makeShredderPart(traderModel, "NpcBrow",      Vector3.new(1.42, 0.24, 0.14), npcBaseCF * CFrame.new(0, 5.66, -0.90), Color3.fromRGB(58, 38, 22), Enum.Material.SmoothPlastic, false)
	makeShredderPart(traderModel, "NpcEyeL",      Vector3.new(0.32, 0.28, 0.10), npcBaseCF * CFrame.new(-0.38, 5.38, -0.89), emBright, Enum.Material.Neon, false)
	makeShredderPart(traderModel, "NpcEyeR",      Vector3.new(0.32, 0.28, 0.10), npcBaseCF * CFrame.new( 0.38, 5.38, -0.89), emBright, Enum.Material.Neon, false)
	makeShredderPart(traderModel, "NpcNose",      Vector3.new(0.42, 0.72, 0.46), npcBaseCF * CFrame.new(0, 4.98, -1.04), Color3.fromRGB(204, 158, 118), Enum.Material.SmoothPlastic, false)
	makeShredderPart(traderModel, "NpcHatBrim",   Vector3.new(2.25, 0.26, 2.25), npcBaseCF * CFrame.new(0, 6.24, 0), goldTrim, Enum.Material.Metal, false)
	makeShredderPart(traderModel, "NpcHatTop",    Vector3.new(1.92, 0.72, 1.92), npcBaseCF * CFrame.new(0, 6.68, 0), Color3.fromRGB(20, 102, 62), Enum.Material.Fabric, false)
	makeShredderPart(traderModel, "NpcHatGem",    Vector3.new(0.42, 0.42, 0.20), npcBaseCF * CFrame.new(0, 6.66, -0.98) * CFrame.Angles(0, 0, math.rad(45)), emBright, Enum.Material.Neon, false)

	-- Warm merchant illumination without bulky hanging prop chains
	spawnCavePointLight(decorFolder, (traderCF * CFrame.new(0, 6.8, -1.6)).Position, Color3.fromRGB(246, 238, 222), 0.62, 20)

	-- Trader ProximityPrompt (Press [E] to open Match Upgrades Modal!)
	local traderAnchor = makeShredderPart(traderModel, "TraderPromptAnchor", Vector3.new(1, 1, 1), traderCF * CFrame.new(0, 4.1, -1.55), slateBase, Enum.Material.SmoothPlastic, false)
	traderAnchor.Transparency = 1
	traderAnchor.CastShadow = false

	local tPrompt = Instance.new("ProximityPrompt")
	tPrompt.Name = "TraderOpenPrompt"
	tPrompt.ActionText = "Open Upgrades"
	tPrompt.ObjectText = "MINE TRADER"
	tPrompt.KeyboardKeyCode = Enum.KeyCode.E
	tPrompt.HoldDuration = 0
	tPrompt.MaxActivationDistance = 13
	tPrompt.RequiresLineOfSight = false
	tPrompt.Style = Enum.ProximityPromptStyle.Custom
	tPrompt.Parent = traderAnchor
	traderPrompt = tPrompt

	-- Overhead Minecraft-Style Trader Sign BillboardGui
	local tSignAnchor = makeShredderPart(traderModel, "TraderSignAnchor", Vector3.new(0.5, 0.5, 0.5), traderCF * CFrame.new(0, 9.7, -0.4), slateBase, Enum.Material.SmoothPlastic, false)
	tSignAnchor.Transparency = 1
	tSignAnchor.CastShadow = false

	buildMinecraftWorldSign(tSignAnchor, "TraderSign", 248, 58, 95,
		emBright, "EMERALD", "MINE TRADER", "[E] Pickaxes & Match Boosts")

	-- B) Subtle Zero-Geometry Cavern & Grotto Ambient PointLights (ZERO unbreakable tunnel arches, rails, carts, or rock spires!)
	for _, g in ipairs(grottoCenters) do
		local gp = GameConfig.GridToWorld(g.x, g.y, g.z)
		local lCol = Color3.fromRGB(240, 234, 222)
		if g.kind == "CRYSTAL" then
			lCol = Color3.fromRGB(168, 224, 245)
		elseif g.kind == "LUSH" then
			lCol = Color3.fromRGB(178, 232, 192)
		elseif g.kind == "MAGMA" then
			lCol = Color3.fromRGB(245, 162, 108)
		end
		spawnCavePointLight(decorFolder, gp, lCol, 0.65, 32)
	end

	-- 7. STAGE D: Collect 30 Well-Spaced Procedural Random Spawn Points Across All Shafts & Caverns!
	local rawWalkable: {Vector3} = {}
	for x = 4, GX - 3, 2 do
		for y = 3, GY - 4 do
			for z = 4, GZ - 3, 2 do
				if grid[x][y][z] == "Air"
					and grid[x][y + 1][z] == "Air"
					and isSolid(x, y - 1, z)
					and grid[x][y - 1][z] ~= "MagmaRock" then
					table.insert(rawWalkable, GameConfig.GridToWorld(x, y, z))
				end
			end
		end
	end

	for i = #rawWalkable, 2, -1 do
		local j = rng:NextInteger(1, i)
		rawWalkable[i], rawWalkable[j] = rawWalkable[j], rawWalkable[i]
	end

	for _, cand in ipairs(rawWalkable) do
		if #spawnPoints >= 30 then break end
		local ok = true
		for _, chosen in ipairs(spawnPoints) do
			if (cand - chosen).Magnitude < 24 then
				ok = false
				break
			end
		end
		if ok then
			table.insert(spawnPoints, cand)
			-- Invisible ambient cave light at key tunnel junctions so caves stay readable with ZERO unbreakable props!
			spawnCavePointLight(decorFolder, cand + Vector3.new(0, 2.4, 0), Color3.fromRGB(240, 234, 222), 0.52, 26)
		end
	end

	if #spawnPoints == 0 then
		table.insert(spawnPoints, adminSpawnPos)
	end

	return created
end

function VoxelMineService.GetBlockType(gx: number, gy: number, gz: number): string?
	if not inBounds(gx, gy, gz) or not grid[gx] or not grid[gx][gy] then return nil end
	return grid[gx][gy][gz]
end

function VoxelMineService.DamageBlock(gx: number, gy: number, gz: number, damage: number)
	if not inBounds(gx, gy, gz) then return nil end
	local bType = grid[gx][gy][gz]
	if bType == "Air" then return nil end
	local def = GameConfig.BLOCKS[bType]
	if not def or def.Unbreakable then return nil end

	local k = cellKey(gx, gy, gz)
	local curHp = hpGrid[k] or def.Hardness
	curHp -= damage
	local worldPos = GameConfig.GridToWorld(gx, gy, gz)

	if curHp > 0 then
		hpGrid[k] = curHp
		local p = partMap[k]
		if p and p.Parent then
			p:SetAttribute("HP", curHp)
		end
		return {
			broke = false,
			gx = gx,
			gy = gy,
			gz = gz,
			hp = curHp,
			maxHp = def.Hardness,
			worldPos = worldPos,
			trueType = bType,
			displayType = def.DisplayAs or bType,
		}
	end

	grid[gx][gy][gz] = "Air"
	hpGrid[k] = nil
	local baitEntry = baitOres[k]
	if baitEntry then
		baitOres[k] = nil
		local vein = baitVeins[baitEntry.veinId]
		if vein then
			vein.cells[k] = nil
			if next(vein.cells) == nil then
				baitVeins[baitEntry.veinId] = nil
			end
		end
	end

	local oldPart = partMap[k]
	if oldPart then
		oldPart:Destroy()
		partMap[k] = nil
	end

	for _, n in ipairs(NEIGHBORS) do
		local nx, ny, nz = gx + n[1], gy + n[2], gz + n[3]
		if inBounds(nx, ny, nz) and grid[nx][ny][nz] ~= "Air" then
			local nk = cellKey(nx, ny, nz)
			if partMap[nk] and partMap[nk].Parent then
				partMap[nk]:SetAttribute("AirMask", computeAirMask(nx, ny, nz))
			else
				spawnBlockPart(nx, ny, nz)
			end
		end
	end

	return {
		broke = true,
		gx = gx,
		gy = gy,
		gz = gz,
		hp = 0,
		maxHp = def.Hardness,
		worldPos = worldPos,
		trueType = bType,
		displayType = def.DisplayAs or bType,
		coins = def.Coins or 0,
		isOre = def.IsOre == true,
		isRare = def.IsRare == true,
		isBait = def.IsBait == true,
	}
end

-- Admin places an ORGANIC MULTI-BLOCK Bait Diamond Vein (4-6 connected hidden blocks!) inside solid rock!
function VoxelMineService.PlaceBaitOre(originPos: Vector3, lookDir: Vector3)
	local activeVeins = 0
	for _ in pairs(baitVeins) do activeVeins += 1 end
	if activeVeins >= GameConfig.BAIT_MAX_ACTIVE then
		return nil, "Max active Bait Veins reached (" .. GameConfig.BAIT_MAX_ACTIVE .. ")!"
	end

	local dir = lookDir.Unit
	local seedX, seedY, seedZ = nil, nil, nil
	local fallbackExposed = nil

	for dist = 4, 46, 2 do
		local sample = originPos + dir * dist
		local gx, gy, gz = GameConfig.WorldToGrid(sample)
		if gx > 2 and gx < GX - 1 and gy > 1 and gy < GY - 1 and gz > 2 and gz < GZ - 1 then
			local bType = grid[gx][gy][gz]
			if bType == "Stone" or bType == "Deepslate" or bType == "MossStone" or bType == "MagmaRock" or bType == "Coal" or bType == "Iron" then
				if not isExposedToAir(gx, gy, gz) then
					seedX, seedY, seedZ = gx, gy, gz
					break
				elseif not fallbackExposed then
					fallbackExposed = {gx, gy, gz}
				end
			end
		end
	end

	if not seedX and fallbackExposed then
		local fx, fy, fz = fallbackExposed[1], fallbackExposed[2], fallbackExposed[3]
		for _, n in ipairs(NEIGHBORS) do
			local nx, ny, nz = fx + n[1], fy + n[2], fz + n[3]
			if isInner(nx, ny, nz) then
				local bt = grid[nx][ny][nz]
				if (bt == "Stone" or bt == "Deepslate" or bt == "MossStone" or bt == "MagmaRock" or bt == "Coal" or bt == "Iron") and not isExposedToAir(nx, ny, nz) then
					seedX, seedY, seedZ = nx, ny, nz
					break
				end
			end
		end
	end

	if not seedX then
		return nil, "Aim toward a solid rock wall to hide a Bait Diamond Vein!"
	end

	local targetCount = math.random(GameConfig.BAIT_VEIN_MIN or 4, GameConfig.BAIT_VEIN_MAX or 6)
	nextVeinId += 1
	local veinId = nextVeinId
	local chosenList = {{gx = seedX, gy = seedY, gz = seedZ}}
	local chosenSet = {[cellKey(seedX, seedY, seedZ)] = true}

	local attempts = 0
	while #chosenList < targetCount and attempts < 50 do
		attempts += 1
		local anchor = chosenList[math.random(1, #chosenList)]
		local n = NEIGHBORS[math.random(1, #NEIGHBORS)]
		local nx, ny, nz = anchor.gx + n[1], anchor.gy + n[2], anchor.gz + n[3]
		if isInner(nx, ny, nz) then
			local nk = cellKey(nx, ny, nz)
			if not chosenSet[nk] then
				local bt = grid[nx][ny][nz]
				if (bt == "Stone" or bt == "Deepslate" or bt == "MossStone" or bt == "MagmaRock" or bt == "Coal" or bt == "Iron") and not isExposedToAir(nx, ny, nz) then
					chosenSet[nk] = true
					table.insert(chosenList, {gx = nx, gy = ny, gz = nz})
				end
			end
		end
	end

	local veinCells = {}
	local sumPos = Vector3.zero
	for _, c in ipairs(chosenList) do
		grid[c.gx][c.gy][c.gz] = "BaitDiamond"
		local k = cellKey(c.gx, c.gy, c.gz)
		hpGrid[k] = nil
		if partMap[k] then
			partMap[k]:Destroy()
			partMap[k] = nil
			spawnBlockPart(c.gx, c.gy, c.gz)
		end
		local wp = GameConfig.GridToWorld(c.gx, c.gy, c.gz)
		local entry = {gx = c.gx, gy = c.gy, gz = c.gz, worldPos = wp, veinId = veinId}
		baitOres[k] = entry
		veinCells[k] = entry
		sumPos += wp
	end

	baitVeins[veinId] = {
		id = veinId,
		cells = veinCells,
	}

	return {
		veinId = veinId,
		count = #chosenList,
		worldPos = sumPos / #chosenList,
		cells = chosenList,
	}, nil
end

function VoxelMineService.GetActiveBaitOres()
	local veinsOut = {}
	for veinId, vein in pairs(baitVeins) do
		local positions = {}
		local sumPos = Vector3.zero
		for _, c in pairs(vein.cells) do
			table.insert(positions, c.worldPos)
			sumPos += c.worldPos
		end
		if #positions > 0 then
			table.insert(veinsOut, {
				veinId = veinId,
				count = #positions,
				centerPos = sumPos / #positions,
				positions = positions,
			})
		end
	end
	return veinsOut
end

-- Returns nearby resources with stable cellKey IDs for zero-flicker incremental client diffing!
function VoxelMineService.GetHiddenOresNear(pos: Vector3, radiusStuds: number, onlyRare: boolean?)
	local cx, cy, cz = GameConfig.WorldToGrid(pos)
	local rCells = math.ceil(radiusStuds / BS)
	local minX, maxX = math.max(2, cx - rCells), math.min(GX - 1, cx + rCells)
	local minY, maxY = math.max(2, cy - rCells), math.min(GY - 1, cy + rCells)
	local minZ, maxZ = math.max(2, cz - rCells), math.min(GZ - 1, cz + rCells)

	local results = {}
	local includedKeys: {[string]: boolean} = {}
	for x = minX, maxX do
		for y = minY, maxY do
			for z = minZ, maxZ do
				local bType = grid[x][y][z]
				local def = GameConfig.BLOCKS[bType]
				if def and def.XRay and (not onlyRare or def.IsRare) then
					if onlyRare and def.IsBait then
						continue
					end
					local wp = GameConfig.GridToWorld(x, y, z)
					local d = (wp - pos).Magnitude
					if d <= radiusStuds then
						local k = cellKey(x, y, z)
						local exposed = (partMap[k] ~= nil)
						if def.IsBait or not (exposed and d < 8) then
							includedKeys[k] = true
							table.insert(results, {
								key = k,
								pos = wp,
								oreType = def.DisplayAs or bType,
								dist = d,
								prio = def.IsBait and -1 or (def.IsRare and 0 or 1),
							})
						end
					end
				end
			end
		end
	end

	-- Always include active Admin Bait Veins on Cheater X-Ray regardless of range or ore cap!
	if not onlyRare then
		local baitDef = GameConfig.BLOCKS.BaitDiamond
		local baitDisplay = (baitDef and baitDef.DisplayAs) or "Diamond"
		for k, b in pairs(baitOres) do
			if not includedKeys[k] and grid[b.gx] and grid[b.gx][b.gy] and grid[b.gx][b.gy][b.gz] == "BaitDiamond" then
				local d = (b.worldPos - pos).Magnitude
				includedKeys[k] = true
				table.insert(results, {
					key = k,
					pos = b.worldPos,
					oreType = baitDisplay,
					dist = d,
					prio = -1,
				})
			end
		end
	end

	table.sort(results, function(a, b)
		if a.prio ~= b.prio then return a.prio < b.prio end
		return a.dist < b.dist
	end)
	local cap = onlyRare and 360 or 220
	local count = math.min(#results, cap)
	local out = table.create(count)
	for i = 1, count do
		local r = results[i]
		out[i] = {
			key = r.key,
			pos = r.pos,
			oreType = r.oreType,
		}
	end
	return out
end

function VoxelMineService.FindBestCheaterTarget(pos: Vector3)
	local bestBait = nil
	local bestBaitDist = 64
	for _, b in pairs(baitOres) do
		local d = (b.worldPos - pos).Magnitude
		if d < bestBaitDist then
			bestBaitDist = d
			bestBait = {gx = b.gx, gy = b.gy, gz = b.gz, worldPos = b.worldPos, isBait = true}
		end
	end
	if bestBait then return bestBait end

	local ores = VoxelMineService.GetHiddenOresNear(pos, 64, true)
	for _, o in ipairs(ores) do
		if o.oreType == "Diamond" or o.oreType == "Emerald" then
			local gx, gy, gz = GameConfig.WorldToGrid(o.pos)
			return {gx = gx, gy = gy, gz = gz, worldPos = o.pos, isBait = false}
		end
	end
	if #ores > 0 then
		local gx, gy, gz = GameConfig.WorldToGrid(ores[1].pos)
		return {gx = gx, gy = gy, gz = gz, worldPos = ores[1].pos, isBait = false}
	end
	return nil
end

function VoxelMineService.FindAdjacentSolid(gx: number, gy: number, gz: number, preferDir: Vector3?)
	local candidates = {}
	for _, n in ipairs(NEIGHBORS) do
		local nx, ny, nz = gx + n[1], gy + n[2], gz + n[3]
		if nx > 1 and nx < GX and ny >= 2 and ny <= GY - 3 and nz > 1 and nz < GZ then
			local bType = grid[nx][ny][nz]
			if bType ~= "Air" and bType ~= "Bedrock" and bType ~= "WoodPlank" then
				local score = math.random() * 0.4
				if preferDir then
					local v = Vector3.new(n[1], n[2], n[3]).Unit
					score += v:Dot(preferDir.Unit) * 2.0
				end
				if bType == "Coal" or bType == "Iron" or bType == "Gold" or bType == "Diamond" or bType == "Emerald" then
					score += 0.85
				end
				table.insert(candidates, {gx = nx, gy = ny, gz = nz, score = score})
			end
		end
	end
	if #candidates == 0 then return nil end
	table.sort(candidates, function(a, b) return a.score > b.score end)
	return candidates[1]
end

function VoxelMineService.GetStartZoneSpawns(): {Vector3}
	local list = {}
	for _, p in ipairs(startZoneSpawns) do
		table.insert(list, p)
	end
	if #list == 0 then
		table.insert(list, adminSpawnPos)
	end
	for i = #list, 2, -1 do
		local j = math.random(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

function VoxelMineService.GetShredderPosition(): Vector3
	return shredderPos
end

function VoxelMineService.GetShredderPrompt(): ProximityPrompt?
	return shredderPrompt
end

function VoxelMineService.GetTraderPosition(): Vector3
	return traderPos
end

function VoxelMineService.GetTraderPrompt(): ProximityPrompt?
	return traderPrompt
end

function VoxelMineService.PlayShredderEffect(oreColors: {Color3}?)
	local colors = (oreColors and #oreColors > 0) and oreColors or {Color3.fromRGB(255, 204, 48)}
	local origin = shredderPos + Vector3.new(0, 1.8, 0)
	for i = 1, math.min(18, math.max(8, #colors * 3)) do
		local col = colors[((i - 1) % #colors) + 1]
		local chip = Instance.new("Part")
		chip.Name = "ShredderSpark"
		chip.Size = Vector3.new(0.55, 0.55, 0.55)
		chip.Color = col
		chip.Material = Enum.Material.Neon
		chip.CanCollide = false
		chip.CanQuery = false
		chip.Position = origin + Vector3.new(math.random(-22, 22) / 10, math.random(-2, 6) / 10, math.random(-22, 22) / 10)
		chip.AssemblyLinearVelocity = Vector3.new(math.random(-14, 14), math.random(10, 22), math.random(-14, 14))
		chip.Parent = Workspace
		Debris:AddItem(chip, 0.55)
	end
	if shredderLight and shredderLight.Parent then
		local origCol = shredderLight.Color
		local origBright = shredderLight.Brightness
		shredderLight.Color = colors[1]
		shredderLight.Brightness = 2.4
		task.delay(0.35, function()
			if shredderLight and shredderLight.Parent then
				shredderLight.Color = origCol
				shredderLight.Brightness = origBright
			end
		end)
	end
end

function VoxelMineService.GetCavernSpawns(): {Vector3}
	local list = {}
	for _, p in ipairs(spawnPoints) do
		table.insert(list, p)
	end
	if #list == 0 then
		table.insert(list, adminSpawnPos)
	end
	for i = #list, 2, -1 do
		local j = math.random(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

function VoxelMineService.GetRandomSafeSpawn(): Vector3
	local list = VoxelMineService.GetCavernSpawns()
	return list[1]
end

function VoxelMineService.GetAdminSpawn(): Vector3
	return adminSpawnPos
end

return VoxelMineService
