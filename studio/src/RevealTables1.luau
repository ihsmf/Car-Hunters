-- CUE HUNTERS ball-drop scenes, tables 1-25 (one story per table, props from blender/reveal_props_a.py).
-- Each entry: function(S, it, k, col, K) -> step(u, dt) -> eye, at. See RevealKit for the helpers.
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

-- 1 Apple Orchard: a golden apple sways on the branch, drops, bounces and splits; the ball is its core
T[1] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 15, Brightness = 2.6 })
	K.ground(S, rgb(110, 185, 80), Enum.Material.Grass)
	for i = 1, 5 do S.mesh("LandTree", CFrame.new(S.O + V(math.cos(i * 1.3) * 18, 0, -12 + math.sin(i * 1.3) * 6)) * A(0, i, 0), 1.6) end
	K.prop(S, "Rv_t01_Branch")
	local a, b = K.prop(S, "Rv_t01_A"), K.prop(S, "Rv_t01_B")
	K.fx(S, V(0, 20, -2), V(24, 1, 16), "leaves", rgb(130, 200, 80), rgb(240, 170, 60), 18 + 20 * k, { EmissionDirection = Enum.NormalId.Bottom })
	local juice = K.fx(S, V(0, 3, 0), V(2, 2, 2), "sparks", rgb(255, 220, 90), WHITE, 0)
	K.prize(S, V(0, 3, 0), nil, 0.01)
	return function(u)
		local hang, drop, split = 7.8, K.seg(u, 0.3, 0.52), K.ss(u, 0.56, 0.7)
		local y = hang * (1 - K.bounce(drop))
		local sway = (1 - K.seg(u, 0.25, 0.3)) * math.sin(u * 30) * 0.12
		local base = CFrame.new(0, y, 0) * CFrame.new(0, 6.8, 0) * A(0, 0, sway) * CFrame.new(0, -6.8, 0)
		a.at(base * CFrame.new(-1.4 * split, 0, 0) * CFrame.new(0, 0.3, 0) * A(0, 0, 1.0 * split) * CFrame.new(0, -0.3, 0))
		b.at(base * CFrame.new(1.4 * split, 0, 0) * CFrame.new(0, 0.3, 0) * A(0, 0, -1.0 * split) * CFrame.new(0, -0.3, 0))
		if split > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); K.puff(juice, 40) end) end
		local show = K.ss(u, 0.58, 0.72)
		K.prize(S, V(0, 3 + 0.8 * math.sin(show * math.pi), 0), A(0, u * 6, 0), show)
		return K.path(S, { { 0, V(7, 11, 15), V(0, 12, 0) }, { 0.3, V(6, 9, 14), V(0, 9, 0) }, { 0.5, V(5, 5, 12), V(0, 3, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3.2, 0) } }, u)
	end
end

-- 2 Stone Canal: the lock gates swing open, water rushes through and a stone barge brings the ball in
T[2] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 9, Brightness = 2.3 })
	K.ground(S, rgb(120, 150, 90), Enum.Material.Grass)
	K.water(S, 0.3, 60, rgb(70, 140, 170), 0.2)
	K.prop(S, "Rv_t02_Walls")
	local gl, gr, barge = K.prop(S, "Rv_t02_GateL"), K.prop(S, "Rv_t02_GateR"), K.prop(S, "Rv_t02_Barge")
	local rush = K.fx(S, V(0, 1, -4), V(9, 1, 1), "splash", rgb(200, 235, 255), rgb(120, 190, 230), 0, { EmissionDirection = Enum.NormalId.Front })
	return function(u)
		local open = K.ss(u, 0.12, 0.32)
		gl.hinge(V(-5.3, 0, -4), A(0, rad(85) * open, 0))
		gr.hinge(V(5.3, 0, -4), A(0, -rad(85) * open, 0))
		K.rate(rush, (open > 0 and open < 1) and 120 or (u < 0.5 and open >= 1 and 40 or 0))
		local sail = K.ss(u, 0.28, 0.7)
		local z = -20 + 20 * sail
		local bob = math.sin(u * 14) * 0.15
		barge.at(CFrame.new(0, bob, z) * A(0, 0, math.sin(u * 9) * 0.03))
		K.prize(S, V(0, 3 + bob, z), A(0, u * 4, 0), 1)
		if sail >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		return K.path(S, { { 0, V(0, 8, 18), V(0, 4, -4) }, { 0.3, V(8, 7, 10), V(0, 3, -8) }, { 0.62, V(7, 5, 9), V(0, 3, -1) }, { 1, V(3, 4.4, 8), V(0, 3, 0) } }, u)
	end
end

-- 3 Candy Fair: the claw machine dives into the candy, grabs the ball and drops it down the chute
T[3] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 13, Brightness = 2.4 })
	K.ground(S, rgb(255, 200, 225), Enum.Material.SmoothPlastic)
	K.prop(S, "Rv_t03_Cabinet")
	local claw = K.prop(S, "Rv_t03_Claw")
	local cable = S.part(V(0.15, 1, 0.15), CFrame.new(S.O), rgb(220, 220, 235), Enum.Material.Metal)
	local conf = K.fx(S, V(0, 3, 0), V(1, 1, 1), "confetti", rgb(255, 120, 180), rgb(120, 230, 200), 0)
	K.fx(S, V(0, 16, -7), V(9, 0.5, 1), "stars", rgb(255, 240, 150), WHITE, 6)
	return function(u)
		local down, up, move, drop = K.ss(u, 0.1, 0.26), K.ss(u, 0.32, 0.45), K.ss(u, 0.47, 0.57), K.seg(u, 0.6, 0.68)
		local hub = V(0, 13 - 5.6 * down + 5.6 * up, -7):Lerp(V(3, 13, -3.4), move)
		claw.at(CFrame.new(hub) * A(0, u * 2, 0))
		K.beam(cable, S.O + V(hub.X, 15.2, hub.Z), S.O + hub + V(0, 0.6, 0), 0.15)
		local ball
		if u < 0.3 then ball = V(0, 5.4, -7)
		elseif u < 0.6 then ball = hub - V(0, 2.1, 0)
		elseif u < 0.68 then ball = V(3, 13 - 2.1, -3.4):Lerp(V(3, 1.6, -3.4), K.inQuad(drop))
		else ball = K.arc(V(3, 1.6, -2.2), V(0, 3, 0), 2.5, K.ss(u, 0.68, 0.8)) end
		K.prize(S, ball, A(u * 5, 0, 0), 1)
		if u > 0.8 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); K.puff(conf, 80) end) end
		return K.path(S, { { 0, V(0, 10, 10), V(0, 9, -7) }, { 0.28, V(4, 9, 5), V(0, 6, -7) }, { 0.55, V(7, 10, 5), V(2, 10, -5) }, { 0.7, V(6, 5, 8), V(1.5, 2.5, -1) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 4 Coral Nursery: the giant clam yawns open on the reef; the ball is its pearl
T[4] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 12, Brightness = 1.2, FogEnd = 110, FogColor = rgb(40, 120, 170) })
	K.ground(S, rgb(230, 210, 160), Enum.Material.Sand)
	for i = 1, 9 do S.mesh("LandCoral", CFrame.new(S.O + V(math.cos(i * 0.9) * 13, 0, math.sin(i * 0.9) * 9 - 6)) * A(0, i, 0), 1.1) end
	K.prop(S, "Rv_t04_Bot")
	local top = K.prop(S, "Rv_t04_Top")
	K.fx(S, V(0, 0.5, -4), V(20, 1, 12), "bubbles", rgb(210, 245, 255), WHITE, 14 + 14 * k)
	local pop = K.fx(S, V(0, 3, 0), V(3, 1, 3), "bubbles", WHITE, rgb(255, 200, 230), 0, { Speed = NumberRange.new(6, 12) })
	return function(u)
		local breathe = (1 - K.seg(u, 0.4, 0.45)) * (0.5 + 0.5 * math.sin(u * 22)) * 0.08
		local open = K.outBack(K.seg(u, 0.45, 0.62))
		top.hinge(V(0, 1.5, -3.6), A(-rad(68) * open - breathe, 0, 0))
		if open > 0.1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); K.puff(pop, 50) end) end
		local s = 0.55 + 0.45 * K.ss(u, 0.5, 0.68)
		K.prize(S, V(0, 1.5 + 1.5 * s + 0.6 * K.ss(u, 0.6, 0.8), 0), A(0, u * 4, 0), s)
		return K.path(S, { { 0, V(10, 4, 16), V(0, 2, 0) }, { 0.42, V(5, 3.5, 11), V(0, 2, 0) }, { 0.65, V(2, 6, 9), V(0, 3, 0) }, { 1, V(1.5, 4.6, 7.5), V(0, 3.4, 0) } }, u)
	end
