--[[
  F3X HERO : کاراکتر انیمه‌ای (طرح اختصاصی) ، همه‌ی قدرت‌ها نمایشی‌اند
  T بیداری  Y عنصر  Z برش  X پرتو  C شهاب  V باران شمشیر
  R مهر آسمان  G جهش  F پرواز (Space بالا ، Ctrl پایین)  B کسوف  N خورشید سیاه
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local Tween = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer
local mouse = player:GetMouse()

local env = (getgenv and getgenv()) or _G
if env.HeroCleanup then pcall(env.HeroCleanup) end

local V3, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local rgb = Color3.fromRGB
local M = Enum.Material
local WHITE, LAMP = rgb(245, 245, 245), rgb(255, 245, 200)
local alive = true
local status

---------------- F3X ----------------
local function findEndpoint()
	for _, place in ipairs({ player.Character, player:FindFirstChild("Backpack") }) do
		for _, tool in ipairs(place:GetChildren()) do
			local api = tool:FindFirstChild("SyncAPI")
			if api then return api:FindFirstChild("ServerEndpoint") end
		end
	end
end

local function f3x(...)
	local remote = findEndpoint()
	if not remote then return nil end
	local ok, result = pcall(remote.InvokeServer, remote, ...)
	if not ok then warn("F3X:", result) return nil end
	return result
end

-- ارسال در دسته‌های ۲۰۰ تایی
local function batch(command, list)
	for i = 1, #list, 200 do
		f3x(command, { table.unpack(list, i, math.min(i + 199, #list)) })
	end
end

-- ساخت همزمان قطعه‌ها و بعد تنظیم گروهی
local function makeParts(specs, progress)
	local out, nextIndex, finished, count = {}, 0, 0, 0
	local workers = math.min(16, #specs)
	for _ = 1, workers do
		task.spawn(function()
			while alive do
				nextIndex += 1
				local i = nextIndex
				if not specs[i] then break end
				out[i] = f3x("CreatePart", specs[i].kind or "Normal", specs[i].cf, workspace)
				count += 1
				if progress then progress(count, #specs) end
			end
			finished += 1
		end)
	end
	while finished < workers do task.wait() end

	local parts, meshAdd, meshSet, lightAdd, lightSet = {}, {}, {}, {}, {}
	local resize, color, material, anchor, collide = {}, {}, {}, {}, {}
	for i, s in ipairs(specs) do
		local p = out[i]
		if p then
			parts[i] = p
			table.insert(resize, { Part = p, Size = s.size, CFrame = s.cf })
			table.insert(color, { Part = p, Color = s.color, UnionColoring = false })
			table.insert(material, { Part = p, Material = s.mat or M.SmoothPlastic,
				Transparency = s.alpha or 0, Reflectance = s.shine or 0 })
			table.insert(anchor, { Part = p, Anchored = true })
			table.insert(collide, { Part = p, CanCollide = false })
			if s.mesh then
				table.insert(meshAdd, { Part = p })
				table.insert(meshSet, { Part = p, MeshType = s.mesh, MeshId = s.meshId,
					TextureId = s.texture, Scale = s.scale })
			end
			if s.light then
				table.insert(lightAdd, { Part = p, LightType = "SpotLight" })
				table.insert(lightSet, { Part = p, LightType = "SpotLight", Face = Enum.NormalId.Front,
					Range = 40, Angle = 70, Brightness = 3, Color = LAMP })
			end
		end
	end
	if #resize > 0 then
		batch("SyncResize", resize)
		batch("SyncColor", color)
		batch("SyncMaterial", material)
		batch("SyncAnchor", anchor)
		batch("SyncCollision", collide)
	end
	if #meshAdd > 0 then
		batch("CreateMeshes", meshAdd)
		batch("SyncMesh", meshSet)
	end
	if #lightAdd > 0 then
		batch("CreateLights", lightAdd)
		batch("SyncLighting", lightSet)
	end
	return parts
end

local CYL, SPH = Enum.MeshType.Cylinder, Enum.MeshType.Sphere
local function add(list, size, cf, color, mat, extra)
	local s = extra and table.clone(extra) or {}
	s.size, s.off, s.color, s.mat = size, cf, color, mat
	table.insert(list, s)
end

-- یک مثلث = حداکثر دو گوه نازک
local function tri(list, a, b, c, color, mat, extra)
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Cross(ac).Magnitude < 0.02 then return end
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local e = extra and table.clone(extra) or {}
	e.kind = "Wedge"
	local d1, d2 = math.abs(ab:Dot(back)), math.abs(ac:Dot(back))
	if d1 > 0.03 then
		add(list, V3(0.06, height, d1), CFrame.fromMatrix((a + b) / 2, right, up, back), color, mat, e)
	end
	if d2 > 0.03 then
		add(list, V3(0.06, height, d2), CFrame.fromMatrix((a + c) / 2, -right, up, -back), color, mat, e)
	end
end

local function quad(list, a, b, c, d, color, mat, extra)
	tri(list, a, b, c, color, mat, extra)
	tri(list, a, c, d, color, mat, extra)
end

local HAIR, HAIR2 = rgb(240, 240, 250), rgb(180, 185, 215)
local COAT, COAT2, GOLD = rgb(18, 16, 24), rgb(34, 30, 44), rgb(230, 180, 60)

-- هر قطعه به Head یا Torso وصل است (bone)، accent یعنی رنگ عنصر را می‌گیرد
local function buildCostume(th)
	local t = {}
	local function piece(bone, size, cf, color, mat, extra)
		local e = extra and table.clone(extra) or {}
		e.bone = bone
		add(t, size, cf, color, mat, e)
	end
	local function face(bone, a, b, c, color, mat, extra)
		local first = #t + 1
		tri(t, a, b, c, color, mat, extra)
		for i = first, #t do t[i].bone = bone end
	end
	-- موی سیخ‌سیخی
	piece("Head", V3(1.36, 0.95, 1.34), CF(0, 0.34, 0.1), HAIR, M.SmoothPlastic, { mesh = SPH })
	local function spike(base, tip, w, color)
		local side = (tip - base):Cross(V3(0, 0, 1))
		if side.Magnitude < 0.1 then side = V3(1, 0, 0) end
		side = side.Unit * w
		local other = (tip - base):Cross(side).Unit * w
		face("Head", base - side, base + side, tip, color, M.SmoothPlastic)
		face("Head", base - other, base + other, tip, color, M.SmoothPlastic)
	end
	for _, s in ipairs({
		{ -0.45, 0.5, 0, -1.25, 0.95, 0.1 }, { 0.45, 0.5, 0, 1.25, 0.95, 0.1 },
		{ -0.25, 0.7, 0, -0.65, 1.6, 0.15 }, { 0.25, 0.7, 0, 0.65, 1.6, 0.15 },
		{ 0, 0.72, 0.1, 0.1, 1.75, 0.35 }, { -0.4, 0.35, 0.4, -1.2, 0.35, 1 },
		{ 0.4, 0.35, 0.4, 1.2, 0.35, 1 }, { 0, 0.5, 0.5, 0, 0.9, 1.45 },
		{ -0.2, 0.2, 0.55, -0.5, -0.25, 1.15 }, { 0.2, 0.2, 0.55, 0.5, -0.25, 1.15 },
		{ -0.3, 0.65, -0.45, -0.5, 0.22, -0.82 }, { 0.05, 0.7, -0.45, -0.12, 0.28, -0.86 },
		{ 0.35, 0.65, -0.45, 0.45, 0.2, -0.8 },
	}) do
		spike(V3(s[1], s[2], s[3]), V3(s[4], s[5], s[6]), 0.24, s[6] < -0.5 and HAIR or (s[4] > 0 and HAIR2 or HAIR))
	end
	-- چشم‌ها
	for _, x in ipairs({ -0.22, 0.22 }) do
		piece("Head", V3(0.22, 0.08, 0.06), CF(x, 0.08, -0.62) * ANG(0, 0, rad(x * 55)), WHITE, M.Neon, { accent = true })
	end
	local hw = th / 2
	-- یقه و کت
	for _, x in ipairs({ -1, 1 }) do
		piece("Torso", V3(0.14, 0.75, 0.9), CF(0.62 * x, hw + 0.18, 0.08) * ANG(0, 0, rad(-18 * x)), COAT, M.Fabric)
		piece("Torso", V3(0.75, th + 0.05, 0.1), CF(0.66 * x, 0, -0.55), COAT, M.Fabric)
		piece("Torso", V3(0.07, th, 0.06), CF(0.3 * x, 0, -0.61), GOLD, M.Metal)
		-- زره شانه سه‌لایه
		for i = 0, 2 do
			piece("Torso", V3(1.05 - i * 0.14, 0.16, 1.3 - i * 0.12), CF((1.35 + i * 0.22) * x, hw + 0.2 - i * 0.2, 0) * ANG(0, 0, rad(-(14 + i * 12) * x)), i == 1 and GOLD or COAT2, M.Metal)
		end
		piece("Torso", V3(0.2, 0.2, 0.2), CF(1.45 * x, hw + 0.38, 0), WHITE, M.Neon, { mesh = SPH, accent = true })
	end
	piece("Torso", V3(2.1, th + 0.05, 0.12), CF(0, 0, 0.56), COAT, M.Fabric)
	piece("Torso", V3(2.14, 0.24, 1.18), CF(0, -hw + 0.05, 0), GOLD, M.Metal)
	piece("Torso", V3(0.34, 0.34, 0.1), CF(0, 0.2, -0.64) * ANG(0, 0, rad(45)), WHITE, M.Neon, { accent = true })
	-- دنباله‌ی کت (تکان می‌خورد)
	for i, x in ipairs({ -0.78, -0.26, 0.26, 0.78 }) do
		for j = 0, 2 do
			piece("Torso", V3(0.5 - j * 0.07, 0.85, 0.08), CF(0, -0.42 - j * 0.8, 0), j == 2 and COAT2 or COAT, M.Fabric,
				{ tail = V3(x, -hw, 0.6), phase = i, seg = j })
		end
		piece("Torso", V3(0.3, 0.07, 0.11), CF(0, -2.42, 0), WHITE, M.Neon, { tail = V3(x, -hw, 0.6), phase = i, seg = 2, accent = true })
	end
	-- کاتانا روی کمر
	local k = CF(0, 0.1, 0.82) * ANG(0, 0, rad(40))
	piece("Torso", V3(0.24, 3, 0.16), k * CF(0, -0.45, 0), COAT2, M.SmoothPlastic)
	piece("Torso", V3(0.06, 2.8, 0.18), k * CF(0, -0.45, 0), WHITE, M.Neon, { accent = true })
	piece("Torso", V3(0.55, 0.1, 0.4), k * CF(0, 1.1, 0), GOLD, M.Metal)
	piece("Torso", V3(0.16, 0.9, 0.14), k * CF(0, 1.6, 0), rgb(120, 20, 30), M.Fabric)
	piece("Torso", V3(0.22, 0.14, 0.2), k * CF(0, 2.1, 0), GOLD, M.Metal)
	-- هاله‌ی چرخان پشت
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		piece("Torso", V3(0.55, 0.1, 0.06), CF(math.sin(a) * 1.9, math.cos(a) * 1.9, 0) * ANG(0, 0, -a), WHITE, M.Neon, { halo = true, accent = true })
		if i % 2 == 0 then
			piece("Torso", V3(0.1, 0.55, 0.06), CF(math.sin(a) * 2.3, math.cos(a) * 2.3, 0) * ANG(0, 0, -a), GOLD, M.Neon, { halo = true })
		end
	end
	for i = 0, 2 do
		piece("Torso", V3(0.45, 0.45, 0.45), CF(), WHITE, M.Neon, { mesh = SPH, orb = i, accent = true })
	end
	-- بال‌های انرژی (موقع پرواز)
	for _, x in ipairs({ -1, 1 }) do
		for i = 0, 6 do
			local len = 4.8 - i * 0.42
			piece("Torso", V3(len, 0.32, 0.07), CF(x * len / 2, 0, 0), WHITE, M.Neon,
				{ wing = x, feather = i, alpha = 0.25, accent = true })
		end
	end
	return t
end

-- محل هر قطعه نسبت به استخوان در لحظه‌ی time
local function animate(s, time, speed, flying)
	if s.tail then
		local lift = math.min(speed / 40, 1) * 0.9 + math.sin(time * 3 + s.phase) * 0.08 + 0.08
		return CF(s.tail) * ANG(-lift * (1 + s.seg * 0.15), 0, math.sin(time * 2 + s.phase) * 0.04) * s.off
	elseif s.halo then
		return CF(0, 0.7, 1.35) * ANG(0, 0, time * 0.8) * s.off
	elseif s.orb then
		local a = time * 2 + s.orb * math.pi * 2 / 3
		return CF(math.cos(a) * 2.8, math.sin(time * 3 + s.orb * 2) * 0.8, math.sin(a) * 2.8)
	elseif s.wing then
		if not flying then return CF(0, -500, 0) end
		local flap = math.sin(time * 5) * 0.25
		return CF(s.wing * 0.45, 0.4, 0.85) * ANG(0, -s.wing * (0.35 + flap), s.wing * (0.65 - s.feather * 0.25 + flap * 0.5)) * s.off
	end
	return s.off
end

---------------- وضعیت ----------------
local ELEMENTS = {
	{ name = "AZURE STORM", main = rgb(60, 190, 255), soft = rgb(190, 235, 255) },
	{ name = "CRIMSON FLAME", main = rgb(255, 45, 45), soft = rgb(255, 170, 90) },
	{ name = "VOID VIOLET", main = rgb(160, 70, 255), soft = rgb(230, 180, 255) },
}
local element = 1
local function MAIN() return ELEMENTS[element].main end
local function SOFT() return ELEMENTS[element].soft end

local conns, live, localStuff = {}, {}, {}
local costume, aura, transformed, busy, flying = nil, nil, false, false, false
local cooldowns, pose, shake = {}, nil, 0

local function character()
	local c = player.Character
	return c, c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end

local function playSound(id, speed, volume)
	local s = Instance.new("Sound")
	s.SoundId, s.PlaybackSpeed, s.Volume = id, speed, volume or 1
	s.Parent = workspace.CurrentCamera
	s:Play()
	Debris:AddItem(s, 5)
end

---------------- جلوه‌های محلی ----------------
local flashFx = Instance.new("ColorCorrectionEffect")
flashFx.Parent = Lighting
local bloom = Instance.new("BloomEffect")
bloom.Intensity, bloom.Size, bloom.Threshold, bloom.Enabled = 0.9, 28, 1.3, false
bloom.Parent = Lighting

local function flash(color, power)
	flashFx.TintColor, flashFx.Brightness, flashFx.Contrast = color, power, power
	Tween:Create(flashFx, TweenInfo.new(0.6), { TintColor = Color3.new(1, 1, 1), Brightness = 0, Contrast = 0 }):Play()
end

local function quake(power)
	shake = math.max(shake, power)
end

-- حلقه و ذره‌ی فوری (قبل از رسیدن قطعه‌های F3X)
local function burst(position, color, amount)
	local holder = Instance.new("Part")
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.Transparency = true, false, false, 1
	holder.Size, holder.Position = V3(1, 1, 1), position
	holder.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color, e.LightEmission = ColorSequence.new(color), 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 0) })
	e.Speed, e.SpreadAngle, e.Lifetime = NumberRange.new(20, 60), Vector2.new(360, 360), NumberRange.new(0.4, 1)
	e.Rate, e.Parent = 0, holder
	e:Emit(amount)
	local light = Instance.new("PointLight", holder)
	light.Color, light.Range, light.Brightness = color, 40, 6
	Tween:Create(light, TweenInfo.new(0.8), { Brightness = 0 }):Play()
	Debris:AddItem(holder, 1.2)
end

---------------- موتور افکت F3X (همه می‌بینند) ----------------
-- shape: لیست قطعه‌ها نسبت به مبدأ | step(t) -> مبدأ، مقیاس
local function effect(shape, duration, step, fadeFrom)
	fadeFrom = fadeFrom or 0.6
	task.spawn(function()
		local origin, scale = step(0)
		local specs = {}
		for i, s in ipairs(shape) do
			local c = table.clone(s)
			c.cf = origin * CF(s.off.Position * scale) * s.off.Rotation
			c.size = s.size * scale
			specs[i] = c
		end
		local made = makeParts(specs)
		local list, rel = {}, {}
		for i, s in ipairs(shape) do
			if made[i] then
				table.insert(list, made[i])
				table.insert(rel, s)
				live[made[i]] = true
			end
		end
		local start, lastFade = os.clock(), 0
		while alive and #list > 0 do
			local t = (os.clock() - start) / duration
			if t >= 1 then break end
			local o, k = step(t)
			local changes = {}
			for i, p in ipairs(list) do
				local s = rel[i]
				local cf, size = o * CF(s.off.Position * k) * s.off.Rotation, s.size * k
				p.CFrame, p.Size = cf, size
				changes[i] = { Part = p, CFrame = cf, Size = size }
			end
			f3x("SyncResize", changes)
			if t > fadeFrom and os.clock() - lastFade > 0.15 then
				lastFade = os.clock()
				local fade = {}
				for i, p in ipairs(list) do
					fade[i] = { Part = p, Transparency = math.min(1, (rel[i].alpha or 0) + (t - fadeFrom) / (1 - fadeFrom)) }
				end
				batch("SyncMaterial", fade)
			end
			task.wait()
		end
		if #list > 0 then batch("Remove", list) end
		for _, p in ipairs(list) do live[p] = nil end
	end)
end

---------------- شکل‌ها ----------------
local function neonPart(t, size, cf, color, extra)
	add(t, size, cf, color, M.Neon, extra)
end

local function ringShape(radius, thickness, color, n)
	local t = {}
	n = n or 24
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		neonPart(t, V3(2 * math.pi * radius / n * 1.05, thickness, thickness),
			ANG(0, a, 0) * CF(0, 0, radius), color)
	end
	return t
end

local function crescentShape()
	local t = {}
	local n = 10
	local function point(i, inner)
		local a = (i / n - 0.5) * math.rad(150)
		local r = inner and (7 - 2.6 * math.cos(a * 1.2)) or 7
		return V3(math.sin(a) * r, 0, 7 - math.cos(a) * r - 2)
	end
	for i = 0, n - 1 do
		quad(t, point(i), point(i + 1), point(i + 1, true), point(i, true), MAIN(), M.Neon, { alpha = 0.15 })
		local a, b = point(i), point(i + 1)
		neonPart(t, V3(0.2, 0.25, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), WHITE)
	end
	return t
end

local function swordShape()
	local t = {}
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local base = CF(math.sin(a) * 7, 0, math.cos(a) * 7) * ANG(0, a, 0)
		neonPart(t, V3(0.55, 4.6, 0.16), base * CF(0, 2.6, 0), MAIN())
		neonPart(t, V3(0.18, 4.4, 0.2), base * CF(0, 2.6, 0), WHITE)
		neonPart(t, V3(1.7, 0.28, 0.4), base * CF(0, 5, 0), rgb(230, 180, 60))
		add(t, V3(0.26, 1.1, 0.26), base * CF(0, 5.7, 0), rgb(30, 25, 35), M.Fabric)
	end
	return t
end

local function sealShape()
	local t = ringShape(9, 0.35, MAIN(), 32)
	for _, s in ipairs(ringShape(5.5, 0.2, SOFT(), 20)) do table.insert(t, s) end
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local b = (i + 2) / 6 * math.pi * 2
		local p, q = V3(math.sin(a) * 9, 0, math.cos(a) * 9), V3(math.sin(b) * 9, 0, math.cos(b) * 9)
		neonPart(t, V3(0.15, 0.15, (q - p).Magnitude), CFrame.lookAt((p + q) / 2, q), WHITE)
		neonPart(t, V3(0.5, 5, 0.5), CF(p + V3(0, 2.5, 0)), MAIN(), { alpha = 0.3 })
	end
	return t
end

local function orbShape(size, color, rings)
	local t = {}
	neonPart(t, V3(size, size, size), CF(), WHITE, { mesh = SPH })
	neonPart(t, V3(size * 1.5, size * 1.5, size * 1.5), CF(), color, { mesh = SPH, alpha = 0.55 })
	for i = 1, rings or 0 do
		for _, s in ipairs(ringShape(size * (0.9 + i * 0.25), size * 0.06, color, 16)) do
			s.off = ANG(rad(i * 55), 0, rad(i * 35)) * s.off
			table.insert(t, s)
		end
	end
	return t
end

local function shockwave(position, size)
	burst(position, MAIN(), 60)
	effect(ringShape(5, 0.6, SOFT()), 0.9, function(t)
		return CF(position), 0.3 + size * (1 - (1 - t) ^ 3)
	end)
end

local function ground(position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(position + V3(0, 3, 0), V3(0, -200, 0), params)
	return hit and hit.Position or position - V3(0, 3, 0)
end

---------------- انیمیشن ----------------
-- {راست‌جلو, راست‌بغل, چپ‌جلو, چپ‌بغل, کمر} به درجه
local POSES = {
	transform = { 20, 75, 20, 75, -18 },
	slash = { 100, -40, -30, 20, 12 },
	beam = { 92, -12, 92, -12, 6 },
	sky = { 170, 10, -15, 25, -10 },
	seal = { 40, 55, 40, 55, 0 },
	dash = { -60, 15, -60, 15, 20 },
	ult = { 160, 35, 160, 35, -20 },
	fly = { -25, 25, -25, 25, 12 },
}
local weights, angles = 0, { 0, 0, 0, 0, 0 }
local climb = 0

local function setPose(name, duration)
	pose = { name = name, stop = os.clock() + duration }
end

local function joint(char, a, b)
	return char:FindFirstChild(a, true) or char:FindFirstChild(b, true)
end

local function animatePose(dt)
	local char = character()
	if not char then return end
	if pose and os.clock() > pose.stop then pose = nil end
	local target = pose and POSES[pose.name] or (flying and POSES.fly)
	weights += ((target and 1 or 0) - weights) * math.min(1, dt * 12)
	if target then
		for i = 1, 5 do angles[i] += (rad(target[i]) - angles[i]) * math.min(1, dt * 14) end
	end
	if weights < 0.01 then return end

	local r6 = char:FindFirstChild("Torso") ~= nil
	local right, left = joint(char, "RightShoulder", "Right Shoulder"), joint(char, "LeftShoulder", "Left Shoulder")
	local waist = joint(char, "Waist", "RootJoint")
	local ra, rs, la, ls, w = table.unpack(angles)
	local function apply(j, cf)
		if j then pcall(function() j.Transform = j.Transform:Lerp(cf, weights) end) end
	end
	if r6 then
		apply(right, ANG(-rs, 0, ra))
		apply(left, ANG(-ls, 0, -la))
		apply(waist, ANG(w, 0, 0))
	else
		apply(right, ANG(ra, 0, rs))
		apply(left, ANG(la, 0, -ls))
		apply(waist, ANG(-w, 0, 0))
	end
end

---------------- تبدیل ----------------
local hiddenAccessories = {}

local function setAccessories(hide)
	local char = character()
	if hide and char then
		for _, a in ipairs(char:GetChildren()) do
			local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
			if h then
				h.LocalTransparencyModifier = 1
				hiddenAccessories[h] = true
			end
		end
	else
		for h in pairs(hiddenAccessories) do h.LocalTransparencyModifier = 0 end
		hiddenAccessories = {}
	end
end

local function clearLocalAura()
	for _, o in ipairs(localStuff) do o:Destroy() end
	localStuff = {}
end

local function localAura()
	clearLocalAura()
	local char, root = character()
	if not root then return end
	local function make(class, parent, props)
		local o = Instance.new(class)
		for k, v in pairs(props) do o[k] = v end
		o.Parent = parent
		table.insert(localStuff, o)
		return o
	end
	local at = make("Attachment", root, { Position = V3(0, -2.6, 0) })
	for _, d in ipairs({
		{ "sparkles_main", 60, 0.9, 9, 14 }, { "smoke_main", 25, 2.8, 4, 8 }, { "sparkles_main", 20, 2.2, 1, 3 },
	}) do
		make("ParticleEmitter", at, {
			Texture = "rbxasset://textures/particles/" .. d[1] .. ".dds",
			Color = ColorSequence.new(MAIN(), SOFT()), LightEmission = 1, Rate = d[2],
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, d[3]), NumberSequenceKeypoint.new(1, 0) }),
			Transparency = NumberSequence.new(0.35, 1), Speed = NumberRange.new(d[4], d[5]),
			Lifetime = NumberRange.new(0.5, 1.1), SpreadAngle = Vector2.new(25, 25),
			EmissionDirection = Enum.NormalId.Top, LockedToPart = false,
		})
	end
	make("PointLight", root, { Color = MAIN(), Range = 22, Brightness = 3 })
	local a0 = make("Attachment", root, { Position = V3(0, 1.2, 0.4) })
	local a1 = make("Attachment", root, { Position = V3(0, -1.6, 0.4) })
	make("Trail", root, { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(MAIN()),
		Lifetime = 0.45, LightEmission = 1, Transparency = NumberSequence.new(0.35, 1) })
	make("Highlight", char, { FillTransparency = 1, OutlineColor = MAIN(), DepthMode = Enum.HighlightDepthMode.Occluded })
end

local function syncRemove(list)
	if #list > 0 then batch("Remove", list) end
end

local function revert()
	if not transformed then return end
	local _, _, hum = character()
	if flying and hum then hum.PlatformStand = false end
	transformed, flying = false, false
	bloom.Enabled = false
	clearLocalAura()
	setAccessories(false)
	local list = {}
	if costume then for _, p in ipairs(costume.parts) do table.insert(list, p) end end
	if aura then table.insert(list, aura) end
	costume, aura = nil, nil
	task.spawn(syncRemove, list)
end

local function bones()
	local char = character()
	if not char then return end
	local head = char:FindFirstChild("Head")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	return head, torso
end

local function costumeCFrames(head, torso, speed)
	local list = {}
	local time = os.clock()
	for i, s in ipairs(costume.specs) do
		local bone = s.bone == "Head" and head or torso
		list[i] = bone.CFrame * animate(s, time, speed, flying)
	end
	return list
end

local function transform()
	if busy then return end
	if transformed then return revert() end
	local _, root = character()
	local head, torso = bones()
	if not root or not torso then return end
	if not findEndpoint() then status.Text = "F3X tool not found!" return end
	busy = true
	status.Text = "AWAKENING..."
	setPose("transform", 3.5)
	playSound("rbxasset://sounds/action_falling.ogg", 0.5, 2)
	quake(0.5)
	local feet = ground(root.Position)
	effect(sealShape(), 3, function(t)
		return CF(feet + V3(0, 0.2, 0)) * ANG(0, t * 6, 0), 0.2 + math.min(1, t * 3) * 0.8
	end)
	local pillar = {}
	neonPart(pillar, V3(80, 6, 6), CF(0, 40, 0) * ANG(0, 0, rad(90)), MAIN(), { mesh = CYL, alpha = 0.55 })
	neonPart(pillar, V3(80, 2.5, 2.5), CF(0, 40, 0) * ANG(0, 0, rad(90)), WHITE, { mesh = CYL, alpha = 0.25 })
	effect(pillar, 2.2, function(t) return CF(feet), 0.6 + math.sin(t * math.pi) * 0.5 end)

	local specs = buildCostume(torso.Size.Y)
	for _, s in ipairs(specs) do
		if s.accent then s.color = MAIN() end
		s.cf = (s.bone == "Head" and head or torso).CFrame * animate(s, 0, 0, false)
	end
	local made = makeParts(specs, function(n, total)
		status.Text = ("AWAKENING %d%%"):format(n / total * 100)
	end)
	local parts, kept, accents = {}, {}, {}
	for i, s in ipairs(specs) do
		if made[i] then
			table.insert(parts, made[i])
			table.insert(kept, s)
			if s.accent then table.insert(accents, made[i]) end
		end
	end
	-- هسته‌ی نامرئی با Sparkles تا aura را همه ببینند
	aura = makeParts({ { size = V3(2, 3, 1), cf = root.CFrame, color = MAIN(), alpha = 1 } })[1]
	if aura then
		f3x("CreateDecorations", { { Part = aura, DecorationType = "Sparkles" } })
		f3x("SyncDecorate", { { Part = aura, DecorationType = "Sparkles", SparkleColor = MAIN() } })
	end
	busy = false
	if not alive or not root.Parent then
		batch("Remove", parts)
		if aura then batch("Remove", { aura }) end
		return
	end
	costume = { parts = parts, specs = kept, accents = accents }
	transformed = true
	bloom.Enabled = true
	setAccessories(true)
	localAura()
	flash(SOFT(), 0.5)
	quake(1.4)
	shockwave(feet + V3(0, 0.3, 0), 7)
	status.Text = ELEMENTS[element].name
end

local function nextElement()
	element = element % #ELEMENTS + 1
	status.Text = ELEMENTS[element].name
	if not transformed then return end
	localAura()
	flash(SOFT(), 0.35)
	local changes = {}
	for _, p in ipairs(costume.accents) do
		p.Color = MAIN()
		table.insert(changes, { Part = p, Color = MAIN(), UnionColoring = false })
	end
	batch("SyncColor", changes)
	if aura then f3x("SyncDecorate", { { Part = aura, DecorationType = "Sparkles", SparkleColor = MAIN() } }) end
end

---------------- قدرت‌ها (نمایشی) ----------------
local function aimPoint()
	if UIS:GetLastInputType() ~= Enum.UserInputType.Touch then return mouse.Hit.Position end
	local camera = workspace.CurrentCamera.CFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(camera.Position, camera.LookVector * 300, params)
	return hit and hit.Position or camera.Position + camera.LookVector * 100
end

local function aimFrame()
	local _, root = character()
	local from = root.Position
	local point = aimPoint()
	local target = V3(point.X, from.Y, point.Z)
	if (target - from).Magnitude < 1 then target = from + root.CFrame.LookVector end
	local look = CFrame.lookAt(from, target)
	root.CFrame = look
	return look
end

local function slash()
	setPose("slash", 0.6)
	local at = aimFrame()
	playSound("rbxasset://sounds/swordslash.wav", 0.5, 2)
	burst((at * CF(0, 0, -4)).Position, MAIN(), 30)
	quake(0.4)
	effect(crescentShape(), 1.3, function(t)
		return at * CF(0, 0, -5 - 75 * t) * ANG(0, 0, rad(25)), 0.7 + t * 1.2
	end)
end

local function beam()
	setPose("beam", 3.2)
	local at = aimFrame()
	local mouthCF = at * CF(0, 0.3, -5)
	playSound("rbxasset://sounds/electronicpingshort.wav", 0.25, 2)
	effect(orbShape(3, MAIN(), 2), 1.1, function(t)
		return mouthCF * ANG(t * 8, t * 11, 0), 0.2 + t
	end)
	task.wait(1.1)
	if not alive then return end
	flash(SOFT(), 0.45)
	quake(1.2)
	playSound("rbxasset://sounds/swordlunge.wav", 0.3, 2)
	local t2 = {}
	local along = ANG(0, rad(90), 0)
	neonPart(t2, V3(90, 3, 3), CF(0, 0, -45) * along, WHITE, { mesh = CYL })
	neonPart(t2, V3(90, 5.5, 5.5), CF(0, 0, -45) * along, MAIN(), { mesh = CYL, alpha = 0.55 })
	for i = 1, 4 do
		for _, s in ipairs(ringShape(4, 0.4, SOFT(), 14)) do
			s.off = CF(0, 0, -i * 18) * ANG(rad(90), 0, 0) * s.off
			table.insert(t2, s)
		end
	end
	effect(t2, 1.8, function(t)
		return mouthCF, 1 + math.sin(t * 40) * 0.015
	end)
	for i = 1, 5 do
		burst((mouthCF * CF(0, 0, -i * 16)).Position, MAIN(), 25)
		task.wait(0.08)
	end
end

local function meteors()
	setPose("sky", 2)
	local center = aimPoint()
	for i = 1, 4 do
		local target = center + V3(math.random(-12, 12), 0, math.random(-12, 12))
		local start = target + V3(math.random(-25, 25), 70, math.random(-25, 25))
		local rock = {}
		add(rock, V3(5, 5, 5), CF(), rgb(45, 30, 28), M.Slate, { mesh = SPH })
		neonPart(rock, V3(6.2, 6.2, 6.2), CF(), MAIN(), { mesh = SPH, alpha = 0.6 })
		for j = 1, 4 do
			local d = (start - target).Unit
			neonPart(rock, V3(5 - j, 5 - j, 5 - j), CF(d * (j * 3)), SOFT(), { mesh = SPH, alpha = 0.35 + j * 0.1 })
		end
		effect(rock, 1.2, function(t)
			return CF(start:Lerp(target, t * t)), 1
		end)
		task.delay(1.5, function()
			if not alive then return end
			playSound("rbxasset://sounds/collide.wav", 0.4, 3)
			quake(1)
			shockwave(target + V3(0, 0.3, 0), 3.5)
		end)
		task.wait(0.35)
	end
end

local function swordRain()
	setPose("sky", 1.4)
	local center = ground(aimPoint())
	effect(ringShape(8, 0.3, MAIN()), 2.8, function(t)
		return CF(center + V3(0, 0.2, 0)) * ANG(0, t * 4, 0), 1
	end)
	effect(swordShape(), 2.8, function(t)
		local fall = math.clamp((t - 0.2) / 0.22, 0, 1)
		return CF(center + V3(0, 30 * (1 - fall * fall), 0)) * ANG(0, (1 - fall) * 3, 0), 1
	end)
	task.wait(1.3)
	playSound("rbxasset://sounds/swordlunge.wav", 0.5, 2)
	quake(0.9)
	shockwave(center + V3(0, 0.4, 0), 3)
end

local function skySeal()
	setPose("seal", 4)
	local _, root = character()
	local feet = ground(root.Position)
	playSound("rbxasset://sounds/electronicpingshort.wav", 0.4, 2)
	flash(SOFT(), 0.3)
	effect(sealShape(), 4.5, function(t)
		return CF(feet + V3(0, 0.2, 0)) * ANG(0, t * 5, 0), 0.3 + math.min(1, t * 2.5) * 1.7
	end)
	for _ = 1, 3 do
		shockwave(feet + V3(0, 1, 0), 4)
		task.wait(0.8)
	end
end

local function dash()
	local _, root = character()
	setPose("dash", 0.4)
	local at = aimFrame()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	params.RespectCanCollide = true
	local wall = workspace:Raycast(at.Position, at.LookVector * 30, params)
	local distance = wall and math.max(0, wall.Distance - 3) or 30
	local ghost = {}
	for _, d in ipairs({ { V3(1.2, 1.2, 1.2), V3(0, 1.6, 0) }, { V3(2, 2, 1), V3(0, 0, 0) },
		{ V3(0.9, 2, 0.9), V3(-1.5, 0, 0) }, { V3(0.9, 2, 0.9), V3(1.5, 0, 0) },
		{ V3(0.9, 2, 0.9), V3(-0.5, -2, 0) }, { V3(0.9, 2, 0.9), V3(0.5, -2, 0) } }) do
		neonPart(ghost, d[1], CF(d[2]), MAIN(), { alpha = 0.45 })
	end
	for i = 0, 2 do
		local where = at * CF(0, 0, -distance * i / 3)
		effect(ghost, 0.7 + i * 0.15, function() return where, 1 end)
	end
	playSound("rbxasset://sounds/swordslash.wav", 1.3, 1.5)
	burst(at.Position, MAIN(), 30)
	root.CFrame = at * CF(0, 0, -distance)
	burst(root.Position, SOFT(), 30)
	quake(0.4)
end

local function toggleFly()
	local _, root, hum = character()
	flying = not flying
	hum.PlatformStand = flying
	if flying then
		root.AssemblyLinearVelocity = V3(0, 40, 0)
		shockwave(ground(root.Position) + V3(0, 0.3, 0), 3)
	end
	status.Text = flying and "FLIGHT ON" or ELEMENTS[element].name
end

local function ultimate()
	setPose("ult", 4.2)
	local _, root = character()
	local start = root.CFrame
	task.spawn(function()
		local t0 = os.clock()
		while alive and root.Parent and os.clock() - t0 < 3.1 do
			root.CFrame = start + V3(0, 8 * math.sin(math.min(1, (os.clock() - t0) / 1.2) * math.pi / 2), 0)
			root.AssemblyLinearVelocity = Vector3.zero
			RunService.Heartbeat:Wait()
		end
	end)
	local sun = start.Position + V3(0, 30, 0)
	playSound("rbxasset://sounds/action_falling.ogg", 0.3, 3)
	local t1 = orbShape(6, MAIN(), 3)
	t1[1].color, t1[1].mat = rgb(8, 0, 12), M.SmoothPlastic
	effect(t1, 3, function(t)
		return CF(sun) * ANG(t * 5, t * 9, t * 3), 0.2 + t * 1.8
	end)
	for i = 1, 6 do
		quake(0.2 * i)
		burst(sun + V3(math.random(-10, 10), math.random(-6, 6), math.random(-10, 10)), SOFT(), 20)
		task.wait(0.45)
	end
	task.wait(0.4)
	if not alive then return end
	flash(Color3.new(1, 1, 1), 1)
	quake(3)
	playSound("rbxasset://sounds/collide.wav", 0.25, 4)
	local feet = ground(start.Position)
	burst(sun, MAIN(), 200)
	effect(orbShape(12, SOFT(), 0), 1.6, function(t)
		return CF(sun), 0.5 + t * 4
	end)
	shockwave(feet + V3(0, 0.5, 0), 14)
	task.wait(0.25)
	shockwave(feet + V3(0, 3, 0), 9)
end

---------------- خورشید سیاه ----------------
local function raysShape(count, length, width, color)
	local t = {}
	for i = 0, count - 1 do
		local a = i / count * math.pi * 2
		local len = length * (i % 2 == 0 and 1 or 0.6)
		neonPart(t, V3(width, len, width), ANG(0, 0, a) * CF(0, 6 + len / 2, 0), color, { alpha = 0.25 })
	end
	return t
end

local function join(target, shape, rotation)
	for _, s in ipairs(shape) do
		if rotation then s.off = rotation * s.off end
		table.insert(target, s)
	end
	return target
end

local function tint(color, brightness, contrast, time)
	Tween:Create(flashFx, TweenInfo.new(time), { TintColor = color, Brightness = brightness, Contrast = contrast }):Play()
end

local function blackSun()
	local _, root = character()
	local look = root.CFrame.LookVector * V3(1, 0, 1)
	local at = CFrame.lookAt(root.Position, root.Position + look) -- Z مثبت = پشت سر
	local peak = at * CF(0, 26, 14)

	-- ۱) طلوع از پشت
	setPose("transform", 3.4)
	playSound("rbxasset://sounds/action_falling.ogg", 0.25, 3)
	tint(rgb(255, 205, 150), 0.08, 0.15, 2.5)
	local sun = {}
	neonPart(sun, V3(10, 10, 10), CF(), rgb(255, 250, 200), { mesh = SPH })
	neonPart(sun, V3(13, 13, 13), CF(), rgb(255, 140, 20), { mesh = SPH, alpha = 0.55 })
	join(sun, raysShape(16, 11, 0.5, rgb(255, 190, 50)))
	join(sun, ringShape(9, 0.35, rgb(255, 120, 20), 24), ANG(rad(90), 0, 0))
	effect(sun, 3.2, function(t)
		local up = 1 - (1 - math.min(1, t / 0.75)) ^ 3
		local collapse = math.clamp((t - 0.82) / 0.18, 0, 1)
		local origin = at * CF(0, -10 + 36 * up, 14) * ANG(0, 0, t * 2.5)
		return origin, (0.5 + 0.5 * up) * (1 - 0.85 * collapse)
	end, 0.96)
	task.wait(3)
	if not alive then return end

	-- ۲) تبدیل به سیاه‌چاله
	setPose("ult", 3)
	tint(rgb(170, 130, 255), -0.22, 0.3, 0.5)
	playSound("rbxasset://sounds/action_falling.ogg", 0.15, 4)
	local hole = {}
	add(hole, V3(9, 9, 9), CF(), rgb(0, 0, 0), M.SmoothPlastic, { mesh = SPH })
	neonPart(hole, V3(10, 10, 10), CF(), rgb(130, 40, 255), { mesh = SPH, alpha = 0.7 })
	join(hole, ringShape(7, 0.9, rgb(255, 190, 80), 24))
	join(hole, ringShape(9, 0.55, rgb(255, 90, 30), 24))
	join(hole, ringShape(11.5, 0.25, rgb(150, 60, 255), 20))
	effect(hole, 2.6, function(t)
		return peak * ANG(rad(18), 0, rad(-14)) * ANG(0, t * 14, 0), 0.3 + math.min(1, t * 4) * 0.8 - math.max(0, t - 0.8) * 3.5
	end, 0.97)
	local debris = {}
	for i = 1, 30 do
		local a, r = i * 0.9, 12 + i * 0.7
		add(debris, V3(1.4, 1.4, 1.4), CF(math.cos(a) * r, (i % 7 - 3) * 1.6, math.sin(a) * r) * ANG(a, a * 2, 0),
			i % 3 == 0 and rgb(255, 150, 60) or rgb(40, 30, 45), i % 3 == 0 and M.Neon or M.Slate)
	end
	effect(debris, 2.4, function(t)
		return peak * ANG(0, t * t * 16, 0), 1 - 0.95 * t * t
	end, 0.95)
	for i = 1, 6 do
		quake(0.25 * i)
		task.wait(0.4)
	end

	-- ۳) انفجار
	if not alive then return end
	setPose("beam", 1.2)
	tint(Color3.new(1, 1, 1), 1, 1, 0.05)
	task.wait(0.12)
	tint(Color3.new(1, 1, 1), 0, 0, 1.4)
	quake(3.5)
	playSound("rbxasset://sounds/collide.wav", 0.2, 5)
	burst(peak.Position, rgb(255, 170, 60), 200)
	burst(peak.Position, rgb(150, 60, 255), 150)
	effect(orbShape(14, rgb(150, 60, 255), 0), 1.6, function(t)
		return peak, 0.4 + 5 * (1 - (1 - t) ^ 3)
	end, 0.25)
	effect(raysShape(24, 20, 0.8, rgb(255, 220, 150)), 1.3, function(t)
		return peak * ANG(0, 0, t), 0.3 + t * 3
	end, 0.4)
	local feet = ground(root.Position)
	shockwave(feet + V3(0, 0.5, 0), 15)
	task.wait(0.3)
	shockwave(feet + V3(0, 2, 0), 10)
