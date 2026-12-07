-- CUE HUNTERS ball-drop scenes, tables 26-50 (props from blender/reveal_props_b.py). See RevealTables1 / RevealKit.
local V = Vector3.new
local A = CFrame.Angles
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local rad = math.rad
local T = {}

local function once(S, key, fn)
	if S[key] then return end
	S[key] = true
	fn()
end

local function bounceIn(u, t0, y, h) -- small settling hops after a landing at t0
	return y + math.abs(math.sin((u - t0) * 25)) * h * (1 - math.clamp((u - t0) / 0.12, 0, 1))
end

-- 26 Rain Garden: a rain cloud drifts over the bed and pours; a sprout shoots up into a flower holding the ball
T[26] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 13, Brightness = 1.7 })
	K.ground(S, rgb(100, 170, 90), Enum.Material.Grass)
	K.prop(S, "Rv_t26_Bed")
	local cloud, plant = K.prop(S, "Rv_t26_Cloud"), K.prop(S, "Rv_t26_Plant")
	local rain, ra = K.fx(S, V(0, 13, 0), V(9, 0.5, 6), "rain", rgb(190, 220, 255), WHITE, 0)
	local sparkle = K.fx(S, V(0, 3, 0), V(3, 1, 3), "stars", rgb(255, 240, 150), rgb(160, 255, 170), 0)
	return function(u)
		local arrive = K.ss(u, 0, 0.22)
		local leave = K.ss(u, 0.72, 0.95)
		local cp = V(-24 + 24 * arrive + 30 * leave, 14 + math.sin(u * 6) * 0.3, -1)
		cloud.at(CFrame.new(cp))
		ra.Position = S.O + cp - V(0, 1.5, 0)
		K.rate(rain, (arrive >= 1 and u < 0.62) and 260 or 0)
		local grow = K.outBack(K.seg(u, 0.3, 0.6))
		plant.grow(V(0, 0, 0), 0.03 + 0.97 * grow, A(0, u * 1.5, math.sin(u * 12) * 0.05 * (1 - grow)))
		if grow > 0.9 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); K.puff(sparkle, 40) end) end
		K.prize(S, V(0, 3 + 0.6 * K.ss(u, 0.62, 0.8), 0), A(0, u * 5, 0), math.max(0.01, K.ss(u, 0.5, 0.62)))
		return K.path(S, { { 0, V(10, 6, 16), V(0, 9, 0) }, { 0.3, V(8, 5, 13), V(0, 6, 0) }, { 0.6, V(5, 5, 10), V(0, 3, 0) }, { 1, V(2.5, 4.6, 8), V(0, 3.4, 0) } }, u)
	end
end

-- 27 Waterlily Steps: the ball surfaces in the top pool and skips down the terraces, splash after splash
T[27] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 10, Brightness = 2.5 })
	K.ground(S, rgb(110, 180, 100), Enum.Material.Grass)
	K.prop(S, "Rv_t27_Steps")
	local sp = {}
	for i, p in { V(0, 8.6, -14), V(0, 4.8, -7), V(0, 1.0, 0) } do sp[i] = K.fx(S, p, V(3, 0.5, 3), "splash", WHITE, rgb(170, 230, 255), 0) end
	K.fx(S, V(0, 6.6, -9), V(2.4, 0.5, 0.5), "splash", WHITE, rgb(170, 230, 255), 25, { EmissionDirection = Enum.NormalId.Front, Speed = NumberRange.new(3, 6) })
	K.fx(S, V(0, 2.8, -2), V(2.4, 0.5, 0.5), "splash", WHITE, rgb(170, 230, 255), 25, { EmissionDirection = Enum.NormalId.Front, Speed = NumberRange.new(3, 6) })
	return function(u)
		local surf = K.ss(u, 0.08, 0.24)
		local h1, h2 = K.seg(u, 0.3, 0.44), K.seg(u, 0.48, 0.62)
		local ball = V(0, 7.6 + 2.6 * surf, -14)
		if h1 > 0 then ball = K.arc(V(0, 10.2, -14), V(0, 6.2, -7), 4, h1) end
		if h2 > 0 then ball = K.arc(V(0, 6.2, -7), V(0, 2.5, 0), 4, h2) end
		if surf > 0 then once(S, "s1", function() K.puff(sp[1], 40) end) end
		if h1 >= 1 then once(S, "s2", function() K.puff(sp[2], 40); S.sound("Hit") end) end
		if h2 >= 1 then
			once(S, "hit", function() K.puff(sp[3], 60); S.boom(S.O + V(0, 3, 0)) end)
			ball = V(0, 2.5 + math.sin(u * 12) * 0.12 + 0.6 * K.ss(u, 0.66, 0.85), 0)
		end
		K.prize(S, ball, A((h1 + h2) * 6, u * 2, 0), 1)
		return K.path(S, { { 0, V(8, 14, -2), V(0, 9, -14) }, { 0.3, V(10, 12, 2), V(0, 8, -11) }, { 0.5, V(10, 8, 7), V(0, 5, -5) }, { 1, V(3, 4.4, 8), V(0, 3, 0) } }, u)
	end
end