end

-- 5 Saguaro Flats: the saguaro's crown flower blooms in the heat, the ball tumbles down; a tumbleweed rolls past
T[5] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 17, Brightness = 2.8 })
	K.ground(S, rgb(226, 170, 90), Enum.Material.Sand)
	for i = 1, 4 do S.mesh("LandMesa", CFrame.new(S.O + V(-30 + i * 15, 0, -40 - (i % 2) * 8)), 1.3) end
	K.prop(S, "Rv_t05_Cactus")
	local flower, weed = K.prop(S, "Rv_t05_Flower"), K.prop(S, "Rv_t05_Weed")
	local pollen = K.fx(S, V(-3, 15.6, -2), V(2, 1, 2), "stars", rgb(255, 230, 120), rgb(255, 140, 170), 0)
	K.fx(S, V(0, 0.5, 0), V(40, 1, 30), "dust", rgb(240, 200, 140), rgb(220, 170, 110), 3)
	return function(u)
		local bloom = K.outBack(K.seg(u, 0.18, 0.4))
		flower.grow(V(-3, 15, -2), 0.05 + 0.95 * bloom)
		if bloom > 0.2 then once(S, "bloom", function() K.puff(pollen, 40) end) end
		local wx = -24 + 48 * K.seg(u, 0.0, 0.6)
		weed.at(CFrame.new(wx, 1.5 + math.abs(math.sin(u * 20)) * 1.2, 4) * A(0, 0, -wx * 0.7))
		local fall = K.seg(u, 0.5, 0.72)
		local p = fall <= 0 and V(-3, 16.4, -2) or V(-3, 16.4, -2):Lerp(V(0, 3, 0), fall) + V(0, 3 * math.sin(fall * math.pi), 0)
		if fall >= 1 then p = V(0, 3 + math.abs(math.sin((u - 0.72) * 25)) * (1 - K.seg(u, 0.72, 0.85)), 0) end
		K.prize(S, p, A(u * 8, u * 3, 0), K.ss(u, 0.3, 0.42))
		if fall >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		return K.path(S, { { 0, V(9, 4, 15), V(-3, 6, -2) }, { 0.4, V(6, 14, 11), V(-3, 15, -2) }, { 0.6, V(8, 9, 13), V(-1.5, 9, -1) }, { 1, V(3, 4.2, 8.5), V(0, 3, 0) } }, u)
	end
end

-- 6 Frost Garden: an ice rose bud trembles, cracks and sheds its shell; the open bloom holds the ball
T[6] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 11, Brightness = 2.6 })
	K.ground(S, rgb(235, 248, 255), Enum.Material.Snow)
	for i = 1, 6 do S.mesh("LandIceSpire", CFrame.new(S.O + V(math.cos(i) * 20, 0, math.sin(i) * 10 - 14)), 1) end
	K.prop(S, "Rv_t06_Stem")
	local bud, bloom = K.prop(S, "Rv_t06_Bud"), K.prop(S, "Rv_t06_Bloom")
	K.fx(S, V(0, 18, 0), V(30, 1, 30), "snow", WHITE, rgb(200, 235, 255), 20)
	local mist = K.fx(S, V(0, 2, 0), V(4, 2, 4), "glow", rgb(180, 240, 255), WHITE, 0)
	return function(u)
		local shiver = K.seg(u, 0.15, 0.45)
		bud.at(A(math.sin(u * 60) * 0.03 * shiver, 0, math.cos(u * 55) * 0.03 * shiver))
		if u > 0.47 then
			once(S, "crack", function()
				bud.fade(1)
				K.shatter(S, S.O + V(0, 3, 0), 16, rgb(190, 235, 255), Enum.Material.Glass, 16, 0.8)
				K.puff(mist, 30)
				S.boom(S.O + V(0, 3, 0))
			end)
		end
		bloom.grow(V(0, 1.4, 0), 0.05 + 0.95 * K.outBack(K.seg(u, 0.47, 0.64)))
		K.prize(S, V(0, 3 + 0.7 * K.ss(u, 0.55, 0.75), 0), A(0, u * 4, 0), 1)
		local e, a = K.orbit(S, u, 13 - 4 * u, 5 - u, 0.9, 1.4, V(0, 3, 0))
		return e, a
	end
end

-- 7 Ember Kiln: the kiln door swings open, a white-hot vase slides out and cracks around the ball
T[7] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 21, Brightness = 0.9, Ambient = rgb(110, 60, 40) })
	K.ground(S, rgb(90, 60, 45), Enum.Material.Slate)
	K.prop(S, "Rv_t07_Kiln")
	local door, va, vb = K.prop(S, "Rv_t07_Door"), K.prop(S, "Rv_t07_VaseA"), K.prop(S, "Rv_t07_VaseB")
	local fire = K.fx(S, V(0, 1.5, -5), V(3, 1, 2), "embers", rgb(255, 200, 80), rgb(255, 80, 20), 25)
	K.fx(S, V(3.5, 14.5, -10), V(1.5, 0.5, 1.5), "smoke", rgb(80, 70, 70), rgb(40, 35, 35), 6)
	local heat = S.light(K.anchor(S, V(0, 3, -2)), rgb(255, 140, 50), 0, 18)
	return function(u)
		local open = K.outBack(K.seg(u, 0.12, 0.3))
		door.hinge(V(-2.2, 0, -0.9), A(0, -rad(100) * open, 0))
		heat.Brightness = 1 + 4 * open
		local slide = K.ss(u, 0.32, 0.5)
		local z = -6 + 6 * slide
		local crack = K.ss(u, 0.56, 0.7)
		va.at(CFrame.new(-1.2 * crack, 0, z) * CFrame.new(0, 0.6, 0) * A(0, 0, 0.7 * crack) * CFrame.new(0, -0.6, 0))
		vb.at(CFrame.new(1.2 * crack, 0, z) * CFrame.new(0, 0.6, 0) * A(0, 0, -0.7 * crack) * CFrame.new(0, -0.6, 0))
		if crack > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); K.puff(fire, 60) end) end
		K.prize(S, V(0, 3 + 0.6 * K.ss(u, 0.62, 0.8), z), A(0, u * 5, 0), crack > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(6, 6, 16), V(0, 3, -3) }, { 0.3, V(3, 4, 10), V(0, 2.5, -3) }, { 0.55, V(5, 4, 9), V(0, 3, -0.5) }, { 1, V(2.5, 4.3, 7.5), V(0, 3.2, 0) } }, u)
	end
