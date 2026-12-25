-- Generates crisp handcrafted 3D voxel ability icons rendered inside ViewportFrames
-- Supports lightweight live 3D idle bobbing & active/hover spin animation!
local AbilityIconFactory = {}

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, trans: number?, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Transparency = trans or 0
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildIconModel(iconId: string): (Model, Vector3, Vector3)
	local m = Instance.new("Model")
	m.Name = "Icon_" .. iconId
	local root = part(m, Vector3.new(0.1, 0.1, 0.1), CFrame.identity, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	root.Name = "PivotRoot"
	m.PrimaryPart = root

	if iconId == "XRay" then
		local cyan = Color3.fromRGB(45, 242, 255)
		local deep = Color3.fromRGB(16, 150, 205)
		local white = Color3.fromRGB(225, 255, 255)
		part(m, Vector3.new(1.5, 1.5, 1.5), CFrame.Angles(math.rad(45), math.rad(45), 0), deep, Enum.Material.Ice)
		part(m, Vector3.new(1.15, 1.15, 1.15), CFrame.Angles(math.rad(45), math.rad(45), math.rad(25)), cyan, Enum.Material.Neon)
		part(m, Vector3.new(3.4, 0.26, 0.28), CFrame.new(0, 1.45, 0), white, Enum.Material.Neon)
		part(m, Vector3.new(3.4, 0.26, 0.28), CFrame.new(0, -1.45, 0), white, Enum.Material.Neon)
		part(m, Vector3.new(0.26, 1.18, 0.28), CFrame.new(-1.85, 0.85, 0) * CFrame.Angles(0, 0, math.rad(-35)), cyan, Enum.Material.Neon)
		part(m, Vector3.new(0.26, 1.18, 0.28), CFrame.new(1.85, 0.85, 0) * CFrame.Angles(0, 0, math.rad(35)), cyan, Enum.Material.Neon)
		part(m, Vector3.new(0.26, 1.18, 0.28), CFrame.new(-1.85, -0.85, 0) * CFrame.Angles(0, 0, math.rad(35)), cyan, Enum.Material.Neon)
		part(m, Vector3.new(0.26, 1.18, 0.28), CFrame.new(1.85, -0.85, 0) * CFrame.Angles(0, 0, math.rad(-35)), cyan, Enum.Material.Neon)
		return m, Vector3.new(0, 0.35, 5.25), Vector3.zero

	elseif iconId == "FastMine" then
		local tilt = CFrame.Angles(0, 0, math.rad(-38))
		part(m, Vector3.new(0.38, 3.2, 0.38), tilt * CFrame.new(0, -0.2, 0), Color3.fromRGB(150, 95, 45), Enum.Material.Wood)
		part(m, Vector3.new(2.2, 0.52, 0.45), tilt * CFrame.new(0, 1.35, 0), Color3.fromRGB(255, 145, 30), Enum.Material.Neon)
		part(m, Vector3.new(0.7, 0.45, 0.42), tilt * CFrame.new(-1.25, 1.0, 0) * CFrame.Angles(0, 0, math.rad(35)), Color3.fromRGB(255, 210, 50), Enum.Material.Neon)
		part(m, Vector3.new(0.7, 0.45, 0.42), tilt * CFrame.new(1.25, 1.0, 0) * CFrame.Angles(0, 0, math.rad(-35)), Color3.fromRGB(255, 210, 50), Enum.Material.Neon)
		part(m, Vector3.new(1.4, 0.22, 0.22), CFrame.new(-1.3, -0.9, -0.4) * CFrame.Angles(0, 0, math.rad(25)), Color3.fromRGB(255, 235, 95), Enum.Material.Neon)
		part(m, Vector3.new(1.1, 0.22, 0.22), CFrame.new(-1.5, -0.2, -0.4) * CFrame.Angles(0, 0, math.rad(25)), Color3.fromRGB(255, 120, 35), Enum.Material.Neon)
		return m, Vector3.new(0.3, 0.2, 5.15), Vector3.new(0, 0.2, 0)

	elseif iconId == "SpeedReach" then
		local purp = Color3.fromRGB(195, 80, 255)
		local pink = Color3.fromRGB(255, 95, 225)
		local white = Color3.fromRGB(245, 220, 255)
		for i = -1, 1 do
			local x = i * 1.15
			local col = (i == 1) and white or ((i == 0) and pink or purp)
			part(m, Vector3.new(0.38, 1.7, 0.4), CFrame.new(x, 0.55, 0) * CFrame.Angles(0, 0, math.rad(42)), col, Enum.Material.Neon)
			part(m, Vector3.new(0.38, 1.7, 0.4), CFrame.new(x, -0.55, 0) * CFrame.Angles(0, 0, math.rad(-42)), col, Enum.Material.Neon)
		end
		return m, Vector3.new(0, 0.3, 5.25), Vector3.zero

	elseif iconId == "Vanish" then
		local ghostCol = Color3.fromRGB(120, 230, 255)
		local eyeCol = Color3.fromRGB(18, 28, 45)
		part(m, Vector3.new(2.1, 2.0, 1.4), CFrame.new(0, 0.45, 0), ghostCol, Enum.Material.Neon, 0.15)
		part(m, Vector3.new(0.62, 0.9, 1.2), CFrame.new(-0.74, -0.75, 0), ghostCol, Enum.Material.Neon, 0.25)
		part(m, Vector3.new(0.62, 1.1, 1.2), CFrame.new(0, -0.85, 0), ghostCol, Enum.Material.Neon, 0.25)
		part(m, Vector3.new(0.62, 0.9, 1.2), CFrame.new(0.74, -0.75, 0), ghostCol, Enum.Material.Neon, 0.25)
		part(m, Vector3.new(0.42, 0.55, 0.3), CFrame.new(-0.48, 0.65, 0.72), eyeCol, Enum.Material.SmoothPlastic)
		part(m, Vector3.new(0.42, 0.55, 0.3), CFrame.new(0.48, 0.65, 0.72), eyeCol, Enum.Material.SmoothPlastic)
		return m, Vector3.new(0.45, 0.38, 5.05), Vector3.new(0, 0.1, 0)

	elseif iconId == "BaitVein" then
		local dia = Color3.fromRGB(50, 240, 255)
		local trap = Color3.fromRGB(255, 65, 225)
		local gold = Color3.fromRGB(255, 215, 65)
		part(m, Vector3.new(1.0, 1.0, 1.0), CFrame.new(-0.45, -0.25, 0) * CFrame.Angles(math.rad(20), math.rad(35), 0), dia, Enum.Material.Neon)
		part(m, Vector3.new(0.95, 0.95, 0.95), CFrame.new(0.55, -0.35, 0.25) * CFrame.Angles(math.rad(-15), math.rad(20), 0), Color3.fromRGB(24, 185, 235), Enum.Material.Ice)
		part(m, Vector3.new(0.9, 0.9, 0.9), CFrame.new(0.05, 0.6, -0.15) * CFrame.Angles(math.rad(35), math.rad(45), 0), dia, Enum.Material.Neon)
		part(m, Vector3.new(3.2, 0.24, 0.24), CFrame.new(0, 1.65, 0.4), trap, Enum.Material.Neon)
		part(m, Vector3.new(3.2, 0.24, 0.24), CFrame.new(0, -1.65, 0.4), trap, Enum.Material.Neon)
		part(m, Vector3.new(0.24, 3.2, 0.24), CFrame.new(-1.65, 0, 0.4), gold, Enum.Material.Neon)
		part(m, Vector3.new(0.24, 3.2, 0.24), CFrame.new(1.65, 0, 0.4), gold, Enum.Material.Neon)
		return m, Vector3.new(0.4, 0.5, 5.45), Vector3.zero

	elseif iconId == "Trails" then
		local c1 = Color3.fromRGB(65, 255, 145)
		local c2 = Color3.fromRGB(55, 230, 255)
		local p1 = Vector3.new(-1.3, -1.1, 0)
		local p2 = Vector3.new(0, 0.1, 0)
		local p3 = Vector3.new(1.3, 1.2, 0)
		part(m, Vector3.new(0.95, 0.95, 0.95), CFrame.new(p1), c1, Enum.Material.Neon, 0, Enum.PartType.Ball)
		part(m, Vector3.new(0.95, 0.95, 0.95), CFrame.new(p2), c2, Enum.Material.Neon, 0, Enum.PartType.Ball)
		part(m, Vector3.new(1.15, 1.15, 1.15), CFrame.new(p3), Color3.fromRGB(255, 220, 75), Enum.Material.Neon, 0, Enum.PartType.Ball)
		part(m, Vector3.new(0.28, 0.28, (p2 - p1).Magnitude), CFrame.lookAt((p1 + p2) * 0.5, p2), c1, Enum.Material.Neon)
		part(m, Vector3.new(0.28, 0.28, (p3 - p2).Magnitude), CFrame.lookAt((p2 + p3) * 0.5, p3), c2, Enum.Material.Neon)
		return m, Vector3.new(0, 0, 5.05), Vector3.zero

	elseif iconId == "BanSmash" then
		local tilt = CFrame.Angles(0, math.rad(25), math.rad(-32))
		part(m, Vector3.new(0.42, 3.0, 0.42), tilt * CFrame.new(0, -0.35, 0), Color3.fromRGB(60, 64, 78), Enum.Material.Metal)
		part(m, Vector3.new(2.5, 1.4, 1.45), tilt * CFrame.new(0, 1.25, 0), Color3.fromRGB(220, 32, 42), Enum.Material.Metal)
		part(m, Vector3.new(0.32, 1.5, 1.55), tilt * CFrame.new(-1.0, 1.25, 0), Color3.fromRGB(255, 205, 52), Enum.Material.Neon)
		part(m, Vector3.new(0.32, 1.5, 1.55), tilt * CFrame.new(1.0, 1.25, 0), Color3.fromRGB(255, 205, 52), Enum.Material.Neon)
		part(m, Vector3.new(1.2, 0.45, 1.52), tilt * CFrame.new(0, 1.25, 0), Color3.fromRGB(255, 80, 80), Enum.Material.Neon)
		return m, Vector3.new(0.2, 0.3, 5.25), Vector3.new(0, 0.25, 0)

	else -- "Report"
		part(m, Vector3.new(2.4, 0.65, 2.4), CFrame.new(0, -1.1, 0), Color3.fromRGB(58, 62, 76), Enum.Material.Metal)
		part(m, Vector3.new(1.75, 1.85, 1.75), CFrame.new(0, 0.15, 0), Color3.fromRGB(255, 55, 55), Enum.Material.Neon)
		part(m, Vector3.new(0.3, 1.1, 0.3), CFrame.new(0, 1.6, 0), Color3.fromRGB(255, 215, 65), Enum.Material.Neon)
		part(m, Vector3.new(0.3, 0.9, 0.3), CFrame.new(-1.4, 1.1, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 215, 65), Enum.Material.Neon)
		part(m, Vector3.new(0.3, 0.9, 0.3), CFrame.new(1.4, 1.1, 0) * CFrame.Angles(0, 0, math.rad(-45)), Color3.fromRGB(255, 215, 65), Enum.Material.Neon)
		return m, Vector3.new(0.4, 0.6, 5.25), Vector3.zero
	end
end

function AbilityIconFactory.CreateViewportIcon(parent: Instance, iconId: string): (ViewportFrame, Model)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "IconViewport"
	vp.Size = UDim2.fromScale(0.88, 0.74)
	vp.Position = UDim2.fromScale(0.06, 0.04)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(200, 214, 240)
	vp.LightColor = Color3.fromRGB(255, 252, 245)
	vp.LightDirection = Vector3.new(-0.8, -1.0, -0.9)
	vp.Parent = parent

	local model, camPos, lookAt = buildIconModel(iconId)
	model.Parent = vp

	local cam = Instance.new("Camera")
	cam.FieldOfView = 43
	cam.CFrame = CFrame.lookAt(camPos, lookAt)
	cam.Parent = vp
	vp.CurrentCamera = cam

	return vp, model
end

function AbilityIconFactory.StepIconMotion(model: Model?, clockNow: number, phaseOffset: number, isActive: boolean, isOnCooldown: boolean)
	if not model or not model.PrimaryPart then return end
	if isOnCooldown then
		model:PivotTo(CFrame.Angles(math.rad(6), 0, 0))
		return
	end
	if isActive then
		local bob = math.sin(clockNow * 5.2 + phaseOffset) * 0.16
		local yaw = math.sin(clockNow * 3.4 + phaseOffset) * math.rad(24)
		local roll = math.cos(clockNow * 4.0 + phaseOffset) * math.rad(7)
		model:PivotTo(CFrame.new(0, bob, 0) * CFrame.Angles(0, yaw, roll))
	else
		local bob = math.sin(clockNow * 2.1 + phaseOffset) * 0.08
		local yaw = math.sin(clockNow * 1.5 + phaseOffset) * math.rad(11)
		model:PivotTo(CFrame.new(0, bob, 0) * CFrame.Angles(0, yaw, 0))
	end
end

return AbilityIconFactory
