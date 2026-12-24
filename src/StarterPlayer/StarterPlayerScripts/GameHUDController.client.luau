-- Client HUD: Bottom-Center Icon Ability Hotbar, Timed Cooldowns, Target Lock, Courtroom & Shop
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

-- Hide default Roblox Backpack/Tool hotbar (1, 2, 3...) — tools are auto-equipped cleanly!
task.spawn(function()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
		if ok then break end
		task.wait(0.2)
	end
end)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))
local AudioHelper = require(ReplicatedStorage.Modules:WaitForChild("AudioHelper"))
local AbilityIconFactory = require(ReplicatedStorage.Modules:WaitForChild("AbilityIconFactory"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ToggleCheatRequest   = Remotes:WaitForChild("ToggleCheatRequest")
local AdminActionRequest   = Remotes:WaitForChild("AdminActionRequest")
local AdminTelemetrySync   = Remotes:WaitForChild("AdminTelemetrySync")
local AdminAlert           = Remotes:WaitForChild("AdminAlert")
local ReportSuspectRequest = Remotes:WaitForChild("ReportSuspectRequest")
local GameStateSync        = Remotes:WaitForChild("GameStateSync")
local TrialUpdate          = Remotes:WaitForChild("TrialUpdate")
local VoteRequest          = Remotes:WaitForChild("VoteRequest")
local EmoteRequest         = Remotes:WaitForChild("EmoteRequest")
local ShopActionRequest    = Remotes:WaitForChild("ShopActionRequest")
local ProfileSync          = Remotes:WaitForChild("ProfileSync")
local RolePrefRequest      = Remotes:WaitForChild("RolePrefRequest")
local PlaySFX              = Remotes:WaitForChild("PlaySFX")

-- Modern Input Action System contexts
local InputsFolder = ReplicatedStorage:WaitForChild("Inputs")
local playCtx    = InputsFolder:WaitForChild("PlayContext")
local cheaterCtx = InputsFolder:WaitForChild("CheaterContext")
local adminCtx   = InputsFolder:WaitForChild("AdminContext")

local currentState: any = {
	phase = "INTERMISSION",
	role = "LOBBY",
	timer = 0,
	adminVanished = false,
	cheats = {XRay = false, FastMine = false, SpeedReach = false},
	abilities = nil,
	suspects = {},
}
local currentProfile: any = {
	Coins = 0,
	Wins = 0,
	Owned = {BanHammer = true},
	EquippedTrail = "",
	EquippedHammer = "BanHammer",
	RolePref = "AUTO",
}
local latestTelemetryById = {}
local trailsEnabled = true
local lastStateSyncClock = os.clock()
localPlayer:SetAttribute("AdminTrailsEnabled", true)

-- Helper UI builders
local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = parent
	return c
end

local function stroke(parent, col, thick)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick or 2
	s.Parent = parent
	return s
end

local function makeBtn(parent, name, size, pos, text, bgColor, textColor)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bgColor
	b.BorderSizePixel = 0
	b.Text = text
	b.TextColor3 = textColor or Color3.new(1, 1, 1)
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = b
	return b
end

local oldGui = playerGui:FindFirstChild("ExposedHUD")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "ExposedHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = playerGui

-- ============================================================
-- 1. TOP STATUS BAR (Phase, Timer, Role, Coins, Shop)
-- ============================================================
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(0, 560, 0, 54)
topBar.Position = UDim2.new(0.5, -280, 0, 10)
topBar.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
topBar.BackgroundTransparency = 0.12
topBar.BorderSizePixel = 0
topBar.Parent = gui
corner(topBar, 14)
local topStroke = stroke(topBar, Color3.fromRGB(70, 195, 255), 2.5)

local rolePill = Instance.new("TextLabel")
rolePill.Size = UDim2.new(0, 145, 0, 38)
rolePill.Position = UDim2.new(0, 10, 0.5, -19)
rolePill.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
rolePill.Text = "LOBBY"
rolePill.TextColor3 = Color3.fromRGB(255, 215, 75)
rolePill.Font = Enum.Font.FredokaOne
rolePill.TextScaled = true
rolePill.Parent = topBar
corner(rolePill, 10)

local phaseLabel = Instance.new("TextLabel")
phaseLabel.Size = UDim2.new(0, 170, 0, 22)
phaseLabel.Position = UDim2.new(0, 165, 0, 5)
phaseLabel.BackgroundTransparency = 1
phaseLabel.Text = "INTERMISSION"
phaseLabel.TextColor3 = Color3.fromRGB(185, 205, 235)
phaseLabel.Font = Enum.Font.GothamBold
phaseLabel.TextScaled = true
phaseLabel.Parent = topBar

local timerLabel = Instance.new("TextLabel")
timerLabel.Size = UDim2.new(0, 170, 0, 26)
timerLabel.Position = UDim2.new(0, 165, 0, 25)
timerLabel.BackgroundTransparency = 1
timerLabel.Text = "00:12"
timerLabel.TextColor3 = Color3.new(1, 1, 1)
timerLabel.Font = Enum.Font.FredokaOne
timerLabel.TextScaled = true
timerLabel.Parent = topBar

local coinsLabel = Instance.new("TextLabel")
coinsLabel.Size = UDim2.new(0, 110, 0, 36)
coinsLabel.Position = UDim2.new(1, -214, 0.5, -18)
coinsLabel.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
coinsLabel.Text = "🪙 120"
coinsLabel.TextColor3 = Color3.fromRGB(255, 215, 65)
coinsLabel.Font = Enum.Font.FredokaOne
coinsLabel.TextScaled = true
coinsLabel.Parent = topBar
corner(coinsLabel, 10)

local shopToggleBtn = makeBtn(topBar, "ShopToggleBtn", UDim2.new(0, 88, 0, 36), UDim2.new(1, -96, 0.5, -18),
	"🛒 SHOP", Color3.fromRGB(45, 165, 235), Color3.new(1, 1, 1))

local bannerLabel = Instance.new("TextLabel")
bannerLabel.Name = "Banner"
bannerLabel.Size = UDim2.new(0, 620, 0, 32)
bannerLabel.Position = UDim2.new(0.5, -310, 0, 70)
bannerLabel.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
bannerLabel.BackgroundTransparency = 0.25
bannerLabel.Text = "Welcome to EXPOSED! Admin vs. Cheater"
bannerLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
bannerLabel.Font = Enum.Font.GothamBold
bannerLabel.TextScaled = true
bannerLabel.Parent = gui
corner(bannerLabel, 10)

local alertBanner = Instance.new("TextLabel")
alertBanner.Name = "AlertToast"
alertBanner.Size = UDim2.new(0, 520, 0, 44)
alertBanner.Position = UDim2.new(0.5, -260, 0, 108)
alertBanner.BackgroundColor3 = Color3.fromRGB(195, 28, 38)
alertBanner.Text = ""
alertBanner.TextColor3 = Color3.new(1, 1, 1)
alertBanner.Font = Enum.Font.FredokaOne
alertBanner.TextScaled = true
alertBanner.Visible = false
alertBanner.Parent = gui
corner(alertBanner, 12)
stroke(alertBanner, Color3.fromRGB(255, 215, 70), 3)

-- Full-Bag Directional Compass Arrow Banner (Appears when Ore Bag is full to guide Miner to Shredder!)
local shredderGuide = Instance.new("Frame")
shredderGuide.Name = "ShredderArrowGuide"
shredderGuide.AnchorPoint = Vector2.new(0.5, 0)
shredderGuide.Size = UDim2.new(0, 368, 0, 54)
shredderGuide.Position = UDim2.new(0.5, 0, 0, 108)
shredderGuide.BackgroundColor3 = Color3.fromRGB(24, 18, 10)
shredderGuide.BackgroundTransparency = 0.08
shredderGuide.BorderSizePixel = 0
shredderGuide.Visible = false
shredderGuide.ZIndex = 9
shredderGuide.Parent = gui
corner(shredderGuide, 14)
local shredderGuideStroke = stroke(shredderGuide, Color3.fromRGB(255, 206, 48), 2.8)

local compassDial = Instance.new("Frame")
compassDial.Name = "CompassDial"
compassDial.Size = UDim2.new(0, 42, 0, 42)
compassDial.Position = UDim2.new(0, 8, 0.5, -21)
compassDial.BackgroundColor3 = Color3.fromRGB(38, 30, 16)
compassDial.BorderSizePixel = 0
compassDial.ZIndex = 10
compassDial.Parent = shredderGuide
corner(compassDial, 21)
stroke(compassDial, Color3.fromRGB(255, 220, 82), 2)

local arrowPivot = Instance.new("Frame")
arrowPivot.Name = "ArrowPivot"
arrowPivot.AnchorPoint = Vector2.new(0.5, 0.5)
arrowPivot.Size = UDim2.fromScale(1, 1)
arrowPivot.Position = UDim2.fromScale(0.5, 0.5)
arrowPivot.BackgroundTransparency = 1
arrowPivot.ZIndex = 11
arrowPivot.Parent = compassDial

local arrowHead = Instance.new("TextLabel")
arrowHead.Name = "ArrowHead"
arrowHead.AnchorPoint = Vector2.new(0.5, 0.5)
arrowHead.Size = UDim2.new(0, 26, 0, 22)
arrowHead.Position = UDim2.new(0.5, 0, 0.34, 0)
arrowHead.BackgroundTransparency = 1
arrowHead.Text = "▲"
arrowHead.TextColor3 = Color3.fromRGB(255, 228, 72)
arrowHead.Font = Enum.Font.FredokaOne
arrowHead.TextScaled = true
arrowHead.ZIndex = 12
arrowHead.Parent = arrowPivot

local arrowShaft = Instance.new("Frame")
arrowShaft.Name = "ArrowShaft"
arrowShaft.AnchorPoint = Vector2.new(0.5, 0.5)
arrowShaft.Size = UDim2.new(0, 6, 0, 14)
arrowShaft.Position = UDim2.new(0.5, 0, 0.67, 0)
arrowShaft.BackgroundColor3 = Color3.fromRGB(255, 212, 56)
arrowShaft.BorderSizePixel = 0
arrowShaft.ZIndex = 11
arrowShaft.Parent = arrowPivot
corner(arrowShaft, 3)

local guideTitle = Instance.new("TextLabel")
guideTitle.Name = "GuideTitle"
guideTitle.Size = UDim2.new(1, -66, 0, 24)
guideTitle.Position = UDim2.new(0, 58, 0, 4)
guideTitle.BackgroundTransparency = 1
guideTitle.Text = "⚠️ BAG FULL! FOLLOW ARROW TO SHREDDER"
guideTitle.TextColor3 = Color3.fromRGB(255, 224, 72)
guideTitle.Font = Enum.Font.FredokaOne
guideTitle.TextScaled = true
guideTitle.TextXAlignment = Enum.TextXAlignment.Left
guideTitle.ZIndex = 10
guideTitle.Parent = shredderGuide

local guideSub = Instance.new("TextLabel")
guideSub.Name = "GuideSub"
guideSub.Size = UDim2.new(1, -66, 0, 20)
guideSub.Position = UDim2.new(0, 58, 0, 29)
guideSub.BackgroundTransparency = 1
guideSub.Text = "⚙️ SHREDDER • 0m"
guideSub.TextColor3 = Color3.fromRGB(232, 242, 255)
guideSub.Font = Enum.Font.GothamBold
guideSub.TextScaled = true
guideSub.TextXAlignment = Enum.TextXAlignment.Left
guideSub.ZIndex = 10
guideSub.Parent = shredderGuide

local function showAlert(text: string, bgColor: Color3?)
	alertBanner.Text = text
	alertBanner.BackgroundColor3 = bgColor or Color3.fromRGB(195, 28, 38)
	alertBanner.Visible = true
	task.delay(3.8, function()
		if alertBanner.Text == text then
			alertBanner.Visible = false
		end
	end)
end

-- ============================================================
-- 2. SHARED TEAM QUOTA PROGRESS BAR (Bottom-Left — Strictly Hidden for Admin!)
-- ============================================================
local quotaFrame = Instance.new("Frame")
quotaFrame.Name = "QuotaBar"
quotaFrame.Size = UDim2.new(0, 296, 0, 48)
quotaFrame.Position = UDim2.new(0, 16, 1, -66)
quotaFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
quotaFrame.BackgroundTransparency = 0.12
quotaFrame.Visible = false
quotaFrame.Parent = gui
corner(quotaFrame, 10)
local quotaStroke = stroke(quotaFrame, Color3.fromRGB(65, 225, 255), 2)

local quotaFillBg = Instance.new("Frame")
quotaFillBg.Size = UDim2.new(1, -16, 0, 14)
quotaFillBg.Position = UDim2.new(0, 8, 1, -20)
quotaFillBg.BackgroundColor3 = Color3.fromRGB(34, 40, 56)
quotaFillBg.BorderSizePixel = 0
quotaFillBg.Parent = quotaFrame
corner(quotaFillBg, 6)

local quotaFill = Instance.new("Frame")
quotaFill.Size = UDim2.fromScale(0, 1)
quotaFill.BackgroundColor3 = Color3.fromRGB(65, 225, 255)
quotaFill.BorderSizePixel = 0
quotaFill.Parent = quotaFillBg
corner(quotaFill, 6)

local quotaText = Instance.new("TextLabel")
quotaText.Size = UDim2.new(1, -16, 0, 20)
quotaText.Position = UDim2.new(0, 8, 0, 3)
quotaText.BackgroundTransparency = 1
quotaText.Text = "TEAM QUOTA: 0 / 1600"
quotaText.TextColor3 = Color3.new(1, 1, 1)
quotaText.Font = Enum.Font.GothamBold
quotaText.TextScaled = true
quotaText.TextXAlignment = Enum.TextXAlignment.Left
quotaText.Parent = quotaFrame

-- Compact Match Gold, Pickaxe & Personal Contribution Pill (above Bottom-Left Team Quota Bar)
local matchGearBar = Instance.new("Frame")
matchGearBar.Name = "MatchGearBar"
matchGearBar.Size = UDim2.new(0, 296, 0, 32)
matchGearBar.Position = UDim2.new(0, 16, 1, -104)
matchGearBar.BackgroundColor3 = Color3.fromRGB(16, 26, 24)
matchGearBar.BackgroundTransparency = 0.12
matchGearBar.Visible = false
matchGearBar.Parent = gui
corner(matchGearBar, 9)
stroke(matchGearBar, Color3.fromRGB(48, 235, 132), 1.8)

local matchGearLbl = Instance.new("TextLabel")
matchGearLbl.Size = UDim2.new(1, -14, 1, -4)
matchGearLbl.Position = UDim2.new(0, 7, 0, 2)
matchGearLbl.BackgroundTransparency = 1
matchGearLbl.Text = "💰 Gold: 0  •  ⛏️ Wood  •  You: +0"
matchGearLbl.TextColor3 = Color3.fromRGB(255, 226, 95)
matchGearLbl.Font = Enum.Font.FredokaOne
matchGearLbl.TextScaled = true
matchGearLbl.TextXAlignment = Enum.TextXAlignment.Left
matchGearLbl.Parent = matchGearBar

-- ============================================================
-- 2B. DYNAMIC 5->8 SLOT ORE INVENTORY BAR (Bottom-Right, Miners Only — Hidden for Admin!)
-- ============================================================
local MAX_INV_SLOTS = GameConfig.INVENTORY_UPGRADED_SLOTS or 8
local ORE_SHORT_NAMES: {[string]: string} = {
	Coal = "COAL",
	Iron = "IRON",
	Gold = "GOLD",
	Diamond = "DIAM",
	Emerald = "EMER",
}

local inventoryFrame = Instance.new("Frame")
inventoryFrame.Name = "OreInventoryBar"
inventoryFrame.AnchorPoint = Vector2.new(1, 1)
inventoryFrame.Size = UDim2.new(0, 316, 0, 96)
inventoryFrame.Position = UDim2.new(1, -16, 1, -16)
inventoryFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
inventoryFrame.BackgroundTransparency = 0.12
inventoryFrame.BorderSizePixel = 0
inventoryFrame.Visible = false
inventoryFrame.Parent = gui
corner(inventoryFrame, 12)
local invStroke = stroke(inventoryFrame, Color3.fromRGB(95, 195, 255), 2.2)

local invTitle = Instance.new("TextLabel")
invTitle.Name = "InvTitle"
invTitle.Size = UDim2.new(0.68, -10, 0, 20)
invTitle.Position = UDim2.new(0, 10, 0, 6)
invTitle.BackgroundTransparency = 1
invTitle.Text = "⛏️ ORE BAG  0 / 5"
invTitle.TextColor3 = Color3.fromRGB(232, 240, 255)
invTitle.Font = Enum.Font.FredokaOne
invTitle.TextScaled = true
invTitle.TextXAlignment = Enum.TextXAlignment.Left
invTitle.Parent = inventoryFrame

local invValueLbl = Instance.new("TextLabel")
invValueLbl.Name = "InvValue"
invValueLbl.Size = UDim2.new(0.32, -10, 0, 20)
invValueLbl.Position = UDim2.new(0.68, 0, 0, 6)
invValueLbl.BackgroundTransparency = 1
invValueLbl.Text = "🪙 0"
invValueLbl.TextColor3 = Color3.fromRGB(255, 215, 70)
invValueLbl.Font = Enum.Font.FredokaOne
invValueLbl.TextScaled = true
invValueLbl.TextXAlignment = Enum.TextXAlignment.Right
invValueLbl.Parent = inventoryFrame

local invSlotsRow = Instance.new("Frame")
invSlotsRow.Name = "SlotsRow"
invSlotsRow.Size = UDim2.new(1, -16, 0, 58)
invSlotsRow.Position = UDim2.new(0, 8, 0, 30)
invSlotsRow.BackgroundTransparency = 1
invSlotsRow.Parent = inventoryFrame

local invRowLayout = Instance.new("UIListLayout")
invRowLayout.FillDirection = Enum.FillDirection.Horizontal
invRowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
invRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
invRowLayout.Padding = UDim.new(0, 7)
invRowLayout.Parent = invSlotsRow

local invSlotRefs = {}
for i = 1, MAX_INV_SLOTS do
	local slot = Instance.new("Frame")
	slot.Name = "InvSlot_" .. i
	slot.Size = UDim2.new(0, 54, 0, 54)
	slot.BackgroundColor3 = Color3.fromRGB(24, 28, 42)
	slot.BorderSizePixel = 0
	slot.Parent = invSlotsRow
	corner(slot, 9)
	local sst = stroke(slot, Color3.fromRGB(58, 66, 86), 1.8)

	local emptyNum = Instance.new("TextLabel")
	emptyNum.Name = "EmptyNum"
	emptyNum.Size = UDim2.fromScale(1, 1)
	emptyNum.BackgroundTransparency = 1
	emptyNum.Text = tostring(i)
	emptyNum.TextColor3 = Color3.fromRGB(72, 82, 106)
	emptyNum.Font = Enum.Font.GothamBold
	emptyNum.TextSize = 18
	emptyNum.Parent = slot

	local gem = Instance.new("Frame")
	gem.Name = "OreGem"
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Size = UDim2.new(0, 18, 0, 18)
	gem.Position = UDim2.new(0.5, 0, 0.32, 0)
	gem.Rotation = 45
	gem.BackgroundColor3 = Color3.fromRGB(48, 238, 255)
	gem.BorderSizePixel = 0
	gem.Visible = false
	gem.Parent = slot
	corner(gem, 4)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "OreName"
	nameLbl.Size = UDim2.new(1, -4, 0, 13)
	nameLbl.Position = UDim2.new(0, 2, 0, 29)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = ""
	nameLbl.TextColor3 = Color3.new(1, 1, 1)
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextScaled = true
	nameLbl.Visible = false
	nameLbl.Parent = slot

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "OreVal"
	valLbl.Size = UDim2.new(1, -4, 0, 11)
	valLbl.Position = UDim2.new(0, 2, 1, -13)
	valLbl.BackgroundTransparency = 1
	valLbl.Text = ""
	valLbl.TextColor3 = Color3.fromRGB(255, 222, 90)
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextScaled = true
	valLbl.Visible = false
	valLbl.Parent = slot

	invSlotRefs[i] = {
		Frame = slot,
		Stroke = sst,
		EmptyNum = emptyNum,
		Gem = gem,
		NameLbl = nameLbl,
		ValLbl = valLbl,
	}
end

local function updateInventoryUI(inv: {string}?, maxSlots: number?)
	local items = inv or {}
	local cap = math.clamp(maxSlots or (GameConfig.INVENTORY_MAX_SLOTS or 5), 1, MAX_INV_SLOTS)
	local count = #items
	local totalVal = 0

	-- Scale bar cleanly when player buys Bigger Ore Bag (5 -> 8 slots)!
	local expanded = (cap > 5)
	inventoryFrame.Size = expanded and UDim2.new(0, 408, 0, 92) or UDim2.new(0, 316, 0, 96)
	invRowLayout.Padding = expanded and UDim.new(0, 5) or UDim.new(0, 7)

	for i = 1, MAX_INV_SLOTS do
		local ref = invSlotRefs[i]
		ref.Frame.Visible = (i <= cap)
		ref.Frame.Size = expanded and UDim2.new(0, 44, 0, 50) or UDim2.new(0, 54, 0, 54)
		local oreType = items[i]
		if oreType and i <= cap then
			local def = GameConfig.BLOCKS[oreType]
			local col = (def and (def.XRayColor or def.FleckColor or def.Color)) or Color3.fromRGB(48, 238, 255)
			local val = (def and def.Coins) or 0
			totalVal += val

			ref.EmptyNum.Visible = false
			ref.Gem.Visible = true
			ref.Gem.BackgroundColor3 = col
			ref.NameLbl.Visible = true
			ref.NameLbl.Text = ORE_SHORT_NAMES[oreType] or string.upper(string.sub(oreType, 1, 4))
			ref.NameLbl.TextColor3 = col
			ref.ValLbl.Visible = true
			ref.ValLbl.Text = "+" .. tostring(val)
			ref.Frame.BackgroundColor3 = Color3.fromRGB(30, 36, 52)
			ref.Stroke.Color = col
			ref.Stroke.Thickness = 2
		else
			ref.EmptyNum.Visible = true
			ref.Gem.Visible = false
			ref.NameLbl.Visible = false
			ref.ValLbl.Visible = false
			ref.Frame.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
			ref.Stroke.Color = Color3.fromRGB(58, 66, 86)
			ref.Stroke.Thickness = 1.6
		end
	end

	local isFull = (count >= cap)
	if isFull then
		invTitle.Text = string.format("⚠️ FULL (%d/%d) — SHREDDER!", count, cap)
		invTitle.TextColor3 = Color3.fromRGB(255, 195, 65)
		invStroke.Color = Color3.fromRGB(255, 155, 40)
	else
		invTitle.Text = string.format("⛏️ ORE BAG  %d / %d", count, cap)
		invTitle.TextColor3 = Color3.fromRGB(232, 240, 255)
		invStroke.Color = (currentState.role == "CHEATER") and Color3.fromRGB(195, 85, 255) or Color3.fromRGB(65, 225, 255)
	end
	invValueLbl.Text = "🪙 " .. tostring(totalVal)
end

-- ============================================================
-- 3. SLIM ADMIN TELEMETRY MINI-FEED (Top-Right, Compact & Read-Only!)
-- ============================================================
local adminMini = Instance.new("Frame")
adminMini.Name = "AdminTelemetryMini"
adminMini.Size = UDim2.new(0, 232, 0, 188)
adminMini.Position = UDim2.new(1, -246, 0, 74)
adminMini.BackgroundColor3 = Color3.fromRGB(16, 19, 28)
adminMini.BackgroundTransparency = 0.14
adminMini.Visible = false
adminMini.Parent = gui
corner(adminMini, 12)
stroke(adminMini, Color3.fromRGB(255, 78, 78), 2)

local strikesLbl = Instance.new("TextLabel")
strikesLbl.Size = UDim2.new(1, -14, 0, 22)
strikesLbl.Position = UDim2.new(0, 7, 0, 6)
strikesLbl.BackgroundTransparency = 1
strikesLbl.Text = "Strikes: ❤️❤️ (2/2)"
strikesLbl.TextColor3 = Color3.fromRGB(255, 210, 95)
strikesLbl.Font = Enum.Font.FredokaOne
strikesLbl.TextScaled = true
strikesLbl.Parent = adminMini

local miniSub = Instance.new("TextLabel")
miniSub.Size = UDim2.new(1, -14, 0, 16)
miniSub.Position = UDim2.new(0, 7, 0, 28)
miniSub.BackgroundTransparency = 1
miniSub.Text = "Hover & Click Suspect to Ban Smash!"
miniSub.TextColor3 = Color3.fromRGB(175, 198, 228)
miniSub.Font = Enum.Font.GothamBold
miniSub.TextScaled = true
miniSub.Parent = adminMini

local miniList = Instance.new("Frame")
miniList.Size = UDim2.new(1, -14, 1, -52)
miniList.Position = UDim2.new(0, 7, 0, 48)
miniList.BackgroundTransparency = 1
miniList.Parent = adminMini
local miniLayout = Instance.new("UIListLayout")
miniLayout.Padding = UDim.new(0, 4)
miniLayout.Parent = miniList

-- ============================================================
-- 4. BOTTOM-CENTER ICON ABILITY HOTBAR (Simple Pressable Icon Slots!)
-- ============================================================
local targetPill = Instance.new("TextLabel")
targetPill.Name = "TargetLockPill"
targetPill.Size = UDim2.new(0, 390, 0, 32)
targetPill.AnchorPoint = Vector2.new(0.5, 1)
targetPill.Position = UDim2.new(0.5, 0, 1, -116)
targetPill.BackgroundColor3 = Color3.fromRGB(185, 24, 34)
targetPill.BackgroundTransparency = 0.08
targetPill.Text = ""
targetPill.TextColor3 = Color3.new(1, 1, 1)
targetPill.Font = Enum.Font.FredokaOne
targetPill.TextScaled = true
targetPill.Visible = false
targetPill.Parent = gui
corner(targetPill, 10)
stroke(targetPill, Color3.fromRGB(255, 220, 70), 2)

local hotbar = Instance.new("Frame")
hotbar.Name = "AbilityHotbar"
hotbar.AnchorPoint = Vector2.new(0.5, 1)
hotbar.Position = UDim2.new(0.5, 0, 1, -14)
hotbar.Size = UDim2.new(0, 300, 0, 96)
hotbar.AutomaticSize = Enum.AutomaticSize.X
hotbar.BackgroundColor3 = Color3.fromRGB(14, 17, 26)
hotbar.BackgroundTransparency = 0.14
hotbar.BorderSizePixel = 0
hotbar.Visible = false
hotbar.Parent = gui
corner(hotbar, 16)
local hotbarStroke = stroke(hotbar, Color3.fromRGB(70, 195, 255), 2.5)

local hbPad = Instance.new("UIPadding")
hbPad.PaddingLeft = UDim.new(0, 12)
hbPad.PaddingRight = UDim.new(0, 12)
hbPad.PaddingTop = UDim.new(0, 8)
hbPad.PaddingBottom = UDim.new(0, 8)
hbPad.Parent = hotbar

local hbLayout = Instance.new("UIListLayout")
hbLayout.FillDirection = Enum.FillDirection.Horizontal
hbLayout.SortOrder = Enum.SortOrder.LayoutOrder
hbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hbLayout.VerticalAlignment = Enum.VerticalAlignment.Center
hbLayout.Padding = UDim.new(0, 12)
hbLayout.Parent = hotbar

type SlotRef = {
	Id: string,
	Button: TextButton,
	Stroke: UIStroke,
	KeyBadge: TextLabel,
	TitleLbl: TextLabel,
	Overlay: Frame,
	TimerLbl: TextLabel,
	ActiveBar: Frame,
	Accent: Color3,
}

local abilitySlots: {[string]: SlotRef} = {}

local function createAbilitySlot(id: string, title: string, keyHint: string, accent: Color3, iconId: string, layoutOrder: number, onPress: () -> ())
	local btn = Instance.new("TextButton")
	btn.Name = "Slot_" .. id
	btn.LayoutOrder = layoutOrder
	btn.Size = UDim2.new(0, 82, 0, 80)
	btn.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.ClipsDescendants = true
	btn.Visible = false
	btn.Parent = hotbar
	corner(btn, 12)
	local st = stroke(btn, accent, 2.5)

	-- Handcrafted 3D Voxel Icon inside ViewportFrame!
	AbilityIconFactory.CreateViewportIcon(btn, iconId)

	-- Keybind Badge (Top-Left, auto-hidden on Touch devices)
	local keyBadge = Instance.new("TextLabel")
	keyBadge.Name = "KeyBadge"
	keyBadge.Size = UDim2.new(0, 32, 0, 18)
	keyBadge.Position = UDim2.new(0, 4, 0, 4)
	keyBadge.BackgroundColor3 = Color3.fromRGB(12, 15, 22)
	keyBadge.BackgroundTransparency = 0.15
	keyBadge.Text = keyHint
	keyBadge.TextColor3 = Color3.fromRGB(235, 242, 255)
	keyBadge.Font = Enum.Font.GothamBold
	keyBadge.TextScaled = true
	keyBadge.ZIndex = 4
	keyBadge.Parent = btn
	corner(keyBadge, 5)

	-- Bottom Label Pill
	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, -6, 0, 18)
	titleLbl.Position = UDim2.new(0, 3, 1, -20)
	titleLbl.BackgroundColor3 = Color3.fromRGB(12, 15, 24)
	titleLbl.BackgroundTransparency = 0.25
	titleLbl.Text = title
	titleLbl.TextColor3 = accent
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextScaled = true
	titleLbl.ZIndex = 4
	titleLbl.Parent = btn
	corner(titleLbl, 5)

	-- Active Duration Glow Fill Bar (along bottom)
	local activeBar = Instance.new("Frame")
	activeBar.Name = "ActiveBar"
	activeBar.AnchorPoint = Vector2.new(0, 1)
	activeBar.Position = UDim2.new(0, 0, 1, 0)
	activeBar.Size = UDim2.new(1, 0, 0, 4)
	activeBar.BackgroundColor3 = accent
	activeBar.BorderSizePixel = 0
	activeBar.Visible = false
	activeBar.ZIndex = 5
	activeBar.Parent = btn

	-- Cooldown / Active Timer Overlay
	local overlay = Instance.new("Frame")
	overlay.Name = "CooldownOverlay"
	overlay.AnchorPoint = Vector2.new(0, 1)
	overlay.Position = UDim2.new(0, 0, 1, 0)
	overlay.Size = UDim2.fromScale(1, 0)
	overlay.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	overlay.BackgroundTransparency = 0.32
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.ZIndex = 6
	overlay.Parent = btn

	local timerLbl = Instance.new("TextLabel")
	timerLbl.Name = "TimerLabel"
	timerLbl.Size = UDim2.fromScale(1, 0.72)
	timerLbl.Position = UDim2.fromScale(0, 0.08)
	timerLbl.BackgroundTransparency = 1
	timerLbl.Text = ""
	timerLbl.TextColor3 = Color3.new(1, 1, 1)
	timerLbl.TextStrokeTransparency = 0.15
	timerLbl.Font = Enum.Font.FredokaOne
	timerLbl.TextScaled = true
	timerLbl.Visible = false
	timerLbl.ZIndex = 7
	timerLbl.Parent = btn

	btn.Activated:Connect(onPress)

	abilitySlots[id] = {
		Id = id,
		Button = btn,
		Stroke = st,
		KeyBadge = keyBadge,
		TitleLbl = titleLbl,
		Overlay = overlay,
		TimerLbl = timerLbl,
		ActiveBar = activeBar,
		Accent = accent,
	}
end

-- Ability Triggers
local function triggerCheatAbility(name: string)
	if currentState.role ~= "CHEATER" or currentState.phase ~= "MINING" then return end
	ToggleCheatRequest:FireServer(name)
end

local function doAdminSmash()
	if currentState.role ~= "ADMIN" or currentState.phase ~= "MINING" then return end
	local tid = localPlayer:GetAttribute("HoveredTargetId")
	if tid and tid ~= "" then
		AdminActionRequest:FireServer("HAMMER_ATTACK", tid)
	else
		showAlert("Hover over a miner first to Ban Smash them!", Color3.fromRGB(58, 86, 155))
	end
end

local function doVanish()
	if currentState.role ~= "ADMIN" or currentState.phase ~= "MINING" then return end
	AdminActionRequest:FireServer("TOGGLE_VANISH")
end

local function doPlaceBait()
	if currentState.role ~= "ADMIN" or currentState.phase ~= "MINING" then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	AdminActionRequest:FireServer("PLACE_BAIT", {
		origin = cam.CFrame.Position,
		lookDir = cam.CFrame.LookVector,
	})
end

local function doToggleTrails()
	if currentState.role ~= "ADMIN" or currentState.phase ~= "MINING" then return end
	trailsEnabled = not trailsEnabled
	localPlayer:SetAttribute("AdminTrailsEnabled", trailsEnabled)
	AudioHelper.Play2D("UiClick", 0.5)
end

local function doDiggerReport()
	if currentState.role ~= "DIGGER" or currentState.phase ~= "MINING" then return end
	local elapsed = os.clock() - lastStateSyncClock
	local rcd = math.max(0, (currentState.reportCooldown or 0) - elapsed)
	if rcd > 0.1 then
		showAlert("🚩 Report on cooldown (" .. tostring(math.ceil(rcd)) .. "s)!", Color3.fromRGB(70, 74, 92))
		return
	end
	local tid = localPlayer:GetAttribute("HoveredTargetId")
	if not tid or tid == "" then
		for _, s in ipairs(currentState.suspects or {}) do
			if s.id ~= currentState.myActorId then
				tid = s.id
				break
			end
		end
	end
	if tid and tid ~= "" then
		ReportSuspectRequest:FireServer(tid)
	end
end

-- Create all Role Ability Slots in crisp ordered layout (Cheater, Admin, Digger)
createAbilitySlot("XRay",       "X-RAY",     "X",   Color3.fromRGB(45, 240, 255),  "XRay",       1, function() triggerCheatAbility("XRay") end)
createAbilitySlot("FastMine",   "FAST MINE", "F",   Color3.fromRGB(255, 155, 38),  "FastMine",   2, function() triggerCheatAbility("FastMine") end)
createAbilitySlot("SpeedReach", "SPEED",     "G",   Color3.fromRGB(200, 85, 255),  "SpeedReach", 3, function() triggerCheatAbility("SpeedReach") end)

createAbilitySlot("BanSmash",   "SMASH",     "LMB", Color3.fromRGB(255, 65, 72),   "BanSmash",   1, doAdminSmash)
createAbilitySlot("Vanish",     "VANISH",    "V",   Color3.fromRGB(95, 225, 255),  "Vanish",     2, doVanish)
createAbilitySlot("BaitVein",   "BAIT VEIN", "B",   Color3.fromRGB(255, 85, 235),  "BaitVein",   3, doPlaceBait)
createAbilitySlot("Trails",     "TRAILS",    "T",   Color3.fromRGB(65, 245, 145),  "Trails",     4, doToggleTrails)

createAbilitySlot("Report",     "REPORT",    "R",   Color3.fromRGB(255, 115, 55),  "Report",     1, doDiggerReport)

-- ============================================================
-- 5. LOBBY ROLE PREFERENCE BAR + NEXT-ROUND QUEUE STATUS PILL
-- ============================================================
local queueStatusPill = Instance.new("TextLabel")
queueStatusPill.Name = "QueueStatusPill"
queueStatusPill.Size = UDim2.new(0, 400, 0, 30)
queueStatusPill.Position = UDim2.new(0.5, -200, 1, -110)
queueStatusPill.BackgroundColor3 = Color3.fromRGB(16, 26, 28)
queueStatusPill.BackgroundTransparency = 0.10
queueStatusPill.Text = "🟢 STEP INTO GREEN PLAY ZONE TO JOIN (0 / 10)"
queueStatusPill.TextColor3 = Color3.fromRGB(195, 236, 215)
queueStatusPill.Font = Enum.Font.FredokaOne
queueStatusPill.TextScaled = true
queueStatusPill.Visible = false
queueStatusPill.Parent = gui
corner(queueStatusPill, 10)
local queuePillStroke = stroke(queueStatusPill, Color3.fromRGB(48, 245, 138), 2)

local lobbyBar = Instance.new("Frame")
lobbyBar.Name = "LobbyRoleBar"
lobbyBar.Size = UDim2.new(0, 400, 0, 56)
lobbyBar.Position = UDim2.new(0.5, -200, 1, -74)
lobbyBar.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
lobbyBar.BackgroundTransparency = 0.12
lobbyBar.Parent = gui
corner(lobbyBar, 14)
stroke(lobbyBar, Color3.fromRGB(255, 210, 65), 2)

local lobbyPrefTitle = Instance.new("TextLabel")
lobbyPrefTitle.Size = UDim2.new(1, 0, 0, 16)
lobbyPrefTitle.Position = UDim2.new(0, 0, 0, 2)
lobbyPrefTitle.BackgroundTransparency = 1
lobbyPrefTitle.Text = "ROLE PREFERENCE (Works in Solo & Multiplayer!)"
lobbyPrefTitle.TextColor3 = Color3.fromRGB(190, 205, 230)
lobbyPrefTitle.Font = Enum.Font.GothamBold
lobbyPrefTitle.TextScaled = true
lobbyPrefTitle.Parent = lobbyBar

local rolePrefBtns = {}
local prefDefs = {
	{Id = "AUTO",    Label = "🎲 AUTO",    Col = Color3.fromRGB(110, 118, 138)},
	{Id = "ADMIN",   Label = "🛡️ ADMIN",   Col = Color3.fromRGB(215, 55, 65)},
	{Id = "CHEATER", Label = "💀 CHEATER", Col = Color3.fromRGB(160, 65, 225)},
	{Id = "DIGGER",  Label = "⛏️ DIGGER",  Col = Color3.fromRGB(45, 175, 225)},
}
for i, pd in ipairs(prefDefs) do
	local btn = makeBtn(lobbyBar, "Pref_" .. pd.Id, UDim2.new(0, 90, 0, 30), UDim2.new(0, 10 + (i - 1) * 96, 0, 21),
		pd.Label, pd.Col, Color3.new(1, 1, 1))
	rolePrefBtns[pd.Id] = btn
	btn.Activated:Connect(function()
		RolePrefRequest:FireServer(pd.Id)
	end)
end

-- ============================================================
-- 6. COURTROOM OVERLAY (Vote Buttons + Non-Text Emotes)
-- ============================================================
local courtBar = Instance.new("Frame")
courtBar.Name = "CourtroomOverlay"
courtBar.Size = UDim2.new(0, 640, 0, 118)
courtBar.Position = UDim2.new(0.5, -320, 1, -132)
courtBar.BackgroundColor3 = Color3.fromRGB(14, 17, 26)
courtBar.BackgroundTransparency = 0.1
courtBar.Visible = false
courtBar.Parent = gui
corner(courtBar, 16)
stroke(courtBar, Color3.fromRGB(255, 200, 60), 3)

local voteGuiltyBtn = makeBtn(courtBar, "VoteGuilty", UDim2.new(0, 195, 0, 50), UDim2.new(0, 14, 0, 12),
	"🔨 VOTE GUILTY", Color3.fromRGB(215, 38, 48))
local voteInnocentBtn = makeBtn(courtBar, "VoteInnocent", UDim2.new(0, 195, 0, 50), UDim2.new(1, -209, 0, 12),
	"🛡️ VOTE INNOCENT", Color3.fromRGB(38, 185, 88))

local voteStatusLbl = Instance.new("TextLabel")
voteStatusLbl.Size = UDim2.new(0, 210, 0, 50)
voteStatusLbl.Position = UDim2.new(0.5, -105, 0, 12)
voteStatusLbl.BackgroundTransparency = 1
voteStatusLbl.Text = "Walk on Pad or Click!\n🔴 0  vs  🟢 0"
voteStatusLbl.TextColor3 = Color3.new(1, 1, 1)
voteStatusLbl.Font = Enum.Font.FredokaOne
voteStatusLbl.TextScaled = true
voteStatusLbl.Parent = courtBar

voteGuiltyBtn.Activated:Connect(function() VoteRequest:FireServer("GUILTY") end)
voteInnocentBtn.Activated:Connect(function() VoteRequest:FireServer("INNOCENT") end)

for i, em in ipairs(GameConfig.EMOTES) do
	local eb = makeBtn(courtBar, "Emote_" .. em.Id, UDim2.new(0, 148, 0, 38),
		UDim2.new(0, 14 + (i - 1) * 155, 0, 70),
		em.Icon .. " " .. em.Text, Color3.fromRGB(32, 38, 56), em.Color)
	eb.Activated:Connect(function()
		EmoteRequest:FireServer(em.Id)
	end)
end

-- ============================================================
-- 7. LOBBY COSMETICS & BAN HAMMERS SHOP MODAL (Pickaxes moved to In-Match Mine Trader!)
-- ============================================================
local shopModal = Instance.new("Frame")
shopModal.Name = "ShopModal"
shopModal.Size = UDim2.new(0, 540, 0, 360)
shopModal.Position = UDim2.new(0.5, -270, 0.5, -180)
shopModal.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
shopModal.Visible = false
shopModal.ZIndex = 16
shopModal.Parent = gui
corner(shopModal, 16)
stroke(shopModal, Color3.fromRGB(255, 210, 65), 3)

local shopHdr = Instance.new("TextLabel")
shopHdr.Size = UDim2.new(1, -80, 0, 42)
shopHdr.Position = UDim2.new(0, 16, 0, 8)
shopHdr.BackgroundTransparency = 1
shopHdr.Text = "🛒 TRAILS & BAN HAMMERS (LOBBY)"
shopHdr.TextColor3 = Color3.fromRGB(255, 215, 70)
shopHdr.Font = Enum.Font.FredokaOne
shopHdr.TextScaled = true
shopHdr.TextXAlignment = Enum.TextXAlignment.Left
shopHdr.Parent = shopModal

local shopCloseBtn = makeBtn(shopModal, "CloseShop", UDim2.new(0, 46, 0, 36), UDim2.new(1, -56, 0, 10),
	"X", Color3.fromRGB(205, 45, 55))

local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Size = UDim2.new(1, -24, 1, -66)
shopScroll.Position = UDim2.new(0, 12, 0, 56)
shopScroll.BackgroundTransparency = 1
shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopScroll.ScrollBarThickness = 6
shopScroll.Parent = shopModal

local shopGrid = Instance.new("UIGridLayout")
shopGrid.CellSize = UDim2.new(0, 160, 0, 118)
shopGrid.CellPadding = UDim2.new(0, 10, 0, 10)
shopGrid.Parent = shopScroll

local function rebuildShop()
	for _, c in shopScroll:GetChildren() do
		if c:IsA("Frame") then c:Destroy() end
	end
	for _, item in ipairs(GameConfig.SHOP_ITEMS) do
		local card = Instance.new("Frame")
		card.BackgroundColor3 = Color3.fromRGB(26, 32, 48)
		card.BorderSizePixel = 0
		card.Parent = shopScroll
		corner(card, 12)
		stroke(card, item.Color, 2)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -10, 0, 34)
		title.Position = UDim2.new(0, 5, 0, 6)
		title.BackgroundTransparency = 1
		title.Text = item.Name
		title.TextColor3 = item.Color
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.Parent = card

		local cat = Instance.new("TextLabel")
		cat.Size = UDim2.new(1, -10, 0, 22)
		cat.Position = UDim2.new(0, 5, 0, 42)
		cat.BackgroundTransparency = 1
		cat.Text = item.Category .. " • Permanent"
		cat.TextColor3 = Color3.fromRGB(190, 205, 225)
		cat.Font = Enum.Font.GothamBold
		cat.TextScaled = true
		cat.Parent = card

		local owned = currentProfile.Owned and currentProfile.Owned[item.Id] == true
		local equipped = (currentProfile.EquippedTrail == item.Id)
			or (currentProfile.EquippedHammer == item.Id)

		local btnText = equipped and "EQUIPPED" or (owned and "EQUIP" or ("🪙 " .. item.Price))
		local btnCol = equipped and Color3.fromRGB(40, 175, 95) or (owned and Color3.fromRGB(58, 130, 225) or Color3.fromRGB(220, 155, 32))
		local actionBtn = makeBtn(card, "BuyEquip", UDim2.new(1, -16, 0, 36), UDim2.new(0, 8, 1, -44), btnText, btnCol)
		actionBtn.Activated:Connect(function()
			if owned then
				ShopActionRequest:FireServer("EQUIP", item.Id)
			else
				ShopActionRequest:FireServer("BUY", item.Id)
			end
		end)
	end