end

-- 8 Bamboo Courtyard: one silver slash; the top of the stalk slides off the cut and the ball hops out
T[8] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 18.5, Brightness = 1.6, Ambient = rgb(120, 100, 90) })
	K.ground(S, rgb(200, 190, 150), Enum.Material.Sand)
	for i = 1, 10 do S.mesh("LandBamboo", CFrame.new(S.O + V(-20 + i * 4, 0, -12 - (i % 3) * 3)), 1.1) end
	local lo, hi = K.prop(S, "Rv_t08_A"), K.prop(S, "Rv_t08_B")
	local slash = K.neon(S, V(0.15, 0.15, 16), V(0, 3.6, 3), WHITE)
	slash.Transparency = 1
	K.fx(S, V(0, 14, -4), V(20, 1, 10), "leaves", rgb(150, 210, 90), rgb(90, 160, 60), 10)
	return function(u)
		local cut = K.seg(u, 0.3, 0.36)
		slash.CFrame = CFrame.new(S.O + V(-8 + 16 * cut, 3.6 + 0.45 * (8 - 16 * cut) * 0.25, 0)) * A(0, rad(90), rad(-24))
		slash.Transparency = (cut > 0 and cut < 1) and 0 or 1
		if cut >= 1 then once(S, "slash", function() S.flash(WHITE, 0.25, 0.15); S.sound("Hit") end) end
		local slide = K.inQuad(K.seg(u, 0.4, 0.6))
		hi.at(CFrame.new(5 * slide, -2.2 * slide - 6 * slide * slide, 1.2 * slide) * CFrame.new(0, 3.6, 0) * A(0, 0, -1.3 * slide) * CFrame.new(0, -3.6, 0))
		hi.fade(K.seg(u, 0.62, 0.7))
		local hop = K.seg(u, 0.6, 0.76)
		if hop > 0 then once(S, "hit", function() S.boom(S.O + V(0, 4, 0)) end) end
		K.prize(S, V(0, 3 + 4.5 * math.sin(hop * math.pi) + 0.6 * hop, 0), A(hop * 6, 0, 0), 1)
		return K.path(S, { { 0, V(0, 6, 16), V(0, 7, 0) }, { 0.35, V(6, 5, 12), V(0, 4, 0) }, { 0.6, V(6, 7, 12), V(0, 4, 0) }, { 1, V(2.5, 5, 8), V(0, 3.8, 0) } }, u)
	end
end

-- 9 Crescent Crater: a sleepy crescent moon swings down on its rope and sets the ball in the crater
T[9] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1.2, Ambient = rgb(110, 110, 170) })
	K.ground(S, rgb(120, 120, 150), Enum.Material.Slate)
	K.prop(S, "Rv_t09_Crater")
	local moon = K.prop(S, "Rv_t09_Moon")
	K.fx(S, V(0, 30, -20), V(60, 1, 20), "stars", WHITE, rgb(180, 220, 255), 8)
	local dust = K.fx(S, V(0, 0.5, 0), V(6, 1, 6), "dust", rgb(170, 170, 200), rgb(120, 120, 150), 0)
	return function(u)
		local down = K.ss(u, 0.05, 0.58)
		local y = 36 - 34.6 * down
		local sway = math.sin(u * 9) * 0.18 * (1 - K.seg(u, 0.5, 0.62))
		local cf = CFrame.new(0, y, 0) * CFrame.new(0, 9, 0) * A(0, 0, sway) * CFrame.new(0, -9, 0)
		local up = K.ss(u, 0.72, 0.95)
		moon.at(CFrame.new(0, 40 * up, 0) * cf * A(0, 0, -0.4 * up))
		local ball = cf * V(0, 1.6, 0)
		if u > 0.66 then ball = V(0, 3, 0) end
		if down >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); K.puff(dust, 30) end) end
		K.prize(S, ball, A(0, u * 3, 0), 1)
		return K.path(S, { { 0, V(10, 8, 18), V(0, 18, 0) }, { 0.45, V(9, 6, 15), V(0, 7, 0) }, { 0.65, V(5, 4, 11), V(0, 3, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 10 Brass Workshop: the crank turns, the music box lid lifts and the ball rises on the pinned drum's tune
T[10] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 17, Brightness = 1.8, Ambient = rgb(140, 110, 80) })
	K.ground(S, rgb(110, 75, 50), Enum.Material.WoodPlanks)
	for i = 1, 4 do S.mesh("DecoGear", CFrame.new(S.O + V(-12 + i * 6, 4 + (i % 2) * 3, -12)) * A(rad(90), 0, 0), 1.6) end
	K.prop(S, "Rv_t10_Box")
	local lid, crank = K.prop(S, "Rv_t10_Lid"), K.prop(S, "Rv_t10_Crank")
	local notes = K.fx(S, V(0, 3, 0), V(4, 1, 3), "stars", rgb(120, 255, 230), rgb(255, 220, 120), 0, { EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(3, 6) })
	return function(u)
		crank.hinge(V(4.2, 0.9, 0), A(u * 30 * (1 - K.seg(u, 0.6, 0.8) * 0.8), 0, 0))
		local open = K.outBack(K.seg(u, 0.32, 0.5))
		lid.hinge(V(0, 1.6, -2.6), A(-rad(105) * open, 0, 0))
		K.rate(notes, open > 0 and 20 + 20 * k or 0)
		local rise = K.ss(u, 0.45, 0.68)
		if rise > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 1 + 2.6 * rise, 0), A(0, u * 10, 0), math.max(0.01, rise))
		return K.path(S, { { 0, V(9, 5, 11), V(1, 1, 0) }, { 0.3, V(7, 4, 9), V(3, 1, 0) }, { 0.5, V(3, 7, 9), V(0, 2, 0) }, { 1, V(2, 5, 7.5), V(0, 3.4, 0) } }, u)
	end
end