-- 28 Joystick Alley: the plunger fires, the ball pinballs between the bumpers and the flipper bats it out
T[28] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1, Ambient = rgb(130, 80, 180) })
	K.ground(S, rgb(30, 25, 60), Enum.Material.SmoothPlastic)
	K.prop(S, "Rv_t28_Table")
	local fl, fr = K.prop(S, "Rv_t28_FlipL"), K.prop(S, "Rv_t28_FlipR")
	local zap = K.fx(S, V(0, 6, -12), V(1, 1, 1), "sparks", rgb(255, 60, 200), rgb(60, 255, 230), 0)
	local function field(x, z) return V(x, 2.5 + (-2 - z) * 5.5 / 18 + 1.75, z) end
	local route = { field(3.9, -4), field(3.9, -19), field(0, -16), field(-2, -13), field(2, -13), field(0, -10), field(-1.6, -4.4) }
	local stops = { 0.08, 0.2, 0.28, 0.34, 0.4, 0.47, 0.58 }
	return function(u)
		local ball = route[1]
		for i = 1, #route - 1 do
			if u >= stops[i] and u < stops[i + 1] then
				ball = route[i]:Lerp(route[i + 1], K.seg(u, stops[i], stops[i + 1]))
			elseif u >= stops[i + 1] then
				ball = route[i + 1]
				if i >= 2 then once(S, "b" .. i, function() S.sound("Hit"); zap.Parent.Position = S.O + route[i + 1]; K.puff(zap, 25) end) end
			end
		end
		local flip = K.seg(u, 0.58, 0.62) * (1 - K.seg(u, 0.7, 0.76))
		fl.hinge(V(-2.4, 2.9, -3.2), A(0, -rad(45) * flip, 0))
		fr.hinge(V(2.4, 2.9, -3.2), A(0, rad(45) * flip, 0))
		local out = K.seg(u, 0.6, 0.76)
		if out > 0 then ball = K.arc(route[#route], V(0, 1.5, 4), 5, out) end
		if out >= 1 then
			ball = V(0, bounceIn(u, 0.76, 1.5, 1.4), 4)
			once(S, "hit", function() S.boom(S.O + V(0, 2, 4)) end)
		end
		K.prize(S, ball, A(u * 20, 0, 0), 1)
		return K.path(S, { { 0, V(9, 14, 4), V(0, 4, -12) }, { 0.55, V(8, 13, 2), V(0, 5, -9) }, { 0.7, V(7, 6, 12), V(0, 3, 0) }, { 1, V(2.5, 3, 11), V(0, 1.8, 4) } }, u)
	end
end

-- 29 Saucer Bay: a flying saucer sweeps in over the bay and lowers the ball down its tractor beam
T[29] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 22, Brightness = 1, Ambient = rgb(90, 120, 110) })
	K.ground(S, rgb(200, 190, 150), Enum.Material.Sand)
	local sea = K.water(S, 0.1, 700, rgb(30, 70, 100), 0.1)
	sea.CFrame = sea.CFrame + V(0, 0, -362)
	local ufo = K.prop(S, "Rv_t29_Ufo")
	local beam = S.part(V(1, 1, 1), CFrame.new(S.O), rgb(120, 255, 150), Enum.Material.Neon, Enum.PartType.Cylinder)
	beam.Transparency = 1
	local motes = K.fx(S, V(0, 6, 0), V(4, 10, 4), "glow", rgb(150, 255, 170), WHITE, 0, { Speed = NumberRange.new(1, 3) })
	return function(u)
		local fly = K.ss(u, 0, 0.35)
		local leave = K.inQuad(K.seg(u, 0.8, 1))
		local p = V(50, 30, -70):Lerp(V(0, 14, 0), fly) + V(0, 50 * leave, -30 * leave)
		ufo.at(CFrame.new(p + V(0, math.sin(u * 9) * 0.3, 0)) * A(math.sin(u * 7) * 0.06, u * 6, 0))
		local on = K.ss(u, 0.38, 0.45) * (1 - K.ss(u, 0.74, 0.8))
		beam.Size = V(12, 2.6 + 2 * on, 2.6 + 2 * on)
		beam.CFrame = CFrame.new(S.O + V(0, 8, 0)) * A(0, 0, math.pi / 2)
		beam.Transparency = 1 - 0.55 * on
		K.rate(motes, on > 0.5 and 30 or 0)
		local down = K.ss(u, 0.45, 0.72)
		if down >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 12 - 9 * down, 0), A(0, u * 10, 0), math.max(0.01, K.ss(u, 0.42, 0.5)))
		return K.path(S, { { 0, V(12, 4, 18), V(30, 24, -40) }, { 0.35, V(10, 5, 16), V(0, 12, 0) }, { 0.6, V(6, 5, 12), V(0, 6, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 30 Sapphire Court: the rough geode trembles on its plinth and splits into two halves full of sapphires
T[30] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 19, Brightness = 1.3, Ambient = rgb(110, 110, 170) })
	K.ground(S, rgb(220, 220, 235), Enum.Material.Marble)
	K.prop(S, "Rv_t30_Plinth")
	local a, b = K.prop(S, "Rv_t30_A"), K.prop(S, "Rv_t30_B")
	local shards = K.fx(S, V(0, 3, 0), V(2, 2, 2), "stars", rgb(80, 140, 255), rgb(180, 220, 255), 0)
	local glow = S.light(K.anchor(S, V(0, 3, 2)), rgb(90, 150, 255), 0, 16)
	return function(u)
		local hover = K.ss(u, 0.05, 0.3)
		local shake = K.seg(u, 0.25, 0.5) * math.sin(u * 80) * 0.05
		local base = CFrame.new(0, 1.2 * hover, 0) * A(shake, u * 1.2, shake)
		local open = K.outBack(K.seg(u, 0.52, 0.68))
		a.at(base * CFrame.new(-2.4 * open, 0, 0) * A(0, 0.5 * open, 0))
		b.at(base * CFrame.new(2.4 * open, 0, 0) * A(0, -0.5 * open, 0))
		glow.Brightness = 4 * open
		if open > 0.05 then once(S, "hit", function() S.boom(S.O + V(0, 4.2, 0)); K.puff(shards, 60) end) end
		K.prize(S, (base * V(0, 3, 0)) + V(0, 0.8 * K.ss(u, 0.62, 0.82), 0), A(0, u * 5, 0), open > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(9, 5, 14), V(0, 3, 0) }, { 0.45, V(4, 5, 11), V(0, 4, 0) }, { 0.65, V(6, 6, 10), V(0, 4.2, 0) }, { 1, V(2.5, 5.6, 7.5), V(0, 4.8, 0) } }, u)
	end
end

-- 31 Maple Canopy: an autumn wind whips the maple leaves into a tornado; the sap bucket spits out the ball
T[31] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 16, Brightness = 2.2 })
	K.ground(S, rgb(170, 120, 60), Enum.Material.Grass)
	K.prop(S, "Rv_t31_Tree")
	K.prop(S, "Rv_t31_Bucket")
	local leaves = {}
	local rnd = Random.new(31)
	for i = 1, (K.lite and 24 or 44) do
		local p = S.part(V(0.9, 0.08, 0.7), CFrame.new(S.O), i % 2 == 0 and rgb(230, 80, 40) or rgb(255, 160, 40), Enum.Material.SmoothPlastic)
		leaves[i] = { p = p, a = rnd:NextNumber(0, math.pi * 2), h = rnd:NextNumber(0, 12), r = rnd:NextNumber(1.5, 4), s = rnd:NextNumber(0.8, 1.4) }
	end
	K.fx(S, V(-4, 14, -6), V(10, 2, 8), "leaves", rgb(230, 80, 40), rgb(255, 170, 50), 10, { EmissionDirection = Enum.NormalId.Bottom })
	return function(u)
		local spin = K.ss(u, 0.08, 0.3) * (1 - K.ss(u, 0.62, 0.8))
		local burst = K.ss(u, 0.6, 0.85)
		for _, l in leaves do
			local a = l.a + u * 18 * l.s
			local r = (l.r + l.h * 0.25) * (0.3 + 0.7 * spin) + 14 * burst
			local pos = V(-2 + math.cos(a) * r, 0.5 + l.h * spin + 3 * burst, -1.5 + math.sin(a) * r)
			l.p.CFrame = CFrame.new(S.O + pos) * A(a, a * 2, a * 0.5)
			l.p.Transparency = (spin < 0.05 and burst <= 0) and 1 or burst
		end
		local spit = K.seg(u, 0.52, 0.7)
		local ball = V(-4, 3, -2.6)
		if spit > 0 then ball = K.arc(V(-4, 3.4, -2.6), V(0, 3, 0), 5, spit) end
		if spit >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end); ball = V(0, bounceIn(u, 0.7, 3, 1.2), 0) end
		K.prize(S, ball, A(spit * 8, 0, 0), spit > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(8, 6, 14), V(-3, 7, -4) }, { 0.3, V(10, 8, 12), V(-2, 6, -2) }, { 0.6, V(7, 6, 11), V(-1, 4, -1) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 32 Windmill Lock: the sails pick up speed, the grain sack drops off the hoist, bursts, and the ball rolls out
T[32] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 9, Brightness = 2.4 })
	K.ground(S, rgb(130, 180, 90), Enum.Material.Grass)
	K.water(S, 0.2, 10, rgb(70, 140, 180), 0.2).CFrame = CFrame.new(S.O + V(-14, 0.2, 0)) * A(0, 0, math.pi / 2)
	K.prop(S, "Rv_t32_Mill")
	local sails, sack = K.prop(S, "Rv_t32_Sails"), K.prop(S, "Rv_t32_Sack")
	local grain = K.fx(S, V(3.2, 1.2, -2.4), V(2, 1, 2), "dust", rgb(240, 210, 140), rgb(220, 190, 120), 0)
	return function(u)
		local turn = u * 4 + u * u * 10
		sails.hinge(V(0, 14, -4.9), A(0, 0, -turn))
		local drop = K.inQuad(K.seg(u, 0.4, 0.5))
		local squash = K.seg(u, 0.5, 0.56)
		sack.at(CFrame.new(0, -4.6 * drop, 0))
		sack.scale(1 + 0.25 * math.sin(squash * math.pi))
		if squash > 0.6 then once(S, "burst", function() sack.fade(1); K.puff(grain, 80); K.shatter(S, S.O + V(3.2, 1.5, -2.4), 10, rgb(200, 170, 110), Enum.Material.Fabric, 12, 0.6) end) end
		local roll = K.ss(u, 0.56, 0.75)
		local ball = V(3.2, 1.5, -2.4):Lerp(V(0, 1.5, 2), roll)
		if roll > 0.9 then once(S, "hit", function() S.boom(S.O + V(0, 2, 2)) end) end
		K.prize(S, ball, A(-roll * 8, 0, roll * 4), squash > 0.6 and 1 or 0.01)
		return K.path(S, { { 0, V(12, 10, 20), V(0, 12, -5) }, { 0.38, V(10, 7, 12), V(2, 6, -2) }, { 0.58, V(8, 4, 10), V(2, 2, -1) }, { 1, V(2.5, 3, 9), V(0, 1.8, 2) } }, u)
	end
