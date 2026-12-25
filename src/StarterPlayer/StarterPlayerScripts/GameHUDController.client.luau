-- Client HUD: Modern Glass Design, Spring Micro-Animations, Simplified Unified Cards, Live 3D Hotbar Icons & Modals
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

-- Hide default Roblox Backpack/Tool hotbar (tools are auto-equipped cleanly)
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

local InputsFolder = ReplicatedStorage:WaitForChild("Inputs")
local playCtx    = InputsFolder:WaitForChild("PlayContext")
local cheaterCtx = InputsFolder:WaitForChild("CheaterContext")
local adminCtx   = InputsFolder:WaitForChild("AdminContext")

-- ============================================================
-- DESIGN TOKENS & MOTION HELPERS
-- ============================================================
local THEME = {
	GlassTop   = Color3.fromRGB(24, 30, 46),
	GlassBot   = Color3.fromRGB(12, 15, 24),
	CardBg     = Color3.fromRGB(20, 26, 40),
	ChipBg     = Color3.fromRGB(26, 33, 50),
	MutedText  = Color3.fromRGB(168, 184, 212),
	BrightText = Color3.fromRGB(242, 247, 255),
	Gold       = Color3.fromRGB(255, 214, 68),
	Emerald    = Color3.fromRGB(52, 238, 142),
	Admin      = Color3.fromRGB(255, 78, 86),
	Cheater    = Color3.fromRGB(198, 92, 255),
	Digger     = Color3.fromRGB(64, 224, 255),
	Lobby      = Color3.fromRGB(255, 210, 72),
}

local PICKAXE_COLORS: {[string]: Color3} = {
	WoodPickaxe    = Color3.fromRGB(198, 146, 88),
	StonePickaxe   = Color3.fromRGB(175, 184, 198),
	IronPickaxe    = Color3.fromRGB(230, 238, 250),
	GoldPickaxe    = Color3.fromRGB(255, 212, 64),
	DiamondPickaxe = Color3.fromRGB(62, 240, 255),
}

local TWEEN_FAST   = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_SMOOTH = TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local TWEEN_SPRING = TweenInfo.new(0.30, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = parent
	return c
end

local function stroke(parent: Instance, col: Color3, thick: number?, trans: number?)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick or 1.8
	s.Transparency = trans or 0.12
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function glass(frame: GuiObject, topCol: Color3?, botCol: Color3?, trans: number?)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = trans or 0.10
	frame.BorderSizePixel = 0
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(topCol or THEME.GlassTop, botCol or THEME.GlassBot)
	grad.Parent = frame
	return grad
end

local function maxText(lbl: GuiObject, maxPx: number, minPx: number?)
	local c = lbl:FindFirstChildOfClass("UITextSizeConstraint")
	if not c then
		c = Instance.new("UITextSizeConstraint")
		c.Parent = lbl
	end
	c.MaxTextSize = maxPx
	c.MinTextSize = minPx or 9
	return c
end

local function ensureScale(obj: GuiObject): UIScale
	local sc = obj:FindFirstChildOfClass("UIScale")
	if not sc then
		sc = Instance.new("UIScale")
		sc.Parent = obj
	end
	return sc
end

local function pulsePop(obj: GuiObject, peak: number?, dur: number?)
	local sc = ensureScale(obj)
	sc.Scale = peak or 1.12
	TweenService:Create(sc, TweenInfo.new(dur or 0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

local function bindButtonJuice(btn: GuiButton, hoverScale: number?, pressScale: number?)
	local sc = ensureScale(btn)
	local hScale = hoverScale or 1.05
	local pScale = pressScale or 0.92
	local hovered = false

	btn.MouseEnter:Connect(function()
		hovered = true
		TweenService:Create(sc, TWEEN_FAST, {Scale = hScale}):Play()
	end)
	btn.MouseLeave:Connect(function()
		hovered = false
		TweenService:Create(sc, TWEEN_FAST, {Scale = 1}):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = pScale}):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(sc, TWEEN_SPRING, {Scale = hovered and hScale or 1}):Play()
	end)
	return sc
end

local function makeBtn(parent: Instance, name: string, size: UDim2, pos: UDim2, text: string, bgColor: Color3, textColor: Color3?, maxFont: number?)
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
	corner(b, 10)
	maxText(b, maxFont or 18, 9)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = b
	bindButtonJuice(b)
	return b
end

local function formatNumber(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local k
	while true do
		s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return s
end

local function lerpAngleDeg(cur: number, target: number, alpha: number): number
	local diff = ((target - cur + 180) % 360) - 180
	return cur + diff * math.clamp(alpha, 0, 1)
end

-- ============================================================
-- LIVE CLIENT STATE
-- ============================================================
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
local lastRoleSeen = ""
local lastPhaseSeen = ""
local lastCoinsSeen: number? = nil
local lastGoldSeen: number? = nil
local lastTeamProgSeen = -1
local lastStrikesSeen: number? = nil
local lastInQueueSeen: boolean? = nil
local prevInvCount = 0
local displayedArrowAngle = 0
local slotWasOnCooldown: {[string]: boolean} = {}

localPlayer:SetAttribute("AdminTrailsEnabled", true)

local oldGui = playerGui:FindFirstChild("ExposedHUD")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "ExposedHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- ============================================================
-- 1. STREAMLINED AUTO-SIZING TOP CAPSULE (Zero Dead Gaps!)
-- ============================================================
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 10)
topBar.Size = UDim2.new(0, 0, 0, 46)
topBar.AutomaticSize = Enum.AutomaticSize.X
topBar.Parent = gui
glass(topBar)
corner(topBar, 23)
local topStroke = stroke(topBar, THEME.Lobby, 2, 0.10)

local topPad = Instance.new("UIPadding")
topPad.PaddingLeft = UDim.new(0, 7)
topPad.PaddingRight = UDim.new(0, 7)
topPad.PaddingTop = UDim.new(0, 5)
topPad.PaddingBottom = UDim.new(0, 5)
topPad.Parent = topBar

local topLayout = Instance.new("UIListLayout")
topLayout.FillDirection = Enum.FillDirection.Horizontal
topLayout.SortOrder = Enum.SortOrder.LayoutOrder
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topLayout.Padding = UDim.new(0, 8)
topLayout.Parent = topBar

local rolePill = Instance.new("TextLabel")
rolePill.Name = "RolePill"
rolePill.LayoutOrder = 1
rolePill.Size = UDim2.new(0, 124, 0, 34)
rolePill.BackgroundColor3 = THEME.ChipBg
rolePill.BackgroundTransparency = 0.08
rolePill.Text = "🏠 LOBBY"
rolePill.TextColor3 = THEME.Lobby
rolePill.Font = Enum.Font.FredokaOne
rolePill.TextScaled = true
rolePill.Parent = topBar
corner(rolePill, 17)
maxText(rolePill, 18)
local rolePillStroke = stroke(rolePill, THEME.Lobby, 1.5, 0.35)

local timerChip = Instance.new("Frame")
timerChip.Name = "TimerChip"
timerChip.LayoutOrder = 2
timerChip.Size = UDim2.new(0, 118, 0, 34)
timerChip.BackgroundColor3 = Color3.fromRGB(16, 21, 34)
timerChip.BackgroundTransparency = 0.25
timerChip.BorderSizePixel = 0
timerChip.Parent = topBar
corner(timerChip, 17)

local phaseLabel = Instance.new("TextLabel")
phaseLabel.Name = "PhaseLabel"
phaseLabel.Size = UDim2.new(1, -10, 0, 11)
phaseLabel.Position = UDim2.new(0, 5, 0, 2)
phaseLabel.BackgroundTransparency = 1
phaseLabel.Text = "LOBBY"
phaseLabel.TextColor3 = THEME.MutedText
phaseLabel.Font = Enum.Font.GothamBold
phaseLabel.TextScaled = true
phaseLabel.Parent = timerChip
maxText(phaseLabel, 10, 7)

local timerLabel = Instance.new("TextLabel")
timerLabel.Name = "TimerLabel"
timerLabel.Size = UDim2.new(1, -10, 0, 20)
timerLabel.Position = UDim2.new(0, 5, 0, 13)
timerLabel.BackgroundTransparency = 1
timerLabel.Text = "00:12"
timerLabel.TextColor3 = THEME.BrightText
timerLabel.Font = Enum.Font.FredokaOne
timerLabel.TextScaled = true
timerLabel.Parent = timerChip
maxText(timerLabel, 19, 10)

local coinsChip = Instance.new("Frame")
coinsChip.Name = "CoinsPill"
coinsChip.LayoutOrder = 3
coinsChip.Size = UDim2.new(0, 106, 0, 34)
coinsChip.BackgroundColor3 = THEME.ChipBg
coinsChip.BackgroundTransparency = 0.08
coinsChip.BorderSizePixel = 0
coinsChip.Parent = topBar
corner(coinsChip, 17)
stroke(coinsChip, THEME.Gold, 1.3, 0.50)

local coinIcon = Instance.new("TextLabel")
coinIcon.Name = "CoinEmblem"
coinIcon.Size = UDim2.new(0, 20, 0, 20)
coinIcon.Position = UDim2.new(0, 8, 0.5, -10)
coinIcon.BackgroundColor3 = Color3.fromRGB(255, 198, 38)
coinIcon.BorderSizePixel = 0
coinIcon.Text = "C"
coinIcon.TextColor3 = Color3.fromRGB(92, 58, 8)
coinIcon.Font = Enum.Font.FredokaOne
coinIcon.TextScaled = true
coinIcon.Parent = coinsChip
corner(coinIcon, 10)
stroke(coinIcon, Color3.fromRGB(255, 238, 138), 1.4, 0.1)
maxText(coinIcon, 13, 9)

local coinsLabel = Instance.new("TextLabel")
coinsLabel.Name = "CoinsValue"
coinsLabel.Size = UDim2.new(1, -38, 1, -4)
coinsLabel.Position = UDim2.new(0, 32, 0, 2)
coinsLabel.BackgroundTransparency = 1
coinsLabel.Text = "120"
coinsLabel.TextColor3 = THEME.Gold
coinsLabel.Font = Enum.Font.FredokaOne
coinsLabel.TextScaled = true
coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
coinsLabel.Parent = coinsChip
maxText(coinsLabel, 17, 10)

local shopToggleBtn = makeBtn(topBar, "ShopToggleBtn", UDim2.new(0, 88, 0, 34), UDim2.new(), "🛒 SHOP", Color3.fromRGB(38, 152, 232), Color3.new(1, 1, 1), 16)
shopToggleBtn.LayoutOrder = 4
corner(shopToggleBtn, 17)

-- Smart Event Banner (Auto-fades during quiet mining so top-center stays clean!)
local bannerLabel = Instance.new("TextLabel")
bannerLabel.Name = "Banner"
bannerLabel.AnchorPoint = Vector2.new(0.5, 0)
bannerLabel.Size = UDim2.new(0, 500, 0, 28)
bannerLabel.Position = UDim2.new(0.5, 0, 0, 62)
bannerLabel.BackgroundColor3 = Color3.fromRGB(15, 19, 30)
bannerLabel.BackgroundTransparency = 0.22
bannerLabel.Text = ""
bannerLabel.TextColor3 = THEME.BrightText
bannerLabel.Font = Enum.Font.GothamBold
bannerLabel.TextScaled = true
bannerLabel.Visible = false
bannerLabel.Parent = gui
corner(bannerLabel, 14)
maxText(bannerLabel, 15, 9)
local bannerPad = Instance.new("UIPadding")
bannerPad.PaddingLeft = UDim.new(0, 14)
bannerPad.PaddingRight = UDim.new(0, 14)
bannerPad.Parent = bannerLabel
local bannerStroke = stroke(bannerLabel, Color3.fromRGB(80, 110, 160), 1.4, 0.45)

local lastBannerText = ""
local bannerSeq = 0
local bannerShownVisible = false

local function updateSmartBanner(text: string, phase: string)
	local clean = text or ""
	if clean == "" then
		bannerLabel.Visible = false
		bannerShownVisible = false
		return
	end
	local keepPinned = (phase ~= "MINING")
	if clean ~= lastBannerText or (keepPinned and not bannerShownVisible) then
		lastBannerText = clean
		bannerSeq += 1
		local mySeq = bannerSeq
		bannerLabel.Text = clean
		bannerLabel.Visible = true
		bannerShownVisible = true
		bannerLabel.BackgroundTransparency = 0.22
		bannerLabel.TextTransparency = 0
		bannerStroke.Transparency = 0.45
		bannerLabel.Position = UDim2.new(0.5, 0, 0, 56)
		TweenService:Create(bannerLabel, TWEEN_SMOOTH, {
			Position = UDim2.new(0.5, 0, 0, 62),
		}):Play()

		if not keepPinned then
			task.delay(5.0, function()
				if bannerSeq == mySeq and currentState.phase == "MINING" then
					local fadeOut = TweenService:Create(bannerLabel, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						BackgroundTransparency = 1,
						TextTransparency = 1,
						Position = UDim2.new(0.5, 0, 0, 54),
					})
					TweenService:Create(bannerStroke, TweenInfo.new(0.35), {Transparency = 1}):Play()
					fadeOut.Completed:Connect(function()
						if bannerSeq == mySeq then
							bannerLabel.Visible = false
							bannerShownVisible = false
						end
					end)
					fadeOut:Play()
				end
			end)
		end
	end
