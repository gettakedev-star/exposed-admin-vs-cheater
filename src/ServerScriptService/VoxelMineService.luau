-- Server-authoritative Surface-Reveal Voxel Mine Engine (Expanded 36x20x36 Multi-Level Architectural Mine!)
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

local mineFolder: Folder = Workspace:WaitForChild("VoxelMine")
local oreTemplates: Folder? = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("OreTemplates")

local NEIGHBORS = {
	{1, 0, 0}, {-1, 0, 0},
	{0, 1, 0}, {0, -1, 0},
	{0, 0, 1}, {0, 0, -1},
}

local function cellKey(x: number, y: number, z: number): string
	return string.format("%d_%d_%d", x, y, z)
end

local function inBounds(x: number, y: number, z: number): boolean
	return x >= 1 and x <= GX and y >= 1 and y <= GY and z >= 1 and z <= GZ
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

		-- Organic stone depth & mineral tint variation so caves look handcrafted!
		local h = ((x * 37 + y * 17 + z * 53) % 15) - 7
		local baseCol = def.Color
		if bType == "Stone" or bType == "Deepslate" then
			-- Subtle mossy tint inside NW Lush Cavern area
			if x <= 12 and z <= 12 and y >= 9 and y <= 15 and ((x + y + z) % 4 == 0) then
				p.Color = Color3.fromRGB(92 + h, 118 + h, 88 + h)
			else
				p.Color = Color3.fromRGB(
					math.clamp(math.floor(baseCol.R * 255) + h, 25, 220),
					math.clamp(math.floor(baseCol.G * 255) + h, 25, 220),
					math.clamp(math.floor(baseCol.B * 255) + h, 25, 220)
				)
			end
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

	p.Parent = mineFolder
	partMap[k] = p
end

-- ============================================================
-- ARCHITECTURAL MINE PROPS (Timber Arches, Rails, Lanterns, Crystals, Lava Pools)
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

local function spawnCavernTorch(parent: Instance, worldPos: Vector3, color: Color3?, brightness: number?)
	local stick = makeDecor(parent, "CavernTorch", Vector3.new(0.45, 2.0, 0.45), CFrame.new(worldPos), Color3.fromRGB(115, 76, 42), Enum.Material.Wood, false)
	local flameCol = color or Color3.fromRGB(255, 195, 70)
	local flame = makeDecor(parent, "Flame", Vector3.new(0.65, 0.65, 0.65), CFrame.new(worldPos + Vector3.new(0, 1.15, 0)), flameCol, Enum.Material.Neon, false)
	local pl = Instance.new("PointLight")
	pl.Color = flameCol
	pl.Brightness = brightness or 0.85
	pl.Range = 24
	pl.Parent = flame
	return stick
end