-- 11 Cloud Coast: a striped balloon drifts in over the cloud cliffs, lands, and the ball hops out of the basket
T[11] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 14, Brightness = 2.6 })
	K.prop(S, "Rv_t11_Cliff")
	local bal = K.prop(S, "Rv_t11_Balloon")
	local puff = K.fx(S, V(-4, 0.5, -3), V(4, 1, 4), "dust", WHITE, rgb(230, 240, 255), 0)
	return function(u)
		local fly = K.ss(u, 0, 0.5)
		local p = V(-24, 26, -16):Lerp(V(-4, 0, -3), fly) + V(0, math.sin(u * 8) * 0.6 * (1 - fly), 0)
		local land = K.seg(u, 0.5, 0.56)
		bal.at(CFrame.new(p - V(0, 0.4 * math.sin(land * math.pi), 0)) * A(0, u * 0.6, math.sin(u * 6) * 0.05 * (1 - fly)))
		if fly >= 1 then once(S, "land", function() K.puff(puff, 30); S.sound("Hit") end) end
		local hop = K.seg(u, 0.58, 0.74)
		local ball = p + V(0, 1.9, 0)
		if hop > 0 then ball = K.arc(V(-4, 1.9, -3), V(0, 3, 0), 4, hop) end
		if hop >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, ball, A(hop * 8, 0, 0), 1)
		return K.path(S, { { 0, V(6, 10, 16), V(-18, 22, -14) }, { 0.45, V(7, 6, 13), V(-4, 4, -3) }, { 0.65, V(6, 5, 11), V(-2, 3, -1) }, { 1, V(3, 4.4, 8), V(0, 3, 0) } }, u)
	end
end

-- 12 Lotus Pond: a fat frog leaps onto the lily pad, puffs up and burps the ball out
T[12] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 10, Brightness = 2.5 })
	K.ground(S, rgb(90, 170, 80), Enum.Material.Grass)
	K.water(S, 0.15, 40, rgb(70, 160, 170), 0.15)
	K.prop(S, "Rv_t12_Pad")
	local frog = K.prop(S, "Rv_t12_Frog")
	local splash = K.fx(S, V(-3, 0.3, -3), V(5, 1, 5), "splash", rgb(200, 240, 255), WHITE, 0)
	return function(u)
		local leap = K.seg(u, 0.08, 0.32)
		local p = leap <= 0 and V(9, 0, -9) or K.arc(V(9, 0, -9), V(-3, 0.3, -3), 7, leap)
		local face = CFrame.lookAt(V(), V(-12, 0, 6)) * A(0, math.pi, 0)
		local land = K.seg(u, 0.32, 0.4)
		if leap >= 1 then once(S, "land", function() K.puff(splash, 40) end) end
		local puffUp = K.ss(u, 0.42, 0.52) * (1 - K.seg(u, 0.53, 0.56))
		local turn = K.ss(u, 0.33, 0.45)
		frog.at(CFrame.new(p) * face:Lerp(A(0, rad(35), 0), turn))
		frog.scale((1 - 0.18 * math.sin(land * math.pi)) * (1 + 0.18 * puffUp))
		local shot = K.seg(u, 0.54, 0.72)
		local mouth = p + (A(0, rad(35), 0) * V(0, 3.6, 2.6))
		local ball = shot <= 0 and mouth or K.arc(mouth, V(0, 3, 0), 5, shot)
		if shot >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, ball, A(shot * 9, 0, 0), shot > 0 and math.min(1, 0.3 + shot * 2) or 0.01)
		return K.path(S, { { 0, V(12, 6, 10), V(6, 2, -7) }, { 0.35, V(5, 5, 11), V(-3, 2, -3) }, { 0.6, V(6, 6, 11), V(-1, 4, -1) }, { 1, V(3, 4.3, 8), V(0, 3, 0) } }, u)
	end
end

-- 13 Pixel Plaza: the arcade screen glitches and the ball streams out of it as voxels that snap together
T[13] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1, Ambient = rgb(120, 80, 180) })
	K.ground(S, rgb(40, 30, 70), Enum.Material.SmoothPlastic)
	for i = 1, 5 do S.mesh("LandPixel", CFrame.new(S.O + V(-24 + i * 10, 0, -22)), 1.2) end
	local cab = K.prop(S, "Rv_t13_Cabinet")
	local vox = {}
	local n = K.lite and 40 or 70
	local rnd = Random.new(13)
	for i = 1, n do
		local th, ph = rnd:NextNumber(0, math.pi * 2), math.acos(rnd:NextNumber(-1, 1))
		local target = V(math.sin(ph) * math.cos(th), math.cos(ph), math.sin(ph) * math.sin(th)) * 1.4 + V(0, 3, 0)
		local p = K.neon(S, V(0.45, 0.45, 0.45), V(0, 7.2, -1.6), i % 3 == 0 and rgb(50, 255, 230) or i % 3 == 1 and rgb(255, 60, 200) or col)
		p.Transparency = 1
		vox[i] = { p = p, from = V(rnd:NextNumber(-2, 2), 7.2 + rnd:NextNumber(-1.6, 1.6), -1.6), to = target, d = rnd:NextNumber(0, 0.12) }
	end
	return function(u)
		cab.slot("Glow", { Color = (u < 0.35 and math.floor(u * 40) % 2 == 0) and rgb(255, 60, 200) or rgb(50, 255, 230) })
		for _, v in vox do
			local t = K.ss(u, 0.35 + v.d, 0.62 + v.d)
			v.p.Position = S.O + K.arc(v.from, v.to, 2, t)
			v.p.Transparency = (t > 0 and u < 0.76) and 0 or 1
		end
		local done = u > 0.76
		if done then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3, 0), A(0, u * 6, 0), done and 1 or 0.01)
		return K.path(S, { { 0, V(0, 7.5, 6), V(0, 7.2, -2) }, { 0.35, V(2, 7, 9), V(0, 6, -2) }, { 0.65, V(5, 5, 10), V(0, 4, -1) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 14 Orbital Dock: a shuttle settles onto the pad on its thrusters, opens its bay doors and the ball rises out
T[14] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1.2, Ambient = rgb(110, 110, 160) })
	K.ground(S, rgb(70, 75, 95), Enum.Material.Metal)
	S.mesh("DecoPlanet", CFrame.new(S.O + V(-30, 30, -60)), 4)
	K.prop(S, "Rv_t14_Pad")
	local body, bl, br = K.prop(S, "Rv_t14_Body"), K.prop(S, "Rv_t14_BayL"), K.prop(S, "Rv_t14_BayR")
	local thrust, ta = K.fx(S, V(0, 0, -8), V(2, 0.5, 1), "embers", rgb(120, 220, 255), rgb(255, 160, 60), 0, { EmissionDirection = Enum.NormalId.Bottom, Speed = NumberRange.new(10, 20), Size = NumberSequence.new(1.2, 0) })
	local smoke = K.fx(S, V(0, 0.3, 0), V(10, 1, 10), "dust", rgb(200, 200, 210), rgb(140, 140, 150), 0)
	return function(u)
		local land = K.ss(u, 0, 0.42)
		local y = 30 * (1 - land)
		local cf = CFrame.new(0, y, 0) * A(0, (1 - land) * 0.8, 0)
		body.at(cf)
		ta.Position = S.O + cf * V(0, 1.4, -8.6)
		K.rate(thrust, land < 1 and 80 or 0)
		K.rate(smoke, (land > 0.75 and land < 1) and 60 or 0)
		local open = K.outBack(K.seg(u, 0.48, 0.62))
		bl.at(cf * CFrame.new(-1.9, 3.1, 0) * A(0, 0, rad(120) * open) * CFrame.new(1.9, -3.1, 0))
		br.at(cf * CFrame.new(1.9, 3.1, 0) * A(0, 0, -rad(120) * open) * CFrame.new(-1.9, -3.1, 0))
		local rise = K.ss(u, 0.58, 0.75)
		if rise > 0 then once(S, "hit", function() S.boom(S.O + V(0, 4.5, 0)) end) end
		K.prize(S, cf * V(0, 2 + 2.6 * rise, 0), A(0, u * 6, 0), 0.85 + 0.15 * rise)
		return K.path(S, { { 0, V(14, 6, 16), V(0, 22, 0) }, { 0.42, V(11, 5, 13), V(0, 3, 0) }, { 0.6, V(4, 9, 9), V(0, 3.5, 0) }, { 1, V(2.5, 6, 7.5), V(0, 4.4, 0) } }, u)
	end
end

-- 15 Royal Gallery: the velvet curtains part, the portrait glows and the ball rolls right out of the painting
T[15] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 19, Brightness = 1.3, Ambient = rgb(140, 100, 80) })
	K.ground(S, rgb(120, 40, 60), Enum.Material.Fabric)
	K.prop(S, "Rv_t15_Frame")
	local cl, cr = K.prop(S, "Rv_t15_CurtL"), K.prop(S, "Rv_t15_CurtR")
	local spot = S.light(K.anchor(S, V(0, 9, 3)), rgb(255, 230, 170), 0, 16)
	local sparkle = K.fx(S, V(0, 6.5, -2.6), V(8, 8, 0.5), "stars", rgb(255, 230, 150), WHITE, 0)
	return function(u)
		local part = K.ss(u, 0.1, 0.34)
		cl.at(CFrame.new(-5.5 * part, 0, 0))
		cr.at(CFrame.new(5.5 * part, 0, 0))
		spot.Brightness = 3 * part
		K.rate(sparkle, part > 0.5 and u < 0.6 and 20 or 0)
		local out = K.ss(u, 0.4, 0.54)
		local roll = K.seg(u, 0.56, 0.74)
		local ball = V(0, 6.5, -2.8):Lerp(V(0, 6.5, -1), out)
		if roll > 0 then ball = K.arc(V(0, 6.5, -1), V(0, 1.5, 2), 1.2, K.inQuad(roll)) end
		if roll >= 1 then
			ball = V(0, 1.5 + math.abs(math.sin((u - 0.74) * 22)) * 0.8 * (1 - K.seg(u, 0.74, 0.86)), 2)
			once(S, "hit", function() S.boom(S.O + V(0, 2, 2)) end)
		end
		K.prize(S, ball, A(roll * 10, 0, 0), math.max(0.01, out))
		return K.path(S, { { 0, V(0, 6.5, 16), V(0, 6.5, -2) }, { 0.38, V(0, 6.5, 9), V(0, 6.5, -2) }, { 0.6, V(5, 5, 10), V(0, 4, 0) }, { 1, V(2.5, 3, 8), V(0, 1.8, 2) } }, u)
	end