end

-- ============================================================
-- 1B. FULL-BAG COMPASS WAYPOINT CAPSULE & SPRING TOAST ALERTS
-- ============================================================
local shredderGuide = Instance.new("Frame")
shredderGuide.Name = "ShredderArrowGuide"
shredderGuide.AnchorPoint = Vector2.new(0.5, 0)
shredderGuide.Size = UDim2.new(0, 326, 0, 48)
shredderGuide.Position = UDim2.new(0.5, 0, 0, 96)
shredderGuide.Visible = false
shredderGuide.ZIndex = 9
shredderGuide.Parent = gui
glass(shredderGuide, Color3.fromRGB(34, 26, 14), Color3.fromRGB(18, 14, 8), 0.08)
corner(shredderGuide, 24)
local shredderGuideStroke = stroke(shredderGuide, THEME.Gold, 2.2, 0.05)
local shredderGuideScale = ensureScale(shredderGuide)

local compassDial = Instance.new("Frame")
compassDial.Name = "CompassDial"
compassDial.Size = UDim2.new(0, 36, 0, 36)
compassDial.Position = UDim2.new(0, 7, 0.5, -18)
compassDial.BackgroundColor3 = Color3.fromRGB(44, 34, 16)
compassDial.BorderSizePixel = 0
compassDial.ZIndex = 10
compassDial.Parent = shredderGuide
corner(compassDial, 18)
stroke(compassDial, Color3.fromRGB(255, 224, 92), 1.6, 0.2)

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
arrowHead.Size = UDim2.new(0, 22, 0, 18)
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
arrowShaft.Size = UDim2.new(0, 5, 0, 12)
arrowShaft.Position = UDim2.new(0.5, 0, 0.67, 0)
arrowShaft.BackgroundColor3 = Color3.fromRGB(255, 212, 56)
arrowShaft.BorderSizePixel = 0
arrowShaft.ZIndex = 11
arrowShaft.Parent = arrowPivot
corner(arrowShaft, 3)

local guideTitle = Instance.new("TextLabel")
guideTitle.Name = "GuideTitle"
guideTitle.Size = UDim2.new(1, -58, 0, 21)
guideTitle.Position = UDim2.new(0, 50, 0, 5)
guideTitle.BackgroundTransparency = 1
guideTitle.Text = "BAG FULL • GO TO SHREDDER"
guideTitle.TextColor3 = Color3.fromRGB(255, 224, 72)
guideTitle.Font = Enum.Font.FredokaOne
guideTitle.TextScaled = true
guideTitle.TextXAlignment = Enum.TextXAlignment.Left
guideTitle.ZIndex = 10
guideTitle.Parent = shredderGuide
maxText(guideTitle, 16, 9)

local guideSub = Instance.new("TextLabel")
guideSub.Name = "GuideSub"
guideSub.Size = UDim2.new(1, -58, 0, 16)
guideSub.Position = UDim2.new(0, 50, 0, 26)
guideSub.BackgroundTransparency = 1
guideSub.Text = "⚙️ 0m away"
guideSub.TextColor3 = Color3.fromRGB(224, 236, 252)
guideSub.Font = Enum.Font.GothamBold
guideSub.TextScaled = true
guideSub.TextXAlignment = Enum.TextXAlignment.Left
guideSub.ZIndex = 10
guideSub.Parent = shredderGuide
maxText(guideSub, 13, 8)

local alertBanner = Instance.new("TextLabel")
alertBanner.Name = "AlertToast"
alertBanner.AnchorPoint = Vector2.new(0.5, 0)
alertBanner.Size = UDim2.new(0, 440, 0, 38)
alertBanner.Position = UDim2.new(0.5, 0, 0, 96)
alertBanner.BackgroundColor3 = Color3.fromRGB(185, 28, 38)
alertBanner.BackgroundTransparency = 0.06
alertBanner.Text = ""
alertBanner.TextColor3 = Color3.new(1, 1, 1)
alertBanner.Font = Enum.Font.FredokaOne
alertBanner.TextScaled = true
alertBanner.Visible = false
alertBanner.ZIndex = 13
alertBanner.Parent = gui
corner(alertBanner, 19)
maxText(alertBanner, 17, 10)
local alertPad = Instance.new("UIPadding")
alertPad.PaddingLeft = UDim.new(0, 16)
alertPad.PaddingRight = UDim.new(0, 16)
alertPad.Parent = alertBanner
local alertStroke = stroke(alertBanner, Color3.fromRGB(255, 235, 165), 2, 0.2)
local alertScale = ensureScale(alertBanner)

local alertSeq = 0
local function getAlertTargetY(): number
	local y = 64
	if bannerShownVisible then y = 96 end
	if shredderGuide.Visible then y = math.max(y, 150) end
	return y
end

local function showAlert(text: string, bgColor: Color3?)
	alertSeq += 1
	local mySeq = alertSeq
	local targetY = getAlertTargetY()

	alertBanner.Text = text
	alertBanner.BackgroundColor3 = bgColor or Color3.fromRGB(185, 28, 38)
	alertBanner.BackgroundTransparency = 0.06
	alertBanner.TextTransparency = 0
	alertStroke.Transparency = 0.2
	alertBanner.Position = UDim2.new(0.5, 0, 0, targetY - 10)
	alertScale.Scale = 0.86
	alertBanner.Visible = true

	TweenService:Create(alertScale, TWEEN_SPRING, {Scale = 1}):Play()
	TweenService:Create(alertBanner, TWEEN_SMOOTH, {
		Position = UDim2.new(0.5, 0, 0, targetY),
	}):Play()

	task.delay(3.1, function()
		if alertSeq ~= mySeq then return end
		local outTw = TweenService:Create(alertBanner, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			BackgroundTransparency = 1,
			TextTransparency = 1,
			Position = UDim2.new(0.5, 0, 0, getAlertTargetY() - 10),
		})
		TweenService:Create(alertStroke, TweenInfo.new(0.22), {Transparency = 1}):Play()
		outTw.Completed:Connect(function()
			if alertSeq == mySeq then
				alertBanner.Visible = false
			end
		end)
		outTw:Play()
	end)
end

-- ============================================================
-- 2. UNIFIED BOTTOM-LEFT MINER STATUS CARD (Team Quota + Gold + Pickaxe!)
-- Strictly hidden for Admin!
-- ============================================================
local quotaFrame = Instance.new("Frame")
quotaFrame.Name = "QuotaBar"
quotaFrame.AnchorPoint = Vector2.new(0, 1)
quotaFrame.Size = UDim2.new(0, 284, 0, 78)
quotaFrame.Position = UDim2.new(0, 16, 1, -16)
quotaFrame.Visible = false
quotaFrame.Parent = gui
glass(quotaFrame)
corner(quotaFrame, 14)
local quotaStroke = stroke(quotaFrame, THEME.Digger, 2, 0.14)

local quotaText = Instance.new("TextLabel")
quotaText.Name = "QuotaTitle"
quotaText.Size = UDim2.new(0.58, -10, 0, 18)
quotaText.Position = UDim2.new(0, 12, 0, 7)
quotaText.BackgroundTransparency = 1
quotaText.Text = "⛏️ TEAM QUOTA (3)"
quotaText.TextColor3 = THEME.BrightText
quotaText.Font = Enum.Font.FredokaOne
quotaText.TextScaled = true
quotaText.TextXAlignment = Enum.TextXAlignment.Left
quotaText.Parent = quotaFrame
maxText(quotaText, 14, 9)

local quotaFracText = Instance.new("TextLabel")
quotaFracText.Name = "QuotaNumbers"
quotaFracText.Size = UDim2.new(0.42, -12, 0, 18)
quotaFracText.Position = UDim2.new(0.58, 0, 0, 7)
quotaFracText.BackgroundTransparency = 1
quotaFracText.Text = "0 / 1,650"
quotaFracText.TextColor3 = THEME.Digger
quotaFracText.Font = Enum.Font.FredokaOne
quotaFracText.TextScaled = true
quotaFracText.TextXAlignment = Enum.TextXAlignment.Right
quotaFracText.Parent = quotaFrame
maxText(quotaFracText, 15, 9)

local quotaFillBg = Instance.new("Frame")
quotaFillBg.Name = "Track"
quotaFillBg.Size = UDim2.new(1, -24, 0, 10)
quotaFillBg.Position = UDim2.new(0, 12, 0, 29)
quotaFillBg.BackgroundColor3 = Color3.fromRGB(32, 39, 56)
quotaFillBg.BorderSizePixel = 0
quotaFillBg.ClipsDescendants = true
quotaFillBg.Parent = quotaFrame
corner(quotaFillBg, 5)

local quotaFill = Instance.new("Frame")
quotaFill.Name = "Fill"
quotaFill.Size = UDim2.fromScale(0, 1)
quotaFill.BackgroundColor3 = THEME.Digger
quotaFill.BorderSizePixel = 0
quotaFill.Parent = quotaFillBg
corner(quotaFill, 5)

-- Integrated Gear & Match Gold Row inside the same card (keeps legacy MatchGearBar node hidden/synced for zero breakage!)
local matchGearBar = Instance.new("Frame")
matchGearBar.Name = "MatchGearBar"
matchGearBar.Size = UDim2.new(1, -24, 0, 24)
matchGearBar.Position = UDim2.new(0, 12, 1, -30)
matchGearBar.BackgroundTransparency = 1
matchGearBar.Visible = false
matchGearBar.Parent = quotaFrame

local goldChip = Instance.new("TextLabel")
goldChip.Name = "GoldChip"
goldChip.Size = UDim2.new(0, 92, 1, 0)
goldChip.Position = UDim2.new(0, 0, 0, 0)
goldChip.BackgroundColor3 = THEME.ChipBg
goldChip.BackgroundTransparency = 0.15
goldChip.Text = "💰 0"
goldChip.TextColor3 = THEME.Gold
goldChip.Font = Enum.Font.FredokaOne
goldChip.TextScaled = true
goldChip.Parent = matchGearBar
corner(goldChip, 8)
maxText(goldChip, 14, 9)