end

shopToggleBtn.Activated:Connect(function()
	if currentState.role ~= "LOBBY" and currentState.role ~= "SPECTATOR" then return end
	shopModal.Visible = not shopModal.Visible
	if shopModal.Visible then rebuildShop() end
	AudioHelper.Play2D("UiClick", 0.5)
end)
shopCloseBtn.Activated:Connect(function()
	shopModal.Visible = false
	AudioHelper.Play2D("UiClick", 0.5)
end)

task.spawn(function()
	local lobby = Workspace:WaitForChild("Lobby", 10)
	local stall = lobby and lobby:WaitForChild("ShopStall", 10)
	local disp = stall and stall:WaitForChild("ShopPromptPart", 10)
	local prompt = disp and disp:WaitForChild("OpenShopPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function()
			if currentState.role ~= "LOBBY" and currentState.role ~= "SPECTATOR" then return end
			shopModal.Visible = true
			rebuildShop()
			AudioHelper.Play2D("UiClick", 0.5)
		end)
	end
end)

-- ============================================================
-- 7B. CENTRAL ROOM MINE TRADER MODAL (Match-Only Pickaxes & Boosts + First-Person Cursor Unlock!)
-- ============================================================
local modalCursorUnlock = Instance.new("TextButton")
modalCursorUnlock.Name = "TraderCursorBackdrop"
modalCursorUnlock.Size = UDim2.fromScale(1, 1)
modalCursorUnlock.BackgroundColor3 = Color3.fromRGB(4, 8, 14)
modalCursorUnlock.BackgroundTransparency = 0.55
modalCursorUnlock.BorderSizePixel = 0
modalCursorUnlock.Text = ""
modalCursorUnlock.AutoButtonColor = false
modalCursorUnlock.Modal = true -- Unlocks cursor cleanly EVEN during LockFirstPerson!
modalCursorUnlock.Visible = false
modalCursorUnlock.ZIndex = 14
modalCursorUnlock.Parent = gui

