-- Client HUD: Minecraft-Inspired Blocky Pixel-Bevel Design System
-- Features: Mitered 3D Stone/Obsidian Bevels, Notched Boss-Bar Timer, Notched XP-Bar Team Quota,
-- Recessed Inventory & Hotbar Slots, Handcrafted 8x8 Pixel-Art Sprites, Arcade Pixel Typography & Tactile Animations!
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")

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
local CaseRollResult       = Remotes:WaitForChild("CaseRollResult")

local InputsFolder = ReplicatedStorage:WaitForChild("Inputs")
local playCtx    = InputsFolder:WaitForChild("PlayContext")
local cheaterCtx = InputsFolder:WaitForChild("CheaterContext")
local adminCtx   = InputsFolder:WaitForChild("AdminContext")

-- ============================================================
-- MINECRAFT PALETTE, PIXEL FONTS & BEVEL BUILDERS
-- ============================================================
local PIXEL_FONT = Enum.Font.Arcade
local SUB_FONT   = Enum.Font.Code

local MC = {
	Black      = Color3.fromRGB(10, 10, 14),
	TooltipBg  = Color3.fromRGB(16, 12, 24), -- Classic Minecraft dark obsidian-violet tooltip bg
	TooltipRim = Color3.fromRGB(88, 52, 168), -- Classic Minecraft enchanted tooltip border
	PanelBg    = Color3.fromRGB(48, 50, 58),
	PanelHi    = Color3.fromRGB(116, 120, 134),
	PanelSh    = Color3.fromRGB(24, 25, 30),
	WinBg      = Color3.fromRGB(58, 60, 68),
	WinHi      = Color3.fromRGB(148, 152, 166),
	WinSh      = Color3.fromRGB(26, 27, 34),
	SlotBg     = Color3.fromRGB(36, 38, 46),
	SlotSh     = Color3.fromRGB(16, 17, 22),
	SlotHi     = Color3.fromRGB(108, 112, 126),
	White      = Color3.fromRGB(248, 248, 252),
	HoverYel   = Color3.fromRGB(255, 255, 160), -- Classic Minecraft yellow hover text
	Muted      = Color3.fromRGB(170, 174, 188),
	Gold       = Color3.fromRGB(255, 204, 42),
	Emerald    = Color3.fromRGB(58, 232, 104),
	XpGreen    = Color3.fromRGB(128, 255, 32),
	Admin      = Color3.fromRGB(255, 72, 76),
	Cheater    = Color3.fromRGB(198, 86, 255),
	Digger     = Color3.fromRGB(64, 230, 255),
	Lobby      = Color3.fromRGB(255, 206, 56),
}

local BTN_THEMES: {[string]: {bg: Color3, hi: Color3, sh: Color3}} = {
	STONE    = {bg = Color3.fromRGB(106, 108, 118), hi = Color3.fromRGB(176, 180, 192), sh = Color3.fromRGB(50, 52, 58)},
	DARK     = {bg = Color3.fromRGB(56, 60, 70),    hi = Color3.fromRGB(96, 102, 118),  sh = Color3.fromRGB(26, 28, 34)},
	LOCKED   = {bg = Color3.fromRGB(40, 42, 50),    hi = Color3.fromRGB(62, 66, 78),    sh = Color3.fromRGB(20, 21, 26)},
	EMERALD  = {bg = Color3.fromRGB(36, 146, 68),   hi = Color3.fromRGB(96, 226, 126),  sh = Color3.fromRGB(18, 76, 34)},
	REDSTONE = {bg = Color3.fromRGB(176, 36, 42),   hi = Color3.fromRGB(246, 102, 108), sh = Color3.fromRGB(92, 16, 20)},
	GOLD     = {bg = Color3.fromRGB(196, 138, 24),  hi = Color3.fromRGB(255, 216, 86),  sh = Color3.fromRGB(108, 72, 10)},
	DIAMOND  = {bg = Color3.fromRGB(32, 144, 178),  hi = Color3.fromRGB(102, 234, 255), sh = Color3.fromRGB(16, 74, 96)},
	AMETHYST = {bg = Color3.fromRGB(128, 52, 188),  hi = Color3.fromRGB(204, 124, 255), sh = Color3.fromRGB(64, 22, 98)},
}

local PICKAXE_COLORS: {[string]: Color3} = {
	WoodPickaxe    = Color3.fromRGB(186, 134, 74),
	StonePickaxe   = Color3.fromRGB(168, 174, 186),
	IronPickaxe    = Color3.fromRGB(232, 238, 248),
	GoldPickaxe    = Color3.fromRGB(255, 212, 54),
	DiamondPickaxe = Color3.fromRGB(58, 242, 255),
}