local pickChip = Instance.new("TextLabel")
pickChip.Name = "PickChip"
pickChip.Size = UDim2.new(0, 92, 1, 0)
pickChip.Position = UDim2.new(0, 98, 0, 0)
pickChip.BackgroundColor3 = THEME.ChipBg
pickChip.BackgroundTransparency = 0.15
pickChip.Text = "⛏️ Wood"
pickChip.TextColor3 = PICKAXE_COLORS.WoodPickaxe
pickChip.Font = Enum.Font.FredokaOne
pickChip.TextScaled = true
pickChip.Parent = matchGearBar
corner(pickChip, 8)
maxText(pickChip, 13, 9)

local youContribLbl = Instance.new("TextLabel")
youContribLbl.Name = "YouContrib"
youContribLbl.Size = UDim2.new(1, -196, 1, 0)
youContribLbl.Position = UDim2.new(0, 196, 0, 0)
youContribLbl.BackgroundTransparency = 1
youContribLbl.Text = "+0"
youContribLbl.TextColor3 = THEME.MutedText
youContribLbl.Font = Enum.Font.GothamBold
youContribLbl.TextScaled = true
youContribLbl.TextXAlignment = Enum.TextXAlignment.Right
youContribLbl.Parent = matchGearBar
maxText(youContribLbl, 12, 8)

-- ============================================================
-- 2B. ANIMATED 5->8 SLOT ORE BAG CARD (Bottom-Right, Miners Only!)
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
inventoryFrame.Size = UDim2.new(0, 286, 0, 88)
inventoryFrame.Position = UDim2.new(1, -16, 1, -16)
inventoryFrame.Visible = false
inventoryFrame.Parent = gui
glass(inventoryFrame)
corner(inventoryFrame, 14)
local invStroke = stroke(inventoryFrame, THEME.Digger, 2, 0.14)

local invTitle = Instance.new("TextLabel")
invTitle.Name = "InvTitle"
invTitle.Size = UDim2.new(0.62, -10, 0, 18)
invTitle.Position = UDim2.new(0, 12, 0, 6)
invTitle.BackgroundTransparency = 1
invTitle.Text = "🎒 ORE BAG  0 / 5"
invTitle.TextColor3 = THEME.BrightText
invTitle.Font = Enum.Font.FredokaOne
invTitle.TextScaled = true
invTitle.TextXAlignment = Enum.TextXAlignment.Left
invTitle.Parent = inventoryFrame
maxText(invTitle, 14, 9)

local invValueLbl = Instance.new("TextLabel")
invValueLbl.Name = "InvValue"
invValueLbl.Size = UDim2.new(0.38, -12, 0, 18)
invValueLbl.Position = UDim2.new(0.62, 0, 0, 6)
invValueLbl.BackgroundTransparency = 1
invValueLbl.Text = "💰 0"
invValueLbl.TextColor3 = THEME.Gold
invValueLbl.Font = Enum.Font.FredokaOne
invValueLbl.TextScaled = true
invValueLbl.TextXAlignment = Enum.TextXAlignment.Right
invValueLbl.Parent = inventoryFrame
maxText(invValueLbl, 14, 9)

local invSlotsRow = Instance.new("Frame")
invSlotsRow.Name = "SlotsRow"
invSlotsRow.Size = UDim2.new(1, -20, 0, 50)
invSlotsRow.Position = UDim2.new(0, 10, 0, 28)
invSlotsRow.BackgroundTransparency = 1
invSlotsRow.Parent = inventoryFrame

local invRowLayout = Instance.new("UIListLayout")
invRowLayout.FillDirection = Enum.FillDirection.Horizontal
invRowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
invRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
invRowLayout.Padding = UDim.new(0, 6)
invRowLayout.Parent = invSlotsRow

local invSlotRefs = {}
for i = 1, MAX_INV_SLOTS do
	local slot = Instance.new("Frame")
	slot.Name = "InvSlot_" .. i
	slot.Size = UDim2.new(0, 49, 0, 49)
	slot.BackgroundColor3 = Color3.fromRGB(22, 27, 42)
	slot.BorderSizePixel = 0
	slot.Parent = invSlotsRow
	corner(slot, 10)
	local sst = stroke(slot, Color3.fromRGB(54, 64, 88), 1.6, 0.25)
	local ssc = ensureScale(slot)

	local emptyNum = Instance.new("TextLabel")
	emptyNum.Name = "EmptyNum"
	emptyNum.Size = UDim2.fromScale(1, 1)
	emptyNum.BackgroundTransparency = 1
	emptyNum.Text = "•"
	emptyNum.TextColor3 = Color3.fromRGB(68, 78, 104)
	emptyNum.Font = Enum.Font.FredokaOne
	emptyNum.TextSize = 18
	emptyNum.Parent = slot

	local gem = Instance.new("Frame")
	gem.Name = "OreGem"
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Size = UDim2.new(0, 16, 0, 16)
	gem.Position = UDim2.new(0.5, 0, 0.33, 0)
	gem.Rotation = 45
	gem.BackgroundColor3 = THEME.Digger
	gem.BorderSizePixel = 0
	gem.Visible = false
	gem.Parent = slot
	corner(gem, 4)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "OreName"
	nameLbl.Size = UDim2.new(1, -4, 0, 12)
	nameLbl.Position = UDim2.new(0, 2, 0, 26)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = ""
	nameLbl.TextColor3 = Color3.new(1, 1, 1)
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextScaled = true
	nameLbl.Visible = false
	nameLbl.Parent = slot
	maxText(nameLbl, 10, 7)

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "OreVal"
	valLbl.Size = UDim2.new(1, -4, 0, 11)
	valLbl.Position = UDim2.new(0, 2, 1, -12)
	valLbl.BackgroundTransparency = 1
	valLbl.Text = ""
	valLbl.TextColor3 = Color3.fromRGB(255, 224, 92)
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextScaled = true
	valLbl.Visible = false
	valLbl.Parent = slot
	maxText(valLbl, 10, 7)

	invSlotRefs[i] = {
		Frame = slot,
		Stroke = sst,
		Scale = ssc,
		EmptyNum = emptyNum,
		Gem = gem,
		NameLbl = nameLbl,
		ValLbl = valLbl,
	}
end

local lastCapSeen = 5
local function updateInventoryUI(inv: {string}?, maxSlots: number?)
	local items = inv or {}
	local cap = math.clamp(maxSlots or (GameConfig.INVENTORY_MAX_SLOTS or 5), 1, MAX_INV_SLOTS)
	local count = #items
	local totalVal = 0

	local expanded = (cap > 5)
	local targetW = expanded and 386 or 286
	if cap ~= lastCapSeen then
		lastCapSeen = cap
		TweenService:Create(inventoryFrame, TWEEN_SPRING, {Size = UDim2.new(0, targetW, 0, 88)}):Play()
	else
		inventoryFrame.Size = UDim2.new(0, targetW, 0, 88)
	end
	invRowLayout.Padding = expanded and UDim.new(0, 5) or UDim.new(0, 6)

	for i = 1, MAX_INV_SLOTS do
		local ref = invSlotRefs[i]
		ref.Frame.Visible = (i <= cap)
		ref.Frame.Size = expanded and UDim2.new(0, 42, 0, 47) or UDim2.new(0, 49, 0, 49)
		local oreType = items[i]
		if oreType and i <= cap then
			local def = GameConfig.BLOCKS[oreType]
			local col = (def and (def.XRayColor or def.FleckColor or def.Color)) or THEME.Digger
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
			ref.Frame.BackgroundColor3 = Color3.fromRGB(28, 35, 52)
			ref.Stroke.Color = col
			ref.Stroke.Thickness = 2
			ref.Stroke.Transparency = 0.05

			if i > prevInvCount then
				ref.Scale.Scale = 0.62
				TweenService:Create(ref.Scale, TWEEN_SPRING, {Scale = 1}):Play()
			end
		else
			ref.EmptyNum.Visible = true
			ref.Gem.Visible = false
			ref.NameLbl.Visible = false
			ref.ValLbl.Visible = false
			ref.Frame.BackgroundColor3 = Color3.fromRGB(20, 25, 38)
			ref.Stroke.Color = Color3.fromRGB(54, 64, 88)
			ref.Stroke.Thickness = 1.5
			ref.Stroke.Transparency = 0.3
		end
	end

	if count == 0 and prevInvCount > 0 then
		pulsePop(inventoryFrame, 1.05, 0.22)
	end
	prevInvCount = count

	local isFull = (count >= cap)
	if isFull then
		invTitle.Text = string.format("⚡ BAG FULL  %d / %d", count, cap)
		invTitle.TextColor3 = THEME.Gold
		invStroke.Color = THEME.Gold
	else
		invTitle.Text = string.format("🎒 ORE BAG  %d / %d", count, cap)
		invTitle.TextColor3 = THEME.BrightText
		invStroke.Color = (currentState.role == "CHEATER") and THEME.Cheater or THEME.Digger
	end
	invValueLbl.Text = (totalVal > 0) and ("💰 +" .. tostring(totalVal)) or "💰 0"
end

-- ============================================================
-- 3. AUTO-SIZING ADMIN TELEMETRY CARD (Fits 3..9 Suspects Cleanly!)
-- ============================================================
local adminMini = Instance.new("Frame")
adminMini.Name = "AdminTelemetryMini"
adminMini.AnchorPoint = Vector2.new(1, 0)
adminMini.Size = UDim2.new(0, 234, 0, 0)
adminMini.AutomaticSize = Enum.AutomaticSize.Y
adminMini.Position = UDim2.new(1, -16, 0, 68)
adminMini.Visible = false
adminMini.Parent = gui
glass(adminMini)
corner(adminMini, 14)
stroke(adminMini, THEME.Admin, 1.8, 0.16)

local adminPad = Instance.new("UIPadding")
adminPad.PaddingLeft = UDim.new(0, 10)
adminPad.PaddingRight = UDim.new(0, 10)
adminPad.PaddingTop = UDim.new(0, 8)
adminPad.PaddingBottom = UDim.new(0, 10)
adminPad.Parent = adminMini

local adminStack = Instance.new("UIListLayout")
adminStack.FillDirection = Enum.FillDirection.Vertical
adminStack.SortOrder = Enum.SortOrder.LayoutOrder
adminStack.Padding = UDim.new(0, 5)
adminStack.Parent = adminMini

local strikesLbl = Instance.new("TextLabel")
strikesLbl.LayoutOrder = 1
strikesLbl.Size = UDim2.new(1, 0, 0, 20)
strikesLbl.BackgroundTransparency = 1
strikesLbl.Text = "STRIKES  ❤️❤️"
strikesLbl.TextColor3 = THEME.Gold
strikesLbl.Font = Enum.Font.FredokaOne
strikesLbl.TextScaled = true
strikesLbl.TextXAlignment = Enum.TextXAlignment.Left
strikesLbl.Parent = adminMini
maxText(strikesLbl, 15, 9)

local miniList = Instance.new("Frame")
miniList.LayoutOrder = 2
miniList.Size = UDim2.new(1, 0, 0, 0)
miniList.AutomaticSize = Enum.AutomaticSize.Y
miniList.BackgroundTransparency = 1
miniList.Parent = adminMini

local miniLayout = Instance.new("UIListLayout")
miniLayout.Padding = UDim.new(0, 4)
miniLayout.SortOrder = Enum.SortOrder.LayoutOrder
miniLayout.Parent = miniList