local traderModal = Instance.new("Frame")
traderModal.Name = "MineTraderModal"
traderModal.AnchorPoint = Vector2.new(0.5, 0.5)
traderModal.Size = UDim2.new(0, 624, 0, 492)
traderModal.Position = UDim2.new(0.5, 0, 0.5, 0)
traderModal.BackgroundColor3 = Color3.fromRGB(14, 22, 24)
traderModal.Visible = false
traderModal.ZIndex = 16
traderModal.Parent = gui
corner(traderModal, 16)
stroke(traderModal, Color3.fromRGB(48, 235, 132), 3)

local traderHdr = Instance.new("TextLabel")
traderHdr.Size = UDim2.new(0, 320, 0, 36)
traderHdr.Position = UDim2.new(0, 16, 0, 10)
traderHdr.BackgroundTransparency = 1
traderHdr.Text = "🏪 MINE TRADER  (THIS MATCH)"
traderHdr.TextColor3 = Color3.fromRGB(68, 245, 148)
traderHdr.Font = Enum.Font.FredokaOne
traderHdr.TextScaled = true
traderHdr.TextXAlignment = Enum.TextXAlignment.Left
traderHdr.ZIndex = 17
traderHdr.Parent = traderModal

local traderGoldPill = Instance.new("TextLabel")
traderGoldPill.Name = "MatchGoldPill"
traderGoldPill.Size = UDim2.new(0, 190, 0, 34)
traderGoldPill.Position = UDim2.new(1, -256, 0, 11)
traderGoldPill.BackgroundColor3 = Color3.fromRGB(28, 40, 36)
traderGoldPill.Text = "💰 Match Gold: 0"
traderGoldPill.TextColor3 = Color3.fromRGB(255, 222, 75)
traderGoldPill.Font = Enum.Font.FredokaOne
traderGoldPill.TextScaled = true
traderGoldPill.ZIndex = 17
traderGoldPill.Parent = traderModal
corner(traderGoldPill, 9)
stroke(traderGoldPill, Color3.fromRGB(244, 198, 46), 1.8)