-- Authentic Minecraft-style wooden mineshaft arch (2 posts + overhead beam + hanging lantern!)
local function spawnTimberArch(parent: Instance, gx: number, floorY: number, gz: number, alongZ: boolean, addLantern: boolean)
	local center = GameConfig.GridToWorld(gx, floorY + 1, gz)
	local woodCol = Color3.fromRGB(112, 74, 42)
	local darkWood = Color3.fromRGB(82, 54, 30)
	local span = BS * 2 - 0.8 -- spans 2-wide corridor cleanly

	if alongZ then
		-- Corridor runs along Z, arch spans X
		makeDecor(parent, "PostL", Vector3.new(0.75, BS * 2.8, 0.75), CFrame.new(center + Vector3.new(-span * 0.5 + 1.8, 1.4, 0)), woodCol, Enum.Material.Wood, false)
		makeDecor(parent, "PostR", Vector3.new(0.75, BS * 2.8, 0.75), CFrame.new(center + Vector3.new(span * 0.5 + 2.2, 1.4, 0)), woodCol, Enum.Material.Wood, false)
		makeDecor(parent, "Beam",  Vector3.new(span + 1.2, 0.85, 0.9), CFrame.new(center + Vector3.new(2.0, BS * 1.45, 0)), darkWood, Enum.Material.Wood, false)
		if addLantern then
			local lPos = center + Vector3.new(2.0, BS * 1.15, 0)
			local lamp = makeDecor(parent, "HangingLantern", Vector3.new(0.85, 0.95, 0.85), CFrame.new(lPos), Color3.fromRGB(255, 205, 95), Enum.Material.Neon, false)
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 198, 110)
			pl.Brightness = 0.8
			pl.Range = 24
			pl.Parent = lamp
		end
	else
		-- Corridor runs along X, arch spans Z
		makeDecor(parent, "PostL", Vector3.new(0.75, BS * 2.8, 0.75), CFrame.new(center + Vector3.new(0, 1.4, -span * 0.5 + 1.8)), woodCol, Enum.Material.Wood, false)
		makeDecor(parent, "PostR", Vector3.new(0.75, BS * 2.8, 0.75), CFrame.new(center + Vector3.new(0, 1.4, span * 0.5 + 2.2)), woodCol, Enum.Material.Wood, false)
		makeDecor(parent, "Beam",  Vector3.new(0.9, 0.85, span + 1.2), CFrame.new(center + Vector3.new(0, BS * 1.45, 2.0)), darkWood, Enum.Material.Wood, false)
		if addLantern then
			local lPos = center + Vector3.new(0, BS * 1.15, 2.0)
			local lamp = makeDecor(parent, "HangingLantern", Vector3.new(0.85, 0.95, 0.85), CFrame.new(lPos), Color3.fromRGB(255, 205, 95), Enum.Material.Neon, false)
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 198, 110)
			pl.Brightness = 0.8
			pl.Range = 24
			pl.Parent = lamp
		end
	end
end

-- Steel Minecart Rails running cleanly on corridor floor
local function spawnRailSegment(parent: Instance, startPos: Vector3, endPos: Vector3)
	local delta = endPos - startPos
	local len = delta.Magnitude
	if len < 1 then return end
	local mid = (startPos + endPos) * 0.5
	local cf = CFrame.lookAt(mid, endPos)
	local railCol = Color3.fromRGB(160, 168, 182)
	local tieCol = Color3.fromRGB(95, 64, 38)

	makeDecor(parent, "RailL", Vector3.new(0.22, 0.16, len), cf * CFrame.new(-0.95, 0.08, 0), railCol, Enum.Material.Metal, false)
	makeDecor(parent, "RailR", Vector3.new(0.22, 0.16, len), cf * CFrame.new(0.95, 0.08, 0), railCol, Enum.Material.Metal, false)

	local numTies = math.floor(len / 3.2)
	for i = 0, numTies do
		local t = (i / math.max(1, numTies)) - 0.5
		makeDecor(parent, "Tie", Vector3.new(2.5, 0.12, 0.45), cf * CFrame.new(0, 0.04, t * len), tieCol, Enum.Material.Wood, false)
	end
end

-- Decorative Glowing Crystal Cluster (for Crystal Geode Grotto & Atrium accents)
local function spawnCrystalCluster(parent: Instance, basePos: Vector3, color: Color3)
	makeDecor(parent, "CrystalMain", Vector3.new(1.1, 3.8, 1.1), CFrame.new(basePos + Vector3.new(0, 1.6, 0)) * CFrame.Angles(math.rad(12), math.rad(25), math.rad(-8)), color, Enum.Material.Neon, false)
	makeDecor(parent, "CrystalSub1", Vector3.new(0.8, 2.5, 0.8), CFrame.new(basePos + Vector3.new(0.8, 1.1, 0.5)) * CFrame.Angles(math.rad(-22), math.rad(15), math.rad(24)), color, Enum.Material.Glass, false)
	makeDecor(parent, "CrystalSub2", Vector3.new(0.75, 2.2, 0.75), CFrame.new(basePos + Vector3.new(-0.7, 0.9, -0.5)) * CFrame.Angles(math.rad(24), math.rad(40), math.rad(-20)), color, Enum.Material.Ice, false)
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Brightness = 0.9
	pl.Range = 22
	pl.Parent = parent:FindFirstChild("CrystalMain") or parent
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