-- ============================================================
-- 4. BOTTOM-CENTER ABILITY HOTBAR WITH LIVE 3D ANIMATED ICONS!
-- ============================================================
local targetPill = Instance.new("TextLabel")
targetPill.Name = "TargetLockPill"
targetPill.Size = UDim2.new(0, 340, 0, 30)
targetPill.AnchorPoint = Vector2.new(0.5, 1)
targetPill.Position = UDim2.new(0.5, 0, 1, -112)
targetPill.BackgroundColor3 = Color3.fromRGB(185, 24, 34)
targetPill.BackgroundTransparency = 0.08
targetPill.Text = ""
targetPill.TextColor3 = Color3.new(1, 1, 1)
targetPill.Font = Enum.Font.FredokaOne
targetPill.TextScaled = true
targetPill.Visible = false
targetPill.Parent = gui
corner(targetPill, 15)
maxText(targetPill, 15, 9)
local targetPillPad = Instance.new("UIPadding")
targetPillPad.PaddingLeft = UDim.new(0, 12)
targetPillPad.PaddingRight = UDim.new(0, 12)
targetPillPad.Parent = targetPill
stroke(targetPill, THEME.Gold, 1.8, 0.15)
local targetPillScale = ensureScale(targetPill)

local hotbar = Instance.new("Frame")
hotbar.Name = "AbilityHotbar"
hotbar.AnchorPoint = Vector2.new(0.5, 1)
hotbar.Position = UDim2.new(0.5, 0, 1, -14)
hotbar.Size = UDim2.new(0, 0, 0, 90)
hotbar.AutomaticSize = Enum.AutomaticSize.X
hotbar.Visible = false
hotbar.Parent = gui
glass(hotbar)
corner(hotbar, 18)
local hotbarStroke = stroke(hotbar, THEME.Digger, 2, 0.14)

local hbPad = Instance.new("UIPadding")
hbPad.PaddingLeft = UDim.new(0, 10)
hbPad.PaddingRight = UDim.new(0, 10)
hbPad.PaddingTop = UDim.new(0, 7)
hbPad.PaddingBottom = UDim.new(0, 7)
hbPad.Parent = hotbar

local hbLayout = Instance.new("UIListLayout")
hbLayout.FillDirection = Enum.FillDirection.Horizontal
hbLayout.SortOrder = Enum.SortOrder.LayoutOrder
hbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hbLayout.VerticalAlignment = Enum.VerticalAlignment.Center
hbLayout.Padding = UDim.new(0, 10)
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
	IconModel: Model?,
	PhaseOffset: number,
}

local abilitySlots: {[string]: SlotRef} = {}

local function createAbilitySlot(id: string, title: string, keyHint: string, accent: Color3, iconId: string, layoutOrder: number, onPress: () -> ())
	local btn = Instance.new("TextButton")
	btn.Name = "Slot_" .. id
	btn.LayoutOrder = layoutOrder
	btn.Size = UDim2.new(0, 76, 0, 76)
	btn.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.ClipsDescendants = true
	btn.Visible = false
	btn.Parent = hotbar
	corner(btn, 14)
	local st = stroke(btn, accent, 2.2, 0.10)
	bindButtonJuice(btn, 1.07, 0.90)

	local _, iconModel = AbilityIconFactory.CreateViewportIcon(btn, iconId)

	local keyBadge = Instance.new("TextLabel")
	keyBadge.Name = "KeyBadge"
	keyBadge.Size = UDim2.new(0, 28, 0, 16)
	keyBadge.Position = UDim2.new(0, 4, 0, 4)
	keyBadge.BackgroundColor3 = Color3.fromRGB(10, 13, 20)
	keyBadge.BackgroundTransparency = 0.18
	keyBadge.Text = keyHint
	keyBadge.TextColor3 = Color3.fromRGB(232, 240, 255)
	keyBadge.Font = Enum.Font.GothamBold
	keyBadge.TextScaled = true
	keyBadge.ZIndex = 4
	keyBadge.Parent = btn
	corner(keyBadge, 5)
	maxText(keyBadge, 11, 8)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, -8, 0, 16)
	titleLbl.Position = UDim2.new(0, 4, 1, -19)
	titleLbl.BackgroundColor3 = Color3.fromRGB(10, 13, 22)
	titleLbl.BackgroundTransparency = 0.25
	titleLbl.Text = title
	titleLbl.TextColor3 = accent
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextScaled = true
	titleLbl.ZIndex = 4
	titleLbl.Parent = btn
	corner(titleLbl, 5)
	maxText(titleLbl, 11, 7)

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

	local overlay = Instance.new("Frame")
	overlay.Name = "CooldownOverlay"
	overlay.AnchorPoint = Vector2.new(0, 1)
	overlay.Position = UDim2.new(0, 0, 1, 0)
	overlay.Size = UDim2.fromScale(1, 0)
	overlay.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	overlay.BackgroundTransparency = 0.28
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.ZIndex = 6
	overlay.Parent = btn

	local timerLbl = Instance.new("TextLabel")
	timerLbl.Name = "TimerLabel"
	timerLbl.Size = UDim2.fromScale(1, 0.65)
	timerLbl.Position = UDim2.fromScale(0, 0.12)
	timerLbl.BackgroundTransparency = 1
	timerLbl.Text = ""
	timerLbl.TextColor3 = Color3.new(1, 1, 1)
	timerLbl.TextStrokeTransparency = 0.18
	timerLbl.Font = Enum.Font.FredokaOne
	timerLbl.TextScaled = true
	timerLbl.Visible = false
	timerLbl.ZIndex = 7
	timerLbl.Parent = btn
	maxText(timerLbl, 24, 10)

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
		IconModel = iconModel,
		PhaseOffset = layoutOrder * 1.15,
	}
end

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
		showAlert("Hover over a miner first to Ban Smash!", Color3.fromRGB(54, 82, 148))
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
	pulsePop(abilitySlots.Trails.Button, 1.10, 0.20)
	AudioHelper.Play2D("UiClick", 0.5)
end

local function doDiggerReport()
	if currentState.role ~= "DIGGER" or currentState.phase ~= "MINING" then return end
	local elapsed = os.clock() - lastStateSyncClock
	local rcd = math.max(0, (currentState.reportCooldown or 0) - elapsed)
	if rcd > 0.1 then
		showAlert("🚩 Report ready in " .. tostring(math.ceil(rcd)) .. "s", Color3.fromRGB(66, 72, 90))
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

createAbilitySlot("XRay",       "X-RAY",     "X",   Color3.fromRGB(45, 240, 255),  "XRay",       1, function() triggerCheatAbility("XRay") end)
createAbilitySlot("FastMine",   "FASTMINE",  "F",   Color3.fromRGB(255, 155, 38),  "FastMine",   2, function() triggerCheatAbility("FastMine") end)
createAbilitySlot("SpeedReach", "SPEED",     "G",   Color3.fromRGB(200, 85, 255),  "SpeedReach", 3, function() triggerCheatAbility("SpeedReach") end)

createAbilitySlot("BanSmash",   "SMASH",     "LMB", Color3.fromRGB(255, 65, 72),   "BanSmash",   1, doAdminSmash)
createAbilitySlot("Vanish",     "VANISH",    "V",   Color3.fromRGB(95, 225, 255),  "Vanish",     2, doVanish)
createAbilitySlot("BaitVein",   "BAIT",      "B",   Color3.fromRGB(255, 85, 235),  "BaitVein",   3, doPlaceBait)
createAbilitySlot("Trails",     "TRAILS",    "T",   Color3.fromRGB(65, 245, 145),  "Trails",     4, doToggleTrails)

createAbilitySlot("Report",     "REPORT",    "R",   Color3.fromRGB(255, 115, 55),  "Report",     1, doDiggerReport)

-- ============================================================
-- 5. UNIFIED LOBBY DOCK (Queue Status Pill + Clean Role Selector!)
-- ============================================================
local queueStatusPill = Instance.new("TextLabel")
queueStatusPill.Name = "QueueStatusPill"
queueStatusPill.AnchorPoint = Vector2.new(0.5, 1)
queueStatusPill.Size = UDim2.new(0, 396, 0, 28)
queueStatusPill.Position = UDim2.new(0.5, 0, 1, -68)
queueStatusPill.BackgroundColor3 = Color3.fromRGB(16, 24, 34)
queueStatusPill.BackgroundTransparency = 0.10
queueStatusPill.Text = "🟢 STEP INTO PLAY ZONE  •  0 / 10"
queueStatusPill.TextColor3 = Color3.fromRGB(205, 232, 220)
queueStatusPill.Font = Enum.Font.FredokaOne
queueStatusPill.TextScaled = true
queueStatusPill.Visible = false
queueStatusPill.Parent = gui
corner(queueStatusPill, 14)
maxText(queueStatusPill, 14, 9)
local queuePillStroke = stroke(queueStatusPill, THEME.Emerald, 1.6, 0.25)

local lobbyBar = Instance.new("Frame")
lobbyBar.Name = "LobbyRoleBar"
lobbyBar.AnchorPoint = Vector2.new(0.5, 1)
lobbyBar.Size = UDim2.new(0, 396, 0, 48)
lobbyBar.Position = UDim2.new(0.5, 0, 1, -14)
lobbyBar.Parent = gui
glass(lobbyBar)
corner(lobbyBar, 16)
stroke(lobbyBar, THEME.Lobby, 1.8, 0.20)

local lobbyPad = Instance.new("UIPadding")
lobbyPad.PaddingLeft = UDim.new(0, 8)
lobbyPad.PaddingRight = UDim.new(0, 8)
lobbyPad.PaddingTop = UDim.new(0, 7)
lobbyPad.PaddingBottom = UDim.new(0, 7)
lobbyPad.Parent = lobbyBar

local lobbyRow = Instance.new("UIListLayout")
lobbyRow.FillDirection = Enum.FillDirection.Horizontal
lobbyRow.SortOrder = Enum.SortOrder.LayoutOrder
lobbyRow.HorizontalAlignment = Enum.HorizontalAlignment.Center
lobbyRow.VerticalAlignment = Enum.VerticalAlignment.Center
lobbyRow.Padding = UDim.new(0, 8)
lobbyRow.Parent = lobbyBar

local rolePrefBtns: {[string]: {Btn: TextButton, Stroke: UIStroke, BaseCol: Color3}} = {}
local prefDefs = {
	{Id = "AUTO",    Label = "🎲 Auto",    Col = Color3.fromRGB(115, 126, 152)},
	{Id = "ADMIN",   Label = "🛡️ Admin",   Col = Color3.fromRGB(218, 56, 68)},
	{Id = "CHEATER", Label = "💀 Cheater", Col = Color3.fromRGB(165, 68, 230)},
	{Id = "DIGGER",  Label = "⛏️ Digger",  Col = Color3.fromRGB(44, 178, 228)},
}
for i, pd in ipairs(prefDefs) do
	local btn = makeBtn(lobbyBar, "Pref_" .. pd.Id, UDim2.new(0, 89, 0, 34), UDim2.new(), pd.Label, pd.Col, Color3.new(1, 1, 1), 15)
	btn.LayoutOrder = i
	corner(btn, 11)
	local bst = stroke(btn, Color3.new(1, 1, 1), 2.2, 1)
	rolePrefBtns[pd.Id] = {Btn = btn, Stroke = bst, BaseCol = pd.Col}
	btn.Activated:Connect(function()
		RolePrefRequest:FireServer(pd.Id)
	end)
end

-- ============================================================
-- 6. SUPREME COURTROOM OVERLAY (Animated Tug-of-War Vote Bar + Emotes!)
-- ============================================================
local courtBar = Instance.new("Frame")
courtBar.Name = "CourtroomOverlay"
courtBar.AnchorPoint = Vector2.new(0.5, 1)
courtBar.Size = UDim2.new(0, 616, 0, 116)
courtBar.Position = UDim2.new(0.5, 0, 1, -16)
courtBar.Visible = false
courtBar.Parent = gui
glass(courtBar)
corner(courtBar, 18)
stroke(courtBar, THEME.Gold, 2.5, 0.10)