end

---------------- کنترل ----------------
local powers = {
	{ "T", "AWAKEN", transform, 2 },
	{ "Y", "ELEMENT", nextElement, 1 },
	{ "Z", "SLASH", slash, 1.2, true },
	{ "X", "BEAM", beam, 5, true },
	{ "C", "METEOR", meteors, 6, true },
	{ "V", "SWORDS", swordRain, 5, true },
	{ "R", "SEAL", skySeal, 7, true },
	{ "G", "DASH", dash, 1.5, true },
	{ "F", "FLY", toggleFly, 0.8, true },
	{ "B", "ECLIPSE", ultimate, 15, true },
	{ "N", "BLACK\nSUN", blackSun, 18, true },
}

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "HeroHUD", false
gui.Parent = player:WaitForChild("PlayerGui")
status = Instance.new("TextLabel")
status.Size, status.Position = UDim2.fromOffset(320, 36), UDim2.new(0.5, -160, 0, 8)
status.BackgroundTransparency, status.Font, status.TextSize = 1, Enum.Font.Antique, 30
status.TextColor3, status.TextStrokeTransparency = WHITE, 0
status.Text = "Press T to awaken"
status.Parent = gui

-- شبکه‌ی دکمه‌ها سمت راست (دور از دکمه‌ی پرش و جوی‌استیک)
local bar = Instance.new("Frame")
bar.AnchorPoint, bar.Position = Vector2.new(1, 0), UDim2.new(1, -8, 0, 54)
bar.Size, bar.BackgroundTransparency = UDim2.fromOffset(4 * 62, 3 * 62), 1
bar.Parent = gui
local grid = Instance.new("UIGridLayout", bar)
grid.CellSize, grid.CellPadding = UDim2.fromOffset(56, 56), UDim2.fromOffset(6, 6)
grid.SortOrder, grid.HorizontalAlignment = Enum.SortOrder.LayoutOrder, Enum.HorizontalAlignment.Right
Instance.new("UIScale", bar).Scale = math.min(1, workspace.CurrentCamera.ViewportSize.Y / 430)