local traderCloseBtn = makeBtn(traderModal, "CloseTrader", UDim2.new(0, 44, 0, 34), UDim2.new(1, -56, 0, 11),
	"X", Color3.fromRGB(205, 45, 55))
traderCloseBtn.ZIndex = 17

local traderSub = Instance.new("TextLabel")
traderSub.Size = UDim2.new(1, -32, 0, 20)
traderSub.Position = UDim2.new(0, 16, 0, 50)
traderSub.BackgroundTransparency = 1
traderSub.Text = "Spend Match Gold earned at the Ore Shredder! All Trader upgrades last for THIS match only."
traderSub.TextColor3 = Color3.fromRGB(185, 218, 205)
traderSub.Font = Enum.Font.GothamBold
traderSub.TextScaled = true
traderSub.TextXAlignment = Enum.TextXAlignment.Left
traderSub.ZIndex = 17
traderSub.Parent = traderModal

local traderScroll = Instance.new("ScrollingFrame")
traderScroll.Size = UDim2.new(1, -24, 1, -84)
traderScroll.Position = UDim2.new(0, 12, 0, 74)
traderScroll.BackgroundTransparency = 1
traderScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
traderScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
traderScroll.ScrollBarThickness = 6
traderScroll.ZIndex = 17
traderScroll.Parent = traderModal