local voteGuiltyBtn = makeBtn(courtBar, "VoteGuilty", UDim2.new(0, 176, 0, 44), UDim2.new(0, 14, 0, 12),
	"🔨 GUILTY", Color3.fromRGB(212, 38, 48), Color3.new(1, 1, 1), 18)
local voteInnocentBtn = makeBtn(courtBar, "VoteInnocent", UDim2.new(0, 176, 0, 44), UDim2.new(1, -190, 0, 12),
	"🛡️ INNOCENT", Color3.fromRGB(36, 182, 90), Color3.new(1, 1, 1), 18)

local voteStatusLbl = Instance.new("TextLabel")
voteStatusLbl.Size = UDim2.new(0, 214, 0, 26)
voteStatusLbl.Position = UDim2.new(0.5, -107, 0, 11)
voteStatusLbl.BackgroundTransparency = 1
voteStatusLbl.Text = "🔴 0   vs   0 🟢"
voteStatusLbl.TextColor3 = THEME.BrightText
voteStatusLbl.Font = Enum.Font.FredokaOne
voteStatusLbl.TextScaled = true
voteStatusLbl.Parent = courtBar
maxText(voteStatusLbl, 17, 10)

local voteTugTrack = Instance.new("Frame")
voteTugTrack.Name = "VoteTugTrack"
voteTugTrack.Size = UDim2.new(0, 214, 0, 10)
voteTugTrack.Position = UDim2.new(0.5, -107, 0, 42)
voteTugTrack.BackgroundColor3 = Color3.fromRGB(36, 182, 90)
voteTugTrack.BorderSizePixel = 0
voteTugTrack.ClipsDescendants = true
voteTugTrack.Parent = courtBar
corner(voteTugTrack, 5)

local voteTugRed = Instance.new("Frame")
voteTugRed.Name = "GuiltyShare"
voteTugRed.Size = UDim2.fromScale(0.5, 1)
voteTugRed.BackgroundColor3 = Color3.fromRGB(224, 42, 54)
voteTugRed.BorderSizePixel = 0
voteTugRed.Parent = voteTugTrack

voteGuiltyBtn.Activated:Connect(function()
	pulsePop(voteGuiltyBtn, 1.09, 0.2)
	VoteRequest:FireServer("GUILTY")
end)
voteInnocentBtn.Activated:Connect(function()
	pulsePop(voteInnocentBtn, 1.09, 0.2)
	VoteRequest:FireServer("INNOCENT")
end)

local emoteRow = Instance.new("Frame")
emoteRow.Size = UDim2.new(1, -28, 0, 36)
emoteRow.Position = UDim2.new(0, 14, 0, 68)
emoteRow.BackgroundTransparency = 1
emoteRow.Parent = courtBar

local emoteLayout = Instance.new("UIListLayout")
emoteLayout.FillDirection = Enum.FillDirection.Horizontal
emoteLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
emoteLayout.VerticalAlignment = Enum.VerticalAlignment.Center
emoteLayout.Padding = UDim.new(0, 8)
emoteLayout.Parent = emoteRow

for i, em in ipairs(GameConfig.EMOTES) do
	local eb = makeBtn(emoteRow, "Emote_" .. em.Id, UDim2.new(0, 140, 0, 34), UDim2.new(),
		em.Icon .. " " .. em.Text, THEME.ChipBg, em.Color, 14)
	eb.LayoutOrder = i
	stroke(eb, em.Color, 1.2, 0.45)
	eb.Activated:Connect(function()
		EmoteRequest:FireServer(em.Id)
	end)
end

-- ============================================================
-- 7. SHARED MODAL BACKDROP + ANIMATED LOBBY SHOP & MINE TRADER MODALS
-- ============================================================
local modalCursorUnlock = Instance.new("TextButton")
modalCursorUnlock.Name = "TraderCursorBackdrop"
modalCursorUnlock.Size = UDim2.fromScale(1, 1)
modalCursorUnlock.BackgroundColor3 = Color3.fromRGB(4, 7, 14)
modalCursorUnlock.BackgroundTransparency = 1
modalCursorUnlock.BorderSizePixel = 0
modalCursorUnlock.Text = ""
modalCursorUnlock.AutoButtonColor = false
modalCursorUnlock.Modal = true -- Unlocks cursor cleanly even during First-Person lock!
modalCursorUnlock.Visible = false
modalCursorUnlock.ZIndex = 14
modalCursorUnlock.Parent = gui

local shopModal = Instance.new("Frame")
shopModal.Name = "ShopModal"
shopModal.AnchorPoint = Vector2.new(0.5, 0.5)
shopModal.Size = UDim2.new(0, 536, 0, 364)
shopModal.Position = UDim2.new(0.5, 0, 0.5, 0)
shopModal.Visible = false
shopModal.ZIndex = 16
shopModal.Parent = gui
glass(shopModal, Color3.fromRGB(24, 31, 48), Color3.fromRGB(13, 17, 28), 0.04)
corner(shopModal, 18)
stroke(shopModal, THEME.Gold, 2.4, 0.10)
local shopScale = ensureScale(shopModal)

local shopHdr = Instance.new("TextLabel")
shopHdr.Size = UDim2.new(1, -84, 0, 34)
shopHdr.Position = UDim2.new(0, 18, 0, 12)
shopHdr.BackgroundTransparency = 1
shopHdr.Text = "🛒 COSMETIC TRAILS & HAMMERS"
shopHdr.TextColor3 = THEME.Gold
shopHdr.Font = Enum.Font.FredokaOne
shopHdr.TextScaled = true
shopHdr.TextXAlignment = Enum.TextXAlignment.Left
shopHdr.ZIndex = 17
shopHdr.Parent = shopModal
maxText(shopHdr, 22, 12)

local shopCloseBtn = makeBtn(shopModal, "CloseShop", UDim2.new(0, 36, 0, 34), UDim2.new(1, -50, 0, 12),
	"X", Color3.fromRGB(205, 45, 55), Color3.new(1, 1, 1), 18)
shopCloseBtn.ZIndex = 17

local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Size = UDim2.new(1, -28, 1, -68)
shopScroll.Position = UDim2.new(0, 14, 0, 56)
shopScroll.BackgroundTransparency = 1
shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopScroll.ScrollBarThickness = 5
shopScroll.BorderSizePixel = 0
shopScroll.ZIndex = 17
shopScroll.Parent = shopModal

local shopGrid = Instance.new("UIGridLayout")
shopGrid.CellSize = UDim2.new(0, 162, 0, 124)
shopGrid.CellPadding = UDim2.new(0, 10, 0, 10)
shopGrid.Parent = shopScroll

local function rebuildShop()
	for _, c in shopScroll:GetChildren() do
		if c:IsA("Frame") then c:Destroy() end
	end
	for _, item in ipairs(GameConfig.SHOP_ITEMS) do
		local card = Instance.new("Frame")
		card.BackgroundColor3 = THEME.CardBg
		card.BorderSizePixel = 0
		card.ZIndex = 17
		card.Parent = shopScroll
		corner(card, 12)
		stroke(card, item.Color, 1.8, 0.18)

		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.new(1, -20, 0, 4)
		swatch.Position = UDim2.new(0, 10, 0, 8)
		swatch.BackgroundColor3 = item.Color
		swatch.BorderSizePixel = 0
		swatch.ZIndex = 18
		swatch.Parent = card
		corner(swatch, 2)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -14, 0, 28)
		title.Position = UDim2.new(0, 7, 0, 17)
		title.BackgroundTransparency = 1
		title.Text = item.Name
		title.TextColor3 = item.Color
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.ZIndex = 18
		title.Parent = card
		maxText(title, 17, 10)

		local cat = Instance.new("TextLabel")
		cat.Size = UDim2.new(1, -14, 0, 18)
		cat.Position = UDim2.new(0, 7, 0, 47)
		cat.BackgroundTransparency = 1
		cat.Text = string.upper(item.Category) .. " • PERMANENT"
		cat.TextColor3 = THEME.MutedText
		cat.Font = Enum.Font.GothamBold
		cat.TextScaled = true
		cat.ZIndex = 18
		cat.Parent = card
		maxText(cat, 11, 8)

		local owned = currentProfile.Owned and currentProfile.Owned[item.Id] == true
		local equipped = (currentProfile.EquippedTrail == item.Id) or (currentProfile.EquippedHammer == item.Id)
		local canAfford = (currentProfile.Coins or 0) >= item.Price

		local btnText = equipped and "✓ EQUIPPED" or (owned and "EQUIP" or ("💰 " .. formatNumber(item.Price)))
		local btnCol = equipped and Color3.fromRGB(36, 168, 92)
			or (owned and Color3.fromRGB(52, 128, 224)
			or (canAfford and Color3.fromRGB(224, 156, 32) or Color3.fromRGB(68, 72, 86)))
		local actionBtn = makeBtn(card, "BuyEquip", UDim2.new(1, -16, 0, 34), UDim2.new(0, 8, 1, -42), btnText, btnCol, Color3.new(1, 1, 1), 15)
		actionBtn.ZIndex = 18
		actionBtn.Activated:Connect(function()
			if owned then
				ShopActionRequest:FireServer("EQUIP", item.Id)
			else
				ShopActionRequest:FireServer("BUY", item.Id)
			end
		end)
	end
end

local traderModal = Instance.new("Frame")
traderModal.Name = "MineTraderModal"
traderModal.AnchorPoint = Vector2.new(0.5, 0.5)
traderModal.Size = UDim2.new(0, 624, 0, 478)
traderModal.Position = UDim2.new(0.5, 0, 0.5, 0)
traderModal.Visible = false
traderModal.ZIndex = 16
traderModal.Parent = gui
glass(traderModal, Color3.fromRGB(18, 30, 30), Color3.fromRGB(11, 18, 20), 0.04)
corner(traderModal, 18)
stroke(traderModal, THEME.Emerald, 2.5, 0.10)
local traderScale = ensureScale(traderModal)

local traderHdr = Instance.new("TextLabel")
traderHdr.Size = UDim2.new(0, 310, 0, 34)
traderHdr.Position = UDim2.new(0, 18, 0, 12)
traderHdr.BackgroundTransparency = 1
traderHdr.Text = "🏪 MINE TRADER"
traderHdr.TextColor3 = THEME.Emerald
traderHdr.Font = Enum.Font.FredokaOne
traderHdr.TextScaled = true
traderHdr.TextXAlignment = Enum.TextXAlignment.Left
traderHdr.ZIndex = 17
traderHdr.Parent = traderModal
maxText(traderHdr, 23, 12)

local traderGoldPill = Instance.new("TextLabel")
traderGoldPill.Name = "MatchGoldPill"
traderGoldPill.Size = UDim2.new(0, 174, 0, 32)
traderGoldPill.Position = UDim2.new(1, -234, 0, 13)
traderGoldPill.BackgroundColor3 = Color3.fromRGB(26, 38, 34)
traderGoldPill.Text = "💰 0 Gold"
traderGoldPill.TextColor3 = THEME.Gold
traderGoldPill.Font = Enum.Font.FredokaOne
traderGoldPill.TextScaled = true
traderGoldPill.ZIndex = 17
traderGoldPill.Parent = traderModal
corner(traderGoldPill, 16)
maxText(traderGoldPill, 16, 10)
stroke(traderGoldPill, THEME.Gold, 1.5, 0.35)

local traderCloseBtn = makeBtn(traderModal, "CloseTrader", UDim2.new(0, 36, 0, 32), UDim2.new(1, -50, 0, 13),
	"X", Color3.fromRGB(205, 45, 55), Color3.new(1, 1, 1), 18)
traderCloseBtn.ZIndex = 17

