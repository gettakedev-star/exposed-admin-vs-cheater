-- Server-authoritative Surface-Reveal Voxel Mine Engine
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
		-- Deterministic 90-degree rotation per cell so every ore block in a cluster looks organic!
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
		p.Color = def.Color
		p.Material = def.Material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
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

local function spawnCavernTorch(worldPos: Vector3)
	local stick = Instance.new("Part")
	stick.Name = "CavernTorch"
	stick.Anchored = true
	stick.CanCollide = false
	stick.Size = Vector3.new(0.45, 2.0, 0.45)
	stick.Position = worldPos
	stick.Color = Color3.fromRGB(115, 76, 42)
	stick.Material = Enum.Material.Wood
	stick.Parent = mineFolder

	local flame = Instance.new("Part")
	flame.Name = "Flame"
	flame.Anchored = true
	flame.CanCollide = false
	flame.Size = Vector3.new(0.65, 0.65, 0.65)
	flame.Position = worldPos + Vector3.new(0, 1.15, 0)
	flame.Color = Color3.fromRGB(255, 195, 70)
	flame.Material = Enum.Material.Neon
	flame.Parent = stick

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 195, 110)
	pl.Brightness = 0.85
	pl.Range = 22
	pl.Parent = flame
end

local function spawnDebrisBurst(worldPos: Vector3, color: Color3, isRare: boolean)
	local count = isRare and 6 or 4
	for i = 1, count do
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