local traderListLayout = Instance.new("UIListLayout")
traderListLayout.FillDirection = Enum.FillDirection.Vertical
traderListLayout.SortOrder = Enum.SortOrder.LayoutOrder
traderListLayout.Padding = UDim.new(0, 10)
traderListLayout.Parent = traderScroll

local activeTraderPrompt: ProximityPrompt? = nil

local function rebuildTraderShop()
	for _, c in traderScroll:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end

	local matchGold = currentState.roundGold or 0
	local curPickaxe = currentState.roundPickaxe or "WoodPickaxe"
	local curPickUpg = GameConfig.GetRoundUpgrade(curPickaxe)
	local curPickTier = (curPickUpg and curPickUpg.Tier) or 0
	local ownedMap = currentState.roundUpgrades or {}

	traderGoldPill.Text = "💰 Match Gold: " .. tostring(matchGold)

	local function buildSection(orderBase: number, headerText: string, headerCol: Color3, category: string, cols: number)
		local secLbl = Instance.new("TextLabel")
		secLbl.LayoutOrder = orderBase
		secLbl.Size = UDim2.new(1, -8, 0, 24)
		secLbl.BackgroundTransparency = 1
		secLbl.Text = headerText
		secLbl.TextColor3 = headerCol
		secLbl.Font = Enum.Font.FredokaOne
		secLbl.TextScaled = true
		secLbl.TextXAlignment = Enum.TextXAlignment.Left
		secLbl.ZIndex = 18
		secLbl.Parent = traderScroll

		local gridHolder = Instance.new("Frame")
		gridHolder.LayoutOrder = orderBase + 1
		gridHolder.Size = UDim2.new(1, -8, 0, 0)
		gridHolder.AutomaticSize = Enum.AutomaticSize.Y
		gridHolder.BackgroundTransparency = 1
		gridHolder.ZIndex = 18
		gridHolder.Parent = traderScroll

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = (cols == 4) and UDim2.new(0, 140, 0, 108) or UDim2.new(0, 188, 0, 102)
		gl.CellPadding = UDim2.new(0, 10, 0, 8)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = gridHolder

		local itemOrder = 0
		for _, upg in ipairs(GameConfig.ROUND_UPGRADES) do
			if upg.Category == category then
				itemOrder += 1
				local card = Instance.new("Frame")
				card.LayoutOrder = itemOrder
				card.BackgroundColor3 = Color3.fromRGB(22, 32, 38)
				card.BorderSizePixel = 0
				card.ZIndex = 18
				card.Parent = gridHolder
				corner(card, 12)
				stroke(card, upg.Color, 2)

				local title = Instance.new("TextLabel")
				title.Size = UDim2.new(1, -10, 0, 30)
				title.Position = UDim2.new(0, 5, 0, 6)
				title.BackgroundTransparency = 1
				title.Text = upg.Name
				title.TextColor3 = upg.Color
				title.Font = Enum.Font.FredokaOne
				title.TextScaled = true
				title.ZIndex = 19
				title.Parent = card

				local desc = Instance.new("TextLabel")
				desc.Size = UDim2.new(1, -10, 0, 26)
				desc.Position = UDim2.new(0, 5, 0, 38)
				desc.BackgroundTransparency = 1
				desc.Text = upg.Desc or ""
				desc.TextColor3 = Color3.fromRGB(205, 222, 232)
				desc.Font = Enum.Font.GothamBold
				desc.TextScaled = true
				desc.ZIndex = 19
				desc.Parent = card

				local isEquipped = (category == "Pickaxe" and curPickaxe == upg.Id)
				local isOwned = (category == "Pickaxe" and curPickTier >= (upg.Tier or 1)) or (ownedMap[upg.Id] == true)
				local missingReq = (upg.Requires ~= nil and ownedMap[upg.Requires] ~= true)
				local canAfford = (matchGold >= upg.Price)

				local btnText, btnCol
				if isEquipped then
					btnText = "✓ EQUIPPED"
					btnCol = Color3.fromRGB(36, 165, 92)
				elseif isOwned then
					btnText = "✓ OWNED"
					btnCol = Color3.fromRGB(48, 118, 92)
				elseif missingReq then
					local reqDef = GameConfig.GetRoundUpgrade(upg.Requires)
					local reqName = reqDef and string.gsub(string.gsub(reqDef.Name, " Pickaxe", ""), "Swift ", "") or "PREV"
					btnText = "🔒 NEED " .. string.upper(reqName)
					btnCol = Color3.fromRGB(68, 74, 88)
				elseif canAfford then
					btnText = "💰 " .. tostring(upg.Price)
					btnCol = Color3.fromRGB(224, 160, 32)
				else
					btnText = "💰 " .. tostring(upg.Price)
					btnCol = Color3.fromRGB(76, 68, 56)
				end

				local buyBtn = makeBtn(card, "BuyUpgrade_" .. upg.Id, UDim2.new(1, -14, 0, 34), UDim2.new(0, 7, 1, -40), btnText, btnCol)
				buyBtn.ZIndex = 19
				buyBtn.Activated:Connect(function()
					if isOwned or isEquipped then return end
					ShopActionRequest:FireServer("BUY_ROUND_UPGRADE", upg.Id)
				end)
			end
		end
	end

	buildSection(1, "⛏️ PICKAXE UPGRADES  (Starts as Wood Pickaxe each match)", Color3.fromRGB(58, 238, 255), "Pickaxe", 4)
	buildSection(3, "⚡ SPEED & MINER BOOSTS  (Active until round ends)", Color3.fromRGB(72, 240, 155), "Boost", 3)