local function placeOreVein(oreType: string, cx: number, cy: number, cz: number, veinSize: number)
	local x, y, z = cx, cy, cz
	for _ = 1, veinSize do
		if x > 1 and x < GX and y > 1 and y < GY and z > 1 and z < GZ then
			if grid[x][y][z] == "Stone" or grid[x][y][z] == "Deepslate" then
				grid[x][y][z] = oreType
			end
		end
		local dir = NEIGHBORS[math.random(1, #NEIGHBORS)]
		x = math.clamp(x + dir[1], 2, GX - 1)
		y = math.clamp(y + dir[2], 2, GY - 1)
		z = math.clamp(z + dir[3], 2, GZ - 1)
	end
end

local function carveBox(x1: number, x2: number, y1: number, y2: number, z1: number, z2: number)
	for x = math.max(2, x1), math.min(GX - 1, x2) do
		for y = math.max(2, y1), math.min(GY - 1, y2) do
			for z = math.max(2, z1), math.min(GZ - 1, z2) do
				grid[x][y][z] = "Air"
			end
		end
	end
end

function VoxelMineService.GenerateMine()
	mineFolder:ClearAllChildren()
	table.clear(hpGrid)
	table.clear(partMap)
	table.clear(baitOres)
	table.clear(baitVeins)
	table.clear(spawnPoints)
	nextVeinId = 0
	grid = {}

	-- 1. Fill 36x20x36 grid in memory (Bedrock shell, Deepslate below y=9, Stone above)
	for x = 1, GX do
		grid[x] = {}
		for y = 1, GY do
			grid[x][y] = {}
			for z = 1, GZ do
				if x == 1 or x == GX or y == 1 or y == GY or z == 1 or z == GZ then
					grid[x][y][z] = "Bedrock"
				elseif y <= 9 then
					grid[x][y][z] = "Deepslate"
				else
					grid[x][y][z] = "Stone"
				end
			end
		end
	end

	-- 2. Scatter rich organic Ore Veins across the 3x larger map!
	for _ = 1, 130 do
		placeOreVein("Coal", math.random(2, GX - 1), math.random(7, GY - 2), math.random(2, GZ - 1), math.random(3, 6))
	end
	for _ = 1, 110 do
		placeOreVein("Iron", math.random(2, GX - 1), math.random(4, GY - 2), math.random(2, GZ - 1), math.random(3, 5))
	end
	for _ = 1, 80 do
		placeOreVein("Gold", math.random(2, GX - 1), math.random(3, 16), math.random(2, GZ - 1), math.random(2, 4))
	end
	for _ = 1, 68 do
		placeOreVein("Diamond", math.random(2, GX - 1), math.random(2, 15), math.random(2, GZ - 1), math.random(2, 5))
	end
	for _ = 1, 38 do
		placeOreVein("Emerald", math.random(3, GX - 2), math.random(2, 14), math.random(3, GZ - 2), math.random(2, 3))
	end

	-- 3. Carve Multi-Level Architectural Mine Layout!
	-- A) Grand Central Atrium (Upper Level: y=13..17, vaulted center at y=18)
	carveBox(15, 22, 13, 16, 15, 22)
	carveBox(16, 21, 17, 17, 16, 21)

	-- B) 4 Main Mineshaft Corridors (2 wide x 3 tall, y=13..15) radiating N/S/E/W
	carveBox(6, 31, 13, 15, 18, 19) -- West <-> East main shaft
	carveBox(18, 19, 13, 15, 6, 31) -- North <-> South main shaft

	-- C) Outer Perimeter Ring Mineshaft connecting all 4 wings on Upper Level
	carveBox(6, 31, 13, 15, 6, 7)   -- North ring
	carveBox(6, 31, 13, 15, 30, 31) -- South ring
	carveBox(6, 7, 13, 15, 6, 31)   -- West ring
	carveBox(30, 31, 13, 15, 6, 31) -- East ring

	-- D) 4 Unique Corner Chambers at varied depths!
	-- NW: Lush Mossy Cavern (Mid-Upper y=11..15)
	carveBox(5, 11, 11, 15, 5, 11)
	-- Step ramp from West/North ring (y=13) down into NW Lush Cavern (y=11)
	carveBox(12, 13, 12, 15, 6, 7)
	carveBox(6, 7, 12, 15, 12, 13)

	-- NE: Timber Ore Depot (Upper y=13..17)
	carveBox(26, 32, 13, 16, 5, 11)

	-- SW: Deep Crystal Geode Grotto (Deep Deepslate y=5..9)
	carveBox(5, 11, 5, 9, 26, 32)
	-- Stepped wide staircase descending from West corridor (x=6..7, y=13, z=19) down to SW Grotto (z=26, y=5)!
	for step = 0, 7 do
		local sy = 13 - step
		local sz = 19 + step
		carveBox(6, 7, sy, sy + 3, sz, sz + 1)
	end

	-- SE: Deep Magma Cavern (Deep Deepslate y=5..9)
	carveBox(26, 32, 5, 9, 26, 32)
	-- Stepped wide staircase descending from East corridor (x=30..31, y=13, z=19) down to SE Magma Cavern (z=26, y=5)!
	for step = 0, 7 do
		local sy = 13 - step
		local sz = 19 + step
		carveBox(30, 31, sy, sy + 3, sz, sz + 1)
	end

	-- E) Deep Deepslate Connecting Gallery linking SW Crystal Grotto <-> SE Magma Cavern (y=5..7, z=28..29)
	carveBox(11, 26, 5, 7, 28, 29)
	-- Central Deep Pocket off the Deep Gallery (y=5..8, x=17..20, z=24..28)
	carveBox(17, 20, 5, 8, 24, 29)

	-- Showcase starter ores on Atrium & Chamber walls so players immediately see rich veins!
	grid[14][14][17] = "Coal"
	grid[14][14][20] = "Iron"
	grid[23][14][17] = "Iron"
	grid[23][14][20] = "Gold"
	grid[17][14][14] = "Diamond"
	grid[20][14][14] = "Emerald"
	grid[8][6][25] = "Diamond"
	grid[29][6][25] = "Gold"
	grid[8][12][4] = "Emerald"

	-- 4. Instantiate ONLY surface-exposed blocks (yield occasionally so Studio never hitches!)
	local created = 0
	for x = 1, GX do
		for y = 1, GY do
			for z = 1, GZ do
				if isExposedToAir(x, y, z) then
					spawnBlockPart(x, y, z)
					created += 1
					if created % 320 == 0 then
						task.wait()
					end
				end
			end
		end
	end

	-- 5. Add Handcrafted Mine Architecture Props (Timber Arches, Minecart Rails, Crystals, Magma Glow, Lanterns!)
	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "MineArchitecture"
	decorFolder.Parent = mineFolder

	-- Wooden Timber Support Arches + Hanging Lanterns along main shafts!
	for _, zPos in ipairs({10, 14, 23, 27}) do
		spawnTimberArch(decorFolder, 18, 13, zPos, true, (zPos == 10 or zPos == 27))
	end
	for _, xPos in ipairs({10, 14, 23, 27}) do
		spawnTimberArch(decorFolder, xPos, 13, 18, false, (xPos == 10 or xPos == 27))
	end
	-- Timber Arches along Deep Deepslate Gallery
	for _, xPos in ipairs({14, 19, 23}) do
		spawnTimberArch(decorFolder, xPos, 5, 28, false, (xPos == 19))
	end

	-- Steel Minecart Tracks along Upper Cross Corridors & Atrium!
	local railY = GameConfig.GridToWorld(18, 13, 18).Y - BS * 0.5
	spawnRailSegment(decorFolder,
		Vector3.new(GameConfig.GridToWorld(7, 13, 18).X, railY, GameConfig.GridToWorld(18, 13, 18).Z + 2),
		Vector3.new(GameConfig.GridToWorld(30, 13, 18).X, railY, GameConfig.GridToWorld(18, 13, 18).Z + 2))
	spawnRailSegment(decorFolder,
		Vector3.new(GameConfig.GridToWorld(18, 13, 7).X + 2, railY, GameConfig.GridToWorld(18, 13, 7).Z),
		Vector3.new(GameConfig.GridToWorld(18, 13, 30).X + 2, railY, GameConfig.GridToWorld(18, 13, 30).Z))

	-- Grand Atrium Warm Corner Lanterns + Central Overhead Chandelier
	for _, c in ipairs({{15, 14, 15}, {22, 14, 15}, {15, 14, 22}, {22, 14, 22}}) do
		spawnCavernTorch(decorFolder, GameConfig.GridToWorld(c[1], c[2], c[3]), Color3.fromRGB(255, 200, 100), 0.8)
	end
	-- Outer Ring & Corner Chamber Lighting
	spawnCavernTorch(decorFolder, GameConfig.GridToWorld(8, 12, 8), Color3.fromRGB(115, 255, 145), 0.85) -- Lush green glow!
	spawnCavernTorch(decorFolder, GameConfig.GridToWorld(29, 14, 8), Color3.fromRGB(255, 205, 105), 0.9)  -- NE Depot warm glow!
	spawnCavernTorch(decorFolder, GameConfig.GridToWorld(18, 14, 6), Color3.fromRGB(255, 195, 95), 0.75)
	spawnCavernTorch(decorFolder, GameConfig.GridToWorld(18, 14, 31), Color3.fromRGB(255, 195, 95), 0.75)
	spawnCavernTorch(decorFolder, GameConfig.GridToWorld(6, 14, 18), Color3.fromRGB(255, 195, 95), 0.75)
	spawnCavernTorch(decorFolder, GameConfig.GridToWorld(31, 14, 18), Color3.fromRGB(255, 195, 95), 0.75)

	-- SW Crystal Geode Grotto Glowing Crystal Clusters!
	local grottoFloorY = GameConfig.GridToWorld(8, 5, 29).Y - BS * 0.5
	spawnCrystalCluster(decorFolder, Vector3.new(GameConfig.GridToWorld(6, 5, 27).X, grottoFloorY, GameConfig.GridToWorld(6, 5, 27).Z), Color3.fromRGB(48, 240, 255))
	spawnCrystalCluster(decorFolder, Vector3.new(GameConfig.GridToWorld(10, 5, 31).X, grottoFloorY, GameConfig.GridToWorld(10, 5, 31).Z), Color3.fromRGB(190, 95, 255))
	spawnCrystalCluster(decorFolder, Vector3.new(GameConfig.GridToWorld(6, 5, 31).X, grottoFloorY, GameConfig.GridToWorld(6, 5, 31).Z), Color3.fromRGB(65, 245, 255))

	-- SE Deep Magma Cavern Safe Glowing Lava Floor Pool (thin decorative magma pad under walkway!)
	local magmaCenter = GameConfig.GridToWorld(29, 5, 29)
	local magmaPad = makeDecor(decorFolder, "MagmaPoolGlow", Vector3.new(12, 0.25, 12), CFrame.new(magmaCenter.X, grottoFloorY + 0.12, magmaCenter.Z), Color3.fromRGB(255, 90, 18), Enum.Material.Neon, false)
	local magmaLight = Instance.new("PointLight")
	magmaLight.Color = Color3.fromRGB(255, 110, 30)
	magmaLight.Brightness = 1.2
	magmaLight.Range = 28
	magmaLight.Parent = magmaPad
	-- Safe basalt stepping bridge across magma glow
	makeDecor(decorFolder, "MagmaBridge", Vector3.new(14, 0.55, 4.5), CFrame.new(magmaCenter.X, grottoFloorY + 0.3, magmaCenter.Z), Color3.fromRGB(52, 54, 64), Enum.Material.Basalt, true)

	-- 6. Build 18 Spread-Out Guaranteed-Safe Random Spawn Spots Across the Entire Mine!
	local candidateSpawns = {
		{16, 13, 16}, {21, 13, 16}, {16, 13, 21}, {21, 13, 21}, -- Grand Atrium corners
		{8, 11, 8},   {9, 11, 6},                                -- NW Lush Mossy Cavern
		{29, 13, 8},  {27, 13, 10},                              -- NE Timber Ore Depot
		{8, 5, 29},   {10, 5, 27},                               -- SW Deep Crystal Geode Grotto
		{28, 5, 29},  {31, 5, 27},                               -- SE Deep Magma Cavern
		{18, 5, 28},  {19, 5, 26},                               -- Central Deep Deepslate Gallery
		{18, 13, 7},  {18, 13, 30},                              -- North & South Ring Intersections
		{7, 13, 18},  {30, 13, 18},                              -- West & East Ring Intersections
	}
	for _, sc in ipairs(candidateSpawns) do
		local sx, sy, sz = sc[1], sc[2], sc[3]
		if inBounds(sx, sy, sz) and grid[sx][sy][sz] == "Air" and inBounds(sx, sy + 1, sz) and grid[sx][sy + 1][sz] == "Air" then
			table.insert(spawnPoints, GameConfig.GridToWorld(sx, sy, sz))
		end
	end

	return created