end

-- 33 Ribbon Carnival: the crank winds, the lid flies open, the jester springs out and tosses the ball
T[33] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 14, Brightness = 2.4 })
	K.ground(S, rgb(250, 230, 200), Enum.Material.SmoothPlastic)
	for i = 1, 6 do S.mesh("DecoGarland", CFrame.new(S.O + V(-15 + i * 5, 10, -12)), 1.2) end
	K.prop(S, "Rv_t33_Box")
	local lid, jack = K.prop(S, "Rv_t33_Lid"), K.prop(S, "Rv_t33_Jack")
	local conf = K.fx(S, V(0, 6, 0), V(3, 1, 3), "confetti", rgb(255, 80, 120), rgb(80, 160, 255), 0)
	return function(u)
		local pop = K.seg(u, 0.36, 0.48)
		local shake = (1 - K.seg(u, 0.34, 0.36)) * K.seg(u, 0.1, 0.34) * math.sin(u * 90) * 0.04
		lid.hinge(V(0, 4.6, -2.4), A(-rad(115) * K.outBack(pop) + shake, 0, 0))
		local spring = K.outBack(pop)
		jack.at(CFrame.new(0, -5 + 5 * spring, 0) * A(0, 0, math.sin(u * 30) * 0.15 * (1 - K.seg(u, 0.5, 0.8))))
		if pop > 0.3 then once(S, "pop", function() K.puff(conf, 100); S.sound("Hit") end) end
		local toss = K.seg(u, 0.52, 0.72)
		local ball = V(0, 9.4, 0.6)
		if toss > 0 then ball = K.arc(V(0, 9.4, 0.6), V(0, 1.5, 5), 4, toss) end
		if toss >= 1 then ball = V(0, bounceIn(u, 0.72, 1.5, 1.5), 5); once(S, "hit", function() S.boom(S.O + V(0, 2, 5)) end) end
		K.prize(S, ball, A(toss * 8, 0, 0), K.ss(u, 0.46, 0.52))
		return K.path(S, { { 0, V(8, 5, 12), V(0, 3, 0) }, { 0.36, V(7, 6, 12), V(0, 5, 0) }, { 0.55, V(6, 8, 14), V(0, 7, 1) }, { 1, V(2.5, 3, 12), V(0, 1.8, 5) } }, u)
	end
end

-- 34 Seahorse Reef: a big seahorse swims out of the kelp with the ball curled in its tail and sets it down
T[34] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 12, Brightness = 1.2, FogEnd = 120, FogColor = rgb(40, 120, 170) })
	K.prop(S, "Rv_t34_Kelp")
	local horse = K.prop(S, "Rv_t34_Horse", 1.5)
	K.fx(S, V(0, 0.5, -4), V(24, 1, 12), "bubbles", rgb(210, 245, 255), WHITE, 18)
	K.fx(S, V(0, 20, -6), V(30, 1, 20), "glow", rgb(150, 220, 255), rgb(90, 170, 220), 6, { Speed = NumberRange.new(0.2, 0.6), EmissionDirection = Enum.NormalId.Bottom })
	return function(u)
		local swim = K.ss(u, 0, 0.5)
		local away = K.inQuad(K.seg(u, 0.62, 0.95))
		local p = V(-18, 9, -8):Lerp(V(0, 3, 0), swim) + V(0, math.sin(u * 10) * 0.4 * (1 - swim), 0)
		local hp = p + V(0, 0, 0)
		if away > 0 then hp = V(0, 3, 0):Lerp(V(14, 22, -10), away) end
		horse.at(CFrame.new(hp) * A(0, rad(20) - rad(30) * swim, math.sin(u * 8) * 0.06))
		if swim >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, u < 0.62 and p or V(0, 3 + 0.5 * K.ss(u, 0.65, 0.85), 0), A(0, u * 4, 0), 1)
		return K.path(S, { { 0, V(4, 7, 20), V(-12, 8, -6) }, { 0.45, V(8, 8, 18), V(0, 8, 0) }, { 0.62, V(6, 5, 12), V(0, 4, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.4, 0) } }, u)
	end
end