local traderSub = Instance.new("TextLabel")
traderSub.Size = UDim2.new(1, -36, 0, 16)
traderSub.Position = UDim2.new(0, 18, 0, 48)
traderSub.BackgroundTransparency = 1
traderSub.Text = "Match upgrades reset next round • Shred ores to earn Match Gold"
traderSub.TextColor3 = Color3.fromRGB(168, 206, 192)
traderSub.Font = Enum.Font.GothamBold
traderSub.TextScaled = true
traderSub.TextXAlignment = Enum.TextXAlignment.Left
traderSub.ZIndex = 17
traderSub.Parent = traderModal
maxText(traderSub, 12, 8)

local traderScroll = Instance.new("ScrollingFrame")
traderScroll.Size = UDim2.new(1, -28, 1, -80)
traderScroll.Position = UDim2.new(0, 14, 0, 70)
traderScroll.BackgroundTransparency = 1
traderScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
traderScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
traderScroll.ScrollBarThickness = 5
traderScroll.BorderSizePixel = 0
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

	traderGoldPill.Text = "💰 " .. formatNumber(matchGold) .. " Gold"

	local function buildSection(orderBase: number, headerText: string, headerCol: Color3, category: string, cols: number)
		local secLbl = Instance.new("TextLabel")
		secLbl.LayoutOrder = orderBase
		secLbl.Size = UDim2.new(1, -8, 0, 20)
		secLbl.BackgroundTransparency = 1
		secLbl.Text = headerText
		secLbl.TextColor3 = headerCol
		secLbl.Font = Enum.Font.FredokaOne
		secLbl.TextScaled = true
		secLbl.TextXAlignment = Enum.TextXAlignment.Left
		secLbl.ZIndex = 18
		secLbl.Parent = traderScroll
		maxText(secLbl, 15, 10)

		local gridHolder = Instance.new("Frame")
		gridHolder.LayoutOrder = orderBase + 1
		gridHolder.Size = UDim2.new(1, -8, 0, 0)
		gridHolder.AutomaticSize = Enum.AutomaticSize.Y
		gridHolder.BackgroundTransparency = 1
		gridHolder.ZIndex = 18
		gridHolder.Parent = traderScroll

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = (cols == 4) and UDim2.new(0, 140, 0, 110) or UDim2.new(0, 188, 0, 104)
		gl.CellPadding = UDim2.new(0, 10, 0, 8)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = gridHolder

		local itemOrder = 0
		for _, upg in ipairs(GameConfig.ROUND_UPGRADES) do
			if upg.Category == category then
				itemOrder += 1
				local isEquipped = (category == "Pickaxe" and curPickaxe == upg.Id)
				local isOwned = (category == "Pickaxe" and curPickTier >= (upg.Tier or 1)) or (ownedMap[upg.Id] == true)
				local missingReq = (upg.Requires ~= nil and ownedMap[upg.Requires] ~= true)
				local canAfford = (matchGold >= upg.Price)

				local card = Instance.new("Frame")
				card.LayoutOrder = itemOrder
				card.BackgroundColor3 = missingReq and Color3.fromRGB(18, 22, 30) or Color3.fromRGB(22, 32, 38)
				card.BorderSizePixel = 0
				card.ZIndex = 18
				card.Parent = gridHolder
				corner(card, 12)
				stroke(card, upg.Color, 1.8, missingReq and 0.65 or 0.16)

				local title = Instance.new("TextLabel")
				title.Size = UDim2.new(1, -12, 0, 26)
				title.Position = UDim2.new(0, 6, 0, 7)
				title.BackgroundTransparency = 1
				title.Text = upg.Name
				title.TextColor3 = missingReq and Color3.fromRGB(130, 142, 162) or upg.Color
				title.Font = Enum.Font.FredokaOne
				title.TextScaled = true
				title.ZIndex = 19
				title.Parent = card
				maxText(title, 15, 9)

				local desc = Instance.new("TextLabel")
				desc.Size = UDim2.new(1, -12, 0, 22)
				desc.Position = UDim2.new(0, 6, 0, 35)
				desc.BackgroundTransparency = 1
				desc.Text = upg.Desc or ""
				desc.TextColor3 = THEME.MutedText
				desc.Font = Enum.Font.GothamBold
				desc.TextScaled = true
				desc.ZIndex = 19
				desc.Parent = card
				maxText(desc, 12, 8)

				local btnText, btnCol
				if isEquipped then
					btnText = "✓ EQUIPPED"
					btnCol = Color3.fromRGB(36, 165, 92)
				elseif isOwned then
					btnText = "✓ OWNED"
					btnCol = Color3.fromRGB(46, 114, 90)
				elseif missingReq then
					local reqDef = GameConfig.GetRoundUpgrade(upg.Requires)
					local reqName = reqDef and string.gsub(string.gsub(reqDef.Name, " Pickaxe", ""), "Swift ", "") or "PREV"
					btnText = "🔒 " .. string.upper(reqName)
					btnCol = Color3.fromRGB(54, 60, 74)
				elseif canAfford then
					btnText = "💰 " .. tostring(upg.Price)
					btnCol = Color3.fromRGB(224, 158, 32)
				else
					btnText = "💰 " .. tostring(upg.Price)
					btnCol = Color3.fromRGB(72, 66, 56)
				end

				local buyBtn = makeBtn(card, "BuyUpgrade_" .. upg.Id, UDim2.new(1, -14, 0, 32), UDim2.new(0, 7, 1, -39), btnText, btnCol, Color3.new(1, 1, 1), 14)
				buyBtn.ZIndex = 19
				buyBtn.Activated:Connect(function()
					if isOwned or isEquipped then return end
					ShopActionRequest:FireServer("BUY_ROUND_UPGRADE", upg.Id)
				end)
			end
		end
	end

	buildSection(1, "⛏️ SEQUENTIAL PICKAXES", THEME.Digger, "Pickaxe", 4)
	buildSection(3, "⚡ MATCH BOOSTS", THEME.Emerald, "Boost", 3)
end

local function refreshBackdrop()
	local anyOpen = shopModal.Visible or traderModal.Visible
	if anyOpen then
		modalCursorUnlock.Visible = true
		TweenService:Create(modalCursorUnlock, TWEEN_FAST, {BackgroundTransparency = 0.50}):Play()
	else
		local tw = TweenService:Create(modalCursorUnlock, TWEEN_FAST, {BackgroundTransparency = 1})
		tw.Completed:Connect(function()
			if not shopModal.Visible and not traderModal.Visible then
				modalCursorUnlock.Visible = false
			end
		end)
		tw:Play()
	end
end

local function setShopModalOpen(open: boolean)
	if open then
		if traderModal.Visible then traderModal.Visible = false end
		rebuildShop()
		shopModal.Visible = true
		shopScale.Scale = 0.88
		TweenService:Create(shopScale, TWEEN_SPRING, {Scale = 1}):Play()
	else
		shopModal.Visible = false
	end
	refreshBackdrop()
end

local function setTraderModalOpen(open: boolean)
	localPlayer:SetAttribute("TraderModalOpen", open)
	if open then
		if shopModal.Visible then shopModal.Visible = false end
		rebuildTraderShop()
		traderModal.Visible = true
		traderScale.Scale = 0.88
		TweenService:Create(traderScale, TWEEN_SPRING, {Scale = 1}):Play()
	else
		traderModal.Visible = false
	end
	refreshBackdrop()
end

shopToggleBtn.Activated:Connect(function()
	if currentState.role ~= "LOBBY" and currentState.role ~= "SPECTATOR" then return end
	setShopModalOpen(not shopModal.Visible)
	AudioHelper.Play2D("UiClick", 0.5)
end)
shopCloseBtn.Activated:Connect(function()
	setShopModalOpen(false)
	AudioHelper.Play2D("UiClick", 0.5)
end)
traderCloseBtn.Activated:Connect(function()
	setTraderModalOpen(false)
	AudioHelper.Play2D("UiClick", 0.5)
end)
modalCursorUnlock.Activated:Connect(function()
	if traderModal.Visible then setTraderModalOpen(false) end
	if shopModal.Visible then setShopModalOpen(false) end
	AudioHelper.Play2D("UiClick", 0.4)
end)

UserInputService.InputBegan:Connect(function(input)
	if (traderModal.Visible or shopModal.Visible) and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Tab) then
		if traderModal.Visible then setTraderModalOpen(false) end
		if shopModal.Visible then setShopModalOpen(false) end
	end
end)

task.spawn(function()
	local lobby = Workspace:WaitForChild("Lobby", 10)
	local stall = lobby and lobby:WaitForChild("ShopStall", 10)
	local disp = stall and stall:WaitForChild("ShopPromptPart", 10)
	local prompt = disp and disp:WaitForChild("OpenShopPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function()
			if currentState.role ~= "LOBBY" and currentState.role ~= "SPECTATOR" then return end
			setShopModalOpen(true)
			AudioHelper.Play2D("UiClick", 0.5)
		end)
	end
end)