end

-- 16 Acorn Hollow: a giant acorn in the stump hollow wobbles; its cap pops off and the ball springs out
T[16] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 16, Brightness = 2.2 })
	K.ground(S, rgb(140, 120, 70), Enum.Material.Grass)
	for i = 1, 5 do S.mesh("LandTree", CFrame.new(S.O + V(-20 + i * 8, 0, -18 - (i % 2) * 4)), 1.4) end
	K.prop(S, "Rv_t16_Stump")
	local nut, cap = K.prop(S, "Rv_t16_Nut"), K.prop(S, "Rv_t16_Cap")
	K.fx(S, V(0, 16, -6), V(30, 1, 16), "leaves", rgb(230, 140, 50), rgb(190, 90, 40), 14)
	return function(u)
		local wob = K.seg(u, 0.1, 0.4)
		local tilt = math.sin(u * 50) * 0.12 * wob
		local base = CFrame.new(0, -0.2, 0) * A(tilt, 0, tilt * 0.7)
		nut.at(base)
		local pop = K.seg(u, 0.42, 0.7)
		if pop > 0 then once(S, "pop", function() S.sound("Hit"); S.flash(WHITE, 0.15, 0.1) end) end
		local capPos = pop <= 0 and V() or K.arc(V(), V(4, -4, 4), 7, pop)
		cap.at(base * CFrame.new(capPos) * CFrame.new(0, 5, 0) * A(pop * 4, 0, pop * 6) * CFrame.new(0, -5, 0))
		local hop = K.seg(u, 0.44, 0.66)
		local ball = V(0, 2.4, 0) + V(0, 7 * math.sin(hop * math.pi), 0) + V(0, 2.2 * hop, 0)
		if hop >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 4.6, 0)) end) end
		K.prize(S, ball, A(hop * 7, u * 3, 0), hop > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(8, 4, 13), V(0, 3, -2) }, { 0.4, V(6, 4, 11), V(0, 3, 0) }, { 0.55, V(6, 8, 12), V(0, 7, 0) }, { 1, V(2.5, 5.6, 8), V(0, 4.6, 0) } }, u)
	end
end

-- 17 Lantern Wharf: a lantern boat drifts to the pier at dusk; the paper lantern folds open around the ball
T[17] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 19.5, Brightness = 0.9, Ambient = rgb(120, 90, 110) })
	K.ground(S, rgb(70, 60, 60), Enum.Material.Slate, 700, -1)
	K.water(S, 0, 700, rgb(40, 80, 120), 0.15)
	K.prop(S, "Rv_t17_Pier")
	local boat, la, lb = K.prop(S, "Rv_t17_Boat"), K.prop(S, "Rv_t17_LanternA"), K.prop(S, "Rv_t17_LanternB")
	K.fx(S, V(0, 3, -6), V(30, 4, 20), "glow", rgb(255, 210, 120), rgb(255, 150, 80), 10, { Size = NumberSequence.new(0.4, 0) })
	local glow = S.light(K.anchor(S, V(0, 3, 0)), rgb(255, 190, 110), 2, 14)
	return function(u)
		local drift = K.ss(u, 0, 0.48)
		local bob = math.sin(u * 10) * 0.2
		local cf = CFrame.new(0, bob, -26 + 26 * drift) * A(0, 0, math.sin(u * 7) * 0.04)
		boat.at(cf)
		glow.Parent.Position = S.O + cf * V(0, 3, 0)
		local open = K.outBack(K.seg(u, 0.52, 0.68))
		la.at(cf * CFrame.new(0, 0.7, 0) * A(0, 0, rad(70) * open) * CFrame.new(0, -0.7, 0) * CFrame.new(-0.6 * open, 0, 0))
		lb.at(cf * CFrame.new(0, 0.7, 0) * A(0, 0, -rad(70) * open) * CFrame.new(0, -0.7, 0) * CFrame.new(0.6 * open, 0, 0))
		if open > 0.05 then once(S, "hit", function() S.boom(S.O + cf * V(0, 3, 0)) end) end
		K.prize(S, cf * V(0, 3 + 0.8 * K.ss(u, 0.6, 0.8), 0), A(0, u * 4, 0), open > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(-6, 4, 12), V(0, 2, -18) }, { 0.45, V(-7, 4, 10), V(0, 2.5, -2) }, { 0.65, V(5, 5, 10), V(0, 3, 0) }, { 1, V(2.5, 4.6, 8), V(0, 3.6, 0) } }, u)
	end
