-- Blocky Minecraft-Style NPC Bot Miners (Backfills small/solo servers + AI Cheater & Courtroom Jury!)
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))
local VoxelMineService = require(script.Parent:WaitForChild("VoxelMineService"))

local BotMinerService = {}
local botsFolder: Folder = Workspace:WaitForChild("BotMiners")

local BOT_PRESETS = {
	{Name = "Miner_Steve", Shirt = Color3.fromRGB(48, 162, 198), Pants = Color3.fromRGB(58, 66, 135), Helmet = Color3.fromRGB(245, 200, 45)},
	{Name = "Miner_Alex",  Shirt = Color3.fromRGB(92, 178, 72),  Pants = Color3.fromRGB(110, 74, 48), Helmet = Color3.fromRGB(245, 130, 45)},
	{Name = "Miner_Noob",  Shirt = Color3.fromRGB(45, 115, 235), Pants = Color3.fromRGB(108, 185, 58), Helmet = Color3.fromRGB(255, 225, 65)},
	{Name = "Miner_Pro",   Shirt = Color3.fromRGB(175, 58, 195), Pants = Color3.fromRGB(45, 48, 58),  Helmet = Color3.fromRGB(65, 235, 255)},
	{Name = "Miner_Rex",   Shirt = Color3.fromRGB(215, 68, 62),  Pants = Color3.fromRGB(54, 58, 72),  Helmet = Color3.fromRGB(235, 235, 245)},
}

export type BotRecord = {
	Id: string,
	DisplayName: string,
	Model: Model,
	Root: BasePart,
	PickArm: BasePart,
	IsCheater: boolean,
	Alive: boolean,
	Frozen: boolean,
	TargetOre: any?,
	WanderDir: Vector3,
}

local activeBots: {[string]: BotRecord} = {}
local runningLoop = false
local onBotMineCallback: ((bot: BotRecord, result: any, usedFastMine: boolean) -> ())? = nil
local onBotMoveCallback: ((bot: BotRecord, pos: Vector3) -> ())? = nil
local getBotInvCountCallback: ((bot: BotRecord) -> number)? = nil
local onBotDepositCallback: ((bot: BotRecord) -> ())? = nil