local function hookTraderPrompt(inst: Instance)
	if inst:IsA("ProximityPrompt") and inst.Name == "TraderOpenPrompt" then
		activeTraderPrompt = inst
		inst.Triggered:Connect(function()
			if currentState.phase ~= "MINING" then return end
			if currentState.role == "ADMIN" then
				showAlert("🏪 Miners buy match gear here — watch who visits!", Color3.fromRGB(48, 86, 165))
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
	for idx, s in ipairs(currentState.suspects or {}) do
		local t = latestTelemetryById[s.id]
		local flagged = t and (t.baitOres > 0 or t.reportedActive)
		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, 0, 0, 24)
		row.BackgroundColor3 = flagged and Color3.fromRGB(118, 22, 34) or THEME.ChipBg
		row.BackgroundTransparency = 0.12
		row.BorderSizePixel = 0
		row.Parent = miniList
		corner(row, 7)
		if flagged then
			stroke(row, THEME.Admin, 1.4, 0.15)
		end

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.46, -6, 1, 0)
		nameLbl.Position = UDim2.new(0, 7, 0, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = (t and t.reportedActive and "🚩 " or "") .. s.name
		nameLbl.TextColor3 = flagged and Color3.fromRGB(255, 185, 185) or THEME.BrightText
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextScaled = true
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = row
		maxText(nameLbl, 12, 8)

		local statsLbl = Instance.new("TextLabel")
		statsLbl.Size = UDim2.new(0.54, -8, 1, 0)
		statsLbl.Position = UDim2.new(0.46, 0, 0, 0)
		statsLbl.BackgroundTransparency = 1
		if t then
			statsLbl.Text = string.format("💎%d  ⚡%.1f  🎯%d", t.rareOres, t.peakBpm, t.baitOres)
			statsLbl.TextColor3 = (flagged or t.peakBpm >= 2.0) and Color3.fromRGB(255, 152, 120) or THEME.MutedText
		else
			statsLbl.Text = "Scanning..."
			statsLbl.TextColor3 = THEME.MutedText
		end
		statsLbl.Font = Enum.Font.GothamBold
		statsLbl.TextScaled = true
		statsLbl.TextXAlignment = Enum.TextXAlignment.Right
		statsLbl.Parent = row
		maxText(statsLbl, 11, 8)
	end
end

-- ============================================================
-- 9. INPUT ACTION SYSTEM + LIVE ANIMATION LOOP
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

local wasGuideShown = false
local wasHoverShown = false

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	local phase = currentState.phase
	local role = currentState.role
	local inMining = (phase == "MINING")
	local elapsed = now - lastStateSyncClock

	-- Auto-close Mine Trader modal if player walks away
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

	-- Full-Bag Smooth 360° Directional Compass Capsule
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
			local pulse = 0.5 + 0.5 * math.sin(now * 6.0)

			if distStuds <= 13 then
				displayedArrowAngle = lerpAngleDeg(displayedArrowAngle, 0, math.min(1, dt * 16))
				arrowPivot.Rotation = displayedArrowAngle
				guideTitle.Text = "PRESS [E] TO DEPOSIT ORES"
				guideTitle.TextColor3 = Color3.fromRGB(115, 255, 172)
				guideSub.Text = "⚙️ Adds to Team Quota & Match Gold"
				shredderGuideStroke.Color = THEME.Emerald
				arrowHead.TextColor3 = THEME.Emerald
				arrowShaft.BackgroundColor3 = THEME.Emerald
			else
				local targetAngle = 0
				local flatTo = Vector3.new(delta.X, 0, delta.Z)
				local flatFwd = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
				local flatRight = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
				if flatTo.Magnitude > 0.2 and flatFwd.Magnitude > 0.05 and flatRight.Magnitude > 0.05 then
					local toDir = flatTo.Unit
					targetAngle = math.deg(math.atan2(toDir:Dot(flatRight.Unit), toDir:Dot(flatFwd.Unit)))
				end
				displayedArrowAngle = lerpAngleDeg(displayedArrowAngle, targetAngle, math.min(1, dt * 18))
				arrowPivot.Rotation = displayedArrowAngle

				local dy = delta.Y
				local elevHint = (dy > 6) and "⬆ Higher Level"
					or ((dy < -6) and "⬇ Lower Level" or "➡ Same Level")
				guideTitle.Text = "BAG FULL • GO TO SHREDDER"
				guideTitle.TextColor3 = THEME.Gold
				guideSub.Text = string.format("⚙️ %dm away  •  %s", distMeters, elevHint)
				shredderGuideStroke.Color = Color3.fromRGB(255, 190 + math.floor(pulse * 50), 48)
				arrowHead.TextColor3 = Color3.fromRGB(255, 226, 72)
				arrowShaft.BackgroundColor3 = Color3.fromRGB(255, 206, 54)
			end
		end
	end

	local guideY = bannerShownVisible and 96 or 64
	shredderGuide.Position = UDim2.new(0.5, 0, 0, guideY)
	if showGuide ~= wasGuideShown then
		wasGuideShown = showGuide
		if showGuide then
			shredderGuide.Visible = true
			shredderGuideScale.Scale = 0.86
			TweenService:Create(shredderGuideScale, TWEEN_SPRING, {Scale = 1}):Play()
		else
			shredderGuide.Visible = false
		end
	end

	-- Suspect Hover Target Lock Pill
	local hovId = localPlayer:GetAttribute("HoveredTargetId")
	local hovName = localPlayer:GetAttribute("HoveredTargetName")
	local hasHover = inMining and hovId ~= nil and hovId ~= ""

	if hasHover and (role == "ADMIN" or role == "DIGGER") then
		if not wasHoverShown then
			wasHoverShown = true
			targetPillScale.Scale = 0.88
			TweenService:Create(targetPillScale, TWEEN_SPRING, {Scale = 1}):Play()
		end
		targetPill.Visible = true
		if role == "ADMIN" then
			local tcd = math.max(0, (currentState.trialCooldown or 0) - elapsed)
			if tcd > 0.1 then
				targetPill.Text = string.format("🎯 %s  •  Ready in %ds", tostring(hovName), math.ceil(tcd))
				targetPill.BackgroundColor3 = Color3.fromRGB(58, 64, 82)
			else
				local hint = (UserInputService.PreferredInput == Enum.PreferredInput.Touch) and "TAP SMASH" or "CLICK TO SMASH"
				targetPill.Text = string.format("🔨 %s  •  %s", tostring(hovName), hint)
				targetPill.BackgroundColor3 = Color3.fromRGB(192, 26, 38)
			end
		else
			local rcd = math.max(0, (currentState.reportCooldown or 0) - elapsed)
			if rcd > 0.1 then
				targetPill.Text = string.format("🚩 %s  •  %ds", tostring(hovName), math.ceil(rcd))
				targetPill.BackgroundColor3 = Color3.fromRGB(58, 64, 82)
			else
				targetPill.Text = string.format("🚩 %s  •  [R] REPORT", tostring(hovName))
				targetPill.BackgroundColor3 = Color3.fromRGB(205, 102, 24)
			end
		end
	else
		wasHoverShown = false
		targetPill.Visible = false
	end

	if not hotbar.Visible then return end

	local function checkCooldownFinishPop(slot: SlotRef, onCd: boolean)
		local prev = slotWasOnCooldown[slot.Id] == true
		slotWasOnCooldown[slot.Id] = onCd
		if prev and not onCd then
			pulsePop(slot.Button, 1.14, 0.24)
		end
	end

	if role == "CHEATER" and currentState.abilities then
		for _, abName in ipairs({"XRay", "FastMine", "SpeedReach"}) do
			local slot = abilitySlots[abName]
			local ab = currentState.abilities[abName]
			if slot and ab then
				local activeLeft = math.max(0, (ab.activeLeft or 0) - elapsed)
				local cdLeft = (activeLeft > 0) and 0 or math.max(0, (ab.cdLeft or 0) - math.max(0, elapsed - (ab.activeLeft or 0)))
				local isActive = (activeLeft > 0)
				local isCd = (not isActive) and (cdLeft > 0)
				checkCooldownFinishPop(slot, isCd)
				AbilityIconFactory.StepIconMotion(slot.IconModel, now, slot.PhaseOffset, isActive, isCd)

				if isActive then
					slot.Button.BackgroundColor3 = Color3.fromRGB(28, 52, 68)
					slot.Stroke.Thickness = 3
					slot.Stroke.Color = Color3.new(1, 1, 1)
					slot.ActiveBar.Visible = true
					slot.ActiveBar.Size = UDim2.new(math.clamp(activeLeft / math.max(1, ab.duration), 0, 1), 0, 0, 4)
					slot.Overlay.Visible = false
					slot.TimerLbl.Visible = true
					slot.TimerLbl.Text = string.format("%.1fs", activeLeft)
					slot.TimerLbl.TextColor3 = slot.Accent
				elseif isCd then
					slot.Button.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
					slot.Stroke.Thickness = 1.8
					slot.Stroke.Color = Color3.fromRGB(66, 74, 92)
					slot.ActiveBar.Visible = false
					slot.Overlay.Visible = true
					slot.Overlay.Size = UDim2.fromScale(1, math.clamp(cdLeft / math.max(1, ab.cooldown), 0, 1))
					slot.TimerLbl.Visible = true
					slot.TimerLbl.Text = tostring(math.ceil(cdLeft)) .. "s"
					slot.TimerLbl.TextColor3 = Color3.fromRGB(220, 228, 244)
				else
					slot.Button.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
					slot.Stroke.Thickness = 2.2
					slot.Stroke.Color = slot.Accent
					slot.ActiveBar.Visible = false
					slot.Overlay.Visible = false
					slot.TimerLbl.Visible = false
				end
			end
		end
	elseif role == "ADMIN" then
		local sm = abilitySlots.BanSmash
		local tcd = math.max(0, (currentState.trialCooldown or 0) - elapsed)
		local smCd = (tcd > 0.1)
		checkCooldownFinishPop(sm, smCd)
		AbilityIconFactory.StepIconMotion(sm.IconModel, now, sm.PhaseOffset, hasHover and not smCd, smCd)
		if smCd then
			sm.Overlay.Visible = true
			sm.Overlay.Size = UDim2.fromScale(1, math.clamp(tcd / GameConfig.TRIAL_COOLDOWN, 0, 1))
			sm.TimerLbl.Visible = true
			sm.TimerLbl.Text = tostring(math.ceil(tcd)) .. "s"
			sm.Stroke.Color = Color3.fromRGB(82, 76, 90)
			sm.Button.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
		else
			sm.Overlay.Visible = false
			sm.TimerLbl.Visible = false
			sm.Button.BackgroundColor3 = hasHover and Color3.fromRGB(142, 22, 34) or Color3.fromRGB(22, 28, 44)
			sm.Stroke.Color = hasHover and THEME.Gold or sm.Accent
			sm.Stroke.Thickness = hasHover and 3.2 or 2.2
		end

		local vn = abilitySlots.Vanish
		local isVan = (currentState.adminVanished == true)
		AbilityIconFactory.StepIconMotion(vn.IconModel, now, vn.PhaseOffset, isVan, false)
		vn.Button.BackgroundColor3 = isVan and Color3.fromRGB(24, 72, 104) or Color3.fromRGB(22, 28, 44)
		vn.Stroke.Color = isVan and Color3.new(1, 1, 1) or vn.Accent
		vn.ActiveBar.Visible = isVan

		local bt = abilitySlots.BaitVein
		local bcd = math.max(0, (currentState.baitCooldown or 0) - elapsed)
		local btCd = (bcd > 0.1)
		checkCooldownFinishPop(bt, btCd)
		AbilityIconFactory.StepIconMotion(bt.IconModel, now, bt.PhaseOffset, false, btCd)
		if btCd then
			bt.Overlay.Visible = true
			bt.Overlay.Size = UDim2.fromScale(1, math.clamp(bcd / GameConfig.BAIT_COOLDOWN, 0, 1))
			bt.TimerLbl.Visible = true
			bt.TimerLbl.Text = tostring(math.ceil(bcd)) .. "s"
			bt.Stroke.Color = Color3.fromRGB(78, 74, 92)
		else
			bt.Overlay.Visible = false
			bt.TimerLbl.Visible = false
			bt.Stroke.Color = bt.Accent
		end

		local tr = abilitySlots.Trails
		AbilityIconFactory.StepIconMotion(tr.IconModel, now, tr.PhaseOffset, trailsEnabled, false)
		tr.Button.BackgroundColor3 = trailsEnabled and Color3.fromRGB(22, 64, 50) or Color3.fromRGB(18, 22, 32)
		tr.ActiveBar.Visible = trailsEnabled
	elseif role == "DIGGER" then
		local rp = abilitySlots.Report
		local reportMaxCd = GameConfig.REPORT_COOLDOWN or 60
		local rcd = math.max(0, (currentState.reportCooldown or 0) - elapsed)
		local rpCd = (rcd > 0.1)
		checkCooldownFinishPop(rp, rpCd)
		AbilityIconFactory.StepIconMotion(rp.IconModel, now, rp.PhaseOffset, hasHover and not rpCd, rpCd)
		if rpCd then
			rp.Overlay.Visible = true
			rp.Overlay.Size = UDim2.fromScale(1, math.clamp(rcd / reportMaxCd, 0, 1))
			rp.TimerLbl.Visible = true
			rp.TimerLbl.Text = tostring(math.ceil(rcd)) .. "s"
			rp.Stroke.Color = Color3.fromRGB(78, 74, 92)
			rp.Button.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
		else
			rp.Overlay.Visible = false
			rp.TimerLbl.Visible = false
			rp.Button.BackgroundColor3 = hasHover and Color3.fromRGB(162, 56, 26) or Color3.fromRGB(22, 28, 44)
			rp.Stroke.Color = hasHover and THEME.Gold or rp.Accent
			rp.Stroke.Thickness = hasHover and 3.2 or 2.2
		end
	end
end)

-- ============================================================
-- 10. REMOTE LISTENERS & STATE TRANSITION ANIMATIONS
-- ============================================================
local PHASE_DISPLAY: {[string]: string} = {
	INTERMISSION = "LOBBY",
	MINING       = "MINING",
	TRIAL        = "COURT",
	ROUND_END    = "RESULTS",
}