end

-- 18 Waffle Market: the waffle iron sizzles and steams, swings open, and the ball rises out of the golden waffle
T[18] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 10, Brightness = 2.4 })
	K.ground(S, rgb(240, 225, 200), Enum.Material.WoodPlanks)
	K.prop(S, "Rv_t18_IronBot")
	local top, waffle = K.prop(S, "Rv_t18_IronTop"), K.prop(S, "Rv_t18_Waffle")
	local steam = K.fx(S, V(0, 3.5, 0), V(7, 0.5, 7), "steam", WHITE, rgb(240, 230, 220), 30)
	local syrup = K.fx(S, V(0, 3, 0), V(2, 1, 2), "sparks", rgb(230, 150, 50), rgb(255, 220, 120), 0)
	return function(u)
		local jig = (1 - K.seg(u, 0.32, 0.36)) * math.sin(u * 70) * 0.04
		local open = K.outBack(K.seg(u, 0.38, 0.54))
		top.hinge(V(0, 2.2, -4.2), A(-rad(100) * open + jig, 0, 0))
		K.rate(steam, open < 1 and 30 or 8)
		waffle.at(CFrame.new(0, 0.25 * math.sin(K.seg(u, 0.54, 0.6) * math.pi), 0))
		local rise = K.ss(u, 0.56, 0.72)
		if rise > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); K.puff(syrup, 40) end) end
		K.prize(S, V(0, 1.6 + 2 * rise, 0), A(0, u * 6, 0), math.max(0.01, rise))
		return K.path(S, { { 0, V(8, 6, 12), V(0, 2, 0) }, { 0.35, V(6, 5, 10), V(0, 2.4, 0) }, { 0.55, V(3, 9, 8), V(0, 2.5, 0) }, { 1, V(2, 5.6, 7), V(0, 3.4, 0) } }, u)
	end
end

-- 19 Pearl Lagoon: a craggy oyster rides up out of the lagoon on a swelling wave and cracks open
T[19] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 12, Brightness = 2.4 })
	K.ground(S, rgb(230, 215, 170), Enum.Material.Sand, 700, -3)
	local sea = K.water(S, 0, 700, rgb(40, 170, 190), 0.2)
	local swell = S.ball(10, S.O + V(0, -6, 0), rgb(60, 190, 210), Enum.Material.Glass)
	swell.Transparency = 0.3
	local top, bot = K.prop(S, "Rv_t19_Top"), K.prop(S, "Rv_t19_Bot")
	local spray = K.fx(S, V(0, 0.5, 0), V(8, 1, 8), "splash", WHITE, rgb(180, 230, 255), 0)
	return function(u)
		local rise = K.outBack(K.seg(u, 0.05, 0.4))
		local y = -6 + 6 * rise + math.sin(u * 8) * 0.25
		swell.CFrame = CFrame.new(S.O + V(0, y - 3.6, 0))
		swell.Size = V(10, 7, 10)
		K.rate(spray, (rise > 0.2 and rise < 1) and 70 or 0)
		local cf = CFrame.new(0, y, 0) * A(0, u * 0.8, 0)
		bot.at(cf)
		local open = K.outBack(K.seg(u, 0.46, 0.62))
		top.at(cf * CFrame.new(0, 1.6, -3.8) * A(-rad(62) * open, 0, 0) * CFrame.new(0, -1.6, 3.8))
		if open > 0.1 then once(S, "hit", function() S.boom(S.O + cf * V(0, 3, 0)) end) end
		local s = 0.6 + 0.4 * K.ss(u, 0.5, 0.66)
		K.prize(S, cf * V(0, 1.6 + 1.5 * s + 0.4 * K.ss(u, 0.6, 0.8), 0), A(0, u * 4, 0), s)
		return K.path(S, { { 0, V(12, 3, 16), V(0, 0, 0) }, { 0.4, V(9, 4, 12), V(0, 1, 0) }, { 0.62, V(3, 7, 9), V(0, 2.5, 0) }, { 1, V(2, 5, 7.5), V(0, 3.5, 0) } }, u)
	end
end

-- 20 Joshua Dunes: the sand slides off a buried urn in a dust storm; the lid lifts and the ball floats out
T[20] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 16.5, Brightness = 2.7 })
	K.ground(S, rgb(230, 180, 110), Enum.Material.Sand)
	K.prop(S, "Rv_t20_Tree")
	local urn, lid = K.prop(S, "Rv_t20_Urn"), K.prop(S, "Rv_t20_Lid")
	local dune = S.ball(16, S.O + V(0, 0, 0), rgb(230, 180, 110), Enum.Material.Sand)
	local storm = K.fx(S, V(0, 3, 0), V(16, 4, 16), "dust", rgb(240, 200, 140), rgb(210, 160, 100), 0)
	K.fx(S, V(0, 2, -20), V(60, 4, 4), "dust", rgb(240, 210, 160), rgb(220, 180, 120), 4, { EmissionDirection = Enum.NormalId.Front })
	return function(u)
		local slide = K.ss(u, 0.08, 0.4)
		dune.Size = V(16, 16, 16) * (1 - 0.95 * slide) + V(0.1, 0.1, 0.1)
		dune.CFrame = CFrame.new(S.O + V(6 * slide, -7 * slide, -3 * slide))
		K.rate(storm, (slide > 0 and slide < 1) and 90 or 0)
		urn.at(CFrame.identity)
		local lift = K.ss(u, 0.44, 0.6)
		local fall = K.seg(u, 0.6, 0.75)
		local lp = V(0, 4 * lift, 0)
		if fall > 0 then lp = K.arc(V(0, 4, 0), V(3.6, -5.2, 2.6), 3, fall) end
		lid.at(CFrame.new(lp) * CFrame.new(0, 6.2, 0) * A(fall * 2, lift * 3, fall * 1.4) * CFrame.new(0, -6.2, 0))
		local rise = K.ss(u, 0.52, 0.74)
		if rise > 0 then once(S, "hit", function() S.boom(S.O + V(0, 6, 0)) end) end
		K.prize(S, V(0, 4 + 3.6 * rise, 0), A(0, u * 6, 0), math.max(0.01, rise))
		return K.path(S, { { 0, V(12, 7, 18), V(0, 3, 0) }, { 0.4, V(8, 5, 12), V(0, 3, 0) }, { 0.6, V(4, 9, 10), V(0, 6, 0) }, { 1, V(2.5, 8.4, 7.5), V(0, 7.4, 0) } }, u)
	end