-- 35 Agave Canyon: a mine cart thunders out of the tunnel, screeches to a stop and the ball bounces out of it
T[35] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 17, Brightness = 2.6 })
	K.ground(S, rgb(210, 140, 90), Enum.Material.Sand)
	K.prop(S, "Rv_t35_Canyon")
	local cart = K.prop(S, "Rv_t35_Cart")
	local sparks, sa = K.fx(S, V(0, 0.3, 0), V(3.6, 0.3, 3), "sparks", rgb(255, 220, 120), rgb(255, 140, 40), 0)
	local dust = K.fx(S, V(0, 0.5, 0), V(5, 1, 5), "dust", rgb(230, 180, 130), rgb(200, 140, 90), 0)
	return function(u)
		local ride = K.outQuad(K.seg(u, 0.12, 0.48))
		local z = -26 + 26 * ride
		local brake = K.seg(u, 0.48, 0.54)
		cart.at(CFrame.new(0, 0, z) * CFrame.new(0, 0, 2.3) * A(rad(10) * math.sin(brake * math.pi), 0, 0) * CFrame.new(0, 0, -2.3) * A(0, 0, math.sin(u * 40) * 0.02 * (1 - ride)))
		sa.Position = S.O + V(0, 0.3, z)
		K.rate(sparks, (ride > 0.1 and ride < 1) and 90 or 0)
		if brake > 0 then once(S, "brake", function() K.puff(dust, 50); S.sound("Hit") end) end
		local hop = K.seg(u, 0.52, 0.7)
		local ball = V(0, 3, z) + V(0, 5 * math.sin(hop * math.pi), 0)
		if hop >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end); ball = V(0, bounceIn(u, 0.7, 3, 0.8), 0) end
		K.prize(S, ball, A(hop * 7, 0, 0), 1)
		return K.path(S, { { 0, V(3, 5, 14), V(0, 3, -18) }, { 0.45, V(5, 4, 11), V(0, 2.5, -2) }, { 0.6, V(6, 6, 11), V(0, 5, 0) }, { 1, V(2.5, 4.6, 8), V(0, 3.4, 0) } }, u)
	end
end

-- 36 Glacier Observatory: the dome shutters slide apart, the telescope rises and its beam condenses a star
T[36] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 23, Brightness = 1, Ambient = rgb(110, 130, 180) })
	K.ground(S, rgb(230, 240, 255), Enum.Material.Snow)
	K.prop(S, "Rv_t36_Base")
	local dl, dr, scope = K.prop(S, "Rv_t36_DomeL"), K.prop(S, "Rv_t36_DomeR"), K.prop(S, "Rv_t36_Scope")
	local ray = K.neon(S, V(0.8, 0.8, 1), V(0, 10, 0), rgb(150, 230, 255))
	ray.Transparency = 1
	local star = S.ball(1, S.O + V(0, 3, 0), WHITE, Enum.Material.Neon)
	star.Transparency = 1
	K.fx(S, V(0, 30, -10), V(60, 1, 30), "snow", WHITE, rgb(200, 230, 255), 14)
	K.fx(S, V(0, 34, -30), V(80, 4, 4), "glow", rgb(120, 255, 200), rgb(160, 120, 255), 8, { Size = NumberSequence.new(4, 0), Speed = NumberRange.new(1, 2) })
	return function(u)
		local open = K.ss(u, 0.08, 0.3)
		dl.at(CFrame.new(-3.4 * open, 0, 0))
		dr.at(CFrame.new(3.4 * open, 0, 0))
		local tilt = K.ss(u, 0.28, 0.42)
		scope.hinge(V(0, 9, -10), A(-rad(10) * tilt, 0, 0))
		local fire = K.ss(u, 0.42, 0.5) * (1 - K.ss(u, 0.66, 0.72))
		local tip = V(0, 16, -5.5)
		if fire > 0 then K.beam(ray, S.O + tip, S.O + V(0, 3, 0), 0.4 + 0.5 * fire) else ray.Transparency = 1 end
		local cond = K.ss(u, 0.48, 0.66)
		star.Size = V(1, 1, 1) * (9 - 6.2 * cond)
		star.Transparency = cond > 0 and (0.2 + 0.6 * (1 - cond)) or 1
		if cond >= 1 then star.Transparency = 1; once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3, 0), A(0, u * 5, 0), cond >= 1 and 1 or 0.01)
		return K.path(S, { { 0, V(14, 6, 18), V(0, 8, -10) }, { 0.38, V(10, 6, 16), V(0, 12, -8) }, { 0.6, V(7, 5, 12), V(0, 4, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 37 Magma Pipes: the gauge needle redlines, the valve wheel spins, steam screams and the pipe fires the ball out
T[37] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 0.8, Ambient = rgb(120, 60, 40) })
	K.ground(S, rgb(50, 40, 40), Enum.Material.CrackedLava)
	K.prop(S, "Rv_t37_Pipes")
	local wheel, needle = K.prop(S, "Rv_t37_Wheel"), K.prop(S, "Rv_t37_Needle")
	local steam1 = K.fx(S, V(-8, 8.5, -10), V(1, 1, 1), "steam", WHITE, rgb(220, 200, 200), 0)
	local steam2 = K.fx(S, V(0, 7.4, -5.6), V(1, 1, 1), "steam", WHITE, rgb(220, 200, 200), 0)
	local blast = K.fx(S, V(0, 3, -3), V(1.5, 1.5, 0.5), "embers", rgb(255, 200, 80), rgb(255, 80, 20), 0, { EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(12, 24), SpreadAngle = Vector2.new(25, 25) })
	return function(u)
		local press = K.ss(u, 0.05, 0.45)
		needle.hinge(V(-3.4, 9, -3.0), A(0, 0, rad(60) - rad(120) * press + math.sin(u * 70) * 0.06 * press))
		wheel.hinge(V(3.4, 7, -3.4), A(0, 0, -u * 20 * K.seg(u, 0.25, 0.5)))
		K.rate(steam1, press > 0.4 and 40 * press or 0)
		K.rate(steam2, press > 0.6 and 50 * press or 0)
		local fire = K.seg(u, 0.5, 0.68)
		if fire > 0 then once(S, "fire", function() K.puff(blast, 90); S.sound("Hit"); S.flash(rgb(255, 180, 90), 0.2, 0.15) end) end
		local ball = V(0, 3, -4)
		if fire > 0 then ball = K.arc(V(0, 3, -3.5), V(0, 1.5, 5), 4, fire) end
		if fire >= 1 then ball = V(0, bounceIn(u, 0.68, 1.5, 1.4), 5); once(S, "hit", function() S.boom(S.O + V(0, 2, 5)) end) end
		K.prize(S, ball, A(fire * 10, 0, 0), fire > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(-6, 9, 6), V(-3.4, 9, -3) }, { 0.4, V(6, 7, 8), V(1, 6, -4) }, { 0.55, V(7, 5, 10), V(0, 3, 0) }, { 1, V(2.5, 3, 12), V(0, 1.8, 5) } }, u)
	end
end