end

local function setTraderModalOpen(open: boolean)
	traderModal.Visible = open
	modalCursorUnlock.Visible = open
	localPlayer:SetAttribute("TraderModalOpen", open)
	if open then
		rebuildTraderShop()
	end
end

traderCloseBtn.Activated:Connect(function()
	setTraderModalOpen(false)
	AudioHelper.Play2D("UiClick", 0.5)
end)
modalCursorUnlock.Activated:Connect(function()
	setTraderModalOpen(false)
	AudioHelper.Play2D("UiClick", 0.4)
end)

UserInputService.InputBegan:Connect(function(input)
	if traderModal.Visible and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Tab) then
		setTraderModalOpen(false)
	end
end)

local function hookTraderPrompt(inst: Instance)
	if inst:IsA("ProximityPrompt") and inst.Name == "TraderOpenPrompt" then
		activeTraderPrompt = inst
		inst.Triggered:Connect(function()
			if currentState.phase ~= "MINING" then return end
			if currentState.role == "ADMIN" then
				showAlert("🏪 Mine Trader sells match upgrades to Miners — watch who visits!", Color3.fromRGB(48, 86, 165))
				AudioHelper.Play2D("UiClick", 0.5)
				return
			end
			if currentState.role == "DIGGER" or currentState.role == "CHEATER" then
				setTraderModalOpen(true)
				AudioHelper.Play2D("UiClick", 0.5)
			end
		end)
	end
end

task.spawn(function()
	local mine = Workspace:WaitForChild("VoxelMine", 15)
	if not mine then return end
	for _, desc in mine:GetDescendants() do
		hookTraderPrompt(desc)
	end
	mine.DescendantAdded:Connect(hookTraderPrompt)
end)

-- ============================================================
-- 8. COMPACT ADMIN TELEMETRY MINI-LIST
-- ============================================================
local function rebuildAdminMiniList()
	for _, c in miniList:GetChildren() do
		if c:IsA("Frame") then c:Destroy() end
	end
	for _, s in ipairs(currentState.suspects or {}) do
		local t = latestTelemetryById[s.id]
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 28)
		row.BackgroundColor3 = (t and (t.baitOres > 0 or t.reportedActive)) and Color3.fromRGB(110, 24, 32) or Color3.fromRGB(26, 32, 46)
		row.BorderSizePixel = 0
		row.Parent = miniList
		corner(row, 6)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -10, 1, 0)
		lbl.Position = UDim2.new(0, 5, 0, 0)
		lbl.BackgroundTransparency = 1
		if t then
			local flagPrefix = t.reportedActive and "🚩" or ""
			lbl.Text = string.format("%s%s  💎%d ⚡%.1f B:%d", flagPrefix, s.name, t.rareOres, t.peakBpm, t.baitOres)
			lbl.TextColor3 = (t.baitOres > 0 or t.reportedActive or t.peakBpm >= 2.0) and Color3.fromRGB(255, 130, 110) or Color3.fromRGB(220, 232, 248)
		else
			lbl.Text = s.name .. "  (Scanning...)"
			lbl.TextColor3 = Color3.fromRGB(175, 190, 215)
		end
		lbl.Font = Enum.Font.GothamBold
		lbl.TextScaled = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row
	end
end

-- ============================================================
-- 9. INPUT ACTION SYSTEM + LIVE ABILITY SLOT SWEEP UPDATER
-- ============================================================
local function updateKeyBadges()
	local showKeys = (UserInputService.PreferredInput ~= Enum.PreferredInput.Touch)
	for _, slot in pairs(abilitySlots) do
		slot.KeyBadge.Visible = showKeys
	end
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateKeyBadges)
updateKeyBadges()

cheaterCtx:WaitForChild("ToggleXRay").Pressed:Connect(function() triggerCheatAbility("XRay") end)
cheaterCtx:WaitForChild("ToggleFastMine").Pressed:Connect(function() triggerCheatAbility("FastMine") end)
cheaterCtx:WaitForChild("ToggleSpeedReach").Pressed:Connect(function() triggerCheatAbility("SpeedReach") end)

adminCtx:WaitForChild("ToggleVanish").Pressed:Connect(doVanish)
adminCtx:WaitForChild("PlaceBaitOre").Pressed:Connect(doPlaceBait)
adminCtx:WaitForChild("ToggleTrails").Pressed:Connect(doToggleTrails)
playCtx:WaitForChild("ReportSuspect").Pressed:Connect(doDiggerReport)