GameStateSync.OnClientEvent:Connect(function(st)
	local prevTimer = currentState.timer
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

	phaseLabel.Text = PHASE_DISPLAY[st.phase] or st.phase
	local tVal = st.timer or 0
	timerLabel.Text = string.format("%02d:%02d", math.floor(tVal / 60), tVal % 60)

	local urgentTimer = (st.phase == "MINING" or st.phase == "TRIAL") and tVal > 0 and tVal <= 15
	timerLabel.TextColor3 = urgentTimer and THEME.Admin or THEME.BrightText
	if urgentTimer and tVal ~= prevTimer then
		pulsePop(timerLabel, 1.15, 0.20)
	end

	updateSmartBanner(st.banner or "", st.phase)

	local roleAccent = THEME.Lobby
	if st.role == "ADMIN" then
		rolePill.Text = "🛡️ ADMIN"
		roleAccent = THEME.Admin
	elseif st.role == "CHEATER" then
		rolePill.Text = "💀 CHEATER"
		roleAccent = THEME.Cheater
	elseif st.role == "DIGGER" then
		rolePill.Text = "⛏️ DIGGER"
		roleAccent = THEME.Digger
	else
		rolePill.Text = "🏠 LOBBY"
		roleAccent = THEME.Lobby
	end
	rolePill.TextColor3 = roleAccent
	rolePillStroke.Color = roleAccent
	topStroke.Color = roleAccent
	hotbarStroke.Color = roleAccent

	if st.role ~= lastRoleSeen then
		lastRoleSeen = st.role
		pulsePop(rolePill, 1.14, 0.28)
	end

	local inLobby = (st.phase == "INTERMISSION" or st.phase == "ROUND_END")
	local canUseLobbyShop = (st.role == "LOBBY" or st.role == "SPECTATOR")
	lobbyBar.Visible = inLobby or (st.role == "SPECTATOR")
	shopToggleBtn.Visible = canUseLobbyShop

	queueStatusPill.Visible = (st.phase == "INTERMISSION")
	if queueStatusPill.Visible then
		local qCount = st.queueCount or 0
		local maxP = st.maxRoundPlayers or (GameConfig.MAX_ROUND_PLAYERS or 10)
		local inQ = (st.inQueue == true)
		if lastInQueueSeen ~= nil and inQ ~= lastInQueueSeen then
			pulsePop(queueStatusPill, 1.08, 0.24)
		end
		lastInQueueSeen = inQ

		if inQ then
			queueStatusPill.Text = string.format("✅ QUEUED FOR NEXT ROUND  •  %d / %d", qCount, maxP)
			queueStatusPill.BackgroundColor3 = Color3.fromRGB(18, 64, 44)
			queueStatusPill.TextColor3 = Color3.fromRGB(152, 255, 195)
			queuePillStroke.Color = THEME.Emerald
		elseif qCount >= maxP then
			queueStatusPill.Text = string.format("🚫 QUEUE FULL  •  %d / %d", qCount, maxP)
			queueStatusPill.BackgroundColor3 = Color3.fromRGB(72, 20, 28)
			queueStatusPill.TextColor3 = Color3.fromRGB(255, 175, 180)
			queuePillStroke.Color = THEME.Admin
		else
			queueStatusPill.Text = string.format("🟢 STEP INTO PLAY ZONE  •  %d / %d", qCount, maxP)
			queueStatusPill.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
			queueStatusPill.TextColor3 = Color3.fromRGB(206, 228, 246)
			queuePillStroke.Color = Color3.fromRGB(72, 185, 135)
		end
	else
		lastInQueueSeen = nil
	end

	if not canUseLobbyShop and shopModal.Visible then
		setShopModalOpen(false)
	end
	if st.phase ~= "MINING" and traderModal.Visible then
		setTraderModalOpen(false)
	end

	for id, ref in pairs(rolePrefBtns) do
		local selected = (id == st.rolePref)
		TweenService:Create(ref.Stroke, TWEEN_FAST, {Transparency = selected and 0 or 1}):Play()
		TweenService:Create(ref.Btn, TWEEN_FAST, {
			BackgroundTransparency = selected and 0 or 0.42,
			TextTransparency = selected and 0 or 0.22,
		}):Play()
	end

	local inMining = (st.phase == "MINING")
	local enteringMining = (inMining and lastPhaseSeen ~= "MINING")
	lastPhaseSeen = st.phase

	local showHotbar = inMining and (st.role == "CHEATER" or st.role == "ADMIN" or st.role == "DIGGER")
	hotbar.Visible = showHotbar
	if enteringMining and showHotbar then
		hotbar.Position = UDim2.new(0.5, 0, 1, 36)
		TweenService:Create(hotbar, TWEEN_SPRING, {Position = UDim2.new(0.5, 0, 1, -14)}):Play()
	end

	abilitySlots.XRay.Button.Visible       = (inMining and st.role == "CHEATER")
	abilitySlots.FastMine.Button.Visible   = (inMining and st.role == "CHEATER")
	abilitySlots.SpeedReach.Button.Visible = (inMining and st.role == "CHEATER")

	abilitySlots.BanSmash.Button.Visible   = (inMining and st.role == "ADMIN")
	abilitySlots.Vanish.Button.Visible     = (inMining and st.role == "ADMIN")
	abilitySlots.BaitVein.Button.Visible   = (inMining and st.role == "ADMIN")
	abilitySlots.Trails.Button.Visible     = (inMining and st.role == "ADMIN")

	abilitySlots.Report.Button.Visible     = (inMining and st.role == "DIGGER")

	adminMini.Visible = (inMining and st.role == "ADMIN")

	-- Shared Team Quota Card is ONLY shown to Diggers & Cheaters (100% hidden from Admin!)
	local showTeamQuota = inMining and (st.role == "CHEATER" or st.role == "DIGGER") and (st.teamQuotaTarget ~= nil)
	quotaFrame.Visible = showTeamQuota
	matchGearBar.Visible = showTeamQuota
	inventoryFrame.Visible = (inMining and (st.role == "CHEATER" or st.role == "DIGGER"))

	if enteringMining then
		lastTeamProgSeen = -1
		prevInvCount = 0
		if showTeamQuota then
			quotaFrame.Position = UDim2.new(0, -40, 1, -16)
			TweenService:Create(quotaFrame, TWEEN_SPRING, {Position = UDim2.new(0, 16, 1, -16)}):Play()
		end
		if inventoryFrame.Visible then
			inventoryFrame.Position = UDim2.new(1, 40, 1, -16)
			TweenService:Create(inventoryFrame, TWEEN_SPRING, {Position = UDim2.new(1, -16, 1, -16)}):Play()
		end
	end

	if showTeamQuota then
		local teamProg = st.teamQuotaProgress or 0
		local teamGoal = math.max(1, st.teamQuotaTarget or 1)
		local teamCount = st.teamMemberCount or 1
		local ratio = math.clamp(teamProg / teamGoal, 0, 1)
		local col = (st.role == "CHEATER") and THEME.Cheater or THEME.Digger

		quotaFill.BackgroundColor3 = col
		quotaStroke.Color = col
		quotaFracText.TextColor3 = col
		quotaFracText.Text = string.format("%s / %s", formatNumber(teamProg), formatNumber(teamGoal))
		TweenService:Create(quotaFill, TWEEN_SMOOTH, {Size = UDim2.fromScale(ratio, 1)}):Play()

		if lastTeamProgSeen >= 0 and teamProg > lastTeamProgSeen then
			pulsePop(quotaFracText, 1.18, 0.28)
		end
		lastTeamProgSeen = teamProg

		if st.role == "CHEATER" then
			quotaText.Text = (teamCount > 1) and string.format("💀 CHEATERS (%d)", teamCount) or "💀 CHEATER QUOTA"
		else
			quotaText.Text = string.format("⛏️ TEAM QUOTA (%d)", teamCount)
		end

		local curGold = st.roundGold or 0
		goldChip.Text = "💰 " .. formatNumber(curGold)
		if lastGoldSeen ~= nil and curGold ~= lastGoldSeen then
			pulsePop(goldChip, 1.14, 0.24)
		end
		lastGoldSeen = curGold

		local rawPick = st.roundPickaxe or "WoodPickaxe"
		local pickShort = string.gsub(rawPick, "Pickaxe", "")
		pickChip.Text = "⛏️ " .. pickShort
		pickChip.TextColor3 = PICKAXE_COLORS[rawPick] or THEME.BrightText
		youContribLbl.Text = "You +" .. formatNumber(st.roundCoins or 0)
	else
		lastGoldSeen = nil
	end

	if traderModal.Visible then
		rebuildTraderShop()
	end
	if inventoryFrame.Visible then
		updateInventoryUI(st.inventory, st.maxInventory)
	end

	local curStrikes = math.max(0, st.adminStrikes or 0)
	local hearts = string.rep("❤️", curStrikes)
	if hearts == "" then hearts = "💀" end
	strikesLbl.Text = string.format("STRIKES  %s  (%d/%d)", hearts, curStrikes, st.maxStrikes or 2)
	if lastStrikesSeen ~= nil and curStrikes < lastStrikesSeen then
		pulsePop(strikesLbl, 1.20, 0.30)
	end
	lastStrikesSeen = curStrikes

	if adminMini.Visible then
		rebuildAdminMiniList()
	end
end)

ProfileSync.OnClientEvent:Connect(function(prof)
	local newCoins = prof.Coins or 0
	if lastCoinsSeen ~= nil and newCoins > lastCoinsSeen then
		pulsePop(coinsChip, 1.15, 0.26)
	end
	lastCoinsSeen = newCoins
	currentProfile = prof
	coinsLabel.Text = formatNumber(newCoins)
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
	local col = Color3.fromRGB(198, 32, 44)
	local prefix = "⚠️ "
	if alert.kind == "BAIT_PLACED" then
		col = Color3.fromRGB(132, 48, 206)
	elseif alert.kind == "SHRED" then
		col = Color3.fromRGB(28, 146, 78)
		prefix = ""
	elseif alert.kind == "UPGRADE" then
		col = Color3.fromRGB(24, 158, 94)
		prefix = ""
	elseif alert.kind == "QUEUE" then
		col = Color3.fromRGB(26, 154, 92)
		prefix = ""
	elseif alert.kind == "INFO" then
		col = Color3.fromRGB(44, 84, 162)
	end
	showAlert(prefix .. tostring(alert.text or ""), col)
end)

local wasCourtVisible = false
TrialUpdate.OnClientEvent:Connect(function(data)
	if not data or not data.active then
		courtBar.Visible = false
		wasCourtVisible = false
		return
	end
	if not wasCourtVisible then
		wasCourtVisible = true
		courtBar.Visible = true
		courtBar.Position = UDim2.new(0.5, 0, 1, 48)
		TweenService:Create(courtBar, TWEEN_SPRING, {Position = UDim2.new(0.5, 0, 1, -16)}):Play()
	else
		courtBar.Visible = true
	end

	local isAccused = (data.suspectId == currentState.myActorId)
	voteGuiltyBtn.Visible = not isAccused
	voteInnocentBtn.Visible = not isAccused

	local g = data.guilty or 0
	local inn = data.innocent or 0
	local total = g + inn
	local redShare = (total > 0) and (g / total) or 0.5
	TweenService:Create(voteTugRed, TWEEN_SMOOTH, {Size = UDim2.fromScale(redShare, 1)}):Play()

	if data.verdict then
		voteStatusLbl.Text = data.verdict
	elseif isAccused then
		voteStatusLbl.Text = "ON TRIAL! React with Emotes!"
	else
		voteStatusLbl.Text = string.format("🔴 %d   vs   %d 🟢", g, inn)
	end
end)

PlaySFX.OnClientEvent:Connect(function(sfxKey, worldPos)
	if typeof(worldPos) == "Vector3" then
		AudioHelper.Play3D(sfxKey, worldPos, 0.75)
	else
		AudioHelper.Play2D(sfxKey, 0.75)
	end
end)