-- 38 Tea Terrace: the teapot tips and pours a golden stream; the ball rises out of the steaming cup
T[38] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 17.5, Brightness = 2 })
	K.ground(S, rgb(170, 140, 100), Enum.Material.WoodPlanks)
	for i = 1, 4 do S.mesh("LandBamboo", CFrame.new(S.O + V(-16 + i * 8, 0, -16)), 1) end
	K.prop(S, "Rv_t38_Cup")
	local pot = K.prop(S, "Rv_t38_Pot")
	local stream = K.neon(S, V(0.4, 0.4, 1), V(0, 6, 0), rgb(200, 130, 50))
	stream.Material = Enum.Material.Glass
	local steam = K.fx(S, V(0, 4.2, 0), V(5, 0.4, 5), "steam", WHITE, rgb(240, 240, 240), 10)
	local splash = K.fx(S, V(0, 3.7, 0), V(1, 0.4, 1), "splash", rgb(220, 160, 80), rgb(255, 220, 150), 0, { Speed = NumberRange.new(4, 8) })
	return function(u)
		local tilt = K.ss(u, 0.1, 0.3) * (1 - K.ss(u, 0.52, 0.62))
		local pcf = CFrame.new(-5, 9, -3) * A(0, 0, -rad(42) * tilt) * CFrame.new(5, -9, 3)
		pot.at(pcf)
		local spout = pcf * V(-0.6, 10.6, -3)
		local pouring = u > 0.26 and u < 0.55
		if pouring then K.beam(stream, S.O + spout, S.O + V(0, 3.7, 0), 0.4 + 0.08 * math.sin(u * 60)) else stream.Transparency = 1 end
		K.rate(splash, pouring and 40 or 0)
		local rise = K.ss(u, 0.56, 0.76)
		if rise > 0 then once(S, "hit", function() S.boom(S.O + V(0, 4.5, 0)) end) end
		K.prize(S, V(0, 2.2 + 3.2 * rise, 0), A(0, u * 6, 0), math.max(0.01, rise))
		return K.path(S, { { 0, V(5, 9, 14), V(-3, 7, -2) }, { 0.3, V(4, 8, 12), V(-1, 6, -1) }, { 0.55, V(4, 7, 10), V(0, 4, 0) }, { 1, V(2, 6.4, 7.5), V(0, 5.2, 0) } }, u)
	end
end

-- 39 Comet Outpost: the radar dish swings round and locks on; a comet streaks down straight into the catch net
T[39] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 1, Brightness = 1, Ambient = rgb(100, 110, 160) })
	K.ground(S, rgb(150, 150, 170), Enum.Material.Slate)
	K.prop(S, "Rv_t39_Base")
	local dish, net = K.prop(S, "Rv_t39_Dish"), K.prop(S, "Rv_t39_Net")
	local head = S.ball(2.4, S.O + V(0, 80, 0), rgb(160, 230, 255), Enum.Material.Neon)
	local tail = S.emit(head, { Color = ColorSequence.new(rgb(200, 240, 255), rgb(90, 160, 255)), Rate = 120, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(0.5, 1.5), Size = NumberSequence.new(1.8, 0), Transparency = NumberSequence.new(0.2, 1) })
	K.fx(S, V(0, 40, -30), V(80, 1, 20), "stars", WHITE, rgb(180, 220, 255), 6)
	local from, to = V(-50, 60, -70), V(0, 2.6, 0)
	return function(u)
		local fall = K.inQuad(K.seg(u, 0.25, 0.52))
		local p = from:Lerp(to, fall)
		head.Position = S.O + p
		head.Transparency = fall >= 1 and 1 or 0
		tail.Enabled = fall > 0 and fall < 1
		local aim = (u < 0.25 and from or p) - V(-7, 10, -6)
		local yaw = math.atan2(-aim.X, -aim.Z)
		local track = K.ss(u, 0.0, 0.2)
		dish.hinge(V(-7, 10, -6), A(0, yaw * track, 0) * A(rad(30) * track, 0, 0))
		local sag = fall >= 1 and math.sin(K.seg(u, 0.52, 0.62) * math.pi) * 0.8 or 0
		net.at(CFrame.new(0, -sag, 0))
		if fall >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); S.sound("Hit") end) end
		K.prize(S, V(0, 2.6 - sag + 0.8 * K.ss(u, 0.62, 0.82), 0), A(0, u * 5, 0), fall >= 1 and 1 or 0.01)
		return K.path(S, { { 0, V(4, 6, 14), V(-7, 11, -6) }, { 0.25, V(6, 5, 14), V(-30, 40, -50) }, { 0.5, V(7, 5, 12), V(0, 3, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.2, 0) } }, u)
	end
end

-- 40 Copper Turbine: the turbine spools up with a whine, the core capsule overloads and splits, ejecting the ball
T[40] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 17, Brightness = 1.6, Ambient = rgb(130, 100, 80) })
	K.ground(S, rgb(90, 80, 70), Enum.Material.Metal)
	K.prop(S, "Rv_t40_Housing")
	local rotor, ca, cb = K.prop(S, "Rv_t40_Rotor"), K.prop(S, "Rv_t40_CoreA"), K.prop(S, "Rv_t40_CoreB")
	local arcs = K.fx(S, V(0, 3, 0), V(3, 3, 3), "sparks", rgb(90, 240, 255), WHITE, 0)
	local steam = K.fx(S, V(0, 5.6, 0), V(4, 0.5, 4), "steam", WHITE, rgb(220, 230, 240), 0)
	local glow = S.light(K.anchor(S, V(0, 3, 2)), rgb(90, 240, 255), 0, 16)
	local ang = 0
	return function(u, dt)
		local spool = K.ss(u, 0.05, 0.5)
		ang += (1 + 30 * spool) * (dt or 0.016)
		rotor.hinge(V(0, 10, -7), A(0, 0, ang))
		glow.Brightness = 5 * spool
		K.rate(arcs, spool > 0.3 and u < 0.56 and 50 * spool or 0)
		K.rate(steam, (u > 0.4 and u < 0.62) and 40 or 0)
		local open = K.outBack(K.seg(u, 0.56, 0.7))
		local jit = (1 - K.seg(u, 0.54, 0.56)) * K.seg(u, 0.3, 0.54) * math.sin(u * 100) * 0.05
		ca.at(CFrame.new(-1.8 * open + jit, 0, 0) * CFrame.new(-2.3, 0.6, 0) * A(0, 0, 0.6 * open) * CFrame.new(2.3, -0.6, 0))
		cb.at(CFrame.new(1.8 * open - jit, 0, 0) * CFrame.new(2.3, 0.6, 0) * A(0, 0, -0.6 * open) * CFrame.new(-2.3, -0.6, 0))
		if open > 0.05 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		local pop = K.seg(u, 0.58, 0.76)
		K.prize(S, V(0, 3 + 3 * math.sin(pop * math.pi) + 0.6 * pop, 0), A(pop * 6, u * 4, 0), open > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(12, 10, 14), V(0, 9, -7) }, { 0.45, V(8, 6, 12), V(0, 4, -2) }, { 0.65, V(7, 6, 11), V(0, 4.5, 0) }, { 1, V(2.5, 4.6, 8), V(0, 3.6, 0) } }, u)
	end
end