local TWEEN_FAST   = TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_SMOOTH = TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local TWEEN_SPRING = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function miterStroke(parent: Instance, col: Color3, thick: number?, trans: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick or 2
	s.Transparency = trans or 0
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function maxText(lbl: GuiObject, maxPx: number, minPx: number?)
	local c = lbl:FindFirstChildOfClass("UITextSizeConstraint")
	if not c then
		c = Instance.new("UITextSizeConstraint")
		c.Parent = lbl
	end
	c.MaxTextSize = maxPx
	c.MinTextSize = minPx or 8
	return c
end

local function pixelLabel(parent: Instance, name: string, size: UDim2, pos: UDim2, text: string, col: Color3?, maxPx: number?, alignX: Enum.TextXAlignment?, useSubFont: boolean?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = col or MC.White
	lbl.TextStrokeColor3 = MC.Black
	lbl.TextStrokeTransparency = 0.08
	lbl.Font = useSubFont and SUB_FONT or PIXEL_FONT
	lbl.TextScaled = true
	if alignX then lbl.TextXAlignment = alignX end
	lbl.Parent = parent
	maxText(lbl, maxPx or 16, 8)
	return lbl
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
	TweenService:Create(sc, TweenInfo.new(dur or 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

-- Authentic Minecraft Tooltip Box (Dark Obsidian Fill + Black Outer Pixel Frame + Colored Inner Pixel Rim)
local function makeTooltipBox(parent: Instance, name: string, size: UDim2, pos: UDim2, rimCol: Color3?): (Frame, UIStroke)
	local box = Instance.new("Frame")
	box.Name = name
	box.Size = size
	box.Position = pos
	box.BackgroundColor3 = MC.TooltipBg
	box.BackgroundTransparency = 0.07
	box.BorderSizePixel = 0
	box.Parent = parent
	miterStroke(box, MC.Black, 2, 0)

	local innerRim = Instance.new("Frame")
	innerRim.Name = "InnerPixelRim"
	innerRim.Size = UDim2.new(1, -4, 1, -4)
	innerRim.Position = UDim2.new(0, 2, 0, 2)
	innerRim.BackgroundTransparency = 1
	innerRim.BorderSizePixel = 0
	innerRim.ZIndex = box.ZIndex + 1
	innerRim.Parent = box
	local rimStroke = miterStroke(innerRim, rimCol or MC.TooltipRim, 2, 0.08)

	return box, rimStroke
end

-- Authentic 3D Chiseled Stone Panel / Window (Top-Left Light Bevel + Bottom-Right Shadow Bevel + Black Miter Outline)
local function makeStonePanel(parent: Instance, name: string, size: UDim2, pos: UDim2, bgCol: Color3?, hiCol: Color3?, shCol: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = bgCol or MC.PanelBg
	f.BorderSizePixel = 0
	f.Parent = parent
	miterStroke(f, MC.Black, 2, 0)

	local hi = hiCol or MC.PanelHi
	local sh = shCol or MC.PanelSh

	local topHi = Instance.new("Frame")
	topHi.Name = "BevelTop"
	topHi.Size = UDim2.new(1, -2, 0, 2)
	topHi.Position = UDim2.new(0, 0, 0, 0)
	topHi.BackgroundColor3 = hi
	topHi.BorderSizePixel = 0
	topHi.Parent = f

	local leftHi = Instance.new("Frame")
	leftHi.Name = "BevelLeft"
	leftHi.Size = UDim2.new(0, 2, 1, -2)
	leftHi.Position = UDim2.new(0, 0, 0, 0)
	leftHi.BackgroundColor3 = hi
	leftHi.BorderSizePixel = 0
	leftHi.Parent = f

	local botSh = Instance.new("Frame")
	botSh.Name = "BevelBot"
	botSh.Size = UDim2.new(1, 0, 0, 3)
	botSh.Position = UDim2.new(0, 0, 1, -3)
	botSh.BackgroundColor3 = sh
	botSh.BorderSizePixel = 0
	botSh.Parent = f

	local rightSh = Instance.new("Frame")
	rightSh.Name = "BevelRight"
	rightSh.Size = UDim2.new(0, 3, 1, 0)
	rightSh.Position = UDim2.new(1, -3, 0, 0)
	rightSh.BackgroundColor3 = sh
	rightSh.BorderSizePixel = 0
	rightSh.Parent = f

	return f
end

-- Authentic Recessed Minecraft Inventory / Hotbar Slot (Dark Top-Left Inset Shadow + Light Bottom-Right Catch-Light)
local function makeRecessedSlot(parent: Instance, name: string, size: UDim2, pos: UDim2): (Frame, UIStroke)
	local slot = Instance.new("Frame")
	slot.Name = name
	slot.Size = size
	slot.Position = pos
	slot.BackgroundColor3 = MC.SlotBg
	slot.BorderSizePixel = 0
	slot.Parent = parent
	local outerSt = miterStroke(slot, MC.Black, 1.5, 0.15)

	local topSh = Instance.new("Frame")
	topSh.Name = "InsetTop"
	topSh.Size = UDim2.new(1, 0, 0, 2)
	topSh.BackgroundColor3 = MC.SlotSh
	topSh.BorderSizePixel = 0
	topSh.Parent = slot

	local leftSh = Instance.new("Frame")
	leftSh.Name = "InsetLeft"
	leftSh.Size = UDim2.new(0, 2, 1, 0)
	leftSh.BackgroundColor3 = MC.SlotSh
	leftSh.BorderSizePixel = 0
	leftSh.Parent = slot

	local botHi = Instance.new("Frame")
	botHi.Name = "InsetBot"
	botHi.Size = UDim2.new(1, -2, 0, 2)
	botHi.Position = UDim2.new(0, 2, 1, -2)
	botHi.BackgroundColor3 = MC.SlotHi
	botHi.BorderSizePixel = 0
	botHi.Parent = slot

	local rightHi = Instance.new("Frame")
	rightHi.Name = "InsetRight"
	rightHi.Size = UDim2.new(0, 2, 1, -2)
	rightHi.Position = UDim2.new(1, -2, 0, 2)
	rightHi.BackgroundColor3 = MC.SlotHi
	rightHi.BorderSizePixel = 0
	rightHi.Parent = slot

	return slot, outerSt
end

-- Authentic Raised 3D Pixel-Bevel Minecraft Button with Hover Highlight & Tactile Press Shift
local function makeMcButton(parent: Instance, name: string, size: UDim2, pos: UDim2, text: string, themeName: string?, maxFont: number?, textCol: Color3?)
	local pal = BTN_THEMES[themeName or "STONE"] or BTN_THEMES.STONE
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = pal.bg
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = parent
	local outStroke = miterStroke(btn, MC.Black, 2, 0)

	local topHi = Instance.new("Frame")
	topHi.Name = "BevelTop"
	topHi.Size = UDim2.new(1, -2, 0, 2)
	topHi.BackgroundColor3 = pal.hi
	topHi.BorderSizePixel = 0
	topHi.ZIndex = btn.ZIndex + 1
	topHi.Parent = btn

	local leftHi = Instance.new("Frame")
	leftHi.Name = "BevelLeft"
	leftHi.Size = UDim2.new(0, 2, 1, -3)
	leftHi.BackgroundColor3 = pal.hi
	leftHi.BorderSizePixel = 0
	leftHi.ZIndex = btn.ZIndex + 1
	leftHi.Parent = btn

	local botSh = Instance.new("Frame")
	botSh.Name = "BevelBot"
	botSh.Size = UDim2.new(1, 0, 0, 3)
	botSh.Position = UDim2.new(0, 0, 1, -3)
	botSh.BackgroundColor3 = pal.sh
	botSh.BorderSizePixel = 0
	botSh.ZIndex = btn.ZIndex + 1
	botSh.Parent = btn

	local rightSh = Instance.new("Frame")
	rightSh.Name = "BevelRight"
	rightSh.Size = UDim2.new(0, 3, 1, 0)
	rightSh.Position = UDim2.new(1, -3, 0, 0)
	rightSh.BackgroundColor3 = pal.sh
	rightSh.BorderSizePixel = 0
	rightSh.ZIndex = btn.ZIndex + 1
	rightSh.Parent = btn

	local baseTextCol = textCol or MC.White
	local lbl = pixelLabel(btn, "BtnLabel", UDim2.new(1, -12, 1, -8), UDim2.new(0, 6, 0, 3), text, baseTextCol, maxFont or 15)
	lbl.ZIndex = btn.ZIndex + 2

	local sc = ensureScale(btn)
	local hovered = false

	local function applyBtnTheme(newThemeName: string, customTextCol: Color3?)
		pal = BTN_THEMES[newThemeName] or BTN_THEMES.STONE
		btn.BackgroundColor3 = pal.bg
		topHi.BackgroundColor3 = pal.hi
		leftHi.BackgroundColor3 = pal.hi
		botSh.BackgroundColor3 = pal.sh
		rightSh.BackgroundColor3 = pal.sh
		if customTextCol then
			baseTextCol = customTextCol
			if not hovered then lbl.TextColor3 = baseTextCol end
		end
	end

	btn.MouseEnter:Connect(function()
		hovered = true
		outStroke.Color = MC.White
		lbl.TextColor3 = MC.HoverYel
		TweenService:Create(sc, TWEEN_FAST, {Scale = 1.04}):Play()
	end)
	btn.MouseLeave:Connect(function()
		hovered = false
		outStroke.Color = MC.Black
		lbl.TextColor3 = baseTextCol
		topHi.Visible = true
		leftHi.Visible = true
		lbl.Position = UDim2.new(lbl.Position.X.Scale, lbl.Position.X.Offset, 0, 3)
		TweenService:Create(sc, TWEEN_FAST, {Scale = 1}):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		topHi.Visible = false
		leftHi.Visible = false
		lbl.Position = UDim2.new(lbl.Position.X.Scale, lbl.Position.X.Offset, 0, 5)
		TweenService:Create(sc, TweenInfo.new(0.06), {Scale = 0.96}):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		topHi.Visible = true
		leftHi.Visible = true
		lbl.Position = UDim2.new(lbl.Position.X.Scale, lbl.Position.X.Offset, 0, 3)
		TweenService:Create(sc, TWEEN_SPRING, {Scale = hovered and 1.04 or 1}):Play()
	end)

	return btn, lbl, outStroke, applyBtnTheme
end

-- Authentic Notched Minecraft XP / Boss Bar
local function makeNotchedBar(parent: Instance, name: string, size: UDim2, pos: UDim2, fillCol: Color3, segments: number): (Frame, Frame)
	local track = Instance.new("Frame")
	track.Name = name
	track.Size = size
	track.Position = pos
	track.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	track.BorderSizePixel = 0
	track.ClipsDescendants = true
	track.Parent = parent
	miterStroke(track, MC.Black, 2, 0)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = fillCol
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = track

	local topSheen = Instance.new("Frame")
	topSheen.Name = "PixelSheen"
	topSheen.Size = UDim2.new(1, 0, 0, 2)
	topSheen.BackgroundColor3 = Color3.new(1, 1, 1)
	topSheen.BackgroundTransparency = 0.58
	topSheen.BorderSizePixel = 0
	topSheen.ZIndex = 3
	topSheen.Parent = fill

	local botShade = Instance.new("Frame")
	botShade.Name = "PixelShade"
	botShade.Size = UDim2.new(1, 0, 0, 2)
	botShade.Position = UDim2.new(0, 0, 1, -2)
	botShade.BackgroundColor3 = Color3.new(0, 0, 0)
	botShade.BackgroundTransparency = 0.62
	botShade.BorderSizePixel = 0
	botShade.ZIndex = 3
	botShade.Parent = fill

	local segCount = math.max(2, segments or 10)
	for i = 1, segCount - 1 do
		local notch = Instance.new("Frame")
		notch.Name = "Notch_" .. i
		notch.Size = UDim2.new(0, 2, 1, 0)
		notch.Position = UDim2.new(i / segCount, -1, 0, 0)
		notch.BackgroundColor3 = MC.Black
		notch.BackgroundTransparency = 0.38
		notch.BorderSizePixel = 0
		notch.ZIndex = 4
		notch.Parent = track
	end

	return track, fill
end

-- ============================================================
-- HANDCRAFTED 8x8 RUN-LENGTH PIXEL-ART SPRITES (Zero Missing Glyphs!)
-- ============================================================
local SPRITE_GRIDS: {[string]: {rows: {string}, pal: {[string]: Color3}}} = {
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
			Y = Color3.fromRGB(255, 210, 42),
			W = Color3.fromRGB(255, 248, 178),
			G = Color3.fromRGB(186, 124, 16),
		},
	},
	EMERALD = {
		rows = {
			"..EEEE..",
			".EWGGEE.",
			"EWGEEGDE",
			"EWGEEGDE",
			"EGEEEGDE",
			"EGEEEGDE",
			".EDDDDE.",
			"..DDDD..",
		},
		pal = {
			E = Color3.fromRGB(46, 224, 96),
			W = Color3.fromRGB(182, 255, 204),
			G = Color3.fromRGB(92, 248, 138),
			D = Color3.fromRGB(18, 132, 54),
		},
	},
	HEART_FULL = {
		rows = {
			".RR..RR.",
			"RWRRRRRR",
			"RRRRRRRR",
			"RRRRRRDR",
			".RRRRDR.",
			"..RRDR..",
			"...RD...",
			"........",
		},
		pal = {
			R = Color3.fromRGB(238, 34, 42),
			W = Color3.fromRGB(255, 210, 214),
			D = Color3.fromRGB(142, 16, 24),
		},
	},
	HEART_EMPTY = {
		rows = {
			".OO..OO.",
			"O..OO..O",
			"O......O",
			"O......O",
			".O....O.",
			"..O..O..",
			"...OO...",
			"........",
		},
		pal = {
			O = Color3.fromRGB(76, 80, 94),
		},
	},
	GRASS = {
		rows = {
			"GGGGGGGG",
			"GGGGGGGG",
			"GGDGGDGG",
			"DDDDDDDD",
			"DBDDDDBD",
			"DDDDDDDD",
			"DDBDDDDD",
			"DDDDDDDD",
		},
		pal = {
			G = Color3.fromRGB(92, 198, 62),
			D = Color3.fromRGB(134, 92, 56),
			B = Color3.fromRGB(102, 68, 40),
		},
	},
	CROWN = {
		rows = {
			"Y..YY..Y",
			"YY.YY.YY",
			"YYYYYYYY",
			"YRYRRYRY",
			"YYYYYYYY",
			"GGGGGGGG",
			"........",
			"........",
		},
		pal = {
			Y = Color3.fromRGB(255, 214, 52),
			G = Color3.fromRGB(184, 122, 18),
			R = Color3.fromRGB(242, 46, 56),
		},
	},
	SKULL = {
		rows = {
			".PPPPPP.",
			"PWWWWWWP",
			"PWKWWKWP",
			"PWWWWWWP",
			".PWWWWP.",
			".PWKWKP.",
			"..PPPP..",
			"........",
		},
		pal = {
			P = Color3.fromRGB(192, 82, 255),
			W = Color3.fromRGB(238, 220, 255),
			K = Color3.fromRGB(24, 14, 38),
		},
	},
	CHEST = {
		rows = {
			"BBBBBBBB",
			"BWWWWWWB",
			"BBBBBBBB",
			"BBByyBBB",
			"BWWyyWWB",
			"BWWWWWWB",
			"BWWWWWWB",
			"BBBBBBBB",
		},
		pal = {
			B = Color3.fromRGB(72, 46, 22),
			W = Color3.fromRGB(168, 114, 54),
			y = Color3.fromRGB(255, 214, 58),
		},
	},
	DICE = {
		rows = {
			"BBBBBBBB",
			"BWWWWWWB",
			"BWKWWKWB",
			"BWWKKWWB",
			"BWWKKWWB",
			"BWKWWKWB",
			"BWWWWSSB",
			"BBBBBBBB",
		},
		pal = {
			B = Color3.fromRGB(32, 34, 44),
			W = Color3.fromRGB(242, 244, 250),
			S = Color3.fromRGB(178, 186, 204),
			K = Color3.fromRGB(46, 50, 66),
		},
	},
	PICKAXE = {
		rows = {
			"..OOOOO.",
			".OHHHHHO",
			".OHOOWHO",
			"..OOOWHO",
			"...W.OHO",
			"..W...OO",
			".W......",
			"W.......",
		},
		pal = {
			O = Color3.fromRGB(20, 26, 36),
			H = Color3.fromRGB(132, 246, 255),
			W = Color3.fromRGB(168, 114, 58),
		},
	},
	MUSIC_ON = {
		rows = {
			"...MMMMM",
			"...M..MM",
			"...M...M",
			"...M...M",
			".MMM..MM",
			"MWMM.MWM",
			"MMMM.MMM",
			".MM...M.",
		},
		pal = {
			M = Color3.fromRGB(108, 244, 255),
			W = Color3.fromRGB(240, 255, 255),
		},
	},
	MUSIC_OFF = {
		rows = {
			"R..MMMMM",
			".R.M..MM",
			"..RM...M",
			"...R...M",
			".MMMR.MM",
			"MMMM.RMM",
			"MMMM..RM",
			".MM....R",
		},
		pal = {
			M = Color3.fromRGB(136, 142, 156),
			R = Color3.fromRGB(248, 72, 76),
		},
	},
	GEAR = {
		rows = {
			"...SS...",
			".S.WW.S.",
			"..WWWW..",
			"SWW..WWS",
			"SWW..WWS",
			"..WWWW..",
			".S.WW.S.",
			"...SS...",
		},
		pal = {
			W = Color3.fromRGB(224, 230, 244),
			S = Color3.fromRGB(142, 150, 168),
		},
	},
}

local function drawPixelSprite(parent: Instance, name: string, kind: string, size: UDim2, pos: UDim2, headTint: Color3?): (Frame, {Frame})
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.Size = size
	holder.Position = pos
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local def = SPRITE_GRIDS[kind]
	local tintedParts: {Frame} = {}
	if not def then return holder, tintedParts end

	for rIdx, row in ipairs(def.rows) do
		local colIdx = 1
		while colIdx <= 8 do
			local ch = string.sub(row, colIdx, colIdx)
			if ch ~= "." and def.pal[ch] then
				local runEnd = colIdx
				while runEnd < 8 and string.sub(row, runEnd + 1, runEnd + 1) == ch do
					runEnd += 1
				end
				local px = Instance.new("Frame")
				px.BorderSizePixel = 0
				px.Position = UDim2.fromScale((colIdx - 1) / 8, (rIdx - 1) / 8)
				px.Size = UDim2.fromScale((runEnd - colIdx + 1) / 8, 1 / 8)
				px.BackgroundColor3 = (ch == "H" and headTint) and headTint or def.pal[ch]
				px.ZIndex = holder.ZIndex + 1
				px.Parent = holder
				if ch == "H" then
					table.insert(tintedParts, px)
				end
				colIdx = runEnd + 1
			else
				colIdx += 1
			end
		end
	end
	return holder, tintedParts
end

-- Blocky Minecraft Ore Cube Icon inside each Ore Bag Inventory Slot
local function buildOreCubeIcon(parent: Instance): (Frame, Frame, {Frame})
	local cube = Instance.new("Frame")
	cube.Name = "OreGem"
	cube.AnchorPoint = Vector2.new(0.5, 0.5)
	cube.Size = UDim2.new(0, 20, 0, 20)
	cube.Position = UDim2.new(0.5, 0, 0.5, 1)
	cube.BackgroundColor3 = Color3.fromRGB(92, 96, 108)
	cube.BorderSizePixel = 0
	cube.Visible = false
	cube.Parent = parent
	miterStroke(cube, MC.Black, 1.5, 0)

	local topShade = Instance.new("Frame")
	topShade.Size = UDim2.new(1, 0, 0, 3)
	topShade.BackgroundColor3 = Color3.new(1, 1, 1)
	topShade.BackgroundTransparency = 0.72
	topShade.BorderSizePixel = 0
	topShade.Parent = cube

	local flecks: {Frame} = {}
	local coords = {
		{0.16, 0.20, 0.26, 0.26},
		{0.56, 0.16, 0.24, 0.24},
		{0.34, 0.48, 0.28, 0.26},
		{0.14, 0.64, 0.22, 0.20},
		{0.62, 0.58, 0.24, 0.24},
	}
	for _, c in ipairs(coords) do
		local fl = Instance.new("Frame")
		fl.Position = UDim2.fromScale(c[1], c[2])
		fl.Size = UDim2.fromScale(c[3], c[4])
		fl.BackgroundColor3 = MC.Digger
		fl.BorderSizePixel = 0
		fl.Parent = cube
		table.insert(flecks, fl)
	end
	return cube, topShade, flecks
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
	EquippedHat = "",
	EquippedPickaxeSkin = "",
	RoleTokens = {ADMIN = 0, CHEATER = 0},
	ActiveGuaranteedRole = "",
	RolePref = "AUTO",
	PaidRandomRestricted = false,
	IsStudio = RunService:IsStudio(),
	IsDev = RunService:IsStudio(),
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
-- 1. TOP CENTER: MINECRAFT BOSS-BAR TIMER + ROLE & COIN PLAQUES
-- ============================================================
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 8)
topBar.Size = UDim2.new(0, 588, 0, 52)
topBar.BackgroundTransparency = 1
topBar.Parent = gui

local topRow = Instance.new("Frame")
topRow.Name = "TopPlaqueRow"
topRow.AnchorPoint = Vector2.new(0.5, 0)
topRow.Position = UDim2.new(0.5, 0, 0, 0)
topRow.Size = UDim2.new(0, 0, 0, 32)
topRow.AutomaticSize = Enum.AutomaticSize.X
topRow.BackgroundTransparency = 1
topRow.Parent = topBar

local topRowLayout = Instance.new("UIListLayout")
topRowLayout.FillDirection = Enum.FillDirection.Horizontal
topRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
topRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topRowLayout.Padding = UDim.new(0, 6)
topRowLayout.Parent = topRow

-- Role Plaque
local roleBox, roleBoxRim = makeTooltipBox(topRow, "RolePill", UDim2.new(0, 128, 0, 30), UDim2.new(), MC.Lobby)
roleBox.LayoutOrder = 1

local roleIconSlot = Instance.new("Frame")
roleIconSlot.Size = UDim2.new(0, 16, 0, 16)
roleIconSlot.Position = UDim2.new(0, 8, 0.5, -8)
roleIconSlot.BackgroundTransparency = 1
roleIconSlot.ZIndex = 4
roleIconSlot.Parent = roleBox

local roleIcons: {[string]: Frame} = {}
roleIcons.LOBBY   = (drawPixelSprite(roleIconSlot, "IconLobby",   "GRASS",   UDim2.fromScale(1, 1), UDim2.new()))
roleIcons.ADMIN   = (drawPixelSprite(roleIconSlot, "IconAdmin",   "CROWN",   UDim2.fromScale(1, 1), UDim2.new()))
roleIcons.CHEATER = (drawPixelSprite(roleIconSlot, "IconCheater", "SKULL",   UDim2.fromScale(1, 1), UDim2.new()))
roleIcons.DIGGER  = (drawPixelSprite(roleIconSlot, "IconDigger",  "PICKAXE", UDim2.fromScale(1, 1), UDim2.new(), MC.Digger))
for k, ic in pairs(roleIcons) do ic.Visible = (k == "LOBBY") end

local rolePill = pixelLabel(roleBox, "RoleText", UDim2.new(1, -34, 1, -6), UDim2.new(0, 29, 0, 3), "LOBBY", MC.Lobby, 15, Enum.TextXAlignment.Left)
rolePill.ZIndex = 4

-- Timer Plaque
local timerChip, timerChipRim = makeTooltipBox(topRow, "TimerChip", UDim2.new(0, 134, 0, 30), UDim2.new(), MC.PanelHi)
timerChip.LayoutOrder = 2

local phaseLabel = pixelLabel(timerChip, "PhaseLabel", UDim2.new(0.46, -4, 1, -6), UDim2.new(0, 8, 0, 3), "LOBBY", MC.Muted, 11, Enum.TextXAlignment.Left)
phaseLabel.ZIndex = 4
local timerLabel = pixelLabel(timerChip, "TimerLabel", UDim2.new(0.54, -8, 1, -6), UDim2.new(0.46, 0, 0, 3), "00:12", MC.White, 16, Enum.TextXAlignment.Right)
timerLabel.ZIndex = 4

-- Persistent Coins Plaque
local coinsChip = makeTooltipBox(topRow, "CoinsPill", UDim2.new(0, 108, 0, 30), UDim2.new(), MC.Gold)
coinsChip.LayoutOrder = 3
local coinSprite = drawPixelSprite(coinsChip, "CoinSprite", "COIN", UDim2.new(0, 16, 0, 16), UDim2.new(0, 8, 0.5, -8))
coinSprite.ZIndex = 4
local coinsLabel = pixelLabel(coinsChip, "CoinsValue", UDim2.new(1, -34, 1, -6), UDim2.new(0, 29, 0, 3), "120", MC.Gold, 15, Enum.TextXAlignment.Left)
coinsLabel.ZIndex = 4

-- Raised Minecraft Emerald Shop Button (Lobby/Spectator only)
local shopToggleBtn = makeMcButton(topRow, "ShopToggleBtn", UDim2.new(0, 88, 0, 30), UDim2.new(), "SHOP", "EMERALD", 14)
shopToggleBtn.LayoutOrder = 4

-- Raised Minecraft Music Toggle Button (Quick Mute / Unmute)
local musicToggleBtn, _, _, setMusicBtnTheme = makeMcButton(topRow, "MusicToggleBtn", UDim2.new(0, 34, 0, 30), UDim2.new(), "", "DIAMOND", 12)
musicToggleBtn.LayoutOrder = 5
local musicIconOn = drawPixelSprite(musicToggleBtn, "MusicIconOn", "MUSIC_ON", UDim2.new(0, 16, 0, 16), UDim2.new(0.5, -8, 0.5, -8))
local musicIconOff = drawPixelSprite(musicToggleBtn, "MusicIconOff", "MUSIC_OFF", UDim2.new(0, 16, 0, 16), UDim2.new(0.5, -8, 0.5, -8))
for _, iconHolder in ipairs({musicIconOn, musicIconOff}) do
	iconHolder.ZIndex = musicToggleBtn.ZIndex + 3
	for _, px in ipairs(iconHolder:GetChildren()) do
		if px:IsA("GuiObject") then
			px.ZIndex = musicToggleBtn.ZIndex + 4
		end
	end
end
musicIconOff.Visible = false

-- Raised Minecraft Settings Button (Audio, Camera & Graphics Options!)
local settingsToggleBtn = makeMcButton(topRow, "SettingsToggleBtn", UDim2.new(0, 34, 0, 30), UDim2.new(), "", "STONE", 12)
settingsToggleBtn.LayoutOrder = 6
local settingsGearIcon = drawPixelSprite(settingsToggleBtn, "SettingsGearIcon", "GEAR", UDim2.new(0, 16, 0, 16), UDim2.new(0.5, -8, 0.5, -8))
settingsGearIcon.ZIndex = settingsToggleBtn.ZIndex + 3
for _, px in ipairs(settingsGearIcon:GetChildren()) do
	if px:IsA("GuiObject") then
		px.ZIndex = settingsToggleBtn.ZIndex + 4
	end
end

-- Raised Minecraft Developer / Admin Cheat Panel Button (Visible ONLY to authorized Creator / Group Devs / Studio!)
local devToggleBtn = makeMcButton(topRow, "DevToggleBtn", UDim2.new(0, 54, 0, 30), UDim2.new(), "DEV", "AMETHYST", 13)
devToggleBtn.LayoutOrder = 7
devToggleBtn.Visible = RunService:IsStudio()

-- Minecraft Notched Boss-Bar Countdown Gauge underneath TopPlaqueRow!
local bossBarTrack, bossBarFill = makeNotchedBar(topBar, "BossTimerBar", UDim2.new(0, 412, 0, 10), UDim2.new(0.5, -206, 0, 36), MC.Lobby, 10)

-- Minecraft Tooltip-Style Event Banner (Auto-fades during quiet mining!)
local bannerBox, bannerRim = makeTooltipBox(gui, "Banner", UDim2.new(0, 488, 0, 28), UDim2.new(0.5, -244, 0, 64), MC.TooltipRim)
bannerBox.Visible = false
local bannerLabel = pixelLabel(bannerBox, "BannerText", UDim2.new(1, -20, 1, -6), UDim2.new(0, 10, 0, 3), "", MC.White, 13, Enum.TextXAlignment.Center, true)
bannerLabel.ZIndex = 4

local lastBannerText = ""
local bannerSeq = 0
local bannerShownVisible = false

local function updateSmartBanner(text: string, phase: string)
	local clean = text or ""
	if clean == "" then
		bannerBox.Visible = false
		bannerShownVisible = false
		return
	end
	local keepPinned = (phase ~= "MINING")
	if clean ~= lastBannerText or (keepPinned and not bannerShownVisible) then
		lastBannerText = clean
		bannerSeq += 1
		local mySeq = bannerSeq
		bannerLabel.Text = clean
		bannerBox.Visible = true
		bannerShownVisible = true
		bannerBox.BackgroundTransparency = 0.08
		bannerLabel.TextTransparency = 0
		bannerRim.Transparency = 0.08
		bannerBox.Position = UDim2.new(0.5, -244, 0, 58)
		TweenService:Create(bannerBox, TWEEN_SMOOTH, {
			Position = UDim2.new(0.5, -244, 0, 64),
		}):Play()

		if not keepPinned then
			task.delay(4.8, function()
				if bannerSeq == mySeq and currentState.phase == "MINING" then
					local fadeOut = TweenService:Create(bannerBox, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						BackgroundTransparency = 1,
						Position = UDim2.new(0.5, -244, 0, 56),
					})
					TweenService:Create(bannerLabel, TweenInfo.new(0.28), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
					TweenService:Create(bannerRim, TweenInfo.new(0.28), {Transparency = 1}):Play()
					fadeOut.Completed:Connect(function()
						if bannerSeq == mySeq then
							bannerBox.Visible = false
							bannerShownVisible = false
							bannerLabel.TextStrokeTransparency = 0.08
						end
					end)
					fadeOut:Play()
				end
			end)
		end
	end
end

-- ============================================================
-- 1B. FULL-BAG MINECRAFT COMPASS WAYPOINT & TOAST ALERTS
-- ============================================================
local shredderGuide, shredderGuideStroke = makeTooltipBox(gui, "ShredderArrowGuide", UDim2.new(0, 336, 0, 48), UDim2.new(0.5, 0, 0, 98), MC.Gold)
shredderGuide.AnchorPoint = Vector2.new(0.5, 0)
shredderGuide.Visible = false
shredderGuide.ZIndex = 9
local shredderGuideScale = ensureScale(shredderGuide)

local compassDial = makeRecessedSlot(shredderGuide, "CompassDial", UDim2.new(0, 36, 0, 36), UDim2.new(0, 7, 0.5, -18))
compassDial.ZIndex = 10

local arrowPivot = Instance.new("Frame")
arrowPivot.Name = "ArrowPivot"
arrowPivot.AnchorPoint = Vector2.new(0.5, 0.5)
arrowPivot.Size = UDim2.fromScale(1, 1)
arrowPivot.Position = UDim2.fromScale(0.5, 0.5)
arrowPivot.BackgroundTransparency = 1
arrowPivot.ZIndex = 11
arrowPivot.Parent = compassDial

-- Crisp Stepped 8-Bit Pixel Triangle Arrowhead + Shaft inside the Minecraft Compass Slot!
local arrowParts: {Frame} = {}
local arrowTiers = {
	{w = 4,  h = 3,  y = 5},
	{w = 8,  h = 3,  y = 8},
	{w = 12, h = 3,  y = 11},
	{w = 18, h = 3,  y = 14},
	{w = 6,  h = 13, y = 17},
}
for idx, tr in ipairs(arrowTiers) do
	local seg = Instance.new("Frame")
	seg.Name = "ArrowSeg_" .. idx
	seg.AnchorPoint = Vector2.new(0.5, 0)
	seg.Size = UDim2.new(0, tr.w, 0, tr.h)
	seg.Position = UDim2.new(0.5, 0, 0, tr.y)
	seg.BackgroundColor3 = MC.Gold
	seg.BorderSizePixel = 0
	seg.ZIndex = 12
	seg.Parent = arrowPivot
	table.insert(arrowParts, seg)
end

local guideTitle = pixelLabel(shredderGuide, "GuideTitle", UDim2.new(1, -56, 0, 20), UDim2.new(0, 50, 0, 5), "BAG FULL! GO TO SHREDDER", MC.Gold, 14, Enum.TextXAlignment.Left)
guideTitle.ZIndex = 10
local guideSub = pixelLabel(shredderGuide, "GuideSub", UDim2.new(1, -56, 0, 16), UDim2.new(0, 50, 0, 26), "0m away", MC.White, 12, Enum.TextXAlignment.Left, true)
guideSub.ZIndex = 10

local alertBox, alertRim = makeTooltipBox(gui, "AlertToast", UDim2.new(0, 448, 0, 36), UDim2.new(0.5, 0, 0, 98), MC.Gold)
alertBox.AnchorPoint = Vector2.new(0.5, 0)
alertBox.Visible = false
alertBox.ZIndex = 13
local alertLabel = pixelLabel(alertBox, "AlertText", UDim2.new(1, -20, 1, -6), UDim2.new(0, 10, 0, 3), "", MC.White, 14, Enum.TextXAlignment.Center)
alertLabel.ZIndex = 15
local alertScale = ensureScale(alertBox)

local alertSeq = 0
local function getAlertTargetY(): number
	local y = 66
	if bannerShownVisible then y = 98 end
	if shredderGuide.Visible then y = math.max(y, 152) end
	return y
end

local function showAlert(text: string, rimColor: Color3?)
	local clean = string.gsub(text, "[^\32-\126]", "")
	clean = string.gsub(clean, "^%s+", "")
	if clean == "" then clean = text end

	alertSeq += 1
	local mySeq = alertSeq
	local targetY = getAlertTargetY()

	alertLabel.Text = clean
	alertRim.Color = rimColor or MC.Admin
	alertBox.BackgroundTransparency = 0.06
	alertLabel.TextTransparency = 0
	alertLabel.TextStrokeTransparency = 0.08
	alertRim.Transparency = 0
	alertBox.Position = UDim2.new(0.5, 0, 0, targetY - 10)
	alertScale.Scale = 0.88
	alertBox.Visible = true

	TweenService:Create(alertScale, TWEEN_SPRING, {Scale = 1}):Play()
	TweenService:Create(alertBox, TWEEN_SMOOTH, {
		Position = UDim2.new(0.5, 0, 0, targetY),
	}):Play()

	task.delay(3.0, function()
		if alertSeq ~= mySeq then return end
		local outTw = TweenService:Create(alertBox, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			BackgroundTransparency = 1,
			Position = UDim2.new(0.5, 0, 0, getAlertTargetY() - 8),
		})
		TweenService:Create(alertLabel, TweenInfo.new(0.20), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		TweenService:Create(alertRim, TweenInfo.new(0.20), {Transparency = 1}):Play()
		outTw.Completed:Connect(function()
			if alertSeq == mySeq then
				alertBox.Visible = false
			end
		end)
		outTw:Play()
	end)
end

-- ============================================================
-- 2. BOTTOM-LEFT: MINECRAFT STONE PLAQUE + NOTCHED XP TEAM QUOTA BAR!
-- Strictly hidden for Admin!
-- ============================================================
local quotaFrame = makeStonePanel(gui, "QuotaBar", UDim2.new(0, 292, 0, 82), UDim2.new(0, 14, 1, -14),
	Color3.fromRGB(36, 38, 46), Color3.fromRGB(92, 96, 112), Color3.fromRGB(18, 19, 24))
quotaFrame.AnchorPoint = Vector2.new(0, 1)
quotaFrame.Visible = false

local quotaText = pixelLabel(quotaFrame, "QuotaTitle", UDim2.new(0.58, -10, 0, 17), UDim2.new(0, 10, 0, 7), "TEAM QUOTA (3)", MC.XpGreen, 13, Enum.TextXAlignment.Left)
local quotaFracText = pixelLabel(quotaFrame, "QuotaNumbers", UDim2.new(0.42, -10, 0, 17), UDim2.new(0.58, 0, 0, 7), "0 / 1,650", MC.White, 13, Enum.TextXAlignment.Right)

local _, quotaFill = makeNotchedBar(quotaFrame, "XpQuotaTrack", UDim2.new(1, -20, 0, 12), UDim2.new(0, 10, 0, 27), MC.XpGreen, 10)

local matchGearBar = Instance.new("Frame")
matchGearBar.Name = "MatchGearBar"
matchGearBar.Size = UDim2.new(1, -20, 0, 28)
matchGearBar.Position = UDim2.new(0, 10, 1, -35)
matchGearBar.BackgroundTransparency = 1
matchGearBar.Visible = false
matchGearBar.Parent = quotaFrame

local goldSlot = makeRecessedSlot(matchGearBar, "GoldSlot", UDim2.new(0, 96, 1, 0), UDim2.new(0, 0, 0, 0))
drawPixelSprite(goldSlot, "EmeraldGoldIcon", "COIN", UDim2.new(0, 15, 0, 15), UDim2.new(0, 6, 0.5, -7))
local goldChip = pixelLabel(goldSlot, "GoldChip", UDim2.new(1, -28, 1, -4), UDim2.new(0, 25, 0, 2), "0", MC.Gold, 13, Enum.TextXAlignment.Left)

local pickSlot = makeRecessedSlot(matchGearBar, "PickSlot", UDim2.new(0, 102, 1, 0), UDim2.new(0, 102, 0, 0))
local _, pickSpriteHeadParts = drawPixelSprite(pickSlot, "PickSprite", "PICKAXE", UDim2.new(0, 15, 0, 15), UDim2.new(0, 6, 0.5, -7), PICKAXE_COLORS.WoodPickaxe)
local pickChip = pixelLabel(pickSlot, "PickChip", UDim2.new(1, -28, 1, -4), UDim2.new(0, 25, 0, 2), "WOOD", PICKAXE_COLORS.WoodPickaxe, 12, Enum.TextXAlignment.Left)

local youContribLbl = pixelLabel(matchGearBar, "YouContrib", UDim2.new(1, -208, 1, -4), UDim2.new(0, 208, 0, 2), "+0", MC.Muted, 12, Enum.TextXAlignment.Right, true)

-- ============================================================
-- 2B. BOTTOM-RIGHT: MINECRAFT RECESSED INVENTORY SLOTS (ORE BAG 5->8)
-- ============================================================
local MAX_INV_SLOTS = GameConfig.INVENTORY_UPGRADED_SLOTS or 8
local ORE_SHORT_NAMES: {[string]: string} = {
	Coal = "COAL",
	Iron = "IRON",
	Gold = "GOLD",
	Diamond = "DIAM",
	Emerald = "EMER",
}

local inventoryFrame = makeStonePanel(gui, "OreInventoryBar", UDim2.new(0, 286, 0, 86), UDim2.new(1, -14, 1, -14),
	Color3.fromRGB(52, 54, 62), Color3.fromRGB(122, 126, 140), Color3.fromRGB(22, 23, 28))
inventoryFrame.AnchorPoint = Vector2.new(1, 1)
inventoryFrame.Visible = false

drawPixelSprite(inventoryFrame, "ChestIcon", "CHEST", UDim2.new(0, 15, 0, 15), UDim2.new(0, 10, 0, 7))
local invTitle = pixelLabel(inventoryFrame, "InvTitle", UDim2.new(0.62, -28, 0, 17), UDim2.new(0, 30, 0, 6), "ORE BAG 0/5", MC.White, 13, Enum.TextXAlignment.Left)
local invValueLbl = pixelLabel(inventoryFrame, "InvValue", UDim2.new(0.38, -12, 0, 17), UDim2.new(0.62, 0, 0, 6), "+0", MC.Gold, 13, Enum.TextXAlignment.Right)

local invSlotsRow = Instance.new("Frame")
invSlotsRow.Name = "SlotsRow"
invSlotsRow.Size = UDim2.new(1, -18, 0, 50)
invSlotsRow.Position = UDim2.new(0, 9, 0, 27)
invSlotsRow.BackgroundTransparency = 1
invSlotsRow.Parent = inventoryFrame

local invRowLayout = Instance.new("UIListLayout")
invRowLayout.FillDirection = Enum.FillDirection.Horizontal
invRowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
invRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
invRowLayout.Padding = UDim.new(0, 4)
invRowLayout.Parent = invSlotsRow

local invSlotRefs = {}
for i = 1, MAX_INV_SLOTS do
	local slot, sst = makeRecessedSlot(invSlotsRow, "InvSlot_" .. i, UDim2.new(0, 48, 0, 48), UDim2.new())
	local ssc = ensureScale(slot)

	local cube, _, flecks = buildOreCubeIcon(slot)

	local nameLbl = pixelLabel(slot, "OreName", UDim2.new(1, -6, 0, 10), UDim2.new(0, 3, 0, 2), "", MC.White, 8, Enum.TextXAlignment.Left)
	nameLbl.ZIndex = 5
	nameLbl.Visible = false

	local valLbl = pixelLabel(slot, "OreVal", UDim2.new(1, -5, 0, 12), UDim2.new(0, 2, 1, -14), "", MC.White, 11, Enum.TextXAlignment.Right)
	valLbl.ZIndex = 5
	valLbl.Visible = false

	invSlotRefs[i] = {
		Frame = slot,
		Stroke = sst,
		Scale = ssc,
		Cube = cube,
		Flecks = flecks,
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
	local targetW = expanded and 382 or 280
	if cap ~= lastCapSeen then
		lastCapSeen = cap
		TweenService:Create(inventoryFrame, TWEEN_SPRING, {Size = UDim2.new(0, targetW, 0, 86)}):Play()
	else
		inventoryFrame.Size = UDim2.new(0, targetW, 0, 86)
	end
	invRowLayout.Padding = expanded and UDim.new(0, 3) or UDim.new(0, 4)

	for i = 1, MAX_INV_SLOTS do
		local ref = invSlotRefs[i]
		ref.Frame.Visible = (i <= cap)
		ref.Frame.Size = expanded and UDim2.new(0, 42, 0, 46) or UDim2.new(0, 48, 0, 48)
		local oreType = items[i]
		if oreType and i <= cap then
			local def = GameConfig.BLOCKS[oreType]
			local fleckCol = (def and (def.XRayColor or def.FleckColor)) or MC.Digger
			local rockCol = (def and def.Color) or Color3.fromRGB(104, 108, 118)
			local val = (def and def.Coins) or 0
			totalVal += val

			ref.Cube.Visible = true
			ref.Cube.BackgroundColor3 = rockCol
			for _, fl in ipairs(ref.Flecks) do
				fl.BackgroundColor3 = fleckCol
			end
			local labelCol = (oreType == "Coal") and Color3.fromRGB(178, 184, 200) or fleckCol
			ref.NameLbl.Visible = true
			ref.NameLbl.Text = ORE_SHORT_NAMES[oreType] or string.upper(string.sub(oreType, 1, 4))
			ref.NameLbl.TextColor3 = labelCol
			ref.ValLbl.Visible = true
			ref.ValLbl.Text = "+" .. tostring(val)
			ref.ValLbl.TextColor3 = MC.HoverYel
			ref.Frame.BackgroundColor3 = Color3.fromRGB(48, 52, 64)
			ref.Stroke.Color = labelCol
			ref.Stroke.Thickness = 2

			if i > prevInvCount then
				ref.Scale.Scale = 0.58
				TweenService:Create(ref.Scale, TWEEN_SPRING, {Scale = 1}):Play()
			end
		else
			ref.Cube.Visible = false
			ref.NameLbl.Visible = false
			ref.ValLbl.Visible = false
			ref.Frame.BackgroundColor3 = MC.SlotBg
			ref.Stroke.Color = MC.Black
			ref.Stroke.Thickness = 1.5
		end
	end

	if count == 0 and prevInvCount > 0 then
		pulsePop(inventoryFrame, 1.05, 0.20)
	end
	prevInvCount = count

	local isFull = (count >= cap)
	if isFull then
		invTitle.Text = string.format("BAG FULL %d/%d", count, cap)
		invTitle.TextColor3 = MC.Gold
	else
		invTitle.Text = string.format("ORE BAG %d/%d", count, cap)
		invTitle.TextColor3 = MC.White
	end
	invValueLbl.Text = "+" .. tostring(totalVal)
end

-- ============================================================
-- 3. TOP-RIGHT: MINECRAFT SERVER SCOREBOARD ADMIN INSPECTOR + PIXEL HEARTS!
-- ============================================================
local adminMini = makeTooltipBox(gui, "AdminTelemetryMini", UDim2.new(0, 242, 0, 46), UDim2.new(1, -14, 0, 66), MC.Admin)
adminMini.AnchorPoint = Vector2.new(1, 0)
adminMini.Visible = false

local adminContent = Instance.new("Frame")
adminContent.Name = "Content"
adminContent.Size = UDim2.fromScale(1, 1)
adminContent.BackgroundTransparency = 1
adminContent.ZIndex = 4
adminContent.Parent = adminMini

local adminPad = Instance.new("UIPadding")
adminPad.PaddingLeft = UDim.new(0, 10)
adminPad.PaddingRight = UDim.new(0, 10)
adminPad.PaddingTop = UDim.new(0, 8)
adminPad.PaddingBottom = UDim.new(0, 9)
adminPad.Parent = adminContent

local adminStack = Instance.new("UIListLayout")
adminStack.FillDirection = Enum.FillDirection.Vertical
adminStack.SortOrder = Enum.SortOrder.LayoutOrder
adminStack.Padding = UDim.new(0, 6)
adminStack.Parent = adminContent

local heartsHeader = Instance.new("Frame")
heartsHeader.Name = "StrikesRow"
heartsHeader.LayoutOrder = 1
heartsHeader.Size = UDim2.new(1, 0, 0, 20)
heartsHeader.BackgroundTransparency = 1
heartsHeader.ZIndex = 4
heartsHeader.Parent = adminContent

local strikesTitle = pixelLabel(heartsHeader, "StrikesTitle", UDim2.new(0, 114, 1, 0), UDim2.new(0, 0, 0, 0), "BAN ATTEMPTS", MC.Admin, 12, Enum.TextXAlignment.Left)
strikesTitle.ZIndex = 4

local heartContainer = Instance.new("Frame")
heartContainer.Name = "HeartIcons"
heartContainer.Size = UDim2.new(0, 90, 0, 16)
heartContainer.Position = UDim2.new(1, -90, 0.5, -8)
heartContainer.BackgroundTransparency = 1
heartContainer.ZIndex = 4
heartContainer.Parent = heartsHeader

local heartRowLayout = Instance.new("UIListLayout")
heartRowLayout.FillDirection = Enum.FillDirection.Horizontal
heartRowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
heartRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
heartRowLayout.Padding = UDim.new(0, 5)
heartRowLayout.Parent = heartContainer

local MAX_HEARTS_UI = 4
local heartRefs: {{Slot: Frame, Full: Frame, Empty: Frame}} = {}
for i = 1, MAX_HEARTS_UI do
	local slot = Instance.new("Frame")
	slot.LayoutOrder = i
	slot.Size = UDim2.new(0, 16, 0, 16)
	slot.BackgroundTransparency = 1
	slot.Visible = (i <= 2)
	slot.Parent = heartContainer
	local fullH = drawPixelSprite(slot, "Full", "HEART_FULL", UDim2.fromScale(1, 1), UDim2.new())
	local emptyH = drawPixelSprite(slot, "Empty", "HEART_EMPTY", UDim2.fromScale(1, 1), UDim2.new())
	emptyH.Visible = false
	heartRefs[i] = {Slot = slot, Full = fullH, Empty = emptyH}
end

local miniDivider = Instance.new("Frame")
miniDivider.LayoutOrder = 2
miniDivider.Size = UDim2.new(1, 0, 0, 2)
miniDivider.BackgroundColor3 = Color3.fromRGB(68, 42, 64)
miniDivider.BorderSizePixel = 0
miniDivider.Parent = adminContent

local miniList = Instance.new("Frame")
miniList.LayoutOrder = 3
miniList.Size = UDim2.new(1, 0, 0, 0)
miniList.BackgroundTransparency = 1
miniList.Parent = adminContent

local miniLayout = Instance.new("UIListLayout")
miniLayout.Padding = UDim.new(0, 3)
miniLayout.SortOrder = Enum.SortOrder.LayoutOrder
miniLayout.Parent = miniList

-- ============================================================
-- 4. BOTTOM-CENTER: MINECRAFT CHISELED STONE ABILITY HOTBAR!
-- ============================================================
local targetBox, targetBoxRim = makeTooltipBox(gui, "TargetLockPill", UDim2.new(0, 344, 0, 28), UDim2.new(0.5, 0, 1, -106), MC.Admin)
targetBox.AnchorPoint = Vector2.new(0.5, 1)
targetBox.Visible = false
local targetPill = pixelLabel(targetBox, "TargetText", UDim2.new(1, -16, 1, -6), UDim2.new(0, 8, 0, 3), "", MC.HoverYel, 13)
targetPill.ZIndex = 4
local targetPillScale = ensureScale(targetBox)

local hotbar = makeStonePanel(gui, "AbilityHotbar", UDim2.new(0, 236, 0, 82), UDim2.new(0.5, 0, 1, -12),
	Color3.fromRGB(46, 48, 56), Color3.fromRGB(118, 122, 136), Color3.fromRGB(20, 21, 26))
hotbar.AnchorPoint = Vector2.new(0.5, 1)
hotbar.Visible = false

local hbContent = Instance.new("Frame")
hbContent.Name = "SlotsContainer"
hbContent.Size = UDim2.fromScale(1, 1)
hbContent.BackgroundTransparency = 1
hbContent.ZIndex = 3
hbContent.Parent = hotbar

local hbPad = Instance.new("UIPadding")
hbPad.PaddingLeft = UDim.new(0, 7)
hbPad.PaddingRight = UDim.new(0, 7)
hbPad.PaddingTop = UDim.new(0, 6)
hbPad.PaddingBottom = UDim.new(0, 6)
hbPad.Parent = hbContent

local hbLayout = Instance.new("UIListLayout")
hbLayout.FillDirection = Enum.FillDirection.Horizontal
hbLayout.SortOrder = Enum.SortOrder.LayoutOrder
hbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hbLayout.VerticalAlignment = Enum.VerticalAlignment.Center
hbLayout.Padding = UDim.new(0, 6)
hbLayout.Parent = hbContent

type SlotRef = {
	Id: string,
	Button: TextButton,
	SelectorStroke: UIStroke,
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
	btn.Size = UDim2.new(0, 70, 0, 70)
	btn.BackgroundColor3 = MC.SlotBg
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.ClipsDescendants = false
	btn.Visible = false
	btn.Parent = hbContent

	local topSh = Instance.new("Frame")
	topSh.Size = UDim2.new(1, 0, 0, 2)
	topSh.BackgroundColor3 = MC.SlotSh
	topSh.BorderSizePixel = 0
	topSh.Parent = btn
	local leftSh = Instance.new("Frame")
	leftSh.Size = UDim2.new(0, 2, 1, 0)
	leftSh.BackgroundColor3 = MC.SlotSh
	leftSh.BorderSizePixel = 0
	leftSh.Parent = btn
	local botHi = Instance.new("Frame")
	botHi.Size = UDim2.new(1, -2, 0, 2)
	botHi.Position = UDim2.new(0, 2, 1, -2)
	botHi.BackgroundColor3 = MC.SlotHi
	botHi.BorderSizePixel = 0
	botHi.Parent = btn
	local rightHi = Instance.new("Frame")
	rightHi.Size = UDim2.new(0, 2, 1, -2)
	rightHi.Position = UDim2.new(1, -2, 0, 2)
	rightHi.BackgroundColor3 = MC.SlotHi
	rightHi.BorderSizePixel = 0
	rightHi.Parent = btn

	local selSt = miterStroke(btn, accent, 2, 0.25)
	local sc = ensureScale(btn)

	local _, iconModel = AbilityIconFactory.CreateViewportIcon(btn, iconId)

	local keyBadge = pixelLabel(btn, "KeyBadge", UDim2.new(0, 30, 0, 14), UDim2.new(0, 4, 0, 3), "[" .. keyHint .. "]", MC.White, 10, Enum.TextXAlignment.Left)
	keyBadge.ZIndex = 5

	local titleLbl = pixelLabel(btn, "Title", UDim2.new(1, -6, 0, 13), UDim2.new(0, 3, 1, -16), title, accent, 10, Enum.TextXAlignment.Center)
	titleLbl.ZIndex = 5

	local activeBar = Instance.new("Frame")
	activeBar.Name = "ActiveBar"
	activeBar.AnchorPoint = Vector2.new(0, 1)
	activeBar.Position = UDim2.new(0, 2, 1, -2)
	activeBar.Size = UDim2.new(1, -4, 0, 4)
	activeBar.BackgroundColor3 = accent
	activeBar.BorderSizePixel = 0
	activeBar.Visible = false
	activeBar.ZIndex = 6
	activeBar.Parent = btn

	local overlay = Instance.new("Frame")
	overlay.Name = "CooldownOverlay"
	overlay.AnchorPoint = Vector2.new(0, 1)
	overlay.Position = UDim2.new(0, 0, 1, 0)
	overlay.Size = UDim2.fromScale(1, 0)
	overlay.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
	overlay.BackgroundTransparency = 0.25
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.ZIndex = 7
	overlay.Parent = btn

	local timerLbl = pixelLabel(btn, "TimerLabel", UDim2.fromScale(1, 0.56), UDim2.fromScale(0, 0.16), "", MC.White, 19)
	timerLbl.Visible = false
	timerLbl.ZIndex = 8

	btn.MouseEnter:Connect(function()
		TweenService:Create(sc, TWEEN_FAST, {Scale = 1.06}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(sc, TWEEN_FAST, {Scale = 1}):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.06), {Scale = 0.93}):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(sc, TWEEN_SPRING, {Scale = 1.04}):Play()
	end)
	btn.Activated:Connect(onPress)

	abilitySlots[id] = {
		Id = id,
		Button = btn,
		SelectorStroke = selSt,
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
		showAlert("AIM AT A MINER FIRST TO BAN SMASH!", MC.Digger)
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
		showAlert("REPORT READY IN " .. tostring(math.ceil(rcd)) .. "S", MC.Muted)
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

createAbilitySlot("XRay",       "X-RAY",    "X",   MC.Digger,                       "XRay",       1, function() triggerCheatAbility("XRay") end)
createAbilitySlot("FastMine",   "FASTMINE", "F",   Color3.fromRGB(255, 162, 38),    "FastMine",   2, function() triggerCheatAbility("FastMine") end)
createAbilitySlot("SpeedReach", "SPEED",    "G",   MC.Cheater,                      "SpeedReach", 3, function() triggerCheatAbility("SpeedReach") end)

createAbilitySlot("BanSmash",   "SMASH",    "LMB", MC.Admin,                        "BanSmash",   1, doAdminSmash)
createAbilitySlot("Vanish",     "VANISH",   "V",   Color3.fromRGB(108, 232, 255),   "Vanish",     2, doVanish)
createAbilitySlot("BaitVein",   "BAIT",     "B",   Color3.fromRGB(255, 92, 236),    "BaitVein",   3, doPlaceBait)
createAbilitySlot("Trails",     "TRAILS",   "T",   MC.Emerald,                      "Trails",     4, doToggleTrails)

createAbilitySlot("Report",     "REPORT",   "R",   Color3.fromRGB(255, 128, 46),    "Report",     1, doDiggerReport)

-- ============================================================
-- 5. BOTTOM-CENTER LOBBY DOCK: MINECRAFT QUEUE PLAQUE (Roles are assigned randomly at round start!)
-- ============================================================
local queueBox, queuePillStroke = makeTooltipBox(gui, "QueueStatusPill", UDim2.new(0, 548, 0, 34), UDim2.new(0.5, 0, 1, -18), MC.Emerald)
queueBox.AnchorPoint = Vector2.new(0.5, 1)
queueBox.Visible = false
local queueStatusLbl = pixelLabel(queueBox, "QueueText", UDim2.new(1, -16, 1, -6), UDim2.new(0, 8, 0, 3), "STEP INTO PLAY ZONE [0/10]", MC.White, 13)
queueStatusLbl.ZIndex = 4

local lobbyBar = makeStonePanel(gui, "LobbyRoleBar", UDim2.new(0, 476, 0, 48), UDim2.new(0.5, 0, 1, -12))
lobbyBar.AnchorPoint = Vector2.new(0.5, 1)
lobbyBar.Visible = false

local rolePrefBtns: {[string]: {Btn: TextButton, Lbl: TextLabel, Stroke: UIStroke, SetTheme: (string, Color3?) -> (), ActiveTheme: string}} = {}

-- ============================================================
-- 6. SUPREME COURTROOM: MINECRAFT BAN TRIAL PANEL + NOTCHED VOTE BAR
-- ============================================================
local courtBar = makeStonePanel(gui, "CourtroomOverlay", UDim2.new(0, 616, 0, 114), UDim2.new(0.5, 0, 1, -14),
	MC.WinBg, MC.WinHi, MC.WinSh)
courtBar.AnchorPoint = Vector2.new(0.5, 1)
courtBar.Visible = false

local voteGuiltyBtn = makeMcButton(courtBar, "VoteGuilty", UDim2.new(0, 174, 0, 42), UDim2.new(0, 14, 0, 12), "GUILTY", "REDSTONE", 16)
local voteInnocentBtn = makeMcButton(courtBar, "VoteInnocent", UDim2.new(0, 174, 0, 42), UDim2.new(1, -188, 0, 12), "INNOCENT", "EMERALD", 16)

local voteStatusLbl = pixelLabel(courtBar, "VoteStatus", UDim2.new(0, 224, 0, 22), UDim2.new(0.5, -112, 0, 11), "0 GUILTY  VS  0 INNOCENT", MC.White, 13)
local voteTugTrack, voteTugRed = makeNotchedBar(courtBar, "VoteTugTrack", UDim2.new(0, 220, 0, 12), UDim2.new(0.5, -110, 0, 38), Color3.fromRGB(224, 42, 48), 10)
voteTugTrack.BackgroundColor3 = Color3.fromRGB(36, 172, 78)
voteTugRed.Size = UDim2.fromScale(0.5, 1)

voteGuiltyBtn.Activated:Connect(function()
	pulsePop(voteGuiltyBtn, 1.07, 0.18)
	VoteRequest:FireServer("GUILTY")
end)
voteInnocentBtn.Activated:Connect(function()
	pulsePop(voteInnocentBtn, 1.07, 0.18)
	VoteRequest:FireServer("INNOCENT")
end)

local emoteRow = Instance.new("Frame")
emoteRow.Size = UDim2.new(1, -28, 0, 36)
emoteRow.Position = UDim2.new(0, 14, 0, 66)
emoteRow.BackgroundTransparency = 1
emoteRow.Parent = courtBar

local emoteLayout = Instance.new("UIListLayout")
emoteLayout.FillDirection = Enum.FillDirection.Horizontal
emoteLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
emoteLayout.VerticalAlignment = Enum.VerticalAlignment.Center
emoteLayout.Padding = UDim.new(0, 8)
emoteLayout.Parent = emoteRow

for i, em in ipairs(GameConfig.EMOTES) do
	local eb = makeMcButton(emoteRow, "Emote_" .. em.Id, UDim2.new(0, 141, 0, 32), UDim2.new(), em.Text, "DARK", 12, em.Color)
	eb.LayoutOrder = i
	eb.Activated:Connect(function()
		EmoteRequest:FireServer(em.Id)
	end)
end

-- ============================================================
-- 7. MINECRAFT CONTAINER WINDOWS: COSMETICS CHEST & VILLAGER TRADER!
-- ============================================================
local modalCursorUnlock = Instance.new("TextButton")
modalCursorUnlock.Name = "TraderCursorBackdrop"
modalCursorUnlock.Size = UDim2.fromScale(1, 1)
modalCursorUnlock.BackgroundColor3 = Color3.fromRGB(6, 6, 10)
modalCursorUnlock.BackgroundTransparency = 1
modalCursorUnlock.BorderSizePixel = 0
modalCursorUnlock.Text = ""
modalCursorUnlock.AutoButtonColor = false
modalCursorUnlock.Modal = true
modalCursorUnlock.Visible = false
modalCursorUnlock.ZIndex = 14
modalCursorUnlock.Parent = gui

-- 7A. Lobby Shop, Cases & Donate Window (4 Tabs: ROLES & VIP | CASES | ROBUX SHOP | LOCKER & COINS)
local shopModal = makeStonePanel(gui, "ShopModal", UDim2.new(0, 656, 0, 500), UDim2.new(0.5, 0, 0.5, 0),
	MC.WinBg, MC.WinHi, MC.WinSh)
shopModal.AnchorPoint = Vector2.new(0.5, 0.5)
shopModal.Active = true
shopModal.Visible = false
shopModal.ZIndex = 16
local shopScale = ensureScale(shopModal)
local shopCloseBtn = makeMcButton(shopModal, "CloseShop", UDim2.new(0, 34, 0, 34), UDim2.new(1, -48, 0, 12), "X", "REDSTONE", 16)
shopCloseBtn.ZIndex = 17
local rebuildShop: () -> ()
local closeShopSubOverlays: () -> ()
local isLocalPlayerInLobby: () -> boolean
local initiateRobuxPurchase: (productKey: string) -> ()

do
local shopHeaderWell = makeRecessedSlot(shopModal, "HeaderWell", UDim2.new(0, 392, 0, 34), UDim2.new(0, 14, 0, 12))
shopHeaderWell.ZIndex = 17
local shopIcon = drawPixelSprite(shopHeaderWell, "ChestHdrIcon", "CHEST", UDim2.new(0, 18, 0, 18), UDim2.new(0, 10, 0.5, -9))
shopIcon.ZIndex = 18
for _, px in ipairs(shopIcon:GetChildren()) do
	if px:IsA("GuiObject") then px.ZIndex = 19 end
end
local shopHdr = pixelLabel(shopHeaderWell, "Title", UDim2.new(1, -38, 1, -6), UDim2.new(0, 34, 0, 3), "SHOP, CASES & DONATE", MC.Gold, 15, Enum.TextXAlignment.Left)
shopHdr.ZIndex = 18

local shopCoinsWell = makeRecessedSlot(shopModal, "ShopCoinsWell", UDim2.new(0, 180, 0, 34), UDim2.new(1, -234, 0, 12))
shopCoinsWell.ZIndex = 17
local shopCoinSprite = drawPixelSprite(shopCoinsWell, "ShopCoinIcon", "COIN", UDim2.new(0, 16, 0, 16), UDim2.new(0, 9, 0.5, -8))
shopCoinSprite.ZIndex = 18
for _, px in ipairs(shopCoinSprite:GetChildren()) do
	if px:IsA("GuiObject") then px.ZIndex = 19 end
end
local shopCoinsLbl = pixelLabel(shopCoinsWell, "CoinsText", UDim2.new(1, -32, 1, -6), UDim2.new(0, 29, 0, 3), "120 COINS", MC.Gold, 13, Enum.TextXAlignment.Left)
shopCoinsLbl.ZIndex = 18

-- Category Tabs Bar
local activeShopTab = "DONATE" -- "DONATE" | "CASES" | "ROBUX" | "LOCKER"
local shopTabRow = Instance.new("Frame")
shopTabRow.Name = "ShopTabRow"
shopTabRow.Size = UDim2.new(1, -28, 0, 34)
shopTabRow.Position = UDim2.new(0, 14, 0, 52)
shopTabRow.BackgroundTransparency = 1
shopTabRow.ZIndex = 17
shopTabRow.Parent = shopModal

local shopTabLayout = Instance.new("UIListLayout")
shopTabLayout.FillDirection = Enum.FillDirection.Horizontal
shopTabLayout.SortOrder = Enum.SortOrder.LayoutOrder
shopTabLayout.Padding = UDim.new(0, 6)
shopTabLayout.Parent = shopTabRow

local SHOP_TABS = {
	{Id = "DONATE", Label = "100% ROLES",   Theme = "REDSTONE", Sprite = "CROWN"},
	{Id = "CASES",  Label = "CASES",        Theme = "GOLD",     Sprite = "CHEST"},
	{Id = "ROBUX",  Label = "ROBUX ITEMS",  Theme = "EMERALD",  Sprite = "EMERALD"},
	{Id = "LOCKER", Label = "COINS & GEAR", Theme = "DIAMOND",  Sprite = "COIN"},
}
local shopTabBtns: {[string]: {Btn: TextButton, Lbl: TextLabel, Stroke: UIStroke, SetTheme: (string, Color3?) -> (), ActiveTheme: string}} = {}

for idx, td in ipairs(SHOP_TABS) do
	local tBtn, tLbl, tSt, setTTheme = makeMcButton(shopTabRow, "Tab_" .. td.Id, UDim2.new(0, 152, 0, 34), UDim2.new(), td.Label, "DARK", 12)
	tBtn.LayoutOrder = idx
	tBtn.ZIndex = 18
	tLbl.ZIndex = 20
	tLbl.Size = UDim2.new(1, -30, 1, -8)
	tLbl.Position = UDim2.new(0, 25, 0, 3)
	local sp = drawPixelSprite(tBtn, "TabSprite", td.Sprite, UDim2.new(0, 15, 0, 15), UDim2.new(0, 7, 0.5, -7))
	sp.ZIndex = 20
	for _, px in ipairs(sp:GetChildren()) do
		if px:IsA("GuiObject") then px.ZIndex = 21 end
	end
	shopTabBtns[td.Id] = {Btn = tBtn, Lbl = tLbl, Stroke = tSt, SetTheme = setTTheme, ActiveTheme = td.Theme}
	tBtn.Activated:Connect(function()
		if activeShopTab ~= td.Id then
			activeShopTab = td.Id
			AudioHelper.Play2D("UiClick", 0.55)
			rebuildShop()
		end
	end)
end

local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Name = "ShopScroll"
shopScroll.Size = UDim2.new(1, -28, 1, -106)
shopScroll.Position = UDim2.new(0, 14, 0, 94)
shopScroll.BackgroundTransparency = 1
shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopScroll.ScrollBarThickness = 6
shopScroll.BorderSizePixel = 0
shopScroll.ZIndex = 17
shopScroll.Parent = shopModal

local shopListLayout = Instance.new("UIListLayout")
shopListLayout.FillDirection = Enum.FillDirection.Vertical
shopListLayout.SortOrder = Enum.SortOrder.LayoutOrder
shopListLayout.Padding = UDim.new(0, 10)
shopListLayout.Parent = shopScroll

-- ============================================================
-- ROBUX CHECKOUT HELPER + STUDIO ROBUX TEST DIALOG
-- ============================================================
local studioCheckoutOverlay = makeTooltipBox(gui, "StudioRobuxCheckoutModal", UDim2.new(0, 424, 0, 214), UDim2.new(0.5, 0, 0.5, 0), MC.Emerald)
studioCheckoutOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
studioCheckoutOverlay.Active = true
studioCheckoutOverlay.Visible = false
studioCheckoutOverlay.ZIndex = 34
local studioCheckoutScale = ensureScale(studioCheckoutOverlay)

local scTitle = pixelLabel(studioCheckoutOverlay, "Title", UDim2.new(1, -24, 0, 24), UDim2.new(0, 12, 0, 14), "ROBLOX STUDIO TEST PURCHASE", MC.Emerald, 14)
scTitle.ZIndex = 36
local scItemName = pixelLabel(studioCheckoutOverlay, "ItemName", UDim2.new(1, -24, 0, 28), UDim2.new(0, 12, 0, 46), "ITEM NAME", MC.Gold, 16)
scItemName.ZIndex = 36
local scPriceLbl = pixelLabel(studioCheckoutOverlay, "Price", UDim2.new(1, -24, 0, 22), UDim2.new(0, 12, 0, 80), "PRICE: R$ 49", MC.White, 14)
scPriceLbl.ZIndex = 36
local scNoteLbl = pixelLabel(studioCheckoutOverlay, "Note", UDim2.new(1, -28, 0, 32), UDim2.new(0, 14, 0, 110),
	"Studio Dev Test (0 R$ charged).\nLive servers prompt real Roblox MarketplaceService.", MC.Muted, 11, Enum.TextXAlignment.Center, true)
scNoteLbl.ZIndex = 36

local pendingStudioProductKey: string? = nil
local scConfirmBtn, scConfirmLbl = makeMcButton(studioCheckoutOverlay, "ConfirmStudioBuy", UDim2.new(0, 206, 0, 36), UDim2.new(0, 16, 1, -50), "BUY R$ (TEST)", "EMERALD", 13)
scConfirmBtn.ZIndex = 36
scConfirmLbl.ZIndex = 38
local scCancelBtn, scCancelLbl = makeMcButton(studioCheckoutOverlay, "CancelStudioBuy", UDim2.new(0, 174, 0, 36), UDim2.new(1, -190, 1, -50), "CANCEL", "REDSTONE", 13)
scCancelBtn.ZIndex = 36
scCancelLbl.ZIndex = 38

scConfirmBtn.Activated:Connect(function()
	local key = pendingStudioProductKey
	pendingStudioProductKey = nil
	studioCheckoutOverlay.Visible = false
	if key then
		AudioHelper.Play2D("UiClick", 0.6)
		ShopActionRequest:FireServer("STUDIO_TEST_ROBUX", key)
	end
end)
scCancelBtn.Activated:Connect(function()
	pendingStudioProductKey = nil
	studioCheckoutOverlay.Visible = false
	AudioHelper.Play2D("UiClick", 0.5)
end)

isLocalPlayerInLobby = function(): boolean
	local sm = (currentState and currentState.serverMode) or "HUB"
	if sm ~= "HUB" then
		return false
	end
	local ph = (currentState and currentState.phase) or "INTERMISSION"
	local rl = (currentState and currentState.role) or "LOBBY"
	return (ph == "INTERMISSION" or ph == "ROUND_END" or rl == "LOBBY" or rl == "SPECTATOR")
end

initiateRobuxPurchase = function(productKey: string)
	local prod = GameConfig.ROBUX_PRODUCTS and GameConfig.ROBUX_PRODUCTS[productKey]
	if not prod then return end

	if prod.Kind == "ROLE" and not isLocalPlayerInLobby() then
		showAlert("100% ROLE PASSES CAN ONLY BE BOUGHT IN LOBBY!", MC.Admin)
		AudioHelper.Play2D("MetalClang", 0.55)
		return
	end

	if prod.Kind == "CASE" and currentProfile.PaidRandomRestricted == true then
		showAlert("ROBUX CRATES RESTRICTED IN YOUR REGION — USE COINS!", MC.Admin)
		AudioHelper.Play2D("MetalClang", 0.55)
		return
	end

	if prod.ProductId and prod.ProductId > 0 then
		AudioHelper.Play2D("UiClick", 0.55)
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(localPlayer, prod.ProductId)
		end)
		if not ok then
			ShopActionRequest:FireServer("PROMPT_ROBUX", productKey)
		end
	else
		-- Strictly real Robux flow (no fake test checkout; use DEV panel to unlock/test items for free!)
		AudioHelper.Play2D("UiClick", 0.55)
		ShopActionRequest:FireServer("PROMPT_ROBUX", productKey)
	end
end

-- ============================================================
-- CASE ODDS & DETAILS DISCLOSURE MODAL (100% PolicyService Compliant!)
-- ============================================================
local caseOddsModal = makeTooltipBox(gui, "CaseOddsModal", UDim2.new(0, 504, 0, 382), UDim2.new(0.5, 0, 0.5, 0), MC.Gold)
caseOddsModal.AnchorPoint = Vector2.new(0.5, 0.5)
caseOddsModal.Active = true
caseOddsModal.Visible = false
caseOddsModal.ZIndex = 30
local caseOddsScale = ensureScale(caseOddsModal)

local oddsTitleLbl = pixelLabel(caseOddsModal, "OddsTitle", UDim2.new(1, -64, 0, 26), UDim2.new(0, 16, 0, 12), "CASE ODDS & DETAILS", MC.Gold, 15, Enum.TextXAlignment.Left)
oddsTitleLbl.ZIndex = 32
local oddsSubLbl = pixelLabel(caseOddsModal, "OddsSub", UDim2.new(1, -32, 0, 18), UDim2.new(0, 16, 0, 40),
	"Unowned items prioritized (0 duplicates until full set!)  |  Total = 100.0%", MC.HoverYel, 11, Enum.TextXAlignment.Left, true)
oddsSubLbl.ZIndex = 32

local oddsCloseBtn, oddsCloseLbl = makeMcButton(caseOddsModal, "CloseOddsBtn", UDim2.new(0, 32, 0, 30), UDim2.new(1, -44, 0, 10), "X", "REDSTONE", 14)
oddsCloseBtn.ZIndex = 32
oddsCloseLbl.ZIndex = 34
oddsCloseBtn.Activated:Connect(function()
	caseOddsModal.Visible = false
	AudioHelper.Play2D("UiClick", 0.5)
end)

local oddsListFrame = Instance.new("ScrollingFrame")
oddsListFrame.Size = UDim2.new(1, -28, 1, -114)
oddsListFrame.Position = UDim2.new(0, 14, 0, 64)
oddsListFrame.BackgroundTransparency = 1
oddsListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
oddsListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
oddsListFrame.ScrollBarThickness = 5
oddsListFrame.BorderSizePixel = 0
oddsListFrame.ZIndex = 32
oddsListFrame.Parent = caseOddsModal

local oddsRowsLayout = Instance.new("UIListLayout")
oddsRowsLayout.FillDirection = Enum.FillDirection.Vertical
oddsRowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
oddsRowsLayout.Padding = UDim.new(0, 6)
oddsRowsLayout.Parent = oddsListFrame

local oddsFooterNote = pixelLabel(caseOddsModal, "OddsFooter", UDim2.new(1, -28, 0, 32), UDim2.new(0, 14, 1, -40),
	"Probabilities sum to 100.0% and update dynamically as you collect items.", MC.Muted, 11, Enum.TextXAlignment.Center, true)
oddsFooterNote.ZIndex = 32

local CATEGORY_SPRITES: {[string]: string} = {
	PickaxeSkin = "PICKAXE",
	Hat         = "CROWN",
	Hammer      = "PICKAXE",
	Trail       = "EMERALD",
}

local CATEGORY_LABELS: {[string]: string} = {
	PickaxeSkin = "PICKAXE",
	Hat         = "HAT",
	Hammer      = "HAMMER",
	Trail       = "AURA",
}

local function openCaseOddsModal(caseId: string)
	local caseDef = GameConfig.GetCosmeticCase(caseId)
	if not caseDef then return end
	for _, c in ipairs(oddsListFrame:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end

	oddsTitleLbl.Text = string.upper(caseDef.Name) .. " — ODDS & DETAILS"
	oddsTitleLbl.TextColor3 = caseDef.Color

	local odds, allOwned = GameConfig.ComputeCaseOdds(caseId, currentProfile.Owned)
	if allOwned then
		oddsSubLbl.Text = string.format("ALL %d ITEMS OWNED! Duplicate rolls award +%d Bonus Coins.", #odds, caseDef.DuplicateCoins or 350)
	else
		oddsSubLbl.Text = "Smart Protection: Rolls ONLY unowned items! Live odds sum to 100.0%:"
	end

	for i, entry in ipairs(odds) do
		local item = GameConfig.GetShopItem(entry.ItemId)
		local rar = (item and item.Rarity) or "COMMON"
		local rarCol = (GameConfig.RARITY_COLORS and GameConfig.RARITY_COLORS[rar]) or MC.White

		local row, rowSt = makeRecessedSlot(oddsListFrame, "OddRow_" .. i, UDim2.new(1, -6, 0, 38), UDim2.new())
		row.LayoutOrder = i
		row.ZIndex = 33
		rowSt.Color = entry.Owned and MC.Emerald or rarCol

		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(0, 5, 1, -8)
		bar.Position = UDim2.new(0, 5, 0, 4)
		bar.BackgroundColor3 = rarCol
		bar.BorderSizePixel = 0
		bar.ZIndex = 34
		bar.Parent = row

		local nm = pixelLabel(row, "ItemName", UDim2.new(0.54, -18, 0, 18), UDim2.new(0, 16, 0, 3),
			item and string.upper(item.Name) or entry.ItemId, rarCol, 12, Enum.TextXAlignment.Left)
		nm.ZIndex = 34

		local metaTxt = string.format("[%s %s]%s", rar, (item and (CATEGORY_LABELS[item.Category] or string.upper(item.Category))) or "ITEM", entry.Owned and " - OWNED" or "")
		local sub = pixelLabel(row, "Meta", UDim2.new(0.62, -18, 0, 14), UDim2.new(0, 16, 0, 21),
			metaTxt, entry.Owned and MC.Emerald or MC.Muted, 10, Enum.TextXAlignment.Left, true)
		sub.ZIndex = 34

		local pctTxt = (entry.ActiveWeight <= 0)
			and string.format("OWNED (Base %d%%)", entry.BaseWeight)
			or string.format("%.2f%%", entry.Percent)
		local pctLbl = pixelLabel(row, "Pct", UDim2.new(0.38, -12, 1, -8), UDim2.new(0.62, 0, 0, 4),
			pctTxt, (entry.ActiveWeight > 0) and MC.HoverYel or MC.Muted, 13, Enum.TextXAlignment.Right)
		pctLbl.ZIndex = 34
	end

	caseOddsModal.Visible = true
	caseOddsScale.Scale = 0.90
	TweenService:Create(caseOddsScale, TWEEN_SPRING, {Scale = 1}):Play()
end

-- ============================================================
-- ANIMATED MINECRAFT CASE ROULETTE / SPIN REVEAL MODAL!
-- ============================================================
local caseSpinModal, caseSpinRim = makeTooltipBox(gui, "CaseSpinModal", UDim2.new(0, 576, 0, 304), UDim2.new(0.5, 0, 0.5, 0), MC.Gold)
caseSpinModal.AnchorPoint = Vector2.new(0.5, 0.5)
caseSpinModal.Active = true
caseSpinModal.Visible = false
caseSpinModal.ZIndex = 32
local caseSpinScale = ensureScale(caseSpinModal)

local spinHeaderLbl = pixelLabel(caseSpinModal, "SpinHeader", UDim2.new(1, -28, 0, 26), UDim2.new(0, 14, 0, 12), "OPENING CASE...", MC.Gold, 16)
spinHeaderLbl.ZIndex = 34

local spinViewport = makeRecessedSlot(caseSpinModal, "SpinViewport", UDim2.new(1, -32, 0, 128), UDim2.new(0, 16, 0, 46))
spinViewport.ClipsDescendants = true
spinViewport.ZIndex = 34

local spinTrack = Instance.new("Frame")
spinTrack.Name = "SpinTrack"
spinTrack.Size = UDim2.new(0, 3400, 1, -12)
spinTrack.Position = UDim2.new(0, 0, 0, 6)
spinTrack.BackgroundTransparency = 1
spinTrack.ZIndex = 35
spinTrack.Parent = spinViewport

-- Center Golden Selector Needle
local spinNeedle = Instance.new("Frame")
spinNeedle.Name = "SelectorNeedle"
spinNeedle.Size = UDim2.new(0, 4, 1, 0)
spinNeedle.Position = UDim2.new(0.5, -2, 0, 0)
spinNeedle.BackgroundColor3 = MC.Gold
spinNeedle.BorderSizePixel = 0
spinNeedle.ZIndex = 39
spinNeedle.Parent = spinViewport
miterStroke(spinNeedle, MC.Black, 1.5, 0)

local spinResultLbl = pixelLabel(caseSpinModal, "SpinResult", UDim2.new(1, -28, 0, 26), UDim2.new(0, 14, 0, 184), "ROLLING...", MC.HoverYel, 15)
spinResultLbl.ZIndex = 34
local spinSubResultLbl = pixelLabel(caseSpinModal, "SpinSubResult", UDim2.new(1, -28, 0, 18), UDim2.new(0, 14, 0, 212), "", MC.Muted, 12, Enum.TextXAlignment.Center, true)
spinSubResultLbl.ZIndex = 34

local lastWonCosmeticId: string? = nil
local isSpinningCase = false

local spinEquipBtn, spinEquipLbl = makeMcButton(caseSpinModal, "SpinEquipBtn", UDim2.new(0, 196, 0, 36), UDim2.new(0.5, -204, 1, -48), "EQUIP NOW!", "EMERALD", 13)
spinEquipBtn.ZIndex = 35
spinEquipLbl.ZIndex = 37
local spinDoneBtn, spinDoneLbl = makeMcButton(caseSpinModal, "SpinDoneBtn", UDim2.new(0, 196, 0, 36), UDim2.new(0.5, 8, 1, -48), "AWESOME!", "GOLD", 13)
spinDoneBtn.ZIndex = 35
spinDoneLbl.ZIndex = 37

spinEquipBtn.Activated:Connect(function()
	if isSpinningCase then return end
	if lastWonCosmeticId then
		ShopActionRequest:FireServer("EQUIP", lastWonCosmeticId)
		AudioHelper.Play2D("UiClick", 0.6)
	end
	caseSpinModal.Visible = false
end)
spinDoneBtn.Activated:Connect(function()
	if isSpinningCase then return end
	caseSpinModal.Visible = false
	AudioHelper.Play2D("UiClick", 0.55)
end)

local function playCaseSpinAnimation(payload)
	local caseDef = GameConfig.GetCosmeticCase(tostring(payload.caseId or ""))
	local reel = payload.reel or {}
	local winIndex = tonumber(payload.winIndex) or 24
	local wonItemId = tostring(payload.wonItemId or "")
	local wonItem = GameConfig.GetShopItem(wonItemId)
	if not wonItem or #reel == 0 then return end

	isSpinningCase = true
	lastWonCosmeticId = wonItemId
	caseOddsModal.Visible = false
	spinEquipBtn.Visible = false
	spinDoneBtn.Visible = false

	for _, c in ipairs(spinTrack:GetChildren()) do
		c:Destroy()
	end

	local CARD_W = 112
	local CARD_GAP = 8
	local STEP = CARD_W + CARD_GAP

	for idx, itemId in ipairs(reel) do
		local it = GameConfig.GetShopItem(itemId)
		local rar = (it and it.Rarity) or "COMMON"
		local rarCol = (GameConfig.RARITY_COLORS and GameConfig.RARITY_COLORS[rar]) or MC.White

		local tile, tileSt = makeRecessedSlot(spinTrack, "Reel_" .. idx, UDim2.new(0, CARD_W, 1, -4), UDim2.new(0, (idx - 1) * STEP, 0, 2))
		tile.ZIndex = 36
		tileSt.Color = rarCol
		tileSt.Thickness = 2

		local topAccent = Instance.new("Frame")
		topAccent.Size = UDim2.new(1, -10, 0, 5)
		topAccent.Position = UDim2.new(0, 5, 0, 5)
		topAccent.BackgroundColor3 = rarCol
		topAccent.BorderSizePixel = 0
		topAccent.ZIndex = 37
		topAccent.Parent = tile

		local spKind = CATEGORY_SPRITES[(it and it.Category) or "Trail"] or "EMERALD"
		local sp = drawPixelSprite(tile, "Icon", spKind, UDim2.new(0, 26, 0, 26), UDim2.new(0.5, -13, 0, 18), it and it.Color)
		sp.ZIndex = 37
		for _, px in ipairs(sp:GetChildren()) do
			if px:IsA("GuiObject") then px.ZIndex = 38 end
		end

		local nm = pixelLabel(tile, "Name", UDim2.new(1, -10, 0, 32), UDim2.new(0, 5, 0, 50),
			it and string.upper(it.Name) or itemId, it and it.Color or MC.White, 11)
		nm.ZIndex = 37

		local catLbl = pixelLabel(tile, "Cat", UDim2.new(1, -10, 0, 14), UDim2.new(0, 5, 1, -20),
			rar .. " " .. string.upper((it and it.Category) or ""), rarCol, 9, Enum.TextXAlignment.Center, true)
		catLbl.ZIndex = 37
	end

	local caseCol = (caseDef and caseDef.Color) or MC.Gold
	caseSpinRim.Color = caseCol
	spinHeaderLbl.Text = "OPENING " .. string.upper((caseDef and caseDef.Name) or "MYSTERY CASE") .. "..."
	spinHeaderLbl.TextColor3 = caseCol
	spinResultLbl.Text = "SPINNING..."
	spinResultLbl.TextColor3 = MC.HoverYel
	spinSubResultLbl.Text = "Good luck!"

	caseSpinModal.Visible = true
	caseSpinScale.Scale = 0.90
	TweenService:Create(caseSpinScale, TWEEN_SPRING, {Scale = 1}):Play()

	task.spawn(function()
		task.wait(0.04)
		local vpWidth = math.max(480, spinViewport.AbsoluteSize.X)
		local jitter = math.random(-26, 26)
		local targetCenter = (winIndex - 1) * STEP + (CARD_W * 0.5) + jitter
		local startX = 24
		local finalX = (vpWidth * 0.5) - targetCenter

		local duration = 3.05
		local t0 = os.clock()
		local lastTickSlot = -1

		while true do
			local elapsed = os.clock() - t0
			local alpha = math.clamp(elapsed / duration, 0, 1)
			local inv = 1 - alpha
			local eased = 1 - (inv * inv * inv * inv * inv)
			local curX = startX + (finalX - startX) * eased
			spinTrack.Position = UDim2.new(0, math.floor(curX + 0.5), 0, 6)

			local centerOffset = (vpWidth * 0.5) - curX
			local curSlot = math.floor(centerOffset / STEP)
			if curSlot ~= lastTickSlot then
				lastTickSlot = curSlot
				AudioHelper.Play2D("UiClick", 0.48)
			end

			if alpha >= 1 or not caseSpinModal.Visible then
				break
			end
			RunService.RenderStepped:Wait()
		end

		isSpinningCase = false
		local wonRar = wonItem.Rarity or "RARE"
		local wonRarCol = (GameConfig.RARITY_COLORS and GameConfig.RARITY_COLORS[wonRar]) or wonItem.Color
		caseSpinRim.Color = wonRarCol
		AudioHelper.Play2D("RareBell", 0.85)
		pulsePop(caseSpinModal, 1.05, 0.22)

		spinHeaderLbl.Text = wonRar .. " DROP UNLOCKED!"
		spinHeaderLbl.TextColor3 = wonRarCol
		spinResultLbl.Text = string.upper(wonItem.Name) .. "  [" .. (CATEGORY_LABELS[wonItem.Category] or string.upper(wonItem.Category)) .. "]"
		spinResultLbl.TextColor3 = wonItem.Color

		if payload.isDuplicate and (tonumber(payload.bonusCoins) or 0) > 0 then
			spinSubResultLbl.Text = string.format("Set complete! Duplicate converted -> +%d BONUS COINS!", tonumber(payload.bonusCoins) or 0)
			spinSubResultLbl.TextColor3 = MC.Gold
		else
			spinSubResultLbl.Text = wonItem.Desc or "Saved permanently to your Locker!"
			spinSubResultLbl.TextColor3 = MC.Emerald
		end

		spinEquipBtn.Visible = true
		spinDoneBtn.Visible = true
		if shopModal.Visible then
			rebuildShop()
		end
	end)
end

CaseRollResult.OnClientEvent:Connect(playCaseSpinAnimation)

-- ============================================================
-- REBUILD TABBED LOBBY SHOP CONTENT
-- ============================================================
local function buildCosmeticCard(parent: Instance, item: any, layoutOrd: number)
	local rar = item.Rarity or "COMMON"
	local rarCol = (GameConfig.RARITY_COLORS and GameConfig.RARITY_COLORS[rar]) or item.Color
	local owned = (currentProfile.Owned and currentProfile.Owned[item.Id] == true) or (item.Source == "FREE")
	local equipped = (currentProfile.EquippedTrail == item.Id)
		or (currentProfile.EquippedHammer == item.Id)
		or (currentProfile.EquippedHat == item.Id)
		or (currentProfile.EquippedPickaxeSkin == item.Id)

	local card, cardSt = makeRecessedSlot(parent, "Card_" .. item.Id, UDim2.new(), UDim2.new())
	card.LayoutOrder = layoutOrd
	card.ZIndex = 18
	if equipped then
		cardSt.Color = MC.Emerald
		cardSt.Thickness = 2.5
	elseif owned then
		cardSt.Color = rarCol
	end

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.new(1, -14, 0, 5)
	swatch.Position = UDim2.new(0, 7, 0, 6)
	swatch.BackgroundColor3 = item.Color
	swatch.BorderSizePixel = 0
	swatch.ZIndex = 19
	swatch.Parent = card

	local spKind = CATEGORY_SPRITES[item.Category] or "EMERALD"
	local icon = drawPixelSprite(card, "CatIcon", spKind, UDim2.new(0, 16, 0, 16), UDim2.new(0, 8, 0, 16), item.Color)
	icon.ZIndex = 19
	for _, px in ipairs(icon:GetChildren()) do
		if px:IsA("GuiObject") then px.ZIndex = 20 end
	end

	local rarBadge = pixelLabel(card, "Rarity", UDim2.new(1, -32, 0, 14), UDim2.new(0, 26, 0, 17),
		rar .. " " .. (CATEGORY_LABELS[item.Category] or string.upper(item.Category)), rarCol, 10, Enum.TextXAlignment.Left, true)
	rarBadge.ZIndex = 19

	local title = pixelLabel(card, "ItemName", UDim2.new(1, -14, 0, 22), UDim2.new(0, 7, 0, 35),
		string.upper(item.Name), item.Color, 12)
	title.ZIndex = 19

	local desc = pixelLabel(card, "ItemDesc", UDim2.new(1, -14, 0, 26), UDim2.new(0, 7, 0, 58),
		item.Desc or "", MC.Muted, 10, Enum.TextXAlignment.Center, true)
	desc.ZIndex = 19

	local btnText = "EQUIP"
	local btnTheme = "DIAMOND"
	if equipped then
		btnText = (item.Category == "Hammer") and "EQUIPPED" or "UNEQUIP"
		btnTheme = "EMERALD"
	elseif owned then
		btnText = "EQUIP"
		btnTheme = "DIAMOND"
	elseif item.Source == "ROBUX" then
		btnText = "R$ " .. tostring(item.RobuxPrice or 79)
		btnTheme = "EMERALD"
	elseif item.Source == "CASE" then
		btnText = string.upper(item.CaseName or "IN CASE")
		btnTheme = "AMETHYST"
	else
		local canAfford = (currentProfile.Coins or 0) >= (item.Price or 0)
		btnText = formatNumber(item.Price or 0) .. " COINS"
		btnTheme = canAfford and "GOLD" or "LOCKED"
	end

	local actionBtn, actionLbl = makeMcButton(card, "BuyEquip_" .. item.Id, UDim2.new(1, -14, 0, 30), UDim2.new(0, 7, 1, -37), btnText, btnTheme, 11)
	actionBtn.ZIndex = 19
	actionLbl.ZIndex = 21
	actionBtn.Activated:Connect(function()
		if owned then
			ShopActionRequest:FireServer("EQUIP", item.Id)
		elseif item.Source == "ROBUX" and item.ProductKey then
			initiateRobuxPurchase(item.ProductKey)
		elseif item.Source == "CASE" then
			activeShopTab = "CASES"
			AudioHelper.Play2D("UiClick", 0.55)
			rebuildShop()
		elseif item.Source == "COINS" then
			ShopActionRequest:FireServer("BUY", item.Id)
		end
	end)
end

rebuildShop = function()
	shopCoinsLbl.Text = formatNumber(currentProfile.Coins or 0) .. " COINS"

	for id, ref in pairs(shopTabBtns) do
		local sel = (id == activeShopTab)
		ref.SetTheme(sel and ref.ActiveTheme or "DARK", sel and MC.HoverYel or MC.Muted)
		ref.Stroke.Color = sel and MC.White or MC.Black
	end

	for _, c in ipairs(shopScroll:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end

	if activeShopTab == "DONATE" then
		local hdr = pixelLabel(shopScroll, "SecRoles", UDim2.new(1, -8, 0, 20), UDim2.new(),
			"100% GUARANTEED NEXT-ROUND ROLE PASSES (SAVED UNTIL USED!)", MC.Gold, 13, Enum.TextXAlignment.Left)
		hdr.LayoutOrder = 1
		hdr.ZIndex = 18

		local roleRow = Instance.new("Frame")
		roleRow.LayoutOrder = 2
		roleRow.Size = UDim2.new(1, -8, 0, 178)
		roleRow.BackgroundTransparency = 1
		roleRow.ZIndex = 18
		roleRow.Parent = shopScroll

		local rGrid = Instance.new("UIGridLayout")
		rGrid.CellSize = UDim2.new(0, 304, 0, 176)
		rGrid.CellPadding = UDim2.new(0, 10, 0, 10)
		rGrid.SortOrder = Enum.SortOrder.LayoutOrder
		rGrid.Parent = roleRow

		for idx, rp in ipairs(GameConfig.ROLE_PASSES or {}) do
			local tokens = (currentProfile.RoleTokens and currentProfile.RoleTokens[rp.Role]) or 0
			local isArmed = (currentProfile.ActiveGuaranteedRole == rp.Role) and (tokens > 0)

			local rCard, rSt = makeRecessedSlot(roleRow, "RolePass_" .. rp.Role, UDim2.new(), UDim2.new())
			rCard.LayoutOrder = idx
			rCard.ZIndex = 18
			rSt.Color = isArmed and MC.Gold or rp.Color
			rSt.Thickness = isArmed and 3 or 2

			local topBar = Instance.new("Frame")
			topBar.Size = UDim2.new(1, -14, 0, 6)
			topBar.Position = UDim2.new(0, 7, 0, 6)
			topBar.BackgroundColor3 = rp.Color
			topBar.BorderSizePixel = 0
			topBar.ZIndex = 19
			topBar.Parent = rCard

			local sp = drawPixelSprite(rCard, "RoleIcon", rp.Sprite, UDim2.new(0, 24, 0, 24), UDim2.new(0, 12, 0, 20))
			sp.ZIndex = 19
			for _, px in ipairs(sp:GetChildren()) do
				if px:IsA("GuiObject") then px.ZIndex = 20 end
			end

			local nm = pixelLabel(rCard, "PassName", UDim2.new(1, -48, 0, 24), UDim2.new(0, 42, 0, 20),
				string.upper(rp.Name), rp.Color, 15, Enum.TextXAlignment.Left)
			nm.ZIndex = 19

			local tokBadge = pixelLabel(rCard, "TokenCount", UDim2.new(1, -20, 0, 18), UDim2.new(0, 12, 0, 50),
				(tokens > 0)
					and (isArmed and string.format("OWNED: %dx  [ARMED FOR NEXT MATCH!]", tokens) or string.format("OWNED: %dx  [ON HOLD]", tokens))
					or "OWNED: 0x  (INSTANT ACTIVATION)",
				isArmed and MC.XpGreen or MC.HoverYel, 11, Enum.TextXAlignment.Left, true)
			tokBadge.ZIndex = 19

			local desc = pixelLabel(rCard, "Desc", UDim2.new(1, -20, 0, 36), UDim2.new(0, 10, 0, 72),
				rp.Desc, MC.White, 11, Enum.TextXAlignment.Left, true)
			desc.ZIndex = 19

			local canBuyRoleNow = isLocalPlayerInLobby()
			if tokens > 0 then
				local armTxt = isArmed and "ARMED (TAP TO HOLD)" or "ARM FOR NEXT ROUND"
				local armTheme = isArmed and "GOLD" or "STONE"
				local armBtn, armLbl = makeMcButton(rCard, "ArmRole_" .. rp.Role, UDim2.new(0, 154, 0, 34), UDim2.new(0, 10, 1, -44), armTxt, armTheme, 10)
				armBtn.ZIndex = 19
				armLbl.ZIndex = 21
				armBtn.Activated:Connect(function()
					ShopActionRequest:FireServer("TOGGLE_ROLE_PASS", rp.Role)
				end)

				local buyMoreTxt = canBuyRoleNow and ("+1  R$ " .. tostring(rp.RobuxPrice)) or "LOBBY ONLY"
				local buyMoreTheme = canBuyRoleNow and "EMERALD" or "DARK"
				local buyMoreBtn, buyMoreLbl = makeMcButton(rCard, "BuyRole_" .. rp.Role, UDim2.new(0, 122, 0, 34), UDim2.new(1, -132, 1, -44), buyMoreTxt, buyMoreTheme, 12)
				buyMoreBtn.ZIndex = 19
				buyMoreLbl.ZIndex = 21
				buyMoreBtn.Activated:Connect(function()
					initiateRobuxPurchase(rp.ProductKey)
				end)
			else
				local buyTxt = canBuyRoleNow
					and ("BUY 100% " .. rp.Role .. "  —  R$ " .. tostring(rp.RobuxPrice))
					or "LOBBY ONLY"
				local buyTheme = canBuyRoleNow and ((rp.Role == "ADMIN") and "REDSTONE" or "AMETHYST") or "DARK"
				local buyBtn, buyLbl = makeMcButton(rCard, "BuyRole_" .. rp.Role, UDim2.new(1, -20, 0, 36), UDim2.new(0, 10, 1, -46), buyTxt, buyTheme, 13)
				buyBtn.ZIndex = 19
				buyLbl.ZIndex = 21
				buyBtn.Activated:Connect(function()
					initiateRobuxPurchase(rp.ProductKey)
				end)
			end
		end

		-- Quick Cross-Links Banner inside Donate Tab so Cases & Direct Robux Items are 1 click away!
		local promoHdr = pixelLabel(shopScroll, "SecQuickLinks", UDim2.new(1, -8, 0, 20), UDim2.new(),
			"MYSTERY COSMETIC CASES & EXCLUSIVE ROBUX GEAR", MC.Emerald, 13, Enum.TextXAlignment.Left)
		promoHdr.LayoutOrder = 3
		promoHdr.ZIndex = 18

		local promoBox = makeRecessedSlot(shopScroll, "PromoLinksRow", UDim2.new(1, -8, 0, 134), UDim2.new())
		promoBox.LayoutOrder = 4
		promoBox.ZIndex = 18

		local pDesc = pixelLabel(promoBox, "PromoDesc", UDim2.new(1, -24, 0, 52), UDim2.new(0, 12, 0, 12),
			"Open themed Hacker & Supreme Tribunal Cases for custom 3D Hats, Glowing Auras & Ban Hammers — or unlock Mythic Robux cosmetics directly!",
			MC.White, 12, Enum.TextXAlignment.Center, true)
		pDesc.ZIndex = 19

		local goCasesBtn, goCasesLbl = makeMcButton(promoBox, "GotoCasesBtn", UDim2.new(0, 286, 0, 42), UDim2.new(0, 14, 1, -54), "OPEN COSMETIC CASES >>", "GOLD", 13)
		goCasesBtn.ZIndex = 19
		goCasesLbl.ZIndex = 21
		goCasesBtn.Activated:Connect(function()
			activeShopTab = "CASES"
			AudioHelper.Play2D("UiClick", 0.55)
			rebuildShop()
		end)

		local goRobuxBtn, goRobuxLbl = makeMcButton(promoBox, "GotoRobuxBtn", UDim2.new(0, 286, 0, 42), UDim2.new(1, -300, 1, -54), "DIRECT ROBUX ITEMS >>", "EMERALD", 13)
		goRobuxBtn.ZIndex = 19
		goRobuxLbl.ZIndex = 21
		goRobuxBtn.Activated:Connect(function()
			activeShopTab = "ROBUX"
			AudioHelper.Play2D("UiClick", 0.55)
			rebuildShop()
		end)

	elseif activeShopTab == "CASES" then
		local hdr = pixelLabel(shopScroll, "SecCases", UDim2.new(1, -8, 0, 20), UDim2.new(),
			"THEMED MYSTERY CASES  (ZERO DUPLICATES UNTIL FULL SET!)", MC.Gold, 13, Enum.TextXAlignment.Left)
		hdr.LayoutOrder = 1
		hdr.ZIndex = 18

		local caseGridHolder = Instance.new("Frame")
		caseGridHolder.LayoutOrder = 2
		caseGridHolder.Size = UDim2.new(1, -8, 0, 232)
		caseGridHolder.BackgroundTransparency = 1
		caseGridHolder.ZIndex = 18
		caseGridHolder.Parent = shopScroll

		local cg = Instance.new("UIGridLayout")
		cg.CellSize = UDim2.new(0, 304, 0, 228)
		cg.CellPadding = UDim2.new(0, 10, 0, 10)
		cg.SortOrder = Enum.SortOrder.LayoutOrder
		cg.Parent = caseGridHolder

		for idx, cDef in ipairs(GameConfig.COSMETIC_CASES or {}) do
			local ownedInCase = 0
			for _, d in ipairs(cDef.Drops) do
				if currentProfile.Owned and currentProfile.Owned[d.ItemId] then
					ownedInCase += 1
				end
			end

			local cCard, cSt = makeRecessedSlot(caseGridHolder, "CaseCard_" .. cDef.Id, UDim2.new(), UDim2.new())
			cCard.LayoutOrder = idx
			cCard.ZIndex = 18
			cSt.Color = cDef.Color
			cSt.Thickness = 2

			local bar = Instance.new("Frame")
			bar.Size = UDim2.new(1, -14, 0, 6)
			bar.Position = UDim2.new(0, 7, 0, 6)
			bar.BackgroundColor3 = cDef.Color
			bar.BorderSizePixel = 0
			bar.ZIndex = 19
			bar.Parent = cCard

			local chestSp = drawPixelSprite(cCard, "ChestIcon", "CHEST", UDim2.new(0, 28, 0, 28), UDim2.new(0, 12, 0, 20))
			chestSp.ZIndex = 19
			for _, px in ipairs(chestSp:GetChildren()) do
				if px:IsA("GuiObject") then px.ZIndex = 20 end
			end

			local cTitle = pixelLabel(cCard, "CaseTitle", UDim2.new(1, -54, 0, 22), UDim2.new(0, 46, 0, 18),
				string.upper(cDef.Name), cDef.Color, 14, Enum.TextXAlignment.Left)
			cTitle.ZIndex = 19

			local progTxt = string.format("COLLECTED: %d / %d ITEMS", ownedInCase, #cDef.Drops)
			local cProg = pixelLabel(cCard, "CaseProg", UDim2.new(1, -54, 0, 15), UDim2.new(0, 46, 0, 40),
				progTxt, (ownedInCase >= #cDef.Drops) and MC.XpGreen or MC.HoverYel, 10, Enum.TextXAlignment.Left, true)
			cProg.ZIndex = 19

			local cDesc = pixelLabel(cCard, "CaseDesc", UDim2.new(1, -20, 0, 42), UDim2.new(0, 10, 0, 62),
				cDef.Desc, MC.White, 11, Enum.TextXAlignment.Left, true)
			cDesc.ZIndex = 19

			-- Accessible "ODDS & DETAILS" button BEFORE purchase (Required by Roblox Paid Random Items policy!)
			local oddsBtn, oddsLbl = makeMcButton(cCard, "OddsBtn_" .. cDef.Id, UDim2.new(1, -20, 0, 28), UDim2.new(0, 10, 0, 112),
				"ODDS & DETAILS (100%)", "STONE", 11)
			oddsBtn.ZIndex = 19
			oddsLbl.ZIndex = 21
			oddsBtn.Activated:Connect(function()
				AudioHelper.Play2D("UiClick", 0.55)
				openCaseOddsModal(cDef.Id)
			end)

			local restricted = (currentProfile.PaidRandomRestricted == true)
			local robuxTxt = restricted and "R$ RESTRICTED" or ("OPEN  R$ " .. tostring(cDef.RobuxPrice))
			local robuxTheme = restricted and "LOCKED" or "EMERALD"
			local buyRobuxBtn, buyRobuxLbl = makeMcButton(cCard, "OpenRobux_" .. cDef.Id, UDim2.new(0, 138, 0, 36), UDim2.new(0, 10, 1, -46),
				robuxTxt, robuxTheme, 11)
			buyRobuxBtn.ZIndex = 19
			buyRobuxLbl.ZIndex = 21
			buyRobuxBtn.Activated:Connect(function()
				initiateRobuxPurchase(cDef.ProductKey)
			end)

			local canCoins = (currentProfile.Coins or 0) >= cDef.CoinPrice
			local buyCoinsBtn, buyCoinsLbl = makeMcButton(cCard, "OpenCoins_" .. cDef.Id, UDim2.new(0, 138, 0, 36), UDim2.new(1, -148, 1, -46),
				formatNumber(cDef.CoinPrice) .. " COINS", canCoins and "GOLD" or "LOCKED", 11)
			buyCoinsBtn.ZIndex = 19
			buyCoinsLbl.ZIndex = 21
			buyCoinsBtn.Activated:Connect(function()
				ShopActionRequest:FireServer("BUY_CASE_COINS", cDef.Id)
			end)
		end

		-- Preview grid of all Case Drops right underneath so players can see & equip what they unboxed!
		local previewHdr = pixelLabel(shopScroll, "SecCaseDrops", UDim2.new(1, -8, 0, 20), UDim2.new(),
			"ALL CASE COSMETICS (TAP UNLOCKED ITEMS TO EQUIP!)", MC.Digger, 12, Enum.TextXAlignment.Left)
		previewHdr.LayoutOrder = 3
		previewHdr.ZIndex = 18

		local dropsGridFrame = Instance.new("Frame")
		dropsGridFrame.LayoutOrder = 4
		dropsGridFrame.Size = UDim2.new(1, -8, 0, 0)
		dropsGridFrame.AutomaticSize = Enum.AutomaticSize.Y
		dropsGridFrame.BackgroundTransparency = 1
		dropsGridFrame.ZIndex = 18
		dropsGridFrame.Parent = shopScroll

		local dgl = Instance.new("UIGridLayout")
		dgl.CellSize = UDim2.new(0, 198, 0, 126)
		dgl.CellPadding = UDim2.new(0, 10, 0, 10)
		dgl.SortOrder = Enum.SortOrder.LayoutOrder
		dgl.Parent = dropsGridFrame

		local dOrd = 0
		for _, item in ipairs(GameConfig.SHOP_ITEMS) do
			if item.Source == "CASE" then
				dOrd += 1
				buildCosmeticCard(dropsGridFrame, item, dOrd)
			end
		end

	elseif activeShopTab == "ROBUX" then
		local hdr = pixelLabel(shopScroll, "SecRobuxDirect", UDim2.new(1, -8, 0, 20), UDim2.new(),
			"DIRECT ROBUX COSMETICS (INSTANT PERMANENT UNLOCK — NO RNG!)", MC.Emerald, 13, Enum.TextXAlignment.Left)
		hdr.LayoutOrder = 1
		hdr.ZIndex = 18

		local rbxGridFrame = Instance.new("Frame")
		rbxGridFrame.LayoutOrder = 2
		rbxGridFrame.Size = UDim2.new(1, -8, 0, 0)
		rbxGridFrame.AutomaticSize = Enum.AutomaticSize.Y
		rbxGridFrame.BackgroundTransparency = 1
		rbxGridFrame.ZIndex = 18
		rbxGridFrame.Parent = shopScroll

		local rgl = Instance.new("UIGridLayout")
		rgl.CellSize = UDim2.new(0, 198, 0, 132)
		rgl.CellPadding = UDim2.new(0, 10, 0, 10)
		rgl.SortOrder = Enum.SortOrder.LayoutOrder
		rgl.Parent = rbxGridFrame

		local rOrd = 0
		for _, item in ipairs(GameConfig.SHOP_ITEMS) do
			if item.Source == "ROBUX" then
				rOrd += 1
				buildCosmeticCard(rbxGridFrame, item, rOrd)
			end
		end

	else
		-- LOCKER & COINS TAB: Organized by Category (Blender 3D Pickaxe Skins, 3D Hats, Admin Ban Hammers, Trails & Auras)
		local sections = {
			{Cat = "PickaxeSkin", Title = "CUSTOM 3D PICKAXE SKINS (BLENDER)",                   Col = MC.Diamond},
			{Cat = "Hat",         Title = "3D BLOCKY HATS & CROWNS (AUTO-HIDDEN IN 1ST PERSON)", Col = MC.Gold},
			{Cat = "Hammer",      Title = "ADMIN BAN HAMMERS (3D WEAPON SKINS)",                 Col = MC.Admin},
			{Cat = "Trail",       Title = "TRAILS & PARTICLE AURAS",                             Col = MC.Digger},
		}
		for sIdx, sec in ipairs(sections) do
			local sHdr = pixelLabel(shopScroll, "Sec_" .. sec.Cat, UDim2.new(1, -8, 0, 20), UDim2.new(),
				sec.Title, sec.Col, 12, Enum.TextXAlignment.Left)
			sHdr.LayoutOrder = sIdx * 2 - 1
			sHdr.ZIndex = 18

			local gridHolder = Instance.new("Frame")
			gridHolder.LayoutOrder = sIdx * 2
			gridHolder.Size = UDim2.new(1, -8, 0, 0)
			gridHolder.AutomaticSize = Enum.AutomaticSize.Y
			gridHolder.BackgroundTransparency = 1
			gridHolder.ZIndex = 18
			gridHolder.Parent = shopScroll

			local gl = Instance.new("UIGridLayout")
			gl.CellSize = UDim2.new(0, 198, 0, 126)
			gl.CellPadding = UDim2.new(0, 10, 0, 10)
			gl.SortOrder = Enum.SortOrder.LayoutOrder
			gl.Parent = gridHolder

			local ord = 0
			for _, item in ipairs(GameConfig.SHOP_ITEMS) do
				if item.Category == sec.Cat then
					ord += 1
					buildCosmeticCard(gridHolder, item, ord)
				end
			end
		end
	end
end
closeShopSubOverlays = function()
	caseOddsModal.Visible = false
	studioCheckoutOverlay.Visible = false
end
rebuildShop()
end

local traderModal = makeStonePanel(gui, "MineTraderModal", UDim2.new(0, 628, 0, 484), UDim2.new(0.5, 0, 0.5, 0),
	MC.WinBg, MC.WinHi, MC.WinSh)
traderModal.AnchorPoint = Vector2.new(0.5, 0.5)
traderModal.Visible = false
traderModal.ZIndex = 16
local traderScale = ensureScale(traderModal)

local traderHeaderWell = makeRecessedSlot(traderModal, "HeaderWell", UDim2.new(0, 360, 0, 34), UDim2.new(0, 14, 0, 12))
traderHeaderWell.ZIndex = 17
local emIcon = drawPixelSprite(traderHeaderWell, "VillagerEm", "EMERALD", UDim2.new(0, 18, 0, 18), UDim2.new(0, 10, 0.5, -9))
emIcon.ZIndex = 18
local traderHdr = pixelLabel(traderHeaderWell, "Title", UDim2.new(1, -38, 1, -6), UDim2.new(0, 34, 0, 3), "MINE TRADER [THIS MATCH]", MC.Emerald, 15, Enum.TextXAlignment.Left)
traderHdr.ZIndex = 18

local goldWell = makeRecessedSlot(traderModal, "MatchGoldPill", UDim2.new(0, 188, 0, 34), UDim2.new(1, -242, 0, 12))
goldWell.ZIndex = 17
local goldEmIcon = drawPixelSprite(goldWell, "GoldCoin", "COIN", UDim2.new(0, 16, 0, 16), UDim2.new(0, 9, 0.5, -8))
goldEmIcon.ZIndex = 18
local traderGoldPill = pixelLabel(goldWell, "GoldText", UDim2.new(1, -34, 1, -6), UDim2.new(0, 30, 0, 3), "0 GOLD", MC.Gold, 14, Enum.TextXAlignment.Left)
traderGoldPill.ZIndex = 18

local traderCloseBtn = makeMcButton(traderModal, "CloseTrader", UDim2.new(0, 34, 0, 34), UDim2.new(1, -48, 0, 12), "X", "REDSTONE", 16)
traderCloseBtn.ZIndex = 17

local traderSub = pixelLabel(traderModal, "SubHint", UDim2.new(1, -28, 0, 16), UDim2.new(0, 14, 0, 50), "Shred ores to earn Match Gold  |  Upgrades reset next match", MC.HoverYel, 12, Enum.TextXAlignment.Left, true)
traderSub.ZIndex = 17

local traderScroll = Instance.new("ScrollingFrame")
traderScroll.Size = UDim2.new(1, -28, 1, -84)
traderScroll.Position = UDim2.new(0, 14, 0, 72)
traderScroll.BackgroundTransparency = 1
traderScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
traderScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
traderScroll.ScrollBarThickness = 6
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

	traderGoldPill.Text = formatNumber(matchGold) .. " GOLD"

	local function buildSection(orderBase: number, headerText: string, headerCol: Color3, category: string, cols: number)
		local secLbl = pixelLabel(traderScroll, "Sec_" .. category, UDim2.new(1, -8, 0, 18), UDim2.new(), headerText, headerCol, 13, Enum.TextXAlignment.Left)
		secLbl.LayoutOrder = orderBase
		secLbl.ZIndex = 18

		local gridHolder = Instance.new("Frame")
		gridHolder.LayoutOrder = orderBase + 1
		gridHolder.Size = UDim2.new(1, -8, 0, 0)
		gridHolder.AutomaticSize = Enum.AutomaticSize.Y
		gridHolder.BackgroundTransparency = 1
		gridHolder.ZIndex = 18
		gridHolder.Parent = traderScroll

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = (cols == 4) and UDim2.new(0, 138, 0, 112) or UDim2.new(0, 186, 0, 106)
		gl.CellPadding = UDim2.new(0, 8, 0, 8)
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

				local card, cardSt = makeRecessedSlot(gridHolder, "Card_" .. upg.Id, UDim2.new(), UDim2.new())
				card.LayoutOrder = itemOrder
				card.ZIndex = 18
				if isEquipped then
					cardSt.Color = MC.Emerald
					cardSt.Thickness = 2
				elseif not missingReq then
					cardSt.Color = upg.Color
				end

				local bar = Instance.new("Frame")
				bar.Size = UDim2.new(1, -12, 0, 4)
				bar.Position = UDim2.new(0, 6, 0, 6)
				bar.BackgroundColor3 = missingReq and Color3.fromRGB(76, 80, 92) or upg.Color
				bar.BorderSizePixel = 0
				bar.ZIndex = 19
				bar.Parent = card

				local title = pixelLabel(card, "Name", UDim2.new(1, -12, 0, 22), UDim2.new(0, 6, 0, 14),
					string.upper(upg.Name), missingReq and MC.Muted or upg.Color, 12)
				title.ZIndex = 19

				local desc = pixelLabel(card, "Desc", UDim2.new(1, -12, 0, 20), UDim2.new(0, 6, 0, 38),
					upg.Desc or "", MC.White, 11, Enum.TextXAlignment.Center, true)
				desc.ZIndex = 19

				local btnText, btnTheme
				if isEquipped then
					btnText = "EQUIPPED"
					btnTheme = "EMERALD"
				elseif isOwned then
					btnText = "OWNED"
					btnTheme = "DARK"
				elseif missingReq then
					local reqDef = GameConfig.GetRoundUpgrade(upg.Requires)
					local reqName = reqDef and string.gsub(string.gsub(reqDef.Name, " Pickaxe", ""), "Swift ", "") or "PREV"
					btnText = "NEED " .. string.upper(reqName)
					btnTheme = "LOCKED"
				elseif canAfford then
					btnText = tostring(upg.Price) .. " GOLD"
					btnTheme = "GOLD"
				else
					btnText = tostring(upg.Price) .. " GOLD"
					btnTheme = "LOCKED"
				end

				local buyBtn = makeMcButton(card, "BuyUpgrade_" .. upg.Id, UDim2.new(1, -14, 0, 30), UDim2.new(0, 7, 1, -37), btnText, btnTheme, 11)
				buyBtn.ZIndex = 19
				buyBtn.Activated:Connect(function()
					if isOwned or isEquipped then return end
					ShopActionRequest:FireServer("BUY_ROUND_UPGRADE", upg.Id)
				end)
			end
		end
	end

	buildSection(1, "PICKAXE TIERS (WOOD -> STONE -> IRON -> GOLD -> DIAMOND)", MC.Digger, "Pickaxe", 4)
	buildSection(3, "MINER BOOSTS & GEAR", MC.Emerald, "Boost", 3)
end

-- ============================================================
-- 7C. MINECRAFT GAME SETTINGS WINDOW (Music, Audio, Camera & Display!)
-- ============================================================
local clientSettings = {
	musicVol = 1.0,
	sfxVol = 1.0,
	fov = 70,
	cameraShake = true,
	lowParticles = false,
	blockCracks = true,
	skyClouds = true,
	globalShadows = Lighting.GlobalShadows,
	trackAlerts = false,
}

local function syncSettingsAttributes()
	localPlayer:SetAttribute("SettingFOV", clientSettings.fov)
	localPlayer:SetAttribute("SettingCameraShake", clientSettings.cameraShake)
	localPlayer:SetAttribute("SettingLowParticles", clientSettings.lowParticles)
	localPlayer:SetAttribute("SettingBlockCracks", clientSettings.blockCracks)
	localPlayer:SetAttribute("SettingSkyClouds", clientSettings.skyClouds)
	localPlayer:SetAttribute("SettingTrackAlerts", clientSettings.trackAlerts)
	Lighting.GlobalShadows = clientSettings.globalShadows
end
syncSettingsAttributes()

local settingsModal = makeStonePanel(gui, "SettingsModal", UDim2.new(0, 564, 0, 468), UDim2.new(0.5, 0, 0.5, 0),
	MC.WinBg, MC.WinHi, MC.WinSh)
settingsModal.AnchorPoint = Vector2.new(0.5, 0.5)
settingsModal.Visible = false
settingsModal.ZIndex = 16
local settingsScale = ensureScale(settingsModal)
local refreshSettingsUI: () -> ()
local setSettingsModalOpen: (boolean) -> ()

do
local settingsHeaderWell = makeRecessedSlot(settingsModal, "HeaderWell", UDim2.new(1, -64, 0, 34), UDim2.new(0, 14, 0, 12))
settingsHeaderWell.ZIndex = 17
local settingsHdrIcon = drawPixelSprite(settingsHeaderWell, "GearHdrIcon", "GEAR", UDim2.new(0, 18, 0, 18), UDim2.new(0, 10, 0.5, -9))
settingsHdrIcon.ZIndex = 18
for _, px in ipairs(settingsHdrIcon:GetChildren()) do
	if px:IsA("GuiObject") then px.ZIndex = 19 end
end
local settingsHdr = pixelLabel(settingsHeaderWell, "Title", UDim2.new(1, -40, 1, -6), UDim2.new(0, 36, 0, 3), "GAME SETTINGS", MC.Gold, 16, Enum.TextXAlignment.Left)
settingsHdr.ZIndex = 19

local settingsCloseBtn = makeMcButton(settingsModal, "CloseSettings", UDim2.new(0, 34, 0, 34), UDim2.new(1, -48, 0, 12), "X", "REDSTONE", 16)
settingsCloseBtn.ZIndex = 17

-- Section 1: AUDIO & MUSIC
local secAudioLbl = pixelLabel(settingsModal, "SecAudio", UDim2.new(1, -28, 0, 18), UDim2.new(0, 14, 0, 54), "AUDIO & MUSIC", MC.Gold, 13, Enum.TextXAlignment.Left)
secAudioLbl.ZIndex = 17

-- Live Now-Playing Bar inside Settings
local nowPlayingCard = makeRecessedSlot(settingsModal, "NowPlayingCard", UDim2.new(1, -28, 0, 44), UDim2.new(0, 14, 0, 75))
nowPlayingCard.ZIndex = 17
local npMusicIcon = drawPixelSprite(nowPlayingCard, "NpIcon", "MUSIC_ON", UDim2.new(0, 18, 0, 18), UDim2.new(0, 10, 0.5, -9))
npMusicIcon.ZIndex = 18
for _, px in ipairs(npMusicIcon:GetChildren()) do
	if px:IsA("GuiObject") then px.ZIndex = 19 end
end
local npPhaseLbl = pixelLabel(nowPlayingCard, "NpPhase", UDim2.new(0, 320, 0, 14), UDim2.new(0, 36, 0, 5), "NOW PLAYING  [LOBBY]", MC.Muted, 10, Enum.TextXAlignment.Left, true)
npPhaseLbl.ZIndex = 19
local npTrackLbl = pixelLabel(nowPlayingCard, "NpTrack", UDim2.new(0, 320, 0, 18), UDim2.new(0, 36, 0, 20), "LOADING...", MC.Digger, 13, Enum.TextXAlignment.Left)
npTrackLbl.ZIndex = 19

local settingsMuteBtn, settingsMuteLbl, _, setSettingsMuteTheme = makeMcButton(nowPlayingCard, "SettingsMuteBtn", UDim2.new(0, 78, 0, 28), UDim2.new(1, -166, 0.5, -14), "MUTE", "DIAMOND", 11)
settingsMuteBtn.ZIndex = 19
local settingsNextBtn = makeMcButton(nowPlayingCard, "SettingsNextBtn", UDim2.new(0, 76, 0, 28), UDim2.new(1, -82, 0.5, -14), "NEXT >>", "GOLD", 11)
settingsNextBtn.ZIndex = 19

-- Reusable Authentic Minecraft Notched Stone Slider
local function makeMcSlider(
	parent: Instance,
	name: string,
	yPos: number,
	titleText: string,
	fillCol: Color3,
	minVal: number,
	maxVal: number,
	stepVal: number,
	initVal: number,
	formatVal: (number) -> string,
	onChange: (number) -> (),
	onRelease: ((number) -> ())?
)
	local row = makeRecessedSlot(parent, name, UDim2.new(1, -28, 0, 38), UDim2.new(0, 14, 0, yPos))
	row.ZIndex = 17

	local titleLbl = pixelLabel(row, "Title", UDim2.new(0, 156, 1, -8), UDim2.new(0, 10, 0, 4), titleText, MC.White, 12, Enum.TextXAlignment.Left)
	titleLbl.ZIndex = 19

	local trackBtn = Instance.new("TextButton")
	trackBtn.Name = "SliderTrack"
	trackBtn.Size = UDim2.new(0, 290, 0, 20)
	trackBtn.Position = UDim2.new(0, 170, 0.5, -10)
	trackBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	trackBtn.BorderSizePixel = 0
	trackBtn.Text = ""
	trackBtn.AutoButtonColor = false
	trackBtn.ZIndex = 19
	trackBtn.Parent = row
	miterStroke(trackBtn, MC.Black, 2, 0)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = fillCol
	fill.BorderSizePixel = 0
	fill.ZIndex = 20
	fill.Parent = trackBtn

	local sheen = Instance.new("Frame")
	sheen.Size = UDim2.new(1, 0, 0, 2)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.58
	sheen.BorderSizePixel = 0
	sheen.ZIndex = 21
	sheen.Parent = fill

	local shade = Instance.new("Frame")
	shade.Size = UDim2.new(1, 0, 0, 2)
	shade.Position = UDim2.new(0, 0, 1, -2)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.62
	shade.BorderSizePixel = 0
	shade.ZIndex = 21
	shade.Parent = fill

	for i = 1, 9 do
		local notch = Instance.new("Frame")
		notch.Size = UDim2.new(0, 2, 1, 0)
		notch.Position = UDim2.new(i / 10, -1, 0, 0)
		notch.BackgroundColor3 = MC.Black
		notch.BackgroundTransparency = 0.42
		notch.BorderSizePixel = 0
		notch.ZIndex = 21
		notch.Parent = trackBtn
	end

	-- Raised Chiseled Minecraft Stone Thumb Knob
	local thumb = Instance.new("Frame")
	thumb.Name = "Thumb"
	thumb.AnchorPoint = Vector2.new(0.5, 0.5)
	thumb.Size = UDim2.new(0, 14, 0, 26)
	thumb.Position = UDim2.new(0.5, 0, 0.5, 0)
	thumb.BackgroundColor3 = BTN_THEMES.STONE.bg
	thumb.BorderSizePixel = 0
	thumb.ZIndex = 22
	thumb.Parent = trackBtn
	local thumbStroke = miterStroke(thumb, MC.Black, 2, 0)

	local tHi = Instance.new("Frame")
	tHi.Size = UDim2.new(1, -2, 0, 2)
	tHi.BackgroundColor3 = BTN_THEMES.STONE.hi
	tHi.BorderSizePixel = 0
	tHi.ZIndex = 23
	tHi.Parent = thumb
	local tSh = Instance.new("Frame")
	tSh.Size = UDim2.new(1, 0, 0, 3)
	tSh.Position = UDim2.new(0, 0, 1, -3)
	tSh.BackgroundColor3 = BTN_THEMES.STONE.sh
	tSh.BorderSizePixel = 0
	tSh.ZIndex = 23
	tSh.Parent = thumb

	local valLbl = pixelLabel(row, "ValueLabel", UDim2.new(0, 62, 1, -8), UDim2.new(1, -70, 0, 4), "", MC.HoverYel, 12, Enum.TextXAlignment.Right)
	valLbl.ZIndex = 19

	local curVal = initVal
	local dragging = false

	local function applyValue(newVal: number, fireCallback: boolean)
		local snapped = minVal + math.floor(((math.clamp(newVal, minVal, maxVal) - minVal) / stepVal) + 0.5) * stepVal
		snapped = math.clamp(snapped, minVal, maxVal)
		local frac = math.clamp((snapped - minVal) / math.max(0.0001, maxVal - minVal), 0, 1)
		curVal = snapped
		fill.Size = UDim2.fromScale(frac, 1)
		thumb.Position = UDim2.new(frac, 0, 0.5, 0)
		valLbl.Text = formatVal(snapped)
		if fireCallback then
			onChange(snapped)
		end
	end

	local function updateFromScreenX(screenX: number)
		local absW = math.max(1, trackBtn.AbsoluteSize.X)
		local frac = math.clamp((screenX - trackBtn.AbsolutePosition.X) / absW, 0, 1)
		local targetVal = minVal + frac * (maxVal - minVal)
		applyValue(targetVal, true)
	end

	trackBtn.MouseEnter:Connect(function()
		thumbStroke.Color = MC.White
	end)
	trackBtn.MouseLeave:Connect(function()
		if not dragging then thumbStroke.Color = MC.Black end
	end)
	trackBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			thumbStroke.Color = MC.White
			updateFromScreenX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			updateFromScreenX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			thumbStroke.Color = MC.Black
			if onRelease then onRelease(curVal) end
		end
	end)

	applyValue(initVal, false)

	return {
		Row = row,
		SetValue = function(v: number, fireCb: boolean?)
			applyValue(v, fireCb == true)
		end,
		GetValue = function(): number
			return curVal
		end,
	}
end

local musicVolSlider = makeMcSlider(
	settingsModal, "MusicVolSlider", 127, "MUSIC VOLUME", MC.Digger,
	0, 100, 5, 100,
	function(v) return tostring(math.floor(v + 0.5)) .. "%" end,
	function(v)
		clientSettings.musicVol = v / 100
		AudioHelper.SetMusicVolume(clientSettings.musicVol)
		refreshSettingsUI()
	end
)

local sfxVolSlider = makeMcSlider(
	settingsModal, "SfxVolSlider", 171, "SFX VOLUME", MC.Emerald,
	0, 100, 5, 100,
	function(v) return tostring(math.floor(v + 0.5)) .. "%" end,
	function(v)
		clientSettings.sfxVol = v / 100
		AudioHelper.SetSfxVolume(clientSettings.sfxVol)
	end,
	function()
		AudioHelper.Play2D("UiClick", 0.6)
	end
)

-- Section 2: CAMERA, GRAPHICS & ALERTS
local secCamLbl = pixelLabel(settingsModal, "SecCamera", UDim2.new(1, -28, 0, 18), UDim2.new(0, 14, 0, 219), "CAMERA, GRAPHICS & ALERTS", MC.Digger, 13, Enum.TextXAlignment.Left)
secCamLbl.ZIndex = 17

local fovSlider = makeMcSlider(
	settingsModal, "FovSlider", 240, "FIELD OF VIEW", MC.Gold,
	60, 100, 2, 70,
	function(v) return tostring(math.floor(v + 0.5)) .. " DEG" end,
	function(v)
		clientSettings.fov = v
		localPlayer:SetAttribute("SettingFOV", v)
		local cam = Workspace.CurrentCamera
		if cam then cam.FieldOfView = v end
	end
)

-- 2-Column Raised Minecraft Toggle Buttons (Row 1..3)
local function makeOptionToggle(name: string, colIdx: number, rowIdx: number, onClick: () -> ())
	local x = (colIdx == 1) and 14 or 288
	local y = 288 + (rowIdx - 1) * 42
	local btn, lbl, _, setTheme = makeMcButton(settingsModal, name, UDim2.new(0, 262, 0, 34), UDim2.new(0, x, 0, y), "", "EMERALD", 12)
	btn.ZIndex = 18
	btn.Activated:Connect(function()
		AudioHelper.Play2D("UiClick", 0.55)
		pulsePop(btn, 1.05, 0.16)
		onClick()
		syncSettingsAttributes()
		refreshSettingsUI()
	end)
	return {Btn = btn, Lbl = lbl, SetTheme = setTheme}
end

local shakeToggle = makeOptionToggle("ToggleCameraShake", 1, 1, function()
	clientSettings.cameraShake = not clientSettings.cameraShake
end)
local particlesToggle = makeOptionToggle("ToggleParticles", 2, 1, function()
	clientSettings.lowParticles = not clientSettings.lowParticles
end)
local cracksToggle = makeOptionToggle("ToggleBlockCracks", 1, 2, function()
	clientSettings.blockCracks = not clientSettings.blockCracks
end)
local cloudsToggle = makeOptionToggle("ToggleSkyClouds", 2, 2, function()
	clientSettings.skyClouds = not clientSettings.skyClouds
end)
local shadowsToggle = makeOptionToggle("ToggleShadows", 1, 3, function()
	clientSettings.globalShadows = not clientSettings.globalShadows
end)
local alertsToggle = makeOptionToggle("ToggleTrackAlerts", 2, 3, function()
	clientSettings.trackAlerts = not clientSettings.trackAlerts
end)

-- Footer Row: RESET DEFAULTS & DONE
local settingsResetBtn = makeMcButton(settingsModal, "ResetSettingsBtn", UDim2.new(0, 186, 0, 34), UDim2.new(0, 14, 1, -48), "RESET DEFAULTS", "STONE", 12)
settingsResetBtn.ZIndex = 18
local settingsDoneBtn = makeMcButton(settingsModal, "DoneSettingsBtn", UDim2.new(0, 140, 0, 34), UDim2.new(1, -154, 1, -48), "DONE", "EMERALD", 14)
settingsDoneBtn.ZIndex = 18

refreshSettingsUI = function()
	local st = AudioHelper.GetMusicStatus()
	local isMuted = (st.muted == true)

	-- Sync Top-Bar Quick Music Button
	musicIconOn.Visible = not isMuted
	musicIconOff.Visible = isMuted
	setMusicBtnTheme(isMuted and "DARK" or "DIAMOND")

	-- Sync Settings Now-Playing Bar
	local plName = (st.playlist ~= "" and st.playlist) or "LOBBY"
	npPhaseLbl.Text = isMuted and ("NOW PLAYING  [" .. plName .. " - MUTED]") or ("NOW PLAYING  [" .. plName .. "]")
	npTrackLbl.Text = (st.trackName ~= "" and string.upper(st.trackName)) or "WAITING FOR TRACK..."
	npTrackLbl.TextColor3 = isMuted and MC.Muted or MC.Digger

	settingsMuteLbl.Text = isMuted and "MUTED" or "MUTE"
	setSettingsMuteTheme(isMuted and "DARK" or "DIAMOND", isMuted and MC.Muted or MC.White)

	-- Sync 6 Option Toggle Buttons
	shakeToggle.Lbl.Text = "CAMERA SHAKE: " .. (clientSettings.cameraShake and "ON" or "OFF")
	shakeToggle.SetTheme(clientSettings.cameraShake and "EMERALD" or "DARK", clientSettings.cameraShake and MC.White or MC.Muted)

	particlesToggle.Lbl.Text = "PARTICLES: " .. (clientSettings.lowParticles and "LOW" or "HIGH")
	particlesToggle.SetTheme(clientSettings.lowParticles and "STONE" or "DIAMOND", MC.White)

	cracksToggle.Lbl.Text = "BLOCK CRACKS: " .. (clientSettings.blockCracks and "ON" or "OFF")
	cracksToggle.SetTheme(clientSettings.blockCracks and "EMERALD" or "DARK", clientSettings.blockCracks and MC.White or MC.Muted)

	cloudsToggle.Lbl.Text = "SKY CLOUDS: " .. (clientSettings.skyClouds and "ON" or "OFF")
	cloudsToggle.SetTheme(clientSettings.skyClouds and "DIAMOND" or "DARK", clientSettings.skyClouds and MC.White or MC.Muted)

	shadowsToggle.Lbl.Text = "SHADOWS: " .. (clientSettings.globalShadows and "ON" or "OFF")
	shadowsToggle.SetTheme(clientSettings.globalShadows and "EMERALD" or "DARK", clientSettings.globalShadows and MC.White or MC.Muted)

	alertsToggle.Lbl.Text = "TRACK ALERTS: " .. (clientSettings.trackAlerts and "ON" or "OFF")
	alertsToggle.SetTheme(clientSettings.trackAlerts and "AMETHYST" or "DARK", clientSettings.trackAlerts and MC.White or MC.Muted)
end
refreshSettingsUI()

settingsCloseBtn.Activated:Connect(function()
	setSettingsModalOpen(false)
	AudioHelper.Play2D("UiClick", 0.5)
end)
settingsDoneBtn.Activated:Connect(function()
	setSettingsModalOpen(false)
	AudioHelper.Play2D("UiClick", 0.5)
end)
settingsMuteBtn.Activated:Connect(function()
	AudioHelper.Play2D("UiClick", 0.55)
	local nowMuted = AudioHelper.ToggleMusicMuted()
	if not nowMuted and clientSettings.musicVol <= 0.01 then
		clientSettings.musicVol = AudioHelper.GetMusicVolume()
		musicVolSlider.SetValue(math.floor(clientSettings.musicVol * 100 + 0.5), false)
	end
	pulsePop(settingsMuteBtn, 1.07, 0.16)
	refreshSettingsUI()
end)
settingsNextBtn.Activated:Connect(function()
	AudioHelper.Play2D("UiClick", 0.55)
	AudioHelper.SkipMusicTrack()
	pulsePop(settingsNextBtn, 1.08, 0.18)
	refreshSettingsUI()
end)
settingsResetBtn.Activated:Connect(function()
	clientSettings.musicVol = 1.0
	clientSettings.sfxVol = 1.0
	clientSettings.fov = 70
	clientSettings.cameraShake = true
	clientSettings.lowParticles = false
	clientSettings.blockCracks = true
	clientSettings.skyClouds = true
	clientSettings.globalShadows = true
	clientSettings.trackAlerts = false

	AudioHelper.SetMusicMuted(false)
	AudioHelper.SetMusicVolume(1.0)
	AudioHelper.SetSfxVolume(1.0)
	musicVolSlider.SetValue(100, false)
	sfxVolSlider.SetValue(100, false)
	fovSlider.SetValue(70, false)
	local cam = Workspace.CurrentCamera
	if cam then cam.FieldOfView = 70 end

	syncSettingsAttributes()
	refreshSettingsUI()
	AudioHelper.Play2D("UiClick", 0.6)
	pulsePop(settingsResetBtn, 1.07, 0.18)
	showAlert("SETTINGS RESET TO DEFAULTS", MC.Emerald)
end)
end

local devModal = makeStonePanel(gui, "DevCheatModal", UDim2.new(0, 584, 0, 464), UDim2.new(0.5, 0, 0.5, 0),
	MC.WinBg, MC.WinHi, MC.WinSh)
devModal.AnchorPoint = Vector2.new(0.5, 0.5)
devModal.Active = true
devModal.Visible = false
devModal.ZIndex = 16
local devScale = ensureScale(devModal)
local setDevModalOpen: (boolean) -> ()

local function refreshBackdrop()
	local anyOpen = shopModal.Visible or traderModal.Visible or settingsModal.Visible or devModal.Visible
	if anyOpen then
		modalCursorUnlock.Visible = true
		TweenService:Create(modalCursorUnlock, TWEEN_FAST, {BackgroundTransparency = 0.52}):Play()
	else
		local tw = TweenService:Create(modalCursorUnlock, TWEEN_FAST, {BackgroundTransparency = 1})
		tw.Completed:Connect(function()
			if not shopModal.Visible and not traderModal.Visible and not settingsModal.Visible and not devModal.Visible then
				modalCursorUnlock.Visible = false
			end
		end)
		tw:Play()
	end
end

setSettingsModalOpen = function(open: boolean)
	localPlayer:SetAttribute("SettingsModalOpen", open)
	if open then
		if shopModal.Visible then shopModal.Visible = false end
		if devModal.Visible then devModal.Visible = false end
		if traderModal.Visible then
			localPlayer:SetAttribute("TraderModalOpen", false)
			traderModal.Visible = false
		end
		refreshSettingsUI()
		settingsModal.Visible = true
		settingsScale.Scale = 0.90
		TweenService:Create(settingsScale, TWEEN_SPRING, {Scale = 1}):Play()
	else
		settingsModal.Visible = false
	end
	refreshBackdrop()
end

local function setShopModalOpen(open: boolean)
	if open then
		if devModal.Visible then devModal.Visible = false end
		if traderModal.Visible then
			localPlayer:SetAttribute("TraderModalOpen", false)
			traderModal.Visible = false
		end
		if settingsModal.Visible then
			localPlayer:SetAttribute("SettingsModalOpen", false)
			settingsModal.Visible = false
		end
		rebuildShop()
		shopModal.Visible = true
		shopScale.Scale = 0.90
		TweenService:Create(shopScale, TWEEN_SPRING, {Scale = 1}):Play()
	else
		shopModal.Visible = false
		if closeShopSubOverlays then closeShopSubOverlays() end
	end
	refreshBackdrop()
end

local function setTraderModalOpen(open: boolean)
	localPlayer:SetAttribute("TraderModalOpen", open)
	if open then
		if shopModal.Visible then shopModal.Visible = false end
		if devModal.Visible then devModal.Visible = false end
		if settingsModal.Visible then
			localPlayer:SetAttribute("SettingsModalOpen", false)
			settingsModal.Visible = false
		end
		rebuildTraderShop()
		traderModal.Visible = true
		traderScale.Scale = 0.90
		TweenService:Create(traderScale, TWEEN_SPRING, {Scale = 1}):Play()
	else
		traderModal.Visible = false
	end
	refreshBackdrop()
end

setDevModalOpen = function(open: boolean)
	if open and currentProfile.IsDev ~= true and not RunService:IsStudio() then
		return
	end
	localPlayer:SetAttribute("SettingsModalOpen", open)
	if open then
		if shopModal.Visible then shopModal.Visible = false end
		if settingsModal.Visible then settingsModal.Visible = false end
		if traderModal.Visible then
			localPlayer:SetAttribute("TraderModalOpen", false)
			traderModal.Visible = false
		end
		devModal.Visible = true
		devScale.Scale = 0.90
		TweenService:Create(devScale, TWEEN_SPRING, {Scale = 1}):Play()
	else
		devModal.Visible = false
	end
	refreshBackdrop()
end

do
	local devHdrWell = makeRecessedSlot(devModal, "HeaderWell", UDim2.new(1, -64, 0, 34), UDim2.new(0, 14, 0, 12))
	devHdrWell.ZIndex = 17
	local devCrown = drawPixelSprite(devHdrWell, "DevIcon", "CROWN", UDim2.new(0, 18, 0, 18), UDim2.new(0, 10, 0.5, -9), MC.Cheater)
	devCrown.ZIndex = 18
	for _, px in ipairs(devCrown:GetChildren()) do
		if px:IsA("GuiObject") then px.ZIndex = 19 end
	end
	local devTitle = pixelLabel(devHdrWell, "Title", UDim2.new(1, -40, 1, -6), UDim2.new(0, 34, 0, 3),
		"ADMIN / DEV CHEAT PANEL  [F2]", MC.Cheater, 15, Enum.TextXAlignment.Left)
	devTitle.ZIndex = 18

	local devCloseBtn = makeMcButton(devModal, "CloseDev", UDim2.new(0, 34, 0, 34), UDim2.new(1, -48, 0, 12), "X", "REDSTONE", 16)
	devCloseBtn.ZIndex = 17
	devCloseBtn.Activated:Connect(function()
		setDevModalOpen(false)
		AudioHelper.Play2D("UiClick", 0.5)
	end)

	local devBody = Instance.new("ScrollingFrame")
	devBody.Name = "DevScroll"
	devBody.Size = UDim2.new(1, -28, 1, -68)
	devBody.Position = UDim2.new(0, 14, 0, 56)
	devBody.BackgroundTransparency = 1
	devBody.CanvasSize = UDim2.new(0, 0, 0, 0)
	devBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
	devBody.ScrollBarThickness = 5
	devBody.BorderSizePixel = 0
	devBody.ZIndex = 17
	devBody.Parent = devModal

	local devLayout = Instance.new("UIListLayout")
	devLayout.FillDirection = Enum.FillDirection.Vertical
	devLayout.SortOrder = Enum.SortOrder.LayoutOrder
	devLayout.Padding = UDim.new(0, 8)
	devLayout.Parent = devBody

	local function addDevSection(ord: number, titleTxt: string, col: Color3, buttons: {{Id: string, Label: string, Theme: string, CloseOnClick: boolean?}})
		local sLbl = pixelLabel(devBody, "Sec_" .. ord, UDim2.new(1, -8, 0, 18), UDim2.new(), titleTxt, col, 12, Enum.TextXAlignment.Left)
		sLbl.LayoutOrder = ord * 2 - 1
		sLbl.ZIndex = 18

		local gridFrame = Instance.new("Frame")
		gridFrame.Name = "Grid_" .. ord
		gridFrame.LayoutOrder = ord * 2
		gridFrame.Size = UDim2.new(1, -8, 0, 0)
		gridFrame.AutomaticSize = Enum.AutomaticSize.Y
		gridFrame.BackgroundTransparency = 1
		gridFrame.ZIndex = 18
		gridFrame.Parent = devBody

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0, 268, 0, 38)
		gl.CellPadding = UDim2.new(0, 10, 0, 8)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = gridFrame

		for bIdx, bSpec in ipairs(buttons) do
			local b, bLbl = makeMcButton(gridFrame, "DevBtn_" .. bSpec.Id, UDim2.new(), UDim2.new(), bSpec.Label, bSpec.Theme, 11)
			b.LayoutOrder = bIdx
			b.ZIndex = 19
			bLbl.ZIndex = 21
			b.Activated:Connect(function()
				AudioHelper.Play2D("UiClick", 0.6)
				ShopActionRequest:FireServer("DEV_ACTION", bSpec.Id)
				if bSpec.CloseOnClick then
					setDevModalOpen(false)
				end
			end)
		end
	end

	addDevSection(1, "1. MATCH & SOLO / EMPTY-SERVER LAUNCHER (BYPASSES 3-PLAYER LIMIT)", MC.Emerald, {
		{Id = "FORCE_START_ADMIN",   Label = "START AS ADMIN (+AI BOTS)",  Theme = "REDSTONE", CloseOnClick = true},
		{Id = "FORCE_START_CHEATER", Label = "START SOLO AS CHEATER",      Theme = "AMETHYST", CloseOnClick = true},
		{Id = "FORCE_START_DIGGER",  Label = "START SOLO AS DIGGER",       Theme = "DIAMOND",  CloseOnClick = true},
		{Id = "FORCE_START_AUTO",    Label = "FORCE START (AUTO ROLES)",   Theme = "EMERALD",  CloseOnClick = true},
		{Id = "FORCE_END_ROUND",     Label = "END CURRENT ROUND -> LOBBY", Theme = "GOLD",     CloseOnClick = true},
	})

	addDevSection(2, "2. SKINS, FREE CASES & 100% ROLE PASSES", MC.Gold, {
		{Id = "UNLOCK_ALL_SKINS",   Label = "UNLOCK ALL 26 SKINS",        Theme = "EMERALD"},
		{Id = "RESET_SKINS",        Label = "RESET OWNED SKINS",          Theme = "REDSTONE"},
		{Id = "FREE_HACKER_CASE",   Label = "FREE OPEN HACKER CASE",      Theme = "DIAMOND",  CloseOnClick = true},
		{Id = "FREE_TRIBUNAL_CASE", Label = "FREE OPEN TRIBUNAL CASE",    Theme = "GOLD",     CloseOnClick = true},
		{Id = "ADD_ROLE_TOKENS",    Label = "+1 ADMIN & CHEATER PASS",    Theme = "AMETHYST"},
	})

	addDevSection(3, "3. COINS & IN-MATCH TRADER GOLD", MC.Digger, {
		{Id = "ADD_COINS_100",  Label = "+100 LOBBY COINS",        Theme = "GOLD"},
		{Id = "ADD_COINS_1000", Label = "+1,000 LOBBY COINS",      Theme = "EMERALD"},
		{Id = "RESET_COINS",    Label = "SET LOBBY COINS = 0",     Theme = "DARK"},
		{Id = "ADD_MATCH_GOLD", Label = "+500 MATCH TRADER GOLD",  Theme = "DIAMOND"},
	})
end

devToggleBtn.Activated:Connect(function()
	setDevModalOpen(not devModal.Visible)
	AudioHelper.Play2D("UiClick", 0.55)
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.F2 and (currentProfile.IsDev == true or RunService:IsStudio()) then
		setDevModalOpen(not devModal.Visible)
		AudioHelper.Play2D("UiClick", 0.55)
	end
end)

-- ============================================================
-- RIGHT-SIDE QUICK-BUY BUTTONS: "BECOME HACKER 100%" & "BECOME ADMIN 100%"
-- ============================================================
local quickRolePanel = Instance.new("Frame")
quickRolePanel.Name = "QuickRoleBuyPanel"
quickRolePanel.AnchorPoint = Vector2.new(1, 0.5)
quickRolePanel.Position = UDim2.new(1, -14, 0.42, 0)
quickRolePanel.Size = UDim2.new(0, 224, 0, 126)
quickRolePanel.BackgroundTransparency = 1
quickRolePanel.ZIndex = 6
quickRolePanel.Parent = gui

local refreshQuickRoleButtons: () -> ()
do
	local qLayout = Instance.new("UIListLayout")
	qLayout.FillDirection = Enum.FillDirection.Vertical
	qLayout.SortOrder = Enum.SortOrder.LayoutOrder
	qLayout.Padding = UDim.new(0, 10)
	qLayout.Parent = quickRolePanel

	local subRefs: {[string]: {Label: TextLabel, Price: number, RoleKey: string}} = {}

	local function buildQuickRoleBtn(order: number, name: string, titleText: string, spriteKey: string, spriteTint: Color3, theme: string, productKey: string, roleKey: string)
		local prod = GameConfig.ROBUX_PRODUCTS and GameConfig.ROBUX_PRODUCTS[productKey]
		local price = (prod and prod.RobuxPrice) or ((roleKey == "ADMIN") and 39 or 35)

		local btn, baseLbl = makeMcButton(quickRolePanel, name, UDim2.new(1, 0, 0, 58), UDim2.new(), "", theme, 12)
		btn.LayoutOrder = order
		btn.ZIndex = 7
		baseLbl.Visible = false

		-- Left recessed pixel-art icon well
		local iconWell = makeRecessedSlot(btn, "IconWell", UDim2.new(0, 38, 0, 38), UDim2.new(0, 8, 0.5, -19))
		iconWell.ZIndex = 8
		local sp = drawPixelSprite(iconWell, "RoleSprite", spriteKey, UDim2.new(0, 24, 0, 24), UDim2.new(0.5, -12, 0.5, -12), spriteTint)
		sp.ZIndex = 9
		for _, px in ipairs(sp:GetChildren()) do
			if px:IsA("GuiObject") then px.ZIndex = 10 end
		end

		-- Top title line
		local tLbl = pixelLabel(btn, "Title", UDim2.new(1, -56, 0, 20), UDim2.new(0, 52, 0, 8),
			titleText, MC.White, 12, Enum.TextXAlignment.Left)
		tLbl.ZIndex = 9

		-- Bottom Robux price / armed status line
		local subLbl = pixelLabel(btn, "PriceSub", UDim2.new(1, -56, 0, 18), UDim2.new(0, 52, 0, 30),
			string.format("R$ %d  |  BUY NOW", price), MC.Gold, 11, Enum.TextXAlignment.Left)
		subLbl.ZIndex = 9

		subRefs[roleKey] = {Label = subLbl, Price = price, RoleKey = roleKey}

		btn.Activated:Connect(function()
			initiateRobuxPurchase(productKey)
		end)
	end

	buildQuickRoleBtn(
		1,
		"QuickBuyHackerBtn",
		"BECOME HACKER 100%",
		"SKULL",
		MC.Cheater,
		"AMETHYST",
		"Role_GuaranteedCheater",
		"CHEATER"
	)

	buildQuickRoleBtn(
		2,
		"QuickBuyAdminBtn",
		"BECOME ADMIN 100%",
		"CROWN",
		MC.Gold,
		"REDSTONE",
		"Role_GuaranteedAdmin",
		"ADMIN"
	)

	refreshQuickRoleButtons = function()
		local tokens = currentProfile.RoleTokens or {}
		local armedRole = currentProfile.ActiveGuaranteedRole or ""
		for roleKey, ref in pairs(subRefs) do
			local cnt = tokens[roleKey] or 0
			if cnt > 0 and armedRole == roleKey then
				ref.Label.Text = string.format("ARMED x%d | +R$ %d", cnt, ref.Price)
				ref.Label.TextColor3 = MC.Emerald
			elseif cnt > 0 then
				ref.Label.Text = string.format("OWNED x%d | +R$ %d", cnt, ref.Price)
				ref.Label.TextColor3 = MC.HoverYel
			else
				ref.Label.Text = string.format("R$ %d  |  BUY NOW", ref.Price)
				ref.Label.TextColor3 = MC.Gold
			end
		end
	end
end

-- ============================================================
-- CUSTOM MINECRAFT TELEPORT GUI + ISOLATED MATCH SERVER RETURN / REMATCH BAR
-- ============================================================
local updateMatchServerHUD: (st: any) -> ()
do
	local TeleportService = game:GetService("TeleportService")
	local HubTeleportRequest = Remotes:WaitForChild("HubTeleportRequest")
	local TeleportStatus = Remotes:WaitForChild("TeleportStatus")

	local function buildTeleportScreen(name: string, parent: Instance?): (ScreenGui, Frame, TextLabel, TextLabel)
		local sg = Instance.new("ScreenGui")
		sg.Name = name
		sg.IgnoreGuiInset = true
		sg.ResetOnSpawn = false
		sg.DisplayOrder = 120
		if parent then
			sg.Parent = parent
		end

		local bg = Instance.new("Frame")
		bg.Name = "Backdrop"
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(11, 13, 20)
		bg.BorderSizePixel = 0
		bg.ZIndex = 90
		bg.Parent = sg

		local card = makeStonePanel(bg, "TeleportCard", UDim2.new(0, 520, 0, 176), UDim2.new(0.5, 0, 0.5, 0),
			MC.WinBg, MC.WinHi, MC.WinSh)
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.ZIndex = 92

		local topTag = pixelLabel(card, "GameBrand", UDim2.new(1, -32, 0, 22), UDim2.new(0, 16, 0, 18),
			"EXPOSED!  ADMIN VS. CHEATER", MC.Gold, 15, Enum.TextXAlignment.Center)
		topTag.ZIndex = 94

		local mainTitle = pixelLabel(card, "StatusTitle", UDim2.new(1, -32, 0, 28), UDim2.new(0, 16, 0, 54),
			"CONNECTING TO SERVER...", MC.XpGreen, 16, Enum.TextXAlignment.Center)
		mainTitle.ZIndex = 94

		local subTitle = pixelLabel(card, "StatusSub", UDim2.new(1, -36, 0, 22), UDim2.new(0, 18, 0, 92),
			"Teleporting via Roblox TeleportService...", MC.White, 12, Enum.TextXAlignment.Center, true)
		subTitle.ZIndex = 94

		local barTrack = makeRecessedSlot(card, "LoadBar", UDim2.new(1, -64, 0, 16), UDim2.new(0, 32, 1, -38))
		barTrack.ZIndex = 94
		local barFill = Instance.new("Frame")
		barFill.Name = "Fill"
		barFill.Size = UDim2.new(0.68, 0, 1, -4)
		barFill.Position = UDim2.new(0, 2, 0, 2)
		barFill.BackgroundColor3 = MC.Emerald
		barFill.BorderSizePixel = 0
		barFill.ZIndex = 95
		barFill.Parent = barTrack

		return sg, bg, mainTitle, subTitle
	end

	-- 1. Static ScreenGui handed to Roblox Engine during cross-server handoff
	local handoffGui, _, handoffTitle, handoffSub = buildTeleportScreen("ExposedTeleportHandoffGui", nil)
	pcall(function()
		TeleportService:SetTeleportGui(handoffGui)
	end)

	-- 2. Live Pre-Teleport Overlay shown the instant a Match Portal or Hub Return starts
	local liveTpGui, liveTpBg, liveTpTitle, liveTpSub = buildTeleportScreen("ExposedLiveTeleportOverlay", playerGui)
	liveTpGui.Enabled = false
	liveTpBg.BackgroundTransparency = 0.08

	TeleportStatus.OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.active == true then
			local t = tostring(payload.title or "CONNECTING TO SERVER...")
			local s = tostring(payload.subtitle or "Please wait...")
			handoffTitle.Text = t
			handoffSub.Text = s
			liveTpTitle.Text = t
			liveTpSub.Text = s
			pcall(function()
				TeleportService:SetTeleportGui(handoffGui)
			end)
			liveTpGui.Enabled = true
		else
			liveTpGui.Enabled = false
		end
	end)

	-- 3. Post-Match / Spectator Hub Return & Rematch Bar on Isolated Match Servers!
	local returnBar = makeStonePanel(gui, "MatchReturnBar", UDim2.new(0, 504, 0, 54), UDim2.new(0.5, 0, 1, -14),
		MC.WinBg, MC.WinHi, MC.WinSh)
	returnBar.AnchorPoint = Vector2.new(0.5, 1)
	returnBar.Visible = false
	returnBar.ZIndex = 12

	local hubBtn, hubBtnLbl = makeMcButton(returnBar, "ReturnHubBtn", UDim2.new(0, 236, 0, 38), UDim2.new(0, 10, 0.5, -19),
		"<< RETURN TO HUB LOBBY", "GOLD", 12)
	hubBtn.ZIndex = 13
	hubBtnLbl.ZIndex = 15

	local rematchBtn, rematchBtnLbl, _, setRematchTheme = makeMcButton(returnBar, "VoteRematchBtn", UDim2.new(0, 236, 0, 38), UDim2.new(1, -246, 0.5, -19),
		"PLAY AGAIN  [0 / 3]", "DIAMOND", 12)
	rematchBtn.ZIndex = 13
	rematchBtnLbl.ZIndex = 15

	hubBtn.Activated:Connect(function()
		AudioHelper.Play2D("UiClick", 0.6)
		HubTeleportRequest:FireServer("RETURN_HUB")
	end)

	rematchBtn.Activated:Connect(function()
		AudioHelper.Play2D("UiClick", 0.6)
		HubTeleportRequest:FireServer("VOTE_REMATCH")
	end)

	updateMatchServerHUD = function(st: any)
		local sm = st.serverMode or "HUB"
		local ph = st.phase or "INTERMISSION"
		local rl = st.role or "LOBBY"
		local minP = st.minRoundPlayers or (GameConfig.MIN_PLAYERS_TO_START or 3)

		if sm == "MATCH" and ph == "ROUND_END" then
			returnBar.Visible = true
			returnBar.Size = UDim2.new(0, 504, 0, 54)
			returnBar.Position = UDim2.new(0.5, 0, 1, -14)
			hubBtn.Size = UDim2.new(0, 236, 0, 38)
			hubBtn.Position = UDim2.new(0, 10, 0.5, -19)
			hubBtnLbl.Text = string.format("<< HUB LOBBY (%ds)", math.max(0, st.timer or 0))

			rematchBtn.Visible = true
			local votes = st.rematchVotes or 0
			local voted = (st.rematchVoted == true)
			setRematchTheme(voted and "EMERALD" or "DIAMOND", MC.White)
			rematchBtnLbl.Text = voted
				and string.format("VOTED REMATCH [%d/%d]", votes, minP)
				or string.format("PLAY AGAIN [%d/%d]", votes, minP)
		elseif sm == "MATCH" and (ph == "MINING" or ph == "TRIAL") and rl == "SPECTATOR" then
			-- Eliminated / banned spectator on an isolated Match Server can hop back to Hub anytime!
			returnBar.Visible = true
			returnBar.Size = UDim2.new(0, 246, 0, 50)
			returnBar.Position = UDim2.new(1, -14, 1, -14)
			returnBar.AnchorPoint = Vector2.new(1, 1)
			hubBtn.Size = UDim2.new(1, -16, 0, 34)
			hubBtn.Position = UDim2.new(0, 8, 0.5, -17)
			hubBtnLbl.Text = "<< RETURN TO HUB"
			rematchBtn.Visible = false
			return
		else
			returnBar.Visible = false
		end
		returnBar.AnchorPoint = Vector2.new(0.5, 1)
	end
end

settingsToggleBtn.Activated:Connect(function()
	setSettingsModalOpen(not settingsModal.Visible)
	AudioHelper.Play2D("UiClick", 0.5)
end)

AudioHelper.OnMusicTrackChanged(function(playlistKey, trackName)
	refreshSettingsUI()
	if clientSettings.trackAlerts and not AudioHelper.IsMusicMuted() and trackName ~= "" then
		showAlert("NOW PLAYING [" .. playlistKey .. "]: " .. string.upper(trackName), MC.Digger)
	end
end)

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
	if settingsModal.Visible then setSettingsModalOpen(false) end
	AudioHelper.Play2D("UiClick", 0.4)
end)

UserInputService.InputBegan:Connect(function(input)
	if (traderModal.Visible or shopModal.Visible or settingsModal.Visible) and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Tab) then
		if traderModal.Visible then setTraderModalOpen(false) end
		if shopModal.Visible then setShopModalOpen(false) end
		if settingsModal.Visible then setSettingsModalOpen(false) end
	end
end)

task.spawn(function()
	local lobby = Workspace:WaitForChild("Lobby", 10)
	local stall = lobby and lobby:WaitForChild("ShopStall", 10)
	local disp = stall and stall:WaitForChild("ShopPromptPart", 10)
	local prompt = disp and disp:WaitForChild("OpenShopPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Triggered:Connect(function()
			if currentState.role ~= "LOBBY" and currentState.role ~= "SPECTATOR" then return end
			setShopModalOpen(true)
			AudioHelper.Play2D("UiClick", 0.5)
		end)
	end
end)

-- ============================================================
-- 7C. MINECRAFT CUSTOM 3D PROXIMITY PROMPT OVERLAY ([E] INTERACT)
-- ============================================================
local activeShownPrompt: ProximityPrompt? = nil

local mcPromptBillboard = Instance.new("BillboardGui")
mcPromptBillboard.Name = "McProximityPromptGui"
mcPromptBillboard.Size = UDim2.fromOffset(234, 52)
mcPromptBillboard.StudsOffset = Vector3.new(0, 1.35, 0)
mcPromptBillboard.AlwaysOnTop = true
mcPromptBillboard.LightInfluence = 0
mcPromptBillboard.Active = true
mcPromptBillboard.Enabled = false
mcPromptBillboard.ResetOnSpawn = false
mcPromptBillboard.Parent = playerGui

local mcPromptBox, mcPromptRim = makeTooltipBox(mcPromptBillboard, "PromptPlaque", UDim2.fromScale(1, 1), UDim2.new(), MC.Emerald)
local mcPromptScale = ensureScale(mcPromptBox)

local mcKeyBtn, mcKeyLbl = makeMcButton(mcPromptBox, "KeyCap", UDim2.new(0, 36, 0, 36), UDim2.new(0, 8, 0.5, -18), "E", "STONE", 16, MC.HoverYel)
mcKeyBtn.ZIndex = 5

local mcObjLbl = pixelLabel(mcPromptBox, "ObjectText", UDim2.new(1, -56, 0, 18), UDim2.new(0, 50, 0, 7), "MINE TRADER", MC.Emerald, 13, Enum.TextXAlignment.Left)
mcObjLbl.ZIndex = 5
local mcActLbl = pixelLabel(mcPromptBox, "ActionText", UDim2.new(1, -56, 0, 16), UDim2.new(0, 50, 0, 27), "Open Upgrades", MC.White, 12, Enum.TextXAlignment.Left, true)
mcActLbl.ZIndex = 5

local mcHitBtn = Instance.new("TextButton")
mcHitBtn.Name = "PromptClickArea"
mcHitBtn.Size = UDim2.fromScale(1, 1)
mcHitBtn.BackgroundTransparency = 1
mcHitBtn.Text = ""
mcHitBtn.ZIndex = 8
mcHitBtn.Parent = mcPromptBox

mcHitBtn.Activated:Connect(function()
	local pr = activeShownPrompt
	if pr and pr.Parent then
		pulsePop(mcPromptBox, 1.08, 0.16)
		pr:InputHoldBegin()
		task.delay(0.05, function()
			if pr and pr.Parent then
				pr:InputHoldEnd()
			end
		end)
	end
end)

ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then return end
	local adornee = prompt.Parent
	if adornee and (adornee:IsA("BasePart") or adornee:IsA("Attachment") or adornee:IsA("Model")) then
		activeShownPrompt = prompt
		mcPromptBillboard.Adornee = adornee
		local objTxt = string.upper(prompt.ObjectText ~= "" and prompt.ObjectText or "INTERACT")
		local actTxt = (prompt.ActionText ~= "" and prompt.ActionText or "Use")
		local accent = MC.Emerald
		if string.find(objTxt, "SHREDDER", 1, true) then
			accent = MC.Gold
		elseif string.find(objTxt, "SHOP", 1, true) then
			accent = MC.Gold
		end
		mcPromptRim.Color = accent
		mcObjLbl.Text = objTxt
		mcObjLbl.TextColor3 = accent
		mcActLbl.Text = actTxt
		if inputType == Enum.ProximityPromptInputType.Touch then
			mcKeyLbl.Text = "TAP"
		else
			local kn = prompt.KeyboardKeyCode.Name
			mcKeyLbl.Text = (#kn <= 3) and kn or "E"
		end
		mcPromptBillboard.Enabled = true
		mcPromptScale.Scale = 0.86
		TweenService:Create(mcPromptScale, TWEEN_SPRING, {Scale = 1}):Play()
	end
end)

ProximityPromptService.PromptHidden:Connect(function(prompt)
	if activeShownPrompt == prompt then
		activeShownPrompt = nil
		mcPromptBillboard.Enabled = false
		mcPromptBillboard.Adornee = nil
	end
end)

local function hookTraderPrompt(inst: Instance)
	if inst:IsA("ProximityPrompt") and inst.Name == "TraderOpenPrompt" then
		inst.Style = Enum.ProximityPromptStyle.Custom
		activeTraderPrompt = inst
		inst.Triggered:Connect(function()
			if currentState.phase ~= "MINING" then return end
			if currentState.role == "ADMIN" then
				showAlert("MINERS BUY GEAR HERE - WATCH WHO VISITS!", MC.Digger)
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
-- 8. MINECRAFT SCOREBOARD ADMIN TELEMETRY ROWS
-- ============================================================
local function rebuildAdminMiniList()
	for _, c in miniList:GetChildren() do
		if c:IsA("Frame") then c:Destroy() end
	end
	local suspects = currentState.suspects or {}
	local n = #suspects
	miniDivider.Visible = (n > 0)
	miniList.Visible = (n > 0)
	local listH = (n > 0) and (n * 22 + (n - 1) * 3) or 0
	miniList.Size = UDim2.new(1, 0, 0, listH)
	local totalH = 8 + 20 + ((n > 0) and (6 + 2 + 6 + listH) or 0) + 9
	adminMini.Size = UDim2.new(0, 242, 0, totalH)

	for idx, s in ipairs(suspects) do
		local t = latestTelemetryById[s.id]
		local flagged = t and (t.baitOres > 0 or t.reportedActive)
		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, 0, 0, 22)
		row.BackgroundColor3 = flagged and Color3.fromRGB(110, 20, 28) or Color3.fromRGB(26, 22, 38)
		row.BackgroundTransparency = 0.15
		row.BorderSizePixel = 0
		row.ZIndex = 4
		row.Parent = miniList
		if flagged then
			miterStroke(row, MC.Admin, 1.5, 0.1)
		end

		local prefix = (t and t.reportedActive) and "[!] " or ""
		local nameLbl = pixelLabel(row, "Name", UDim2.new(0.46, -6, 1, -4), UDim2.new(0, 5, 0, 2),
			prefix .. s.name, flagged and MC.HoverYel or MC.White, 11, Enum.TextXAlignment.Left, true)
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 5

		local statText = t and string.format("R:%d %.1f/s B:%d", t.rareOres, t.peakBpm, t.baitOres) or "SCAN..."
		local statsLbl = pixelLabel(row, "Stats", UDim2.new(0.54, -6, 1, -4), UDim2.new(0.46, 0, 0, 2),
			statText, (t and (flagged or t.peakBpm >= 2.0)) and MC.Admin or MC.Muted, 11, Enum.TextXAlignment.Right, true)
		statsLbl.ZIndex = 5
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

	-- Full-Bag Smooth 360° Minecraft Compass Waypoint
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

			local function setArrowCol(c: Color3)
				for _, seg in ipairs(arrowParts) do
					seg.BackgroundColor3 = c
				end
			end

			if distStuds <= 13 then
				displayedArrowAngle = lerpAngleDeg(displayedArrowAngle, 0, math.min(1, dt * 16))
				arrowPivot.Rotation = displayedArrowAngle
				guideTitle.Text = "PRESS [E] TO DEPOSIT ORES"
				guideTitle.TextColor3 = MC.Emerald
				guideSub.Text = "Adds to Team Quota & Match Gold"
				shredderGuideStroke.Color = MC.Emerald
				setArrowCol(MC.Emerald)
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
				local elevHint = (dy > 6) and "^ HIGHER LEVEL"
					or ((dy < -6) and "v LOWER LEVEL" or "> SAME LEVEL")
				guideTitle.Text = "BAG FULL! GO TO SHREDDER"
				guideTitle.TextColor3 = MC.Gold
				guideSub.Text = string.format("%dm away  |  %s", distMeters, elevHint)
				local pCol = Color3.fromRGB(255, 190 + math.floor(pulse * 55), 42)
				shredderGuideStroke.Color = pCol
				setArrowCol(pCol)
			end
		end
	end

	local guideY = bannerShownVisible and 98 or 66
	shredderGuide.Position = UDim2.new(0.5, 0, 0, guideY)
	if showGuide ~= wasGuideShown then
		wasGuideShown = showGuide
		if showGuide then
			shredderGuide.Visible = true
			shredderGuideScale.Scale = 0.88
			TweenService:Create(shredderGuideScale, TWEEN_SPRING, {Scale = 1}):Play()
		else
			shredderGuide.Visible = false
		end
	end

	-- Suspect Hover Target Tooltip
	local hovId = localPlayer:GetAttribute("HoveredTargetId")
	local hovName = localPlayer:GetAttribute("HoveredTargetName")
	local hasHover = inMining and hovId ~= nil and hovId ~= ""

	if hasHover and (role == "ADMIN" or role == "DIGGER") then
		if not wasHoverShown then
			wasHoverShown = true
			targetPillScale.Scale = 0.90
			TweenService:Create(targetPillScale, TWEEN_SPRING, {Scale = 1}):Play()
		end
		targetBox.Visible = true
		if role == "ADMIN" then
			local tcd = math.max(0, (currentState.trialCooldown or 0) - elapsed)
			if tcd > 0.1 then
				targetPill.Text = string.format("%s  [READY IN %dS]", tostring(hovName), math.ceil(tcd))
				targetBoxRim.Color = MC.Muted
			else
				local hint = (UserInputService.PreferredInput == Enum.PreferredInput.Touch) and "TAP SMASH" or "CLICK TO SMASH"
				targetPill.Text = string.format(">> %s : %s <<", tostring(hovName), hint)
				targetBoxRim.Color = MC.Admin
			end
		else
			local rcd = math.max(0, (currentState.reportCooldown or 0) - elapsed)
			if rcd > 0.1 then
				targetPill.Text = string.format("%s  [REPORT %dS]", tostring(hovName), math.ceil(rcd))
				targetBoxRim.Color = MC.Muted
			else
				targetPill.Text = string.format("%s  ->  [R] REPORT", tostring(hovName))
				targetBoxRim.Color = MC.Gold
			end
		end
	else
		wasHoverShown = false
		targetBox.Visible = false
	end

	if not hotbar.Visible then return end

	local function checkCooldownFinishPop(slot: SlotRef, onCd: boolean)
		local prev = slotWasOnCooldown[slot.Id] == true
		slotWasOnCooldown[slot.Id] = onCd
		if prev and not onCd then
			pulsePop(slot.Button, 1.14, 0.22)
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
					slot.Button.BackgroundColor3 = Color3.fromRGB(52, 64, 82)
					slot.SelectorStroke.Thickness = 3
					slot.SelectorStroke.Color = MC.White
					slot.SelectorStroke.Transparency = 0
					slot.ActiveBar.Visible = true
					slot.ActiveBar.Size = UDim2.new(math.clamp(activeLeft / math.max(1, ab.duration), 0, 1), -4, 0, 4)
					slot.Overlay.Visible = false
					slot.TimerLbl.Visible = true
					slot.TimerLbl.Text = string.format("%.1fs", activeLeft)
					slot.TimerLbl.TextColor3 = MC.HoverYel
				elseif isCd then
					slot.Button.BackgroundColor3 = Color3.fromRGB(24, 25, 32)
					slot.SelectorStroke.Thickness = 1.5
					slot.SelectorStroke.Color = MC.Black
					slot.SelectorStroke.Transparency = 0.2
					slot.ActiveBar.Visible = false
					slot.Overlay.Visible = true
					slot.Overlay.Size = UDim2.fromScale(1, math.clamp(cdLeft / math.max(1, ab.cooldown), 0, 1))
					slot.TimerLbl.Visible = true
					slot.TimerLbl.Text = tostring(math.ceil(cdLeft))
					slot.TimerLbl.TextColor3 = MC.White
				else
					slot.Button.BackgroundColor3 = MC.SlotBg
					slot.SelectorStroke.Thickness = 2
					slot.SelectorStroke.Color = slot.Accent
					slot.SelectorStroke.Transparency = 0.15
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
			sm.TimerLbl.Text = tostring(math.ceil(tcd))
			sm.SelectorStroke.Color = MC.Black
			sm.Button.BackgroundColor3 = Color3.fromRGB(24, 25, 32)
		else
			sm.Overlay.Visible = false
			sm.TimerLbl.Visible = false
			sm.Button.BackgroundColor3 = hasHover and Color3.fromRGB(118, 24, 30) or MC.SlotBg
			sm.SelectorStroke.Color = hasHover and MC.White or sm.Accent
			sm.SelectorStroke.Thickness = hasHover and 3 or 2
		end

		local vn = abilitySlots.Vanish
		local isVan = (currentState.adminVanished == true)
		AbilityIconFactory.StepIconMotion(vn.IconModel, now, vn.PhaseOffset, isVan, false)
		vn.Button.BackgroundColor3 = isVan and Color3.fromRGB(36, 72, 96) or MC.SlotBg
		vn.SelectorStroke.Color = isVan and MC.White or vn.Accent
		vn.SelectorStroke.Thickness = isVan and 3 or 2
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
			bt.TimerLbl.Text = tostring(math.ceil(bcd))
			bt.SelectorStroke.Color = MC.Black
		else
			bt.Overlay.Visible = false
			bt.TimerLbl.Visible = false
			bt.SelectorStroke.Color = bt.Accent
		end

		local tr = abilitySlots.Trails
		AbilityIconFactory.StepIconMotion(tr.IconModel, now, tr.PhaseOffset, trailsEnabled, false)
		tr.Button.BackgroundColor3 = trailsEnabled and Color3.fromRGB(30, 66, 44) or MC.SlotBg
		tr.SelectorStroke.Color = trailsEnabled and MC.Emerald or MC.Black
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
			rp.TimerLbl.Text = tostring(math.ceil(rcd))
			rp.SelectorStroke.Color = MC.Black
			rp.Button.BackgroundColor3 = Color3.fromRGB(24, 25, 32)
		else
			rp.Overlay.Visible = false
			rp.TimerLbl.Visible = false
			rp.Button.BackgroundColor3 = hasHover and Color3.fromRGB(128, 56, 20) or MC.SlotBg
			rp.SelectorStroke.Color = hasHover and MC.White or rp.Accent
			rp.SelectorStroke.Thickness = hasHover and 3 or 2
		end
	end
end)

-- ============================================================
-- 10. REMOTE LISTENERS & STATE UPDATES
-- ============================================================
local PHASE_DISPLAY: {[string]: string} = {
	INTERMISSION  = "HUB",
	MATCH_ARRIVAL = "READY",
	MINING        = "MINE",
	TRIAL         = "COURT",
	ROUND_END     = "END",
}

local PHASE_MAX_DURATION: {[string]: number} = {
	INTERMISSION  = GameConfig.PORTAL_COUNTDOWN_TIME or 12,
	MATCH_ARRIVAL = GameConfig.MATCH_ARRIVAL_TIMEOUT or 15,
	MINING        = GameConfig.ROUND_TIME or 600,
	TRIAL         = GameConfig.TRIAL_TIME or 18,
	ROUND_END     = GameConfig.MATCH_RETURN_TIME or 12,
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
	timerLabel.TextColor3 = urgentTimer and MC.Admin or MC.White
	timerChipRim.Color = urgentTimer and MC.Admin or MC.PanelHi
	if urgentTimer and tVal ~= prevTimer then
		pulsePop(timerChip, 1.09, 0.18)
	end

	updateSmartBanner(st.banner or "", st.phase)

	local roleAccent = MC.Lobby
	local activeIconKey = "LOBBY"
	if st.role == "ADMIN" then
		rolePill.Text = "ADMIN"
		roleAccent = MC.Admin
		activeIconKey = "ADMIN"
	elseif st.role == "CHEATER" then
		rolePill.Text = "CHEATER"
		roleAccent = MC.Cheater
		activeIconKey = "CHEATER"
	elseif st.role == "DIGGER" then
		rolePill.Text = "DIGGER"
		roleAccent = MC.Digger
		activeIconKey = "DIGGER"
	else
		rolePill.Text = "LOBBY"
		roleAccent = MC.Lobby
		activeIconKey = "LOBBY"
	end
	rolePill.TextColor3 = roleAccent
	roleBoxRim.Color = roleAccent
	for k, ic in pairs(roleIcons) do
		ic.Visible = (k == activeIconKey)
	end

	local maxDur = math.max(1, PHASE_MAX_DURATION[st.phase] or 60)
	local bossRatio = math.clamp(tVal / maxDur, 0, 1)
	bossBarFill.BackgroundColor3 = urgentTimer and MC.Admin or roleAccent
	TweenService:Create(bossBarFill, TWEEN_SMOOTH, {Size = UDim2.fromScale(bossRatio, 1)}):Play()

	if st.role ~= lastRoleSeen then
		lastRoleSeen = st.role
		pulsePop(roleBox, 1.12, 0.24)
	end

	local isHubMode = ((st.serverMode or "HUB") == "HUB")
	local canUseLobbyShop = isHubMode and (st.role == "LOBBY" or st.role == "SPECTATOR")
	lobbyBar.Visible = false
	shopToggleBtn.Visible = canUseLobbyShop
	updateMatchServerHUD(st)

	queueBox.Visible = (isHubMode and st.phase == "INTERMISSION")
	if queueBox.Visible then
		local qCount = st.queueCount or 0
		local myPid = st.portalId or 0
		local pTimer = st.portalTimer or (GameConfig.PORTAL_COUNTDOWN_TIME or 12)
		local minP = st.minRoundPlayers or (GameConfig.MIN_PLAYERS_TO_START or 3)
		local maxP = st.maxRoundPlayers or (GameConfig.MAX_ROUND_PLAYERS or 10)
		local inQ = (st.inQueue == true and myPid > 0)
		if lastInQueueSeen ~= nil and inQ ~= lastInQueueSeen then
			pulsePop(queueBox, 1.07, 0.22)
		end
		lastInQueueSeen = inQ

		local armedRole = (currentProfile.ActiveGuaranteedRole or "")
		local armedTokens = (armedRole ~= "" and currentProfile.RoleTokens and currentProfile.RoleTokens[armedRole]) or 0
		local armedSuffix = (armedTokens > 0) and ("  |  100% " .. armedRole .. "!") or ""

		if inQ then
			if qCount < minP then
				queueStatusLbl.Text = string.format("IN PORTAL #%d [%d/%d] — NEED %d MORE%s", myPid, qCount, minP, minP - qCount, armedSuffix)
				queueStatusLbl.TextColor3 = (armedTokens > 0) and MC.Gold or MC.HoverYel
				queuePillStroke.Color = MC.Gold
			else
				queueStatusLbl.Text = string.format("PORTAL #%d TELEPORTING IN %ds  [%d/%d]%s", myPid, pTimer, qCount, maxP, armedSuffix)
				queueStatusLbl.TextColor3 = (armedTokens > 0) and MC.Gold or MC.XpGreen
				queuePillStroke.Color = (armedTokens > 0) and MC.Gold or MC.Emerald
			end
		else
			local ps = st.portalsSummary
			if type(ps) == "table" and #ps >= 3 then
				queueStatusLbl.Text = string.format("MATCH PORTALS:  #1 [%d/%d]   #2 [%d/%d]   #3 [%d/%d]%s",
					ps[1].count or 0, maxP, ps[2].count or 0, maxP, ps[3].count or 0, maxP, armedSuffix)
			else
				queueStatusLbl.Text = string.format("ENTER ANY MATCH PORTAL (#1 - #3)  [MIN %d]%s", minP, armedSuffix)
			end
			queueStatusLbl.TextColor3 = MC.HoverYel
			queuePillStroke.Color = MC.Gold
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
		ref.SetTheme(selected and ref.ActiveTheme or "DARK", selected and MC.HoverYel or MC.Muted)
		ref.Stroke.Color = selected and MC.White or MC.Black
	end

	local inMining = (st.phase == "MINING")
	local enteringMining = (inMining and lastPhaseSeen ~= "MINING")
	lastPhaseSeen = st.phase

	local showHotbar = inMining and (st.role == "CHEATER" or st.role == "ADMIN" or st.role == "DIGGER")
	hotbar.Visible = showHotbar
	if st.role == "ADMIN" then
		hotbar.Size = UDim2.new(0, 312, 0, 82)
	elseif st.role == "CHEATER" then
		hotbar.Size = UDim2.new(0, 236, 0, 82)
	else
		hotbar.Size = UDim2.new(0, 84, 0, 82)
	end
	if enteringMining and showHotbar then
		hotbar.Position = UDim2.new(0.5, 0, 1, 36)
		TweenService:Create(hotbar, TWEEN_SPRING, {Position = UDim2.new(0.5, 0, 1, -12)}):Play()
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
	local inLobbyNow = isLocalPlayerInLobby()
	local quickWasVis = quickRolePanel.Visible
	quickRolePanel.Visible = inLobbyNow
	quickRolePanel.Position = UDim2.new(1, -14, 0.42, 0)
	if quickWasVis ~= inLobbyNow and shopModal.Visible then
		rebuildShop()
	end

	local showTeamQuota = inMining and (st.role == "CHEATER" or st.role == "DIGGER") and (st.teamQuotaTarget ~= nil)
	quotaFrame.Visible = showTeamQuota
	matchGearBar.Visible = showTeamQuota
	inventoryFrame.Visible = (inMining and (st.role == "CHEATER" or st.role == "DIGGER"))

	if enteringMining then
		lastTeamProgSeen = -1
		prevInvCount = 0
		if showTeamQuota then
			quotaFrame.Position = UDim2.new(0, -40, 1, -14)
			TweenService:Create(quotaFrame, TWEEN_SPRING, {Position = UDim2.new(0, 14, 1, -14)}):Play()
		end
		if inventoryFrame.Visible then
			inventoryFrame.Position = UDim2.new(1, 40, 1, -14)
			TweenService:Create(inventoryFrame, TWEEN_SPRING, {Position = UDim2.new(1, -14, 1, -14)}):Play()
		end
	end

	if showTeamQuota then
		local teamProg = st.teamQuotaProgress or 0
		local teamGoal = math.max(1, st.teamQuotaTarget or 1)
		local teamCount = st.teamMemberCount or 1
		local ratio = math.clamp(teamProg / teamGoal, 0, 1)
		local barCol = (st.role == "CHEATER") and MC.Cheater or MC.XpGreen

		quotaFill.BackgroundColor3 = barCol
		quotaText.TextColor3 = barCol
		quotaFracText.TextColor3 = MC.HoverYel
		quotaFracText.Text = string.format("%s/%s", formatNumber(teamProg), formatNumber(teamGoal))
		TweenService:Create(quotaFill, TWEEN_SMOOTH, {Size = UDim2.fromScale(ratio, 1)}):Play()

		if lastTeamProgSeen >= 0 and teamProg > lastTeamProgSeen then
			pulsePop(quotaFracText, 1.16, 0.24)
		end
		lastTeamProgSeen = teamProg

		if st.role == "CHEATER" then
			quotaText.Text = (teamCount > 1) and string.format("CHEATERS (%d)", teamCount) or "CHEATER QUOTA"
		else
			quotaText.Text = string.format("TEAM QUOTA (%d)", teamCount)
		end

		local curGold = st.roundGold or 0
		goldChip.Text = formatNumber(curGold)
		if lastGoldSeen ~= nil and curGold ~= lastGoldSeen then
			pulsePop(goldSlot, 1.10, 0.22)
		end
		lastGoldSeen = curGold

		local rawPick = st.roundPickaxe or "WoodPickaxe"
		local pickShort = string.upper(string.gsub(rawPick, "Pickaxe", ""))
		local pickCol = PICKAXE_COLORS[rawPick] or MC.White
		pickChip.Text = pickShort
		pickChip.TextColor3 = pickCol
		for _, hp in ipairs(pickSpriteHeadParts) do
			hp.BackgroundColor3 = pickCol
		end
		youContribLbl.Text = "+" .. formatNumber(st.roundCoins or 0)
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
	local maxStrikes = math.clamp(st.maxStrikes or 2, 1, MAX_HEARTS_UI)
	for i = 1, MAX_HEARTS_UI do
		local hr = heartRefs[i]
		hr.Slot.Visible = (i <= maxStrikes)
		hr.Full.Visible = (i <= curStrikes)
		hr.Empty.Visible = (i > curStrikes)
	end
	if lastStrikesSeen ~= nil and curStrikes < lastStrikesSeen then
		pulsePop(heartsHeader, 1.18, 0.28)
	end
	lastStrikesSeen = curStrikes

	if adminMini.Visible then
		rebuildAdminMiniList()
	end
end)

ProfileSync.OnClientEvent:Connect(function(prof)
	local newCoins = prof.Coins or 0
	if lastCoinsSeen ~= nil and newCoins > lastCoinsSeen then
		pulsePop(coinsChip, 1.14, 0.24)
	end
	lastCoinsSeen = newCoins
	currentProfile = prof
	coinsLabel.Text = formatNumber(newCoins)
	devToggleBtn.Visible = (prof.IsDev == true) or RunService:IsStudio()
	refreshQuickRoleButtons()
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
	local rimCol = MC.Admin
	if alert.kind == "BAIT_PLACED" then
		rimCol = MC.Cheater
	elseif alert.kind == "SHRED" or alert.kind == "UPGRADE" or alert.kind == "QUEUE" then
		rimCol = MC.Emerald
	elseif alert.kind == "INFO" then
		rimCol = MC.Digger
	end
	showAlert(tostring(alert.text or ""), rimCol)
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
		TweenService:Create(courtBar, TWEEN_SPRING, {Position = UDim2.new(0.5, 0, 1, -14)}):Play()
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
		voteStatusLbl.Text = string.upper(data.verdict)
	elseif isAccused then
		voteStatusLbl.Text = "ON TRIAL! USE EMOTES BELOW!"
	else
		voteStatusLbl.Text = string.format("%d GUILTY   VS   %d INNOCENT", g, inn)
	end
end)

PlaySFX.OnClientEvent:Connect(function(sfxKey, worldPos)
	if typeof(worldPos) == "Vector3" then
		AudioHelper.Play3D(sfxKey, worldPos, 0.75)
	else
		AudioHelper.Play2D(sfxKey, 0.75)
	end
end)

-- Quick Music Mute/Unmute Toggle Button Handler (synced with Settings Modal!)
musicToggleBtn.MouseButton1Click:Connect(function()
	AudioHelper.Play2D("UiClick", 0.65)
	local nowMuted = AudioHelper.ToggleMusicMuted()
	if not nowMuted and clientSettings.musicVol <= 0.01 then
		clientSettings.musicVol = AudioHelper.GetMusicVolume()
		musicVolSlider.SetValue(math.floor(clientSettings.musicVol * 100 + 0.5), false)
	end
	refreshSettingsUI()
	pulsePop(musicToggleBtn, 1.12, 0.20)
	if nowMuted then
		showAlert("MUSIC MUTED", MC.Muted)
	else
		local st = AudioHelper.GetMusicStatus()
		local label = (st.trackName ~= "") and ("MUSIC ON: " .. string.upper(st.trackName)) or "MUSIC ON"
		showAlert(label, MC.Digger)
	end
end)