-- Smooth 10Hz ability bar sweep & hover target prompt updater
RunService.Heartbeat:Connect(function()
	local phase = currentState.phase
	local role = currentState.role
	local inMining = (phase == "MINING")
	local elapsed = os.clock() - lastStateSyncClock

	-- Full-Bag Live 360° Directional Compass Arrow toward the Ore Shredder!
	local bagFullNow = inMining and (role == "DIGGER" or role == "CHEATER") and (localPlayer:GetAttribute("OreBagFull") == true)
	local shredPosAttr = localPlayer:GetAttribute("ShredderPos")
	local showGuide = false
	if bagFullNow and typeof(shredPosAttr) == "Vector3" then
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		local cam = Workspace.CurrentCamera
		if hrp and hrp:IsA("BasePart") and cam then
			local delta = shredPosAttr - hrp.Position
			local distStuds = delta.Magnitude
			showGuide = true
			local distMeters = math.max(1, math.round(distStuds / (GameConfig.BLOCK_SIZE or 4)))
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 6.5)

			if distStuds <= 13 then
				arrowPivot.Rotation = 0
				guideTitle.Text = "✅ AT SHREDDER! PRESS [E] TO DEPOSIT!"
				guideTitle.TextColor3 = Color3.fromRGB(110, 255, 165)
				guideSub.Text = "⚙️ DEPOSIT ORES TO ADD TO TEAM QUOTA & GOLD"
				shredderGuideStroke.Color = Color3.fromRGB(64, 245, 145)
				arrowHead.TextColor3 = Color3.fromRGB(90, 255, 155)
				arrowShaft.BackgroundColor3 = Color3.fromRGB(90, 255, 155)
			else
				local flatTo = Vector3.new(delta.X, 0, delta.Z)
				local flatFwd = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
				local flatRight = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
				if flatTo.Magnitude > 0.2 and flatFwd.Magnitude > 0.05 and flatRight.Magnitude > 0.05 then
					local toDir = flatTo.Unit
					local fwdDot = toDir:Dot(flatFwd.Unit)
					local rightDot = toDir:Dot(flatRight.Unit)
					arrowPivot.Rotation = math.deg(math.atan2(rightDot, fwdDot))
				else
					arrowPivot.Rotation = 0
				end

				local dy = delta.Y
				local elevHint = (dy > 6) and "⬆ GO UP (HIGHER LEVEL)"
					or ((dy < -6) and "⬇ GO DOWN (LOWER LEVEL)" or "➡ SAME LEVEL")
				guideTitle.Text = "⚠️ BAG FULL! FOLLOW ARROW TO SHREDDER"
				guideTitle.TextColor3 = Color3.fromRGB(255, 224, 72)
				guideSub.Text = string.format("⚙️ %dm AWAY  •  %s", distMeters, elevHint)
				shredderGuideStroke.Color = Color3.fromRGB(255, 185 + math.floor(pulse * 55), 42)
				arrowHead.TextColor3 = Color3.fromRGB(255, 224, 68)
				arrowShaft.BackgroundColor3 = Color3.fromRGB(255, 204, 52)
			end
		end
	end
	shredderGuide.Visible = showGuide
	alertBanner.Position = showGuide and UDim2.new(0.5, -260, 0, 168) or UDim2.new(0.5, -260, 0, 108)

	-- Auto-close Mine Trader modal if player walks away from the Trader or leaves MINING!
	if traderModal.Visible then
		if not inMining then
			setTraderModalOpen(false)
		elseif activeTraderPrompt and activeTraderPrompt.Parent and activeTraderPrompt.Parent:IsA("BasePart") then
			local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
			if hrp and (hrp.Position - activeTraderPrompt.Parent.Position).Magnitude > 19 then
				setTraderModalOpen(false)
			end
		end
	end

	-- Target Lock Pill when hovering a miner (Admin or Digger!)
	local hovId = localPlayer:GetAttribute("HoveredTargetId")
	local hovName = localPlayer:GetAttribute("HoveredTargetName")
	local hasHover = inMining and hovId and hovId ~= ""

	if hasHover and role == "ADMIN" then
		local tcd = math.max(0, (currentState.trialCooldown or 0) - elapsed)
		targetPill.Visible = true
		if tcd > 0.1 then
			targetPill.Text = string.format("🎯 %s — SMASH READY IN %ds", tostring(hovName), math.ceil(tcd))
			targetPill.BackgroundColor3 = Color3.fromRGB(70, 72, 88)
		else
			local actionHint = (UserInputService.PreferredInput == Enum.PreferredInput.Touch) and "TAP SMASH" or "CLICK TO BAN SMASH!"
			targetPill.Text = string.format("🔨 TARGET: %s — %s", tostring(hovName), actionHint)
			targetPill.BackgroundColor3 = Color3.fromRGB(195, 26, 36)
		end
	elseif hasHover and role == "DIGGER" then
		local rcd = math.max(0, (currentState.reportCooldown or 0) - elapsed)
		targetPill.Visible = true
		if rcd > 0.1 then
			targetPill.Text = string.format("🚩 %s — REPORT READY IN %ds", tostring(hovName), math.ceil(rcd))
			targetPill.BackgroundColor3 = Color3.fromRGB(70, 72, 88)
		else
			targetPill.Text = "🚩 SUSPECT: " .. tostring(hovName) .. " — PRESS [R] TO REPORT!"
			targetPill.BackgroundColor3 = Color3.fromRGB(205, 105, 24)
		end
	else
		targetPill.Visible = false
	end

	if not hotbar.Visible then return end

	-- Update Cheater Timed Ability Slots (Active Sweep + Cooldown Sweep)
	if role == "CHEATER" and currentState.abilities then
		for _, abName in ipairs({"XRay", "FastMine", "SpeedReach"}) do
			local slot = abilitySlots[abName]
			local ab = currentState.abilities[abName]
			if slot and ab then
				local activeLeft = math.max(0, (ab.activeLeft or 0) - elapsed)
				local cdLeft = (activeLeft > 0) and 0 or math.max(0, (ab.cdLeft or 0) - math.max(0, elapsed - (ab.activeLeft or 0)))

				if activeLeft > 0 then
					slot.Button.BackgroundColor3 = Color3.fromRGB(30, 56, 72)
					slot.Stroke.Thickness = 3.5
					slot.Stroke.Color = Color3.new(1, 1, 1)
					slot.ActiveBar.Visible = true
					slot.ActiveBar.Size = UDim2.new(math.clamp(activeLeft / math.max(1, ab.duration), 0, 1), 0, 0, 5)
					slot.Overlay.Visible = false
					slot.TimerLbl.Visible = true
					slot.TimerLbl.Text = string.format("%.1fs", activeLeft)
					slot.TimerLbl.TextColor3 = slot.Accent
				elseif cdLeft > 0 then
					slot.Button.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
					slot.Stroke.Thickness = 2
					slot.Stroke.Color = Color3.fromRGB(70, 76, 92)
					slot.ActiveBar.Visible = false
					slot.Overlay.Visible = true
					slot.Overlay.Size = UDim2.fromScale(1, math.clamp(cdLeft / math.max(1, ab.cooldown), 0, 1))
					slot.TimerLbl.Visible = true
					slot.TimerLbl.Text = tostring(math.ceil(cdLeft)) .. "s"
					slot.TimerLbl.TextColor3 = Color3.fromRGB(220, 226, 240)
				else
					slot.Button.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
					slot.Stroke.Thickness = 2.5
					slot.Stroke.Color = slot.Accent
					slot.ActiveBar.Visible = false
					slot.Overlay.Visible = false
					slot.TimerLbl.Visible = false
				end
			end
		end
	elseif role == "ADMIN" then
		-- BanSmash slot lights up crimson when hovering a suspect!
		local sm = abilitySlots.BanSmash
		local tcd = math.max(0, (currentState.trialCooldown or 0) - elapsed)
		if tcd > 0.1 then
			sm.Overlay.Visible = true
			sm.Overlay.Size = UDim2.fromScale(1, math.clamp(tcd / GameConfig.TRIAL_COOLDOWN, 0, 1))
			sm.TimerLbl.Visible = true
			sm.TimerLbl.Text = tostring(math.ceil(tcd)) .. "s"
			sm.Stroke.Color = Color3.fromRGB(90, 80, 90)
			sm.Button.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
		else
			sm.Overlay.Visible = false
			sm.TimerLbl.Visible = false
			sm.Button.BackgroundColor3 = hasHover and Color3.fromRGB(145, 22, 32) or Color3.fromRGB(24, 30, 46)
			sm.Stroke.Color = hasHover and Color3.fromRGB(255, 225, 70) or sm.Accent
			sm.Stroke.Thickness = hasHover and 3.5 or 2.5
		end

		-- Vanish slot glows when vanished
		local vn = abilitySlots.Vanish
		vn.Button.BackgroundColor3 = currentState.adminVanished and Color3.fromRGB(26, 78, 108) or Color3.fromRGB(24, 30, 46)
		vn.Stroke.Color = currentState.adminVanished and Color3.new(1, 1, 1) or vn.Accent
		vn.ActiveBar.Visible = currentState.adminVanished == true

		-- Bait Vein slot cooldown sweep
		local bt = abilitySlots.BaitVein
		local bcd = math.max(0, (currentState.baitCooldown or 0) - elapsed)
		if bcd > 0.1 then
			bt.Overlay.Visible = true
			bt.Overlay.Size = UDim2.fromScale(1, math.clamp(bcd / GameConfig.BAIT_COOLDOWN, 0, 1))
			bt.TimerLbl.Visible = true
			bt.TimerLbl.Text = tostring(math.ceil(bcd)) .. "s"
			bt.Stroke.Color = Color3.fromRGB(80, 76, 94)
		else
			bt.Overlay.Visible = false
			bt.TimerLbl.Visible = false
			bt.Stroke.Color = bt.Accent
		end

		-- Trails slot ON/OFF glow
		local tr = abilitySlots.Trails
		tr.Button.BackgroundColor3 = trailsEnabled and Color3.fromRGB(24, 68, 52) or Color3.fromRGB(22, 24, 34)
		tr.ActiveBar.Visible = trailsEnabled
	elseif role == "DIGGER" then
		-- Report slot 60s cooldown sweep
		local rp = abilitySlots.Report
		local reportMaxCd = GameConfig.REPORT_COOLDOWN or 60
		local rcd = math.max(0, (currentState.reportCooldown or 0) - elapsed)
		if rcd > 0.1 then
			rp.Overlay.Visible = true
			rp.Overlay.Size = UDim2.fromScale(1, math.clamp(rcd / reportMaxCd, 0, 1))
			rp.TimerLbl.Visible = true
			rp.TimerLbl.Text = tostring(math.ceil(rcd)) .. "s"
			rp.Stroke.Color = Color3.fromRGB(80, 76, 94)
			rp.Button.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
		else
			rp.Overlay.Visible = false
			rp.TimerLbl.Visible = false
			rp.Button.BackgroundColor3 = hasHover and Color3.fromRGB(165, 58, 28) or Color3.fromRGB(24, 30, 46)
			rp.Stroke.Color = hasHover and Color3.fromRGB(255, 225, 70) or rp.Accent
			rp.Stroke.Thickness = hasHover and 3.5 or 2.5
		end
	end
end)