-- 41 Thunder Spires: the tesla spires charge and hurl lightning into a plasma knot that collapses into the ball
T[41] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 0.9, Ambient = rgb(90, 100, 140) })
	K.ground(S, rgb(60, 60, 80), Enum.Material.Slate)
	S.mesh("LandStormCloud", CFrame.new(S.O + V(0, 30, -20)), 2.2)
	K.prop(S, "Rv_t41_Spires")
	local ring = K.prop(S, "Rv_t41_Ring")
	local tops = {}
	for i = 0, 2 do local a = rad(90 + i * 120); tops[i + 1] = V(math.cos(a) * 9, 12.8, math.sin(a) * 9 - 2) end
	local bolts = {}
	for i = 1, 3 do bolts[i] = {}; for j = 1, 5 do bolts[i][j] = K.neon(S, V(0.2, 0.2, 1), V(), j % 2 == 0 and WHITE or rgb(170, 255, 120)) end end
	local plasma = S.ball(1, S.O + V(0, 6, 0), rgb(200, 255, 170), Enum.Material.Neon)
	plasma.Transparency = 1
	local rnd = Random.new()
	local timer = 0
	return function(u, dt)
		local on = u > 0.22 and u < 0.6
		timer -= dt or 0.016
		if timer <= 0 then
			timer = 0.06
			for i, segs in bolts do
				local prev = tops[i]
				for j, p in segs do
					local nxt = tops[i]:Lerp(V(0, 6, 0), j / #segs) + (j < #segs and rnd:NextUnitVector() * 1.2 or Vector3.zero)
					if on then K.beam(p, S.O + prev, S.O + nxt, 0.25) else p.Transparency = 1 end
					prev = nxt
				end
			end
			if on then S.sound("Hit") end
		end
		local grow = K.ss(u, 0.22, 0.55)
		local collapse = K.ss(u, 0.55, 0.64)
		plasma.Size = V(1, 1, 1) * (0.5 + 5 * grow) * (1 - 0.85 * collapse) * (1 + 0.08 * math.sin(u * 90))
		plasma.Transparency = (grow > 0 and collapse < 1) and 0.25 or 1
		if collapse >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 6, 0)) end) end
		local down = K.ss(u, 0.66, 0.82)
		ring.at(CFrame.new(0, 3, 0) * A(u * 3, u * 5, 0) * CFrame.new(0, -3, 0) * CFrame.new(0, 3 * (1 - down), 0))
		K.prize(S, V(0, 6 - 3 * down, 0), A(0, u * 6, 0), collapse >= 1 and 1 or 0.01)
		return K.path(S, { { 0, V(0, 8, 22), V(0, 9, -2) }, { 0.4, V(10, 9, 16), V(0, 7, -1) }, { 0.62, V(7, 7, 12), V(0, 6, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.2, 0) } }, u)
	end
end

-- 42 Dragonfly Marsh: a swarm of dragonflies darts over the reeds, then six of them lift the ball together
T[42] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 18, Brightness = 1.8, Ambient = rgb(140, 130, 110) })
	K.prop(S, "Rv_t42_Reeds")
	local cols = { rgb(60, 200, 160), rgb(80, 140, 255), rgb(255, 120, 60), rgb(200, 90, 255), rgb(255, 210, 60), rgb(255, 80, 140) }
	local flies = {}
	for i = 1, 6 do flies[i] = K.prop(S, "Rv_t42_Fly", 1.3, { Body = cols[i] }) end
	K.fx(S, V(0, 2, -2), V(20, 2, 14), "glow", rgb(220, 255, 150), rgb(160, 255, 200), 10, { Size = NumberSequence.new(0.35, 0) })
	return function(u)
		local gather = K.ss(u, 0.35, 0.5)
		local lift = K.ss(u, 0.5, 0.72)
		local away = K.inQuad(K.seg(u, 0.8, 1))
		local ball = V(0, 0.9 + 3 * lift, 0)
		for i, f in flies do
			local a = i * math.pi / 3 + u * 6
			local wild = V(math.cos(a * 1.3 + i) * (5 + i), 3 + math.sin(a * 2 + i) * 2, math.sin(a + i) * 4 - 2)
			local hold = ball + V(math.cos(i * math.pi / 3) * 2.2, 1.4 + math.sin(u * 40 + i) * 0.15, math.sin(i * math.pi / 3) * 2.2)
			local pos = wild:Lerp(hold, gather) + V(math.cos(i) * 20, 10, math.sin(i) * 20) * away
			local look = gather > 0.5 and (ball + V(0, 1.4, 0)) or (pos + V(-math.sin(a), 0, math.cos(a)))
			f.at(CFrame.lookAt(pos, look + V(0.001, 0, 0)) * A(0, math.pi, 0) * A(0, 0, math.sin(u * 120 + i) * 0.1))
		end
		if lift > 0 then once(S, "hit", function() S.boom(S.O + V(0, 2, 0)) end) end
		K.prize(S, ball, A(0, u * 4, 0), math.max(0.01, K.ss(u, 0.42, 0.52)))
		return K.path(S, { { 0, V(10, 6, 14), V(0, 3, -2) }, { 0.4, V(8, 5, 12), V(0, 2, 0) }, { 0.7, V(5, 5, 10), V(0, 3.6, 0) }, { 1, V(2.5, 5, 8), V(0, 3.9, 0) } }, u)
	end
end

-- 43 Hologram Lab: the scanner ring sweeps up and down and prints the ball slice by slice, then it turns solid
T[43] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1, Ambient = rgb(90, 110, 160) })
	K.ground(S, rgb(30, 35, 55), Enum.Material.Metal)
	K.prop(S, "Rv_t43_Lab")
	local ring = K.prop(S, "Rv_t43_Ring")
	local slices = {}
	local n = K.lite and 9 or 15
	for i = 1, n do
		local y = -1.4 + 2.8 * (i - 0.5) / n
		local r = math.sqrt(math.max(0.05, 1.5 ^ 2 - y ^ 2))
		local p = S.part(V(0.12, r * 2, r * 2), CFrame.new(S.O + V(0, 3 + y, 0)) * A(0, 0, math.pi / 2), i % 2 == 0 and rgb(60, 200, 255) or col, Enum.Material.Neon, Enum.PartType.Cylinder)
		p.Transparency = 1
		slices[i] = { p = p, y = y }
	end
	K.fx(S, V(0, 1.3, 0), V(5, 0.2, 5), "glow", rgb(60, 200, 255), WHITE, 12, { EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(1, 3), Size = NumberSequence.new(0.3, 0) })
	return function(u)
		local scan = K.seg(u, 0.18, 0.62)
		local ry = 3 + math.sin(scan * math.pi * 3) * 1.7
		ring.at(CFrame.new(0, (scan > 0 and scan < 1) and ry or 1.2 + 6 * K.ss(u, 0.62, 0.8), 0) * A(0, u * 4, 0))
		local built = scan * n
		for i, sl in slices do
			sl.p.Transparency = (i <= built and u < 0.66) and 0.35 + 0.2 * math.sin(u * 50 + i) or 1
		end
		local solid = u >= 0.66
		if solid then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3 + 0.6 * K.ss(u, 0.68, 0.85), 0), A(0, u * 5, 0), solid and 1 or 0.01)
		return K.path(S, { { 0, V(10, 7, 14), V(0, 3, -4) }, { 0.3, V(5, 5, 10), V(0, 3, 0) }, { 0.62, V(-4, 5, 9), V(0, 3, 0) }, { 1, V(2.5, 4.6, 8), V(0, 3.4, 0) } }, u)
	end
end