local function smallButton(position, text)
	local b = Instance.new("TextButton")
	b.AnchorPoint, b.Position, b.Size = Vector2.new(1, 0), position, UDim2.fromOffset(52, 44)
	b.BackgroundColor3, b.BackgroundTransparency, b.TextColor3 = rgb(16, 14, 22), 0.2, WHITE
	b.Font, b.TextSize, b.Text = Enum.Font.GothamBold, 22, text
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
	b.Parent = gui
	return b
end

local hideButton = smallButton(UDim2.new(1, -8, 0, 4), "☰")
hideButton.Activated:Connect(function() bar.Visible = not bar.Visible end)

-- بالا و پایین رفتن هنگام پرواز
local function holdButton(y, text, direction)
	local b = smallButton(UDim2.new(1, -150, 1, y), text)
	b.Visible = false
	b.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			climb = direction
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then climb = 0 end
			end)
		end
	end)
	return b
end
local upButton, downButton = holdButton(-130, "▲", 1), holdButton(-80, "▼", -1)

local function use(p)
	local key, _, fn, wait, needsForm = table.unpack(p)
	local _, root, hum = character()
	if not root or hum.Health <= 0 or busy then return end
	if needsForm and not transformed then status.Text = "Awaken first (T)" return end
	if (cooldowns[key] or 0) > os.clock() then return end
	cooldowns[key] = os.clock() + wait
	task.spawn(fn)