end

function VoxelMineService.GetBlockType(gx: number, gy: number, gz: number): string?
	if not inBounds(gx, gy, gz) then return nil end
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
			hp = curHp,
			maxHp = def.Hardness,
			worldPos = worldPos,
			trueType = bType,
			displayType = def.DisplayAs or bType,
		}
	end

	-- Block broken!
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
			spawnBlockPart(nx, ny, nz)
		end
	end

	spawnDebrisBurst(worldPos, def.FleckColor or def.Color, def.IsRare == true)

	return {
		broke = true,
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

-- Admin places an ORGANIC MULTI-BLOCK Bait Diamond Vein (4-6 connected hidden blocks!) inside solid stone!
function VoxelMineService.PlaceBaitOre(originPos: Vector3, lookDir: Vector3)
	local activeVeins = 0
	for _ in pairs(baitVeins) do activeVeins += 1 end
	if activeVeins >= GameConfig.BAIT_MAX_ACTIVE then
		return nil, "Max active Bait Veins reached (" .. GameConfig.BAIT_MAX_ACTIVE .. ")!"
	end

	local dir = lookDir.Unit
	local seedX, seedY, seedZ = nil, nil, nil
	local fallbackExposed = nil

	for dist = 4, 44, 2 do
		local sample = originPos + dir * dist
		local gx, gy, gz = GameConfig.WorldToGrid(sample)
		if gx > 2 and gx < GX - 1 and gy > 1 and gy < GY - 1 and gz > 2 and gz < GZ - 1 then
			local bType = grid[gx][gy][gz]
			if bType == "Stone" or bType == "Deepslate" then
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
			if nx > 1 and nx < GX and ny > 1 and ny < GY and nz > 1 and nz < GZ then
				if (grid[nx][ny][nz] == "Stone" or grid[nx][ny][nz] == "Deepslate") and not isExposedToAir(nx, ny, nz) then
					seedX, seedY, seedZ = nx, ny, nz
					break
				end
			end
		end
	end

	if not seedX then
		return nil, "Aim toward a solid stone wall to hide a Bait Diamond Vein!"
	end

	local targetCount = math.random(GameConfig.BAIT_VEIN_MIN or 4, GameConfig.BAIT_VEIN_MAX or 6)
	nextVeinId += 1
	local veinId = nextVeinId
	local chosenList = {{gx = seedX, gy = seedY, gz = seedZ}}
	local chosenSet = {[cellKey(seedX, seedY, seedZ)] = true}

	local attempts = 0
	while #chosenList < targetCount and attempts < 45 do
		attempts += 1
		local anchor = chosenList[math.random(1, #chosenList)]
		local n = NEIGHBORS[math.random(1, #NEIGHBORS)]
		local nx, ny, nz = anchor.gx + n[1], anchor.gy + n[2], anchor.gz + n[3]
		if nx > 1 and nx < GX and ny > 1 and ny < GY and nz > 1 and nz < GZ then
			local nk = cellKey(nx, ny, nz)
			if not chosenSet[nk] then
				local bt = grid[nx][ny][nz]
				if (bt == "Stone" or bt == "Deepslate" or bt == "Coal" or bt == "Iron") and not isExposedToAir(nx, ny, nz) then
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

-- Returns nearby resources within limited range (supports onlyRare & skips right-in-face exposed blocks for comfortable gameplay!)
function VoxelMineService.GetHiddenOresNear(pos: Vector3, radiusStuds: number, onlyRare: boolean?)
	local cx, cy, cz = GameConfig.WorldToGrid(pos)
	local rCells = math.ceil(radiusStuds / BS)
	local minX, maxX = math.max(2, cx - rCells), math.min(GX - 1, cx + rCells)
	local minY, maxY = math.max(2, cy - rCells), math.min(GY - 1, cy + rCells)
	local minZ, maxZ = math.max(2, cz - rCells), math.min(GZ - 1, cz + rCells)

	local results = {}
	for x = minX, maxX do
		for y = minY, maxY do
			for z = minZ, maxZ do
				local bType = grid[x][y][z]
				local def = GameConfig.BLOCKS[bType]
				if def and def.XRay and (not onlyRare or def.IsRare) then
					-- Skip bait blocks for Admin's general resource vision since Admin already has dedicated Magenta Bait Vein markers!
					if onlyRare and def.IsBait then
						continue
					end
					local wp = GameConfig.GridToWorld(x, y, z)
					local d = (wp - pos).Magnitude
					if d <= radiusStuds then
						-- Skip already-exposed blocks right in your face (< 9 studs) so highlights never interfere with mining!
						local exposed = (partMap[cellKey(x, y, z)] ~= nil)
						if not (exposed and d < 9) then
							table.insert(results, {
								pos = wp,
								oreType = def.DisplayAs or bType,
								dist = d,
								prio = def.IsRare and 0 or 1,
							})
						end
					end
				end
			end
		end
	end

	table.sort(results, function(a, b)
		if a.prio ~= b.prio then return a.prio < b.prio end
		return a.dist < b.dist
	end)
	local cap = onlyRare and 64 or 100
	if #results > cap then
		local trimmed = {}
		for i = 1, cap do trimmed[i] = results[i] end
		return trimmed
	end
	return results
end

-- Helper for Cheater Bot AI: prioritizes Admin Bait Ores within 56 studs, else nearest Diamond/Emerald/Gold!
function VoxelMineService.FindBestCheaterTarget(pos: Vector3)
	local bestBait = nil
	local bestBaitDist = 56
	for _, b in pairs(baitOres) do
		local d = (b.worldPos - pos).Magnitude
		if d < bestBaitDist then
			bestBaitDist = d
			bestBait = {gx = b.gx, gy = b.gy, gz = b.gz, worldPos = b.worldPos, isBait = true}
		end
	end
	if bestBait then return bestBait end

	local ores = VoxelMineService.GetHiddenOresNear(pos, 56, true)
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
			if bType ~= "Air" and bType ~= "Bedrock" then
				local score = math.random() * 0.4
				if preferDir then
					local v = Vector3.new(n[1], n[2], n[3]).Unit
					score += v:Dot(preferDir.Unit) * 2.0
				end
				if bType == "Coal" or bType == "Iron" or bType == "Gold" or bType == "Diamond" then
					score += 0.8
				end
				table.insert(candidates, {gx = nx, gy = ny, gz = nz, score = score})
			end
		end
	end
	if #candidates == 0 then return nil end
	table.sort(candidates, function(a, b) return a.score > b.score end)
	return candidates[1]
end

-- Returns a freshly SHUFFLED list of spread-out safe random spawns across the entire mine!
function VoxelMineService.GetCavernSpawns(): {Vector3}
	local list = {}
	for _, p in ipairs(spawnPoints) do
		table.insert(list, p)
	end
	if #list == 0 then
		table.insert(list, GameConfig.GridToWorld(18, 13, 18))
	end
	-- Fisher-Yates shuffle so every round & player spawns in a random part of the mine!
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
	return GameConfig.GridToWorld(18, 15, 18)
end

return VoxelMineService