local function makeWelded(parent: Instance, root: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = root.CFrame * offset
	p.Parent = parent

	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	return p
end

local function createBotRig(botId: string, preset, spawnPos: Vector3): (Model, BasePart, BasePart)
	local model = Instance.new("Model")
	model.Name = preset.Name
	model:SetAttribute("ActorId", botId)
	model:SetAttribute("IsBot", true)

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2.2, 4.8, 1.4)
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.CFrame = CFrame.new(spawnPos)
	root.Parent = model

	-- Blocky Torso, Legs, Arms, Head
	makeWelded(model, root, "Torso",    Vector3.new(2.0, 2.0, 1.0), CFrame.new(0, 0.3, 0), preset.Shirt)
	makeWelded(model, root, "LeftLeg",  Vector3.new(0.9, 1.9, 0.9), CFrame.new(-0.5, -1.65, 0), preset.Pants)
	makeWelded(model, root, "RightLeg", Vector3.new(0.9, 1.9, 0.9), CFrame.new(0.5, -1.65, 0), preset.Pants)
	makeWelded(model, root, "LeftArm",  Vector3.new(0.85, 1.9, 0.85), CFrame.new(-1.45, 0.35, 0), preset.Shirt)
	local rightArm = makeWelded(model, root, "RightArm", Vector3.new(0.85, 1.9, 0.85), CFrame.new(1.45, 0.35, -0.3) * CFrame.Angles(math.rad(35), 0, 0), preset.Shirt)

	-- Head + Eyes + Hardhat with glowing Headlamp!
	local head = makeWelded(model, root, "Head", Vector3.new(1.75, 1.75, 1.75), CFrame.new(0, 2.2, 0), Color3.fromRGB(238, 198, 158))
	makeWelded(model, root, "EyeL", Vector3.new(0.26, 0.26, 0.1), CFrame.new(-0.35, 2.3, -0.9), Color3.fromRGB(25, 28, 36))
	makeWelded(model, root, "EyeR", Vector3.new(0.26, 0.26, 0.1), CFrame.new(0.35, 2.3, -0.9), Color3.fromRGB(25, 28, 36))
	makeWelded(model, root, "Helmet", Vector3.new(1.98, 0.65, 1.98), CFrame.new(0, 2.95, 0), preset.Helmet, Enum.Material.Metal)
	local lamp = makeWelded(model, root, "Headlamp", Vector3.new(0.55, 0.42, 0.25), CFrame.new(0, 2.95, -1.04), Color3.fromRGB(255, 245, 175), Enum.Material.Neon)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 235, 180)
	pl.Brightness = 0.35
	pl.Range = 11
	pl.Parent = lamp

	-- Blocky Pickaxe held in Right Hand
	makeWelded(model, root, "PickShaft", Vector3.new(0.24, 2.1, 0.24), CFrame.new(1.45, 0.2, -1.2) * CFrame.Angles(math.rad(-65), 0, 0), Color3.fromRGB(128, 86, 46), Enum.Material.Wood)
	makeWelded(model, root, "PickHead",  Vector3.new(0.3, 0.38, 1.65), CFrame.new(1.45, 0.9, -2.05) * CFrame.Angles(math.rad(-65), 0, 0), Color3.fromRGB(190, 200, 212), Enum.Material.Metal)

	-- Classic Sharp Minecraft Overhead Nameplate
	local bb = Instance.new("BillboardGui")
	bb.Name = "NameTag"
	bb.Size = UDim2.fromOffset(118, 24)
	bb.StudsOffset = Vector3.new(0, 2.0, 0)
	bb.MaxDistance = 64
	bb.LightInfluence = 0
	bb.Parent = head

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
	bg.BackgroundTransparency = 0.22
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(8, 8, 12)
	st.Thickness = 1.5
	st.LineJoinMode = Enum.LineJoinMode.Miter
	st.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -8, 1, -4)
	lbl.Position = UDim2.new(0, 4, 0, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = preset.Name
	lbl.TextColor3 = Color3.fromRGB(246, 248, 252)
	lbl.TextStrokeColor3 = Color3.fromRGB(8, 8, 12)
	lbl.TextStrokeTransparency = 0.08
	lbl.Font = Enum.Font.Arcade
	lbl.TextScaled = true
	lbl.Parent = bg
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 13
	tc.MinTextSize = 8
	tc.Parent = lbl

	model.PrimaryPart = root
	model.Parent = botsFolder
	return model, root, rightArm
end

function BotMinerService.ClearBots()
	runningLoop = false
	table.clear(activeBots)
	botsFolder:ClearAllChildren()
end

function BotMinerService.SpawnBots(count: number, needBotCheater: boolean, spawns: {Vector3}, onMine, onMove, getInvCount, onDeposit)
	BotMinerService.ClearBots()
	onBotMineCallback = onMine
	onBotMoveCallback = onMove
	getBotInvCountCallback = getInvCount
	onBotDepositCallback = onDeposit

	local cheaterIndex = needBotCheater and math.random(1, math.max(1, count)) or -1

	for i = 1, math.min(count, #BOT_PRESETS) do
		local botId = "BOT_" .. i
		local preset = BOT_PRESETS[i]
		local sp = spawns[((i - 1) % #spawns) + 1] + Vector3.new(0, 0.5, 0)
		local model, root, arm = createBotRig(botId, preset, sp)

		local dirs = {Vector3.new(1,0,0), Vector3.new(-1,0,0), Vector3.new(0,0,1), Vector3.new(0,0,-1)}
		activeBots[botId] = {
			Id = botId,
			DisplayName = preset.Name,
			Model = model,
			Root = root,
			PickArm = arm,
			IsCheater = (i == cheaterIndex),
			Alive = true,
			Frozen = false,
			TargetOre = nil,
			WanderDir = dirs[math.random(1, #dirs)],
		}
	end

	runningLoop = true
	task.spawn(function()
		local stepTick = 0
		while runningLoop do
			task.wait(0.95)
			stepTick += 1
			for _, bot in pairs(activeBots) do
				if not runningLoop then break end
				if bot.Alive and not bot.Frozen and bot.Model.Parent then
					local pos = bot.Root.Position
					local gx, gy, gz = GameConfig.WorldToGrid(pos)
					local preferDir = bot.WanderDir
					local usedFastMine = false
					local invCount = getBotInvCountCallback and getBotInvCountCallback(bot) or 0
					local bagFull = (invCount >= (GameConfig.INVENTORY_MAX_SLOTS or 5))
					local returningToShredder = false
					local shredPos = VoxelMineService.GetShredderPosition()

					-- If bot's 5-slot ore bag is full, walk/tunnel back to the Central Shredder and deposit!
					if bagFull then
						local toShred = shredPos - pos
						if toShred.Magnitude <= 11 then
							if onBotDepositCallback then
								onBotDepositCallback(bot)
							end
							continue
						else
							returningToShredder = true
							preferDir = toShred.Unit
						end
					elseif bot.IsCheater then
						if stepTick % 4 == 0 or not bot.TargetOre or VoxelMineService.GetBlockType(bot.TargetOre.gx, bot.TargetOre.gy, bot.TargetOre.gz) == "Air" then
							bot.TargetOre = VoxelMineService.FindBestCheaterTarget(pos)
						end
						if bot.TargetOre then
							local delta = bot.TargetOre.worldPos - pos
							if delta.Magnitude > 1 then
								preferDir = delta.Unit
							end
						end
						if math.random() < 0.28 then
							usedFastMine = true
						end
					else
						if math.random() < 0.12 then
							local dirs = {Vector3.new(1,0,0), Vector3.new(-1,0,0), Vector3.new(0,0,1), Vector3.new(0,0,-1)}
							bot.WanderDir = dirs[math.random(1, #dirs)]
						end
						preferDir = bot.WanderDir
					end

					-- Decide whether to step into an open Air cell toward preferDir or mine a solid block in front!
					local stepX = math.abs(preferDir.X) >= math.abs(preferDir.Z) and (preferDir.X >= 0 and 1 or -1) or 0
					local stepZ = math.abs(preferDir.Z) > math.abs(preferDir.X) and (preferDir.Z >= 0 and 1 or -1) or 0
					local stepY = 0
					if returningToShredder then
						local _, sy, _ = GameConfig.WorldToGrid(shredPos)
						if math.abs(sy - gy) >= 1 and math.random() < 0.5 then
							stepY = (sy > gy) and 1 or -1
							stepX, stepZ = 0, 0
						end
					elseif bot.IsCheater and bot.TargetOre and math.abs(bot.TargetOre.gy - gy) >= 1 and math.random() < 0.45 then
						stepY = (bot.TargetOre.gy > gy) and 1 or -1
						stepX, stepZ = 0, 0
					end

					local tx, ty, tz = gx + stepX, math.clamp(gy + stepY, 2, GameConfig.GRID_Y - 3), gz + stepZ
					local nextType = VoxelMineService.GetBlockType(tx, ty, tz)

					-- Step UP 1 block automatically onto sloped procedural shaft ramps or ledges!
					if stepY == 0 and nextType and nextType ~= "Air" and ty + 2 <= GameConfig.GRID_Y - 2 then
						if VoxelMineService.GetBlockType(tx, ty + 1, tz) == "Air"
							and VoxelMineService.GetBlockType(tx, ty + 2, tz) == "Air" then
							ty += 1
							nextType = "Air"
						end
					end

					if nextType == "Air" then
						-- Follow downward shaft ramps (1 block drop) and prevent innocent bots from floating in mid-air over caves/pits!
						local below1 = (ty > 2) and VoxelMineService.GetBlockType(tx, ty - 1, tz) or "Bedrock"
						local canStep = true
						if below1 == "Air" then
							local below2 = (ty > 3) and VoxelMineService.GetBlockType(tx, ty - 2, tz) or "Bedrock"
							if below2 ~= "Air" then
								ty -= 1 -- 1-block downward corridor slope
							elseif bot.IsCheater then
								while ty > 2 and VoxelMineService.GetBlockType(tx, ty - 1, tz) == "Air" do
									ty -= 1
								end
							else
								-- Deep drop off a trestle bridge or pit edge: turn around safely!
								canStep = false
								local dirs = {Vector3.new(1,0,0), Vector3.new(-1,0,0), Vector3.new(0,0,1), Vector3.new(0,0,-1)}
								bot.WanderDir = dirs[math.random(1, #dirs)]
							end
						end

						if canStep then
							local nextPos = GameConfig.GridToWorld(tx, ty, tz) + Vector3.new(0, 0.5, 0)
							local lookTarget = Vector3.new(nextPos.X, pos.Y, nextPos.Z)
							if (lookTarget - pos).Magnitude > 0.1 then
								bot.Model:PivotTo(CFrame.lookAt(nextPos, nextPos + (lookTarget - pos).Unit))
							else
								bot.Model:PivotTo(CFrame.new(nextPos))
							end
							if onBotMoveCallback then
								onBotMoveCallback(bot, nextPos)
							end
						end
					elseif nextType and nextType ~= "Bedrock" and nextType ~= "WoodPlank" then
						-- Face the block and mine it!
						local bWorld = GameConfig.GridToWorld(tx, ty, tz)
						local flatTarget = Vector3.new(bWorld.X, pos.Y, bWorld.Z)
						if (flatTarget - pos).Magnitude > 0.1 then
							bot.Model:PivotTo(CFrame.lookAt(pos, flatTarget))
						end
						local dmg = usedFastMine and 5.5 or 2.0
						local res = VoxelMineService.DamageBlock(tx, ty, tz, dmg)
						if res and res.broke and onBotMineCallback then
							onBotMineCallback(bot, res, usedFastMine)
						end
						-- Also clear head-height block above if mining horizontally so bot tunnel is 2-high
						if stepY == 0 and ty + 1 <= GameConfig.GRID_Y - 2 then
							local aboveType = VoxelMineService.GetBlockType(tx, ty + 1, tz)
							if aboveType and aboveType ~= "Air" and aboveType ~= "Bedrock" and res and res.broke then
								VoxelMineService.DamageBlock(tx, ty + 1, tz, 99)
							end
						end
					else
						-- Hit bedrock or wall: find another adjacent solid block to mine
						local alt = VoxelMineService.FindAdjacentSolid(gx, gy, gz, preferDir)
						if alt then
							local res = VoxelMineService.DamageBlock(alt.gx, alt.gy, alt.gz, usedFastMine and 5.5 or 2.0)
							if res and res.broke and onBotMineCallback then
								onBotMineCallback(bot, res, usedFastMine)
							end
						else
							local dirs = {Vector3.new(1,0,0), Vector3.new(-1,0,0), Vector3.new(0,0,1), Vector3.new(0,0,-1)}
							bot.WanderDir = dirs[math.random(1, #dirs)]
						end
					end
				end
			end
		end
	end)

	return activeBots
end

function BotMinerService.GetBots(): {[string]: BotRecord}
	return activeBots
end

function BotMinerService.GetBot(botId: string): BotRecord?
	return activeBots[botId]
end

function BotMinerService.SetAllFrozen(frozen: boolean)
	for _, bot in pairs(activeBots) do
		bot.Frozen = frozen
	end
end

function BotMinerService.TeleportBot(botId: string, cframe: CFrame)
	local bot = activeBots[botId]
	if bot and bot.Model and bot.Model.Parent then
		bot.Model:PivotTo(cframe)
	end
end

-- Drops banned bot through the trapdoor into the lava!
function BotMinerService.DropBotIntoLava(botId: string)
	local bot = activeBots[botId]
	if not bot or not bot.Model or not bot.Model.Parent then return end
	bot.Alive = false
	bot.Frozen = true
	task.spawn(function()
		local startPos = bot.Root.Position
		for i = 1, 18 do
			if not bot.Model or not bot.Model.Parent then break end
			local y = startPos.Y - i * 1.0
			bot.Model:PivotTo(CFrame.new(startPos.X, y, startPos.Z) * CFrame.Angles(0, i * 0.45, i * 0.25))
			task.wait(0.03)
		end
		if bot.Model and bot.Model.Parent then
			bot.Model:Destroy()
		end
	end)
end

-- Jury AI: alive bots physically move onto GUILTY or INNOCENT pad based on Evidence!
function BotMinerService.CastBotJuryVotes(suspectId: string, evidence: any, castVoteFn: (botId: string, vote: string) -> ())
	local guiltyChance = 0.25
	if evidence.baitOres > 0 then guiltyChance += 0.60 end
	if evidence.peakBpm >= 2.1 then guiltyChance += 0.28 end
	if evidence.rareOres >= 4 then guiltyChance += 0.20 end
	if evidence.reports >= 1 then guiltyChance += 0.15 end
	guiltyChance = math.clamp(guiltyChance, 0.15, 0.92)

	local idx = 0
	for botId, bot in pairs(activeBots) do
		if bot.Alive and botId ~= suspectId and bot.Model.Parent then
			idx += 1
			local vote = (math.random() < guiltyChance) and "GUILTY" or "INNOCENT"
			local delaySec = 1.5 + idx * 1.1
			task.delay(delaySec, function()
				if not bot.Alive or not bot.Model or not bot.Model.Parent then return end
				local cx, cy, cz = GameConfig.COURT_CENTER.X, GameConfig.COURT_CENTER.Y, GameConfig.COURT_CENTER.Z
				local targetX = (vote == "GUILTY") and (cx - 14 + (idx - 2) * 3.5) or (cx + 14 + (idx - 2) * 3.5)
				local targetPos = Vector3.new(targetX, cy + 2.8, cz + 19 + (idx % 2) * 2.5)
				bot.Model:PivotTo(CFrame.lookAt(targetPos, Vector3.new(cx, cy + 2.8, cz)))
				castVoteFn(botId, vote)
			end)
		end
	end
end

return BotMinerService