end

local buttons = {}
for i, p in ipairs(powers) do
	local b = Instance.new("TextButton")
	b.LayoutOrder = i
	b.BackgroundColor3, b.TextColor3 = rgb(16, 14, 22), WHITE
	b.Font, b.TextSize = Enum.Font.GothamBold, 11
	b.AutoButtonColor = true
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
	local stroke = Instance.new("UIStroke", b)
	stroke.Thickness, stroke.ApplyStrokeMode = 2, Enum.ApplyStrokeMode.Border
	b.Parent = bar
	b.Activated:Connect(function() use(p) end)
	buttons[i] = { b = b, stroke = stroke, p = p }
end

table.insert(conns, UIS.InputBegan:Connect(function(input, typing)
	if typing or UIS:GetFocusedTextBox() then return end
	for _, p in ipairs(powers) do
		if input.KeyCode == Enum.KeyCode[p[1]] then use(p) end
	end
end))

table.insert(conns, RunService.Stepped:Connect(function(_, dt)
	animatePose(dt)
end))

local lastSync, syncing = 0, false
RunService:BindToRenderStep("HeroForm", Enum.RenderPriority.Camera.Value + 1, function(dt)
	for _, x in ipairs(buttons) do
		local left = (cooldowns[x.p[1]] or 0) - os.clock()
		x.b.Text = left > 0 and ("%.1f"):format(left) or (x.p[1] .. "\n" .. x.p[2])
		x.stroke.Color = MAIN()
		x.b.BackgroundTransparency = left > 0 and 0.55 or 0.1
	end

	upButton.Visible, downButton.Visible = flying, flying
	if not flying then climb = 0 end

	local _, root, hum = character()
	if not root then return end
	shake = math.max(0, shake - dt * 1.8)
	hum.CameraOffset = V3(math.random() - 0.5, math.random() - 0.5, 0) * shake

	if flying then
		local camera = workspace.CurrentCamera.CFrame
		local move = hum.MoveDirection
		local _, yaw = camera:ToOrientation()
		local input = ANG(0, yaw, 0):VectorToObjectSpace(move)
		local velocity = camera:VectorToWorldSpace(input) * 70
		if not UIS:GetFocusedTextBox() then
			if UIS:IsKeyDown(Enum.KeyCode.Space) then velocity += V3(0, 45, 0) end
			if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then velocity -= V3(0, 45, 0) end
		end
		velocity += V3(0, 45 * climb, 0)
		root.AssemblyLinearVelocity = velocity
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CF(root.Position) * ANG(0, yaw, 0)
	end

	local head, torso = bones()
	if not costume or not torso then return end
	local speed = (root.AssemblyLinearVelocity * V3(1, 0, 1)).Magnitude
	local list = costumeCFrames(head, torso, speed)
	workspace:BulkMoveTo(costume.parts, list, Enum.BulkMoveMode.FireCFrameChanged)

	if not syncing and os.clock() - lastSync > 0.12 then
		syncing, lastSync = true, os.clock()
		local changes = {}
		for i, p in ipairs(costume.parts) do changes[i] = { Part = p, CFrame = list[i] } end
		if aura then table.insert(changes, { Part = aura, CFrame = torso.CFrame }) end
		task.spawn(function()
			f3x("SyncMove", changes)
			syncing = false
		end)
	end
end)

table.insert(conns, player.CharacterAdded:Connect(function()
	busy, pose = false, nil
	hiddenAccessories = {}
	revert()
	status.Text = "Press T to awaken"
end))

env.HeroCleanup = function()
	local _, _, hum = character()
	if hum then hum.CameraOffset, hum.PlatformStand = Vector3.zero, false end
	revert()
	alive = false
	RunService:UnbindFromRenderStep("HeroForm")
	for _, c in ipairs(conns) do c:Disconnect() end
	local list = {}
	for p in pairs(live) do table.insert(list, p) end
	syncRemove(list)
	flashFx:Destroy()
	bloom:Destroy()
	gui:Destroy()
end