-- 44 Saturn Rings: under a giant ringed planet three rings whirl round the stage and collapse into the ball
T[44] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1.1, Ambient = rgb(120, 110, 160) })
	K.ground(S, rgb(110, 100, 120), Enum.Material.Slate)
	K.prop(S, "Rv_t44_Planet")
	local rings = K.prop(S, "Rv_t44_Rings")
	local core = S.ball(1, S.O + V(0, 3, 0), rgb(255, 240, 200), Enum.Material.Neon)
	core.Transparency = 1
	K.fx(S, V(0, 30, -20), V(80, 1, 30), "stars", WHITE, rgb(255, 230, 180), 8)
	return function(u)
		local shrink = K.inQuad(K.seg(u, 0.3, 0.62))
		local s = 2.6 - 2.3 * shrink
		rings.grow(V(0, 0, 0), s, CFrame.new(0, 3, 0) * A(0.5 + u * 1.5, u * 6 * (1 + 3 * shrink), 0.3))
		rings.fade(u > 0.62 and 1 or 0)
		core.Size = V(1, 1, 1) * (0.4 + 2.6 * K.ss(u, 0.2, 0.6))
		core.Transparency = (u > 0.2 and u < 0.62) and 0.2 or 1
		if u > 0.62 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3 + 0.6 * K.ss(u, 0.64, 0.84), 0), A(0, u * 5, 0), u > 0.62 and 1 or 0.01)
		return K.path(S, { { 0, V(4, 4, 22), V(8, 14, -36) }, { 0.3, V(10, 8, 16), V(0, 4, 0) }, { 0.6, V(7, 5, 11), V(0, 3, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.4, 0) } }, u)
	end
end

-- 45 Ruby Bastion: the drawbridge crashes down, the cannon in the gate recoils and fires the ball across it
T[45] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 18, Brightness = 1.6 })
	K.ground(S, rgb(110, 150, 90), Enum.Material.Grass)
	K.prop(S, "Rv_t45_Castle")
	local bridge, cannon = K.prop(S, "Rv_t45_Bridge"), K.prop(S, "Rv_t45_Cannon")
	local dust = K.fx(S, V(0, 0.5, -5), V(6, 1, 8), "dust", rgb(190, 170, 140), rgb(150, 130, 110), 0)
	local smoke = K.fx(S, V(0, 1.9, -9.4), V(1.5, 1.5, 0.5), "smoke", rgb(200, 200, 200), rgb(120, 120, 120), 0, { EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(4, 8) })
	return function(u)
		local down = K.bounce(K.seg(u, 0.1, 0.36))
		bridge.hinge(V(0, 0.3, -10), A(-rad(90) * (1 - down), 0, 0))
		if down > 0.99 then once(S, "thud", function() K.puff(dust, 60); S.sound("Hit") end) end
		local recoil = K.seg(u, 0.46, 0.52)
		cannon.at(CFrame.new(0, 0, -1.2 * math.sin(recoil * math.pi)))
		if recoil > 0 then once(S, "fire", function() K.puff(smoke, 50); S.flash(rgb(255, 200, 150), 0.2, 0.12) end) end
		local fly = K.seg(u, 0.47, 0.68)
		local ball = V(0, 1.9, -11)
		if fly > 0 then ball = K.arc(V(0, 1.9, -9.5), V(0, 1.5, 4), 4, fly) end
		if fly >= 1 then ball = V(0, bounceIn(u, 0.68, 1.5, 1.4), 4); once(S, "hit", function() S.boom(S.O + V(0, 2, 4)) end) end
		K.prize(S, ball, A(fly * 10, 0, 0), fly > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(10, 8, 18), V(0, 8, -10) }, { 0.4, V(6, 5, 12), V(0, 3, -8) }, { 0.6, V(8, 5, 12), V(0, 2, -1) }, { 1, V(2.5, 3, 12), V(0, 1.8, 4) } }, u)
	end
end

-- 46 Blossom Ridge: a sakura petal storm spirals under the torii and knots into the ball
T[46] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 18, Brightness = 1.7, Ambient = rgb(170, 130, 140) })
	K.ground(S, rgb(130, 170, 110), Enum.Material.Grass)
	K.prop(S, "Rv_t46_Tree")
	K.prop(S, "Rv_t46_Torii")
	local petals = {}
	local rnd = Random.new(46)
	for i = 1, (K.lite and 26 or 50) do
		local p = S.part(V(0.5, 0.06, 0.4), CFrame.new(S.O), i % 3 == 0 and WHITE or rgb(255, 170, 200), Enum.Material.SmoothPlastic)
		petals[i] = { p = p, a = rnd:NextNumber(0, math.pi * 2), r = rnd:NextNumber(3, 9), h = rnd:NextNumber(0, 10), s = rnd:NextNumber(0.7, 1.3) }
	end
	K.fx(S, V(-6, 10, -5.5), V(8, 3, 6), "petals", rgb(255, 180, 210), WHITE, 14)
	return function(u)
		local swirl = K.ss(u, 0.05, 0.3)
		local knot = K.inQuad(K.seg(u, 0.3, 0.6))
		local burst = K.ss(u, 0.6, 0.85)
		for _, l in petals do
			local a = l.a + u * 14 * l.s
			local r = l.r * (1 - 0.9 * knot) + 16 * burst
			local pos = V(math.cos(a) * r, 3 + (l.h - 3) * (1 - knot) * swirl + 4 * burst, math.sin(a) * r)
			l.p.CFrame = CFrame.new(S.O + pos) * A(a, a * 1.7, a * 0.3)
			l.p.Transparency = swirl < 0.05 and 1 or burst
		end
		if knot >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3 + 0.6 * K.ss(u, 0.62, 0.82), 0), A(0, u * 6, 0), knot >= 1 and 1 or 0.01)
		local e, a = K.orbit(S, u, 15 - 7 * u, 6 - 2 * u, 0.3, 1.6, V(0, 3.5, 0))
		return e, a
	end
end