end

-- 21 New Year Square: the clock hands race to midnight; fireworks burst and the last one rains down the ball
T[21] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 23, Brightness = 1.1, Ambient = rgb(140, 150, 190) })
	K.ground(S, rgb(240, 245, 255), Enum.Material.Snow)
	S.mesh("DecoTree", CFrame.new(S.O + V(-9, 0, -4)), 2.6)
	S.mesh("DecoTree", CFrame.new(S.O + V(9, 0, -5)), 2.2)
	K.prop(S, "Rv_t21_Tower")
	local hands = K.prop(S, "Rv_t21_Hands")
	K.fx(S, V(0, 24, 0), V(40, 1, 40), "snow", WHITE, rgb(220, 230, 255), 22)
	local rockets = {}
	for i = 1, 3 do
		local r = K.neon(S, V(0.4, 1.2, 0.4), V(0, -5, 0), i == 3 and col or (i == 1 and rgb(255, 80, 120) or rgb(80, 200, 255)))
		local burst = S.emit(r, { Color = ColorSequence.new(r.Color, WHITE), Rate = 0, Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(10, 18), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.6, 0), Drag = 2, Acceleration = V(0, -4, 0) })
		rockets[i] = { p = r, e = burst, x = (i - 2) * 6, t0 = 0.4 + i * 0.07 }
	end
	return function(u)
		local spin = K.outQuad(K.seg(u, 0, 0.4))
		hands.hinge(V(0, 15, -5.4), A(0, 0, -math.pi * 2 * 3 * (1 - spin)))
		if spin >= 1 then once(S, "midnight", function() S.sound("Hit"); S.flash(WHITE, 0.15, 0.2) end) end
		for i, r in rockets do
			local t = K.seg(u, r.t0, r.t0 + 0.08)
			r.p.Position = S.O + V(r.x * (1 - t * 0.3), 1 + 17 * K.outQuad(t), 2)
			r.p.Transparency = (t > 0 and t < 1) and 0 or 1
			if t >= 1 then once(S, "boom" .. i, function() K.puff(r.e, 120); S.sound("Reward") end) end
		end
		local fall = K.seg(u, 0.64, 0.8)
		local ball = V(0, 18, 2):Lerp(V(0, 3, 0), K.inQuad(fall))
		if fall >= 1 then
			ball = V(0, 3 + math.abs(math.sin((u - 0.8) * 25)) * (1 - K.seg(u, 0.8, 0.9)) * 1.2, 0)
			once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end)
		end
		K.prize(S, ball, A(u * 8, 0, 0), K.ss(u, 0.6, 0.66))
		return K.path(S, { { 0, V(0, 12, 16), V(0, 15, -5) }, { 0.38, V(2, 13, 10), V(0, 15, -5) }, { 0.58, V(6, 6, 18), V(0, 16, 0) }, { 0.8, V(5, 5, 11), V(0, 4, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 22 Obsidian Foundry: the crucible tips a river of molten metal into the ball mould; the mould splits glowing
T[22] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 0.8, Ambient = rgb(120, 60, 40) })
	K.ground(S, rgb(45, 35, 40), Enum.Material.Basalt)
	for i = 1, 3 do S.mesh("LandBasalt", CFrame.new(S.O + V(-14 + i * 7, 0, -16)), 1.4) end
	local cru, ma, mb = K.prop(S, "Rv_t22_Crucible"), K.prop(S, "Rv_t22_MouldA"), K.prop(S, "Rv_t22_MouldB")
	local stream = K.neon(S, V(0.6, 0.6, 1), V(0, 8, 0), rgb(255, 160, 40))
	local sparks = K.fx(S, V(0, 6.8, 0), V(1, 0.5, 1), "sparks", rgb(255, 220, 120), rgb(255, 100, 30), 0)
	local heat = S.light(K.anchor(S, V(0, 4, 2)), rgb(255, 140, 50), 1, 20)
	return function(u)
		local tilt = K.ss(u, 0.1, 0.3) * (1 - K.ss(u, 0.5, 0.6))
		cru.hinge(V(0, 11, -3), A(rad(58) * tilt, 0, 0))
		local spout = CFrame.new(0, 11, -3) * A(rad(58) * tilt, 0, 0) * CFrame.new(0, 0.8, 2.6)
		local pouring = u > 0.26 and u < 0.52
		if pouring then K.beam(stream, S.O + spout.Position, S.O + V(0, 6.8, 0), 0.6 + 0.2 * math.sin(u * 80)) else stream.Transparency = 1 end
		K.rate(sparks, pouring and 70 or 0)
		heat.Brightness = 1 + 5 * K.seg(u, 0.3, 0.55)
		local open = K.outBack(K.seg(u, 0.58, 0.72))
		ma.at(CFrame.new(-1.6 * open, 0, 0) * CFrame.new(-2.6, 0.3, 0) * A(0, 0, 0.5 * open) * CFrame.new(2.6, -0.3, 0))
		mb.at(CFrame.new(1.6 * open, 0, 0) * CFrame.new(2.6, 0.3, 0) * A(0, 0, -0.5 * open) * CFrame.new(-2.6, -0.3, 0))
		if open > 0.05 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3 + 0.8 * K.ss(u, 0.66, 0.84), 0), A(0, u * 5, 0), open > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(9, 12, 14), V(0, 10, -3) }, { 0.3, V(7, 9, 12), V(0, 7, -1) }, { 0.58, V(6, 5, 10), V(0, 3, 0) }, { 1, V(2.5, 4.6, 8), V(0, 3.6, 0) } }, u)
	end
end

-- 23 Koi Pavilion: a white and a black koi circle like yin and yang, leap together and the ball forms between them
T[23] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 19, Brightness = 1.2, Ambient = rgb(110, 100, 140) })
	K.ground(S, rgb(90, 130, 90), Enum.Material.Grass)
	K.water(S, 0.3, 21, rgb(50, 120, 130), 0.25)
	K.prop(S, "Rv_t23_Pavilion")
	local k1 = K.prop(S, "Rv_t23_Koi", 1.5)
	local k2 = K.prop(S, "Rv_t23_Koi", 1.5, { Body = rgb(30, 30, 34), Spot = rgb(255, 255, 255), Fin = rgb(90, 90, 100) })
	local splash = K.fx(S, V(0, 0.4, 0), V(5, 1, 5), "splash", WHITE, rgb(170, 230, 255), 0)
	K.fx(S, V(0, 0.6, 0), V(16, 0.5, 16), "glow", rgb(255, 230, 160), rgb(255, 180, 120), 6, { Size = NumberSequence.new(0.3, 0) })
	return function(u)
		local leap = K.seg(u, 0.45, 0.66)
		for i, P in { k1, k2 } do
			local a = u * 9 + (i - 1) * math.pi
			local swim = V(math.cos(a) * 3.4, 0.2, math.sin(a) * 3.4)
			local vel = V(-math.sin(a), 0, math.cos(a))
			local pos, dir = swim, vel
			if leap > 0 then
				local from = V(math.cos(0.45 * 9 + (i - 1) * math.pi) * 3.4, 0.2, math.sin(0.45 * 9 + (i - 1) * math.pi) * 3.4)
				local to = -from
				pos = K.arc(from, to, 7, leap)
				dir = (to - from).Unit + V(0, 4 * (1 - 2 * leap), 0)
			end
			P.at(CFrame.lookAt(pos, pos + dir) * A(0, math.pi, 0))
		end
		if leap > 0.1 then once(S, "jump", function() K.puff(splash, 50) end) end
		local form = K.ss(u, 0.52, 0.62)
		if form > 0 then once(S, "hit", function() S.boom(S.O + V(0, 6, 0)) end) end
		local down = K.ss(u, 0.66, 0.82)
		K.prize(S, V(0, 6 - 3 * down, 0), A(0, u * 6, 0), math.max(0.01, form))
		return K.path(S, { { 0, V(0, 13, 9), V(0, 0, 0) }, { 0.4, V(6, 9, 10), V(0, 1, 0) }, { 0.62, V(7, 6, 12), V(0, 5, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3, 0) } }, u)
	end