-- ============================================================
-- 10. REMOTE LISTENERS
-- ============================================================
GameStateSync.OnClientEvent:Connect(function(st)
	currentState = st
	lastStateSyncClock = os.clock()

	localPlayer:SetAttribute("GamePhase", st.phase)
	localPlayer:SetAttribute("GameRole", st.role)
	localPlayer:SetAttribute("AdminVanished", st.adminVanished == true)
	localPlayer:SetAttribute("CheatFastMine", st.cheats and st.cheats.FastMine == true or false)
	localPlayer:SetAttribute("CheatSpeedReach", st.cheats and st.cheats.SpeedReach == true or false)
	localPlayer:SetAttribute("HasHasteGloves", st.roundUpgrades and st.roundUpgrades.HasteGloves == true or false)

	local invCount = (st.inventory and #st.inventory) or 0
	local invCap = st.maxInventory or GameConfig.INVENTORY_MAX_SLOTS or 5
	local bagFull = (st.phase == "MINING") and (st.role == "DIGGER" or st.role == "CHEATER") and (invCount >= invCap)
	localPlayer:SetAttribute("OreBagFull", bagFull)
	localPlayer:SetAttribute("OreBagCap", invCap)
	if typeof(st.shredderPos) == "Vector3" then
		localPlayer:SetAttribute("ShredderPos", st.shredderPos)
	end

	cheaterCtx.Enabled = (st.phase == "MINING" and st.role == "CHEATER")
	adminCtx.Enabled   = (st.phase == "MINING" and st.role == "ADMIN")
	playCtx.Enabled    = (st.phase == "MINING" and st.role == "DIGGER")

	phaseLabel.Text = st.phase
	local mins = math.floor((st.timer or 0) / 60)
	local secs = (st.timer or 0) % 60
	timerLabel.Text = string.format("%02d:%02d", mins, secs)
	bannerLabel.Text = st.banner or ""

	if st.role == "ADMIN" then
		rolePill.Text = "🛡️ ADMIN"
		rolePill.TextColor3 = Color3.fromRGB(255, 85, 85)
		topStroke.Color = Color3.fromRGB(255, 85, 85)
		hotbarStroke.Color = Color3.fromRGB(255, 78, 78)
	elseif st.role == "CHEATER" then
		rolePill.Text = "💀 CHEATER"
		rolePill.TextColor3 = Color3.fromRGB(205, 105, 255)
		topStroke.Color = Color3.fromRGB(195, 85, 255)
		hotbarStroke.Color = Color3.fromRGB(195, 85, 255)
	elseif st.role == "DIGGER" then
		rolePill.Text = "⛏️ DIGGER"
		rolePill.TextColor3 = Color3.fromRGB(65, 225, 255)
		topStroke.Color = Color3.fromRGB(65, 225, 255)
		hotbarStroke.Color = Color3.fromRGB(65, 225, 255)
	else
		rolePill.Text = "🏠 LOBBY"
		rolePill.TextColor3 = Color3.fromRGB(255, 215, 70)
		topStroke.Color = Color3.fromRGB(255, 215, 70)
	end

	local inLobby = (st.phase == "INTERMISSION" or st.phase == "ROUND_END")
	local canUseLobbyShop = (st.role == "LOBBY" or st.role == "SPECTATOR")
	lobbyBar.Visible = inLobby or (st.role == "SPECTATOR")
	shopToggleBtn.Visible = canUseLobbyShop
	queueStatusPill.Visible = (st.phase == "INTERMISSION")
	if queueStatusPill.Visible then
		local qCount = st.queueCount or 0
		local maxP = st.maxRoundPlayers or (GameConfig.MAX_ROUND_PLAYERS or 10)
		if st.inQueue then
			queueStatusPill.Text = string.format("✅ IN NEXT ROUND QUEUE  (%d / %d)", qCount, maxP)
			queueStatusPill.BackgroundColor3 = Color3.fromRGB(20, 72, 48)
			queueStatusPill.TextColor3 = Color3.fromRGB(145, 255, 190)
			queuePillStroke.Color = Color3.fromRGB(48, 245, 138)
		elseif qCount >= maxP then
			queueStatusPill.Text = string.format("🚫 QUEUE FULL (%d / %d) — WAIT FOR NEXT ROUND", qCount, maxP)
			queueStatusPill.BackgroundColor3 = Color3.fromRGB(78, 22, 28)
			queueStatusPill.TextColor3 = Color3.fromRGB(255, 165, 170)
			queuePillStroke.Color = Color3.fromRGB(255, 76, 84)
		else
			queueStatusPill.Text = string.format("🟢 STEP INTO GREEN PLAY ZONE TO JOIN  (%d / %d)", qCount, maxP)
			queueStatusPill.BackgroundColor3 = Color3.fromRGB(18, 24, 36)
			queueStatusPill.TextColor3 = Color3.fromRGB(210, 232, 248)
			queuePillStroke.Color = Color3.fromRGB(72, 185, 135)
		end
	end
	if not canUseLobbyShop and shopModal.Visible then
		shopModal.Visible = false
	end
	if st.phase ~= "MINING" and traderModal.Visible then
		setTraderModalOpen(false)
	end
	for id, btn in pairs(rolePrefBtns) do
		local existingStroke = btn:FindFirstChildOfClass("UIStroke")
		if id == st.rolePref then
			if not existingStroke then stroke(btn, Color3.new(1, 1, 1), 3) end
		elseif existingStroke then
			existingStroke:Destroy()
		end
	end

	-- Show/hide Bottom-Center Ability Hotbar slots by Role
	local inMining = (st.phase == "MINING")
	hotbar.Visible = inMining and (st.role == "CHEATER" or st.role == "ADMIN" or st.role == "DIGGER")

	abilitySlots.XRay.Button.Visible       = (inMining and st.role == "CHEATER")
	abilitySlots.FastMine.Button.Visible   = (inMining and st.role == "CHEATER")
	abilitySlots.SpeedReach.Button.Visible = (inMining and st.role == "CHEATER")

	abilitySlots.BanSmash.Button.Visible   = (inMining and st.role == "ADMIN")
	abilitySlots.Vanish.Button.Visible     = (inMining and st.role == "ADMIN")
	abilitySlots.BaitVein.Button.Visible   = (inMining and st.role == "ADMIN")
	abilitySlots.Trails.Button.Visible     = (inMining and st.role == "ADMIN")

	abilitySlots.Report.Button.Visible     = (inMining and st.role == "DIGGER")

	adminMini.Visible = (inMining and st.role == "ADMIN")
	-- Shared Team Quota is ONLY shown to Diggers & Cheaters (strictly hidden for Admin!)
	local showTeamQuota = inMining and (st.role == "CHEATER" or st.role == "DIGGER") and (st.teamQuotaTarget ~= nil)
	quotaFrame.Visible = showTeamQuota
	matchGearBar.Visible = showTeamQuota
	inventoryFrame.Visible = (inMining and (st.role == "CHEATER" or st.role == "DIGGER"))

	if quotaFrame.Visible then
		local teamProg = st.teamQuotaProgress or 0
		local teamGoal = math.max(1, st.teamQuotaTarget or 1)
		local teamCount = st.teamMemberCount or 1
		local ratio = math.clamp(teamProg / teamGoal, 0, 1)
		quotaFill.Size = UDim2.fromScale(ratio, 1)
		local col = (st.role == "CHEATER") and Color3.fromRGB(195, 85, 255) or Color3.fromRGB(65, 225, 255)
		quotaFill.BackgroundColor3 = col
		quotaStroke.Color = col
		if st.role == "CHEATER" then
			local label = (teamCount > 1) and string.format("💀 CHEATERS TEAM (%d): ", teamCount) or "💀 CHEATER QUOTA: "
			quotaText.Text = string.format("%s%d / %d", label, teamProg, teamGoal)
		else
			quotaText.Text = string.format("⛏️ DIGGERS TEAM (%d): %d / %d", teamCount, teamProg, teamGoal)
		end

		local pickShort = string.gsub(st.roundPickaxe or "WoodPickaxe", "Pickaxe", "")
		matchGearLbl.Text = string.format("💰 Gold: %d  •  ⛏️ %s  •  You: +%d", st.roundGold or 0, pickShort, st.roundCoins or 0)
	end

	if traderModal.Visible then
		rebuildTraderShop()
	end

	if inventoryFrame.Visible then
		updateInventoryUI(st.inventory, st.maxInventory)
	end

	local hearts = string.rep("❤️", math.max(0, st.adminStrikes or 0))
	if hearts == "" then hearts = "💀" end
	strikesLbl.Text = string.format("Strikes: %s (%d/%d)", hearts, st.adminStrikes or 0, st.maxStrikes or 2)

	if adminMini.Visible then
		rebuildAdminMiniList()
	end
end)

ProfileSync.OnClientEvent:Connect(function(prof)
	currentProfile = prof
	coinsLabel.Text = "🪙 " .. tostring(prof.Coins or 0)
	if shopModal.Visible then rebuildShop() end
end)

AdminTelemetrySync.OnClientEvent:Connect(function(data)
	table.clear(latestTelemetryById)
	for _, a in ipairs(data.actors or {}) do
		latestTelemetryById[a.id] = a
	end
	if adminMini.Visible then
		rebuildAdminMiniList()
	end
end)

AdminAlert.OnClientEvent:Connect(function(alert)
	local col = Color3.fromRGB(205, 32, 42)
	local prefix = "⚠️ "
	if alert.kind == "BAIT_PLACED" then
		col = Color3.fromRGB(135, 52, 210)
	elseif alert.kind == "SHRED" then
		col = Color3.fromRGB(36, 152, 78)
		prefix = ""
	elseif alert.kind == "UPGRADE" then
		col = Color3.fromRGB(24, 165, 96)
		prefix = ""
	elseif alert.kind == "QUEUE" then
		col = Color3.fromRGB(26, 158, 94)
		prefix = ""
	elseif alert.kind == "INFO" then
		col = Color3.fromRGB(48, 86, 165)
	end
	showAlert(prefix .. tostring(alert.text or ""), col)
end)

TrialUpdate.OnClientEvent:Connect(function(data)
	if not data or not data.active then
		courtBar.Visible = false
		return
	end
	courtBar.Visible = true
	local isAccused = (data.suspectId == currentState.myActorId)
	voteGuiltyBtn.Visible = not isAccused
	voteInnocentBtn.Visible = not isAccused

	if data.verdict then
		voteStatusLbl.Text = data.verdict
	elseif isAccused then
		voteStatusLbl.Text = "YOU ARE ON TRIAL!\nUse Emotes Below!"
	else
		voteStatusLbl.Text = string.format("Walk on Pad or Click!\n🔴 %d  vs  🟢 %d", data.guilty or 0, data.innocent or 0)
	end
end)

PlaySFX.OnClientEvent:Connect(function(sfxKey, worldPos)
	if typeof(worldPos) == "Vector3" then
		AudioHelper.Play3D(sfxKey, worldPos, 0.75)
	else
		AudioHelper.Play2D(sfxKey, 0.75)
	end
end)