function VoxelMineService.GenerateMine()
	-- Clear old mine cleanly
	mineFolder:ClearAllChildren()
	table.clear(hpGrid)
	table.clear(partMap)
	table.clear(baitOres)
	table.clear(baitVeins)
	nextVeinId = 0
	grid = {}

	-- 1. Fill 3D grid in pure Luau memory (super fast!)
	for x = 1, GX do
		grid[x] = {}
		for y = 1, GY do
			grid[x][y] = {}
			for z = 1, GZ do
				if x == 1 or x == GX or y == 1 or y == GY or z == 1 or z == GZ then
					grid[x][y][z] = "Bedrock"
				elseif y <= 6 then
					grid[x][y][z] = "Deepslate"
				else
					grid[x][y][z] = "Stone"
				end
			end
		end
	end

	-- 2. Scatter rich organic Ore Veins across depths (matching higher quotas!)
	-- Coal veins (everywhere)
	for _ = 1, 60 do
		placeOreVein("Coal", math.random(2, GX - 1), math.random(5, GY - 2), math.random(2, GZ - 1), math.random(3, 6))
	end
	-- Iron veins (mid & upper)
	for _ = 1, 52 do
		placeOreVein("Iron", math.random(2, GX - 1), math.random(3, GY - 2), math.random(2, GZ - 1), math.random(3, 5))
	end
	-- Gold veins (mid & upper)
	for _ = 1, 38 do
		placeOreVein("Gold", math.random(2, GX - 1), math.random(3, 14), math.random(2, GZ - 1), math.random(2, 4))
	end
	-- Diamond veins (hidden behind walls & deep — 2 to 5 blocks organic veins!)
	for _ = 1, 32 do
		placeOreVein("Diamond", math.random(2, GX - 1), math.random(2, 13), math.random(2, GZ - 1), math.random(2, 5))
	end
	-- Emerald veins (hidden treasures — 2 to 3 blocks)
	for _ = 1, 18 do
		placeOreVein("Emerald", math.random(3, GX - 2), math.random(2, 12), math.random(3, GZ - 2), math.random(2, 3))
	end

	-- 3. Carve Welcoming Central Starter Cavern + 4 Starter Branches (high ceiling so camera feels great!)
	for x = 10, 15 do
		for y = 11, 14 do
			for z = 10, 15 do
				grid[x][y][z] = "Air"
			end
		end
	end
	-- 4 starter branches (North, South, East, West, 2 blocks wide x 3 tall)
	for i = 6, 19 do
		for y = 11, 13 do
			grid[i][y][12] = "Air"
			grid[i][y][13] = "Air"
			grid[12][y][i] = "Air"
			grid[13][y][i] = "Air"
		end
	end
	-- Carve a starter stairway shaft down to mid-depth on North-East corner so players can explore deeper easily
	for step = 0, 5 do
		local sy = 11 - step
		local sx = 15 + math.min(step, 3)
		for dy = 0, 2 do
			if sy + dy >= 2 and sy + dy < GY then
				grid[sx][sy + dy][12] = "Air"
				grid[sx][sy + dy][13] = "Air"
			end
		end
	end

	-- Guarantee visible starter showcase ores on cavern walls so players immediately see the upgraded 3D ore models!
	grid[9][12][11] = "Coal"
	grid[9][12][14] = "Iron"
	grid[16][12][11] = "Iron"
	grid[16][12][14] = "Gold"
	grid[11][12][9] = "Diamond"
	grid[14][12][9] = "Emerald"
	grid[14][12][16] = "Gold"
	grid[11][12][16] = "Coal"

	-- 4. Instantiate ONLY surface-exposed blocks (yield occasionally to stay smooth)
	local created = 0
	for x = 1, GX do
		for y = 1, GY do
			for z = 1, GZ do
				if isExposedToAir(x, y, z) then
					spawnBlockPart(x, y, z)
					created += 1
					if created % 250 == 0 then
						task.wait()
					end
				end
			end
		end
	end

	-- 5. Place balanced warm glowing voxel torches around starter cavern & branches
	local torchCoords = {
		{10, 12, 10}, {15, 12, 15},
		{7, 12, 12}, {18, 12, 13},
		{12, 12, 7}, {13, 12, 18},
		{17, 7, 12},
	}
	for _, tc in ipairs(torchCoords) do
		spawnCavernTorch(GameConfig.GridToWorld(tc[1], tc[2], tc[3]))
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

	-- Reveal up to 6 newly exposed neighbor blocks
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
-- Looks 100% like a natural jackpot Diamond Motherlode on X-Ray to heavily tempt the Cheater!
function VoxelMineService.PlaceBaitOre(originPos: Vector3, lookDir: Vector3)
	-- Count active bait veins
	local activeVeins = 0
	for _ in pairs(baitVeins) do activeVeins += 1 end
	if activeVeins >= GameConfig.BAIT_MAX_ACTIVE then
		return nil, "Max active Bait Veins reached (" .. GameConfig.BAIT_MAX_ACTIVE .. ")!"
	end

	local dir = lookDir.Unit
	local seedX, seedY, seedZ = nil, nil, nil
	local fallbackExposed = nil

	-- March along look ray up to 40 studs looking for an unexposed (sealed) Stone/Deepslate block
	for dist = 4, 40, 2 do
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

	-- If ray only touched exposed stone, step 1 block deeper into solid stone behind it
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

	-- Grow an organic, irregular branching vein of 4 to 6 hidden BaitDiamond blocks!
	local targetCount = math.random(GameConfig.BAIT_VEIN_MIN or 4, GameConfig.BAIT_VEIN_MAX or 6)
	nextVeinId += 1
	local veinId = nextVeinId
	local chosenList = {{gx = seedX, gy = seedY, gz = seedZ}}
	local chosenSet = {[cellKey(seedX, seedY, seedZ)] = true}

	local attempts = 0
	while #chosenList < targetCount and attempts < 45 do
		attempts += 1
		-- Pick a random existing cell in the cluster (favors organic branching/L-shapes over straight lines or boxes)
		local anchor = chosenList[math.random(1, #chosenList)]
		local n = NEIGHBORS[math.random(1, #NEIGHBORS)]
		local nx, ny, nz = anchor.gx + n[1], anchor.gy + n[2], anchor.gz + n[3]
		if nx > 1 and nx < GX and ny > 1 and ny < GY and nz > 1 and nz < GZ then
			local nk = cellKey(nx, ny, nz)
			if not chosenSet[nk] then
				local bt = grid[nx][ny][nz]
				-- Strictly stay sealed inside solid stone (not touching air!) so Normal Diggers don't stumble onto it immediately
				if (bt == "Stone" or bt == "Deepslate" or bt == "Coal" or bt == "Iron") and not isExposedToAir(nx, ny, nz) then
					chosenSet[nk] = true
					table.insert(chosenList, {gx = nx, gy = ny, gz = nz})
				end
			end
		end
	end

	-- Commit the organic vein into the server voxel grid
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

	local centerPos = sumPos / #chosenList
	return {
		veinId = veinId,
		count = #chosenList,
		worldPos = centerPos,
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

-- Returns ALL nearby resources within limited range for Cheater's X-Ray Pulse (BaitDiamond disguised as Diamond!)
function VoxelMineService.GetHiddenOresNear(pos: Vector3, radiusStuds: number)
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
				if def and def.XRay then
					local wp = GameConfig.GridToWorld(x, y, z)
					local d = (wp - pos).Magnitude
					if d <= radiusStuds then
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

	-- Prioritize rare veins first if there are very many blocks, then closest first!
	table.sort(results, function(a, b)
		if a.prio ~= b.prio then return a.prio < b.prio end
		return a.dist < b.dist
	end)
	if #results > 120 then
		local trimmed = {}
		for i = 1, 120 do trimmed[i] = results[i] end
		return trimmed
	end
	return results
end

-- Helper for Cheater Bot AI: prioritizes Admin Bait Ores within 44 studs, else nearest Diamond/Emerald/Gold!
function VoxelMineService.FindBestCheaterTarget(pos: Vector3)
	local bestBait = nil
	local bestBaitDist = 44
	for _, b in pairs(baitOres) do
		local d = (b.worldPos - pos).Magnitude
		if d < bestBaitDist then
			bestBaitDist = d
			bestBait = {gx = b.gx, gy = b.gy, gz = b.gz, worldPos = b.worldPos, isBait = true}
		end
	end
	if bestBait then return bestBait end

	local ores = VoxelMineService.GetHiddenOresNear(pos, 48)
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

-- Find an exposed mineable block near a world position (for Bot Miners)
function VoxelMineService.FindAdjacentSolid(gx: number, gy: number, gz: number, preferDir: Vector3?)
	local candidates = {}
	for _, n in ipairs(NEIGHBORS) do
		local nx, ny, nz = gx + n[1], gy + n[2], gz + n[3]
		-- Stay within walkable mining layer bounds (don't dig straight up into ceiling or bedrock)
		if nx > 1 and nx < GX and ny >= 2 and ny <= 13 and nz > 1 and nz < GZ then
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

function VoxelMineService.GetCavernSpawns(): {Vector3}
	return {
		GameConfig.GridToWorld(11, 11, 11),
		GameConfig.GridToWorld(14, 11, 11),
		GameConfig.GridToWorld(11, 11, 14),
		GameConfig.GridToWorld(14, 11, 14),
		GameConfig.GridToWorld(12, 11, 8),
		GameConfig.GridToWorld(13, 11, 17),
		GameConfig.GridToWorld(8, 11, 12),
		GameConfig.GridToWorld(17, 11, 13),
	}
end

function VoxelMineService.GetAdminSpawn(): Vector3
	return GameConfig.GridToWorld(12, 12, 12)
end

return VoxelMineService