end

-- 24 Meteor Camp: the telescope tracks a meteor; it slams down beside the campfire and cracks open
T[24] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 1, Brightness = 1, Ambient = rgb(100, 100, 150) })
	K.ground(S, rgb(90, 100, 80), Enum.Material.Grass)
	K.prop(S, "Rv_t24_Camp")
	local scope, ma, mb = K.prop(S, "Rv_t24_Scope"), K.prop(S, "Rv_t24_MetA"), K.prop(S, "Rv_t24_MetB")
	K.fx(S, V(5, 0.6, -4), V(1, 0.5, 1), "embers", rgb(255, 200, 80), rgb(255, 90, 30), 14)
	local tail, ta = K.fx(S, V(0, -20, 0), V(2, 2, 2), "embers", rgb(255, 200, 90), rgb(255, 90, 40), 0, { Speed = NumberRange.new(0.5, 1.5), Size = NumberSequence.new(2, 0), Lifetime = NumberRange.new(0.4, 0.8) })
	local dust = K.fx(S, V(0, 0.5, 0), V(6, 1, 6), "dust", rgb(150, 130, 110), rgb(90, 80, 70), 0)
	local glow = S.light(ta, rgb(255, 160, 60), 6, 20)
	return function(u)
		local fall = K.inQuad(K.seg(u, 0.2, 0.46))
		local from, to = V(36, 60, -40), V(0, 0, 0)
		local p = from:Lerp(to, fall)
		local aim = (p - V(-4, 4, 2)).Unit
		scope.hinge(V(-4, 4, 2), CFrame.lookAt(V(), V(aim.X, aim.Y, aim.Z)) * A(0, math.pi, 0))
		ma.at(CFrame.new(p) * A(fall * 6, fall * 3, 0) * CFrame.new(-1.2 * K.ss(u, 0.6, 0.72), 0, 0) * CFrame.new(0, 0.6, 0) * A(0, 0, 0.6 * K.ss(u, 0.6, 0.72)) * CFrame.new(0, -0.6, 0))
		mb.at(CFrame.new(p) * A(fall * 6, fall * 3, 0) * CFrame.new(1.2 * K.ss(u, 0.6, 0.72), 0, 0) * CFrame.new(0, 0.6, 0) * A(0, 0, -0.6 * K.ss(u, 0.6, 0.72)) * CFrame.new(0, -0.6, 0))
		ta.Position = S.O + p + V(0, 3, 0)
		K.rate(tail, (fall > 0 and fall < 1) and 120 or 0)
		glow.Brightness = (fall > 0 and fall < 1) and 6 or 1.5
		if fall >= 1 then
			once(S, "impact", function()
				K.puff(dust, 80)
				K.shatter(S, S.O + V(0, 1, 0), 14, rgb(80, 70, 80), Enum.Material.Slate, 22, 0.7)
				S.flash(rgb(255, 200, 140), 0.25, 0.2)
				S.sound("Hit")
			end)
		end
		if u > 0.6 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3 + 0.7 * K.ss(u, 0.66, 0.84), 0), A(0, u * 5, 0), u > 0.6 and 1 or 0.01)
		return K.path(S, { { 0, V(-10, 5, 12), V(-4, 6, 0) }, { 0.2, V(-9, 4, 12), V(20, 30, -20) }, { 0.45, V(10, 6, 14), V(0, 2, 0) }, { 0.62, V(6, 5, 10), V(0, 3, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.4, 0) } }, u)
	end
end

-- 25 Pendulum Hall: the giant pendulum swings into the bronze bell twice; on the third strike the ball drops out
T[25] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 17, Brightness = 1.6, Ambient = rgb(120, 110, 90) })
	K.ground(S, rgb(90, 80, 70), Enum.Material.Marble)
	K.prop(S, "Rv_t25_Frame")
	local pend, bell = K.prop(S, "Rv_t25_Pendulum"), K.prop(S, "Rv_t25_Bell")
	local ring = K.neon(S, V(0.2, 7, 7), V(0, 9.5, -2), col)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 1
	local strikes = { 0.22, 0.38, 0.54 }
	return function(u)
		local ang = -rad(36)
		for i, s in strikes do
			if u >= s - 0.08 and u < s then ang = -rad(36) + rad(61) * K.inQuad((u - (s - 0.08)) / 0.08) end
			if u >= s and u < s + 0.08 then ang = rad(25) - rad(61) * K.outQuad((u - s) / 0.08) end
			if u >= s then once(S, "strike" .. i, function() S.sound("Hit"); S.flash(WHITE, 0.1, 0.1) end) end
		end
		if u >= 0.62 then ang = -rad(36) * (1 - K.ss(u, 0.62, 0.9)) end
		pend.hinge(V(-7, 20, -2), A(0, 0, ang))
		local last = 0
		for _, s in strikes do if u >= s then last = s end end
		local ringT = last > 0 and K.seg(u, last, last + 0.12) or 1
		ring.Size = V(0.2, 7 + 14 * ringT, 7 + 14 * ringT)
		ring.CFrame = CFrame.new(S.O + V(0, 9.5, -2)) * A(0, 0, math.pi / 2)
		ring.Transparency = 0.3 + 0.7 * ringT
		local ringAmp = last > 0 and (1 - K.seg(u, last, last + 0.14)) or 0
		bell.hinge(V(0, 14.8, -2), A(0, 0, math.sin(u * 90) * 0.12 * ringAmp))
		local drop = K.seg(u, 0.56, 0.7)
		local ball = V(0, 10.5, -2):Lerp(V(0, 3, 0), K.inQuad(drop))
		if drop >= 1 then
			ball = V(0, 3 + math.abs(math.sin((u - 0.7) * 25)) * 1.2 * (1 - K.seg(u, 0.7, 0.82)), 0)
			once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end)
		end
		K.prize(S, ball, A(drop * 6, 0, 0), drop > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(0, 10, 22), V(-2, 12, -2) }, { 0.5, V(6, 9, 17), V(-1, 10, -2) }, { 0.7, V(6, 6, 12), V(0, 4, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3, 0) } }, u)
	end
end

return T