-- 47 Sail Loft: the ship rolls in a gust, the sail rips down the middle and the ball drops from the crow's nest
T[47] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 15, Brightness = 2.3 })
	K.water(S, 0, 700, rgb(40, 130, 190), 0.1)
	local ship, sa, sb = K.prop(S, "Rv_t47_Ship"), K.prop(S, "Rv_t47_SailA"), K.prop(S, "Rv_t47_SailB")
	K.fx(S, V(10, 0.5, 0), V(1, 1, 8), "splash", WHITE, rgb(180, 230, 255), 20)
	return function(u)
		local roll = math.sin(u * 7) * 0.05
		local cf = CFrame.new(0, math.sin(u * 5) * 0.3, 0) * A(roll, 0, roll * 0.6)
		ship.at(cf)
		local rip = K.ss(u, 0.36, 0.5)
		if rip > 0 then once(S, "rip", function() S.sound("Hit") end) end
		sa.at(cf * CFrame.new(-2.2 * rip, 0, 0.3 * rip) * CFrame.new(-3.5, 13, -3.8) * A(0, rad(30) * rip, -rad(25) * rip) * CFrame.new(3.5, -13, 3.8))
		sb.at(cf * CFrame.new(2.2 * rip, 0, 0.3 * rip) * CFrame.new(3.5, 13, -3.8) * A(0, -rad(30) * rip, rad(25) * rip) * CFrame.new(-3.5, -13, 3.8))
		local drop = K.seg(u, 0.5, 0.66)
		local ball = cf * V(0, 17.9, -4)
		if drop > 0 then ball = (cf * V(0, 17.9, -4)):Lerp(V(0, 3, 0), K.inQuad(drop)) end
		if drop >= 1 then ball = V(0, bounceIn(u, 0.66, 3, 1.4), 0); once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, ball, A(drop * 6, 0, 0), 1)
		return K.path(S, { { 0, V(16, 8, 20), V(0, 10, -2) }, { 0.45, V(10, 14, 14), V(0, 15, -4) }, { 0.62, V(8, 6, 12), V(0, 4, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 48 Macaron Palace: sprinkles rain on the cake stand; the top macaron shell lifts and flips, the ball floats up
T[48] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 14, Brightness = 2.4 })
	K.ground(S, rgb(255, 225, 235), Enum.Material.SmoothPlastic)
	K.prop(S, "Rv_t48_Stand")
	K.prop(S, "Rv_t48_MacBot")
	local top = K.prop(S, "Rv_t48_MacTop")
	K.fx(S, V(0, 16, -2), V(20, 1, 14), "confetti", rgb(255, 160, 200), rgb(160, 235, 200), 16, { EmissionDirection = Enum.NormalId.Bottom, Speed = NumberRange.new(1, 3), Size = NumberSequence.new(0.25) })
	local puff = K.fx(S, V(0, 3, 0), V(4, 1, 4), "stars", rgb(255, 230, 240), rgb(255, 190, 220), 0)
	return function(u)
		local lift = K.outBack(K.seg(u, 0.36, 0.5))
		local flip = K.ss(u, 0.5, 0.68)
		local wig = (1 - K.seg(u, 0.34, 0.36)) * K.seg(u, 0.12, 0.34) * math.sin(u * 60) * 0.05
		top.at(CFrame.new(4.5 * flip, 3.2 * lift - 2.6 * flip, -1.5 * flip) * CFrame.new(0, 3.6, 0) * A(wig, 0, -math.pi * 0.9 * flip) * CFrame.new(0, -3.6, 0))
		if lift > 0.2 then once(S, "hit", function() S.boom(S.O + V(0, 3.4, 0)); K.puff(puff, 40) end) end
		local rise = K.ss(u, 0.46, 0.68)
		K.prize(S, V(0, 3 + 1.8 * rise, 0), A(0, u * 5, 0), math.max(0.01, K.ss(u, 0.4, 0.5)))
		return K.path(S, { { 0, V(9, 7, 13), V(0, 4, -4) }, { 0.35, V(6, 5, 10), V(0, 3, 0) }, { 0.6, V(4, 7, 9), V(0, 4, 0) }, { 1, V(2, 5.8, 7.5), V(0, 4.8, 0) } }, u)
	end
end

-- 49 Jellyfish Grotto: a giant glowing jellyfish pulses down through the dark grotto and lets the ball go
T[49] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 0.6, Ambient = rgb(70, 60, 130), FogEnd = 90, FogColor = rgb(20, 20, 60) })
	K.ground(S, rgb(50, 45, 80), Enum.Material.Sand)
	K.prop(S, "Rv_t49_Grotto")
	local jelly = K.prop(S, "Rv_t49_Jelly", 1.2)
	K.fx(S, V(0, 0.5, -4), V(20, 1, 12), "bubbles", rgb(170, 220, 255), WHITE, 12)
	local glow = S.light(K.anchor(S, V(0, 8, 0)), rgb(200, 140, 255), 4, 22)
	return function(u)
		local pulse = math.sin(u * 22)
		local down = K.ss(u, 0, 0.55)
		local up = K.inQuad(K.seg(u, 0.64, 1))
		local p = V(0, 24 - 17.6 * down + 24 * up + pulse * 0.3, 0)
		jelly.at(CFrame.new(p) * A(0, u * 1.5, math.sin(u * 5) * 0.06))
		jelly.scale(1 + 0.08 * pulse)
		glow.Parent.Position = S.O + p
		local release = K.ss(u, 0.56, 0.74)
		if release > 0 then once(S, "hit", function() S.boom(S.O + V(0, 4, 0)) end) end
		local ball = (u < 0.56) and p or (V(0, 6.4, 0):Lerp(V(0, 3, 0), release))
		K.prize(S, ball, A(0, u * 4, 0), 1)
		return K.path(S, { { 0, V(6, 8, 16), V(0, 18, 0) }, { 0.5, V(7, 6, 14), V(0, 7, 0) }, { 0.72, V(5, 5, 10), V(0, 3.5, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.2, 0) } }, u)
	end
end

-- 50 Sandstone Mesa: the stone totem's eyes light up, the earth rumbles and its jaw grinds open to roll the ball out
T[50] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 17.5, Brightness = 2.6 })
	K.ground(S, rgb(220, 160, 100), Enum.Material.Sand)
	for i = 1, 4 do S.mesh("LandMesa", CFrame.new(S.O + V(-30 + i * 14, 0, -36 - (i % 2) * 6)), 1.4) end
	local totem, jaw = K.prop(S, "Rv_t50_Totem"), K.prop(S, "Rv_t50_Jaw")
	local dust = K.fx(S, V(0, 13.5, -2.4), V(7, 0.5, 6), "dust", rgb(230, 190, 140), rgb(200, 150, 100), 0, { EmissionDirection = Enum.NormalId.Bottom })
	local eyes = S.light(K.anchor(S, V(0, 8.6, 1.4)), rgb(255, 210, 90), 0, 12)
	return function(u)
		local wake = K.ss(u, 0.1, 0.3)
		eyes.Brightness = 5 * wake
		totem.slot("Glow", { Color = rgb(255, 210, 90):Lerp(WHITE, wake * 0.5) })
		local rumble = K.seg(u, 0.25, 0.45) * (1 - K.seg(u, 0.5, 0.55))
		totem.at(CFrame.new(math.sin(u * 90) * 0.05 * rumble, 0, 0))
		K.rate(dust, rumble > 0 and 40 or 0)
		local open = K.ss(u, 0.4, 0.55)
		jaw.hinge(V(0, 2.4, -4.2), A(rad(18) * open, 0, 0))
		local roll = K.seg(u, 0.55, 0.74)
		local ball = V(0, 3.4, -2)
		if roll > 0 then ball = K.arc(V(0, 3.4, -1.5), V(0, 1.5, 4), 1.5, K.inQuad(roll)) end
		if roll >= 1 then ball = V(0, bounceIn(u, 0.74, 1.5, 1), 4); once(S, "hit", function() S.boom(S.O + V(0, 2, 4)) end) end
		K.prize(S, ball, A(roll * 10, 0, 0), math.max(0.01, K.ss(u, 0.48, 0.58)))
		return K.path(S, { { 0, V(0, 9, 22), V(0, 8, -2) }, { 0.35, V(3, 7, 14), V(0, 7, -1) }, { 0.55, V(6, 4, 11), V(0, 3, 0) }, { 1, V(2.5, 3, 12), V(0, 1.8, 4) } }, u)
	end
end

return T
