-- CUE HUNTERS ball-drop scenes, tables 51-74 (props from blender/reveal_props_c.py). See RevealTables1 / RevealKit.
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

local function bounceIn(u, t0, y, h)
	return y + math.abs(math.sin((u - t0) * 25)) * h * (1 - math.clamp((u - t0) / 0.12, 0, 1))
end

local function ribbon(S, K, n, y, z, c1, c2) -- a waving aurora ribbon of n neon slats
	local slats = {}
	for i = 1, n do
		local p = K.neon(S, V(2.4, 6, 0.2), V(-30 + i * 60 / n, y, z), c1:Lerp(c2, i / n))
		p.Transparency = 0.45
		slats[i] = p
	end
	return function(u)
		for i, p in slats do
			local x = -30 + i * 60 / n
			p.CFrame = CFrame.new(S.O + V(x, y + math.sin(u * 6 + i * 0.5) * 2, z + math.cos(u * 4 + i * 0.4) * 3)) * A(0, math.sin(u * 3 + i) * 0.4, 0)
		end
	end
end

-- 51 Aurora Needles: under a rippling aurora the central ice needle glows from inside and shatters
T[51] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 23, Brightness = 1, Ambient = rgb(100, 140, 170) })
	K.prop(S, "Rv_t51_Field")
	local needle = K.prop(S, "Rv_t51_Needle")
	local wave1 = ribbon(S, K, K.lite and 10 or 18, 26, -30, rgb(80, 255, 170), rgb(150, 100, 255))
	local wave2 = ribbon(S, K, K.lite and 8 or 14, 30, -38, rgb(120, 200, 255), rgb(80, 255, 200))
	local inner = S.light(K.anchor(S, V(0, 3, 0)), rgb(140, 255, 220), 0, 16)
	K.fx(S, V(0, 20, -4), V(40, 1, 30), "snow", WHITE, rgb(210, 240, 255), 12)
	return function(u)
		wave1(u); wave2(u)
		local charge = K.ss(u, 0.15, 0.5)
		inner.Brightness = 6 * charge
		needle.slot("Ice", { Color = rgb(180, 220, 255):Lerp(rgb(200, 255, 240), charge) })
		needle.at(A(0, 0, math.sin(u * 80) * 0.01 * charge))
		if u > 0.52 then
			once(S, "hit", function()
				needle.fade(1)
				K.shatter(S, S.O + V(0, 4, 0), 22, rgb(190, 230, 255), Enum.Material.Glass, 22, 0.9)
				S.boom(S.O + V(0, 3, 0))
			end)
		end
		K.prize(S, V(0, 3 + 0.8 * K.ss(u, 0.55, 0.8), 0), A(0, u * 5, 0), u > 0.52 and 1 or 0.85)
		return K.path(S, { { 0, V(0, 6, 22), V(0, 20, -20) }, { 0.3, V(8, 6, 16), V(0, 6, 0) }, { 0.55, V(6, 5, 11), V(0, 4, 0) }, { 1, V(2.5, 4.6, 8), V(0, 3.6, 0) } }, u)
	end
end

-- 52 Firebird Forge: a firebird bursts out of the forge, circles in flames and drops an egg that hatches on the anvil
T[52] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 21, Brightness = 0.9, Ambient = rgb(120, 70, 50) })
	K.ground(S, rgb(70, 50, 45), Enum.Material.Slate)
	K.prop(S, "Rv_t52_Forge")
	local bird, et, eb = K.prop(S, "Rv_t52_Bird", 1.6), K.prop(S, "Rv_t52_EggTop"), K.prop(S, "Rv_t52_EggBot")
	local flames, fa = K.fx(S, V(0, -20, 0), V(2, 1, 3), "embers", rgb(255, 220, 90), rgb(255, 70, 20), 0, { Size = NumberSequence.new(1.2, 0), Speed = NumberRange.new(1, 3) })
	local burst = K.fx(S, V(0, 2.6, -4.3), V(3, 3, 1), "sparks", rgb(255, 200, 80), rgb(255, 80, 30), 0)
	return function(u)
		local out = K.seg(u, 0.08, 0.2)
		local circ = K.seg(u, 0.2, 0.62)
		local p = V(0, 2.6, -4.3):Lerp(V(0, 10, 0), K.outQuad(out))
		local dir = V(0, 1, 1)
		if circ > 0 then
			local a = circ * math.pi * 3
			p = V(math.sin(a) * 8, 10 + math.sin(a * 2) * 1.5, -math.cos(a) * 6 + 2)
			dir = V(math.cos(a) * 8, 0, math.sin(a) * 6)
		end
		local leave = K.inQuad(K.seg(u, 0.62, 0.9))
		p += V(0, 30, -30) * leave
		bird.at(CFrame.lookAt(p, p + dir + V(0, 0.01, 0)) * A(0, math.pi, 0) * A(0, 0, math.sin(u * 30) * 0.2))
		fa.Position = S.O + p
		K.rate(flames, out > 0 and leave < 1 and 90 or 0)
		if out > 0 then once(S, "burst", function() K.puff(burst, 70); S.sound("Hit") end) end
		local drop = K.inQuad(K.seg(u, 0.44, 0.54))
		local eggAt = drop <= 0 and (u < 0.44 and V(0, -20, 0) or V(0, 9, 0)) or V(0, 9, 0):Lerp(V(0, 1.2, 0), drop)
		local hatch = K.seg(u, 0.6, 0.76)
		eb.at(CFrame.new(eggAt) * A(math.sin(u * 60) * 0.04 * K.seg(u, 0.54, 0.6), 0, 0))
		et.at(CFrame.new(eggAt + (hatch > 0 and K.arc(V(), V(3.5, -2.6, 2), 4, hatch) or V())) * CFrame.new(0, 3.6, 0) * A(hatch * 2.5, 0, hatch * 2) * CFrame.new(0, -3.6, 0))
		if hatch > 0 then once(S, "hit", function() S.boom(S.O + V(0, 4.5, 0)) end) end
		K.prize(S, eggAt + V(0, 3.3 + 1.2 * K.ss(u, 0.62, 0.8), 0), A(0, u * 5, 0), hatch > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(8, 5, 12), V(0, 3, -4) }, { 0.2, V(10, 7, 14), V(0, 9, 0) }, { 0.52, V(7, 6, 12), V(0, 4, 0) }, { 1, V(2.5, 6.4, 8), V(0, 5.6, 0) } }, u)
	end
end

-- 53 Bonsai Sanctuary: the bonsai grows to full size in seconds; its single fruit ripens and drops
T[53] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 7, Brightness = 2.1 })
	K.ground(S, rgb(200, 190, 160), Enum.Material.Sand)
	for i = 1, 6 do S.mesh("LandLotus", CFrame.new(S.O + V(-20 + i * 7, 0, -14)), 0.8) end
	K.prop(S, "Rv_t53_Pot")
	local tree = K.prop(S, "Rv_t53_Tree")
	local petals = K.fx(S, V(0, 11, -4), V(8, 1, 6), "petals", rgb(255, 200, 220), WHITE, 0, { EmissionDirection = Enum.NormalId.Bottom })
	return function(u)
		local grow = K.outBack(K.seg(u, 0.05, 0.45))
		tree.grow(V(0, 2.3, -5), 0.05 + 0.95 * grow, CFrame.new(0, 0, 0))
		K.rate(petals, grow > 0.8 and 20 or 0)
		local ripe = K.ss(u, 0.42, 0.56)
		local fall = K.inQuad(K.seg(u, 0.6, 0.72))
		local ball = V(0, 7.1, 0):Lerp(V(0, 1.5, 0.4), fall)
		if fall >= 1 then ball = V(0, bounceIn(u, 0.72, 1.5, 1.4), 0.4); once(S, "hit", function() S.boom(S.O + V(0, 2, 0.4)) end) end
		K.prize(S, ball + V(0, math.sin(u * 20) * 0.08 * (1 - fall), 0), A(0, u * 3, 0), math.max(0.01, ripe))
		return K.path(S, { { 0, V(7, 5, 10), V(0, 3, -5) }, { 0.45, V(6, 9, 12), V(0, 8, -3) }, { 0.62, V(5, 6, 10), V(0, 5, 0) }, { 1, V(2.5, 3.2, 8), V(0, 2, 0.4) } }, u)
	end
end

-- 54 Lunar Beacons: one by one the beacons on the moon flare and fire their beams into a floating lens
T[54] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1.1, Ambient = rgb(120, 130, 170) })
	K.prop(S, "Rv_t54_Beacons")
	local lens = K.prop(S, "Rv_t54_Lens")
	S.mesh("DecoPlanet", CFrame.new(S.O + V(30, 26, -60)), 5)
	local beams = {}
	for i = 1, 6 do
		local a = rad(200 + (i - 1) * 28)
		beams[i] = { p = K.neon(S, V(0.4, 0.4, 1), V(), rgb(140, 220, 255)), top = V(math.cos(a) * 13, 8.4, math.sin(a) * 13 - 2), t = 0.1 + (i - 1) * 0.06 }
		beams[i].p.Transparency = 1
	end
	local down = K.neon(S, V(1, 1, 1), V(), WHITE)
	down.Transparency = 1
	return function(u)
		lens.at(CFrame.new(0, 7.5 + math.sin(u * 6) * 0.2, 0) * A(0, u * 2, 0))
		for i, b in beams do
			local on = u > b.t and u < 0.72
			if on then K.beam(b.p, S.O + b.top, S.O + V(0, 7.5, 0), 0.3 + 0.1 * math.sin(u * 40 + i)) else b.p.Transparency = 1 end
			if u > b.t then once(S, "b" .. i, function() S.sound("Hit") end) end
		end
		local focus = K.ss(u, 0.48, 0.62) * (1 - K.ss(u, 0.68, 0.74))
		if focus > 0 then K.beam(down, S.O + V(0, 7.5, 0), S.O + V(0, 3, 0), 0.3 + 1.6 * focus) else down.Transparency = 1 end
		local form = K.ss(u, 0.55, 0.66)
		if form > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3, 0), A(0, u * 6, 0), math.max(0.01, form))
		return K.path(S, { { 0, V(0, 10, 24), V(0, 6, -6) }, { 0.45, V(14, 9, 16), V(0, 6, 0) }, { 0.62, V(7, 5, 11), V(0, 4, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 55 Chronometer Vault: the lid of a giant pocket watch springs open, the hands race, and the ball pops off the dial
T[55] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 18, Brightness = 1.4, Ambient = rgb(120, 120, 150) })
	K.ground(S, rgb(60, 60, 80), Enum.Material.Marble)
	K.prop(S, "Rv_t55_Watch")
	local lid, hands = K.prop(S, "Rv_t55_WLid"), K.prop(S, "Rv_t55_Hands")
	local tick = K.fx(S, V(0, 7, -2), V(6, 6, 0.5), "stars", rgb(130, 170, 255), WHITE, 0)
	return function(u)
		local open = K.outBack(K.seg(u, 0.12, 0.28))
		lid.hinge(V(-4.3, 7, -2), A(0, -rad(115) * open, 0))
		local race = K.outQuad(K.seg(u, 0.25, 0.52))
		hands.hinge(V(0, 7, -2.2), A(0, 0, -math.pi * 2 * 4 * race))
		K.rate(tick, (race > 0 and race < 1) and 30 or 0)
		if race >= 1 then once(S, "chime", function() S.sound("Hit"); S.flash(WHITE, 0.15, 0.12) end) end
		local popT = K.seg(u, 0.54, 0.72)
		local ball = K.arc(V(0, 7, -1.6), V(0, 1.5, 3.5), 3, popT)
		if popT >= 1 then ball = V(0, bounceIn(u, 0.72, 1.5, 1.2), 3.5); once(S, "hit", function() S.boom(S.O + V(0, 2, 3.5)) end) end
		K.prize(S, ball, A(popT * 8, 0, 0), math.max(0.01, K.ss(u, 0.52, 0.58)))
		return K.path(S, { { 0, V(0, 8, 14), V(0, 7, -2) }, { 0.3, V(-2, 7.5, 10), V(0, 7, -2) }, { 0.55, V(6, 6, 12), V(0, 4, 0) }, { 1, V(2.5, 3, 11), V(0, 1.8, 3.5) } }, u)
	end
end

-- 56 Storm Kites: lightning splits the storm clouds and a kite dives down, the ball swinging from its tail
T[56] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 17, Brightness = 1, Ambient = rgb(90, 100, 120) })
	K.prop(S, "Rv_t56_Hill")
	local kite = K.prop(S, "Rv_t56_Kite")
	K.fx(S, V(0, 26, -4), V(50, 1, 30), "rain", rgb(190, 210, 240), WHITE, 140)
	local bolt = {}
	for j = 1, 6 do bolt[j] = K.neon(S, V(0.3, 0.3, 1), V(), WHITE) end
	local rnd = Random.new(56)
	local strikes = { 0.22, 0.4 }
	return function(u)
		for i, s in strikes do
			local on = u > s and u < s + 0.03
			if u > s then once(S, "l" .. i, function() S.flash(rgb(220, 230, 255), 0.3, 0.12); S.sound("Hit") end) end
			if on or (i == #strikes and not on and u > s + 0.03 and u < s + 0.035) then
				local x = (i == 1) and -14 or 12
				local prev = V(x, 30, -18)
				for j, p in bolt do
					local nxt = V(x, 30, -18):Lerp(V(x * 0.8, 0, -14), j / #bolt) + (j < #bolt and rnd:NextUnitVector() * 2 or Vector3.zero)
					K.beam(p, S.O + prev, S.O + nxt, 0.35)
					prev = nxt
				end
			elseif u > s + 0.03 and u < s + 0.2 then
				for _, p in bolt do p.Transparency = 1 end
			end
		end
		local dive = K.ss(u, 0.08, 0.58)
		local rise = K.inQuad(K.seg(u, 0.68, 1))
		local p = V(-22, 28, -14):Lerp(V(0, 8.5, 0), dive) + V(math.sin(u * 14) * 1.5 * (1 - dive), 0, 0) + V(6, 24, -10) * rise
		kite.at(CFrame.new(p) * A(0, math.sin(u * 5) * 0.2, math.sin(u * 9) * 0.25 * (1 - dive)))
		local ball = p + V(0, -5.5, 0)
		if u > 0.66 then ball = V(0, 3, 0) end
		if dive >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, ball + V(math.sin(u * 12) * 0.5 * (1 - dive), 0, 0), A(0, u * 4, 0), 1)
		return K.path(S, { { 0, V(6, 8, 20), V(-16, 22, -12) }, { 0.45, V(8, 7, 18), V(-2, 9, -2) }, { 0.62, V(6, 5, 12), V(0, 4, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 57 Lotus Lanterns: floating lotus lanterns drift together on the night lake; the great lotus rises and offers the ball
T[57] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 21, Brightness = 0.8, Ambient = rgb(110, 90, 140) })
	K.ground(S, rgb(40, 40, 60), Enum.Material.Slate, 120, -2)
	K.water(S, 0, 120, rgb(30, 40, 80), 0.1)
	local big = K.prop(S, "Rv_t57_Big")
	local lanterns = {}
	for i = 1, (K.lite and 7 or 12) do
		local a = i * math.pi * 2 / (K.lite and 7 or 12)
		lanterns[i] = { P = K.prop(S, "Rv_t57_Lantern"), a = a, l = S.light(K.anchor(S, V()), rgb(255, 200, 120), 1.5, 8) }
	end
	return function(u)
		local gather = K.ss(u, 0, 0.5)
		local lift = K.inQuad(K.seg(u, 0.66, 1))
		for i, L in lanterns do
			local a = L.a + u * 0.8
			local r = 20 - 14 * gather
			local p = V(math.cos(a) * r, math.sin(u * 6 + i) * 0.1 + lift * (10 + i), math.sin(a) * r)
			L.P.at(CFrame.new(p) * A(0, a, 0))
			L.l.Parent.Position = S.O + p + V(0, 0.6, 0)
		end
		local up = K.outBack(K.seg(u, 0.35, 0.55))
		big.at(CFrame.new(0, -4 + 4 * up, 0) * A(0, u, 0))
		local rise = K.ss(u, 0.52, 0.72)
		if rise > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 1.2 + 2.4 * rise, 0), A(0, u * 4, 0), math.max(0.01, rise))
		return K.path(S, { { 0, V(0, 14, 24), V(0, 0, 0) }, { 0.45, V(10, 7, 14), V(0, 1, 0) }, { 0.65, V(5, 5, 10), V(0, 3, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.4, 0) } }, u)
	end
end

-- 58 Synthwave Towers: a retro car races down the neon grid into the sunset; the ball rises out of the sun and flies home
T[58] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 19.2, Brightness = 1.2, Ambient = rgb(160, 80, 160) })
	K.prop(S, "Rv_t58_Grid")
	K.prop(S, "Rv_t58_Sun")
	local car = K.prop(S, "Rv_t58_Car")
	local trails = { K.neon(S, V(0.25, 0.25, 1), V(), rgb(255, 60, 60)), K.neon(S, V(0.25, 0.25, 1), V(), rgb(255, 60, 60)) }
	return function(u)
		local drive = K.ss(u, 0, 0.48)
		local drift = K.ss(u, 0.46, 0.6)
		local z = 26 - 34 * drive
		local cf = CFrame.new(5 * drift, 0, z) * A(0, rad(40) * drift, 0)
		car.at(cf)
		for i, t in trails do
			local x = i == 1 and -1.6 or 1.6
			local back = cf * V(x, 1.1, -4.1)
			K.beam(t, S.O + back, S.O + back + V(0, 0, 3 + 10 * drive * (1 - drift)), 0.25, drift >= 1 and 1 or 0)
		end
		local fly = K.ss(u, 0.52, 0.76)
		local ball = V(0, 14, -49):Lerp(V(0, 3, 0), fly)
		if fly >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, ball, A(0, u * 8, 0), math.max(0.01, K.ss(u, 0.5, 0.56)))
		return K.path(S, { { 0, V(0, 4, 36), V(0, 6, -20) }, { 0.45, V(-4, 4, 4), V(0, 8, -40) }, { 0.6, V(-5, 5, 12), V(0, 8, -20) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 59 Nebula Fleet: fighters warp in, the mothership drops its hangar ramp and the ball floats down it
T[59] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1, Ambient = rgb(110, 90, 160) })
	K.ground(S, rgb(60, 50, 90), Enum.Material.Slate)
	local mother, door = K.prop(S, "Rv_t59_Mother"), K.prop(S, "Rv_t59_Door")
	local cols = { rgb(160, 90, 255), rgb(90, 200, 255), rgb(255, 90, 160), rgb(120, 255, 180), rgb(255, 200, 80) }
	local ships = {}
	for i = 1, (K.lite and 3 or 5) do ships[i] = { P = K.prop(S, "Rv_t59_Ship", 1.2, { Accent = cols[i] }), at = V(-14 + i * 6, 14 + (i % 2) * 4, -2 - (i % 3) * 4), t = 0.02 + i * 0.04 } end
	K.fx(S, V(0, 40, -40), V(90, 1, 30), "stars", WHITE, rgb(200, 160, 255), 10)
	return function(u)
		for i, s in ships do
			local w = K.outQuad(K.seg(u, s.t, s.t + 0.12))
			local p = V(s.at.X, s.at.Y, -260):Lerp(s.at, w) + V(0, math.sin(u * 8 + i) * 0.3, 0)
			s.P.at(CFrame.new(p) * A(0, 0, math.sin(u * 5 + i) * 0.15))
			if w > 0 then once(S, "w" .. i, function() S.flash(rgb(200, 180, 255), 0.08, 0.08) end) end
		end
		local arrive = K.ss(u, 0.1, 0.4)
		local mcf = CFrame.new(0, 40 * (1 - arrive), 0)
		mother.at(mcf)
		local open = K.bounce(K.seg(u, 0.42, 0.58))
		door.at(mcf * CFrame.new(0, 6, -6) * A(-rad(90) + rad(125) * open, 0, 0) * CFrame.new(0, -6, 6))
		if open > 0.98 then once(S, "ramp", function() S.sound("Hit") end) end
		local float = K.ss(u, 0.58, 0.78)
		local ball = V(0, 9, -7):Lerp(V(0, 3, 1.5), float)
		if float > 0.9 then once(S, "hit", function() S.boom(S.O + V(0, 3, 1.5)) end) end
		K.prize(S, ball, A(0, u * 5, 0), math.max(0.01, K.ss(u, 0.55, 0.62)))
		return K.path(S, { { 0, V(0, 10, 26), V(0, 14, -40) }, { 0.4, V(10, 8, 20), V(0, 12, -10) }, { 0.62, V(7, 6, 13), V(0, 6, -3) }, { 1, V(2.5, 4.4, 9), V(0, 3.2, 1.5) } }, u)
	end
end

-- 60 Opal Conservatory: in the glass dome an opal egg shimmers through every colour, rocks, and hatches
T[60] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 11, Brightness = 2.5 })
	K.ground(S, rgb(150, 190, 120), Enum.Material.Grass)
	K.prop(S, "Rv_t60_House")
	local et, eb = K.prop(S, "Rv_t60_EggTop"), K.prop(S, "Rv_t60_EggBot")
	K.fx(S, V(0, 9, -2), V(14, 1, 14), "glow", rgb(255, 250, 220), WHITE, 6, { EmissionDirection = Enum.NormalId.Bottom, Size = NumberSequence.new(0.3, 0) })
	local shell = K.fx(S, V(0, 4, 0), V(2, 1, 2), "stars", rgb(255, 160, 220), rgb(150, 255, 220), 0)
	return function(u)
		local hue = (u * 1.6) % 1
		local c = Color3.fromHSV(hue, 0.25, 1)
		et.slot("Opal", { Color = c })
		eb.slot("Opal", { Color = c })
		local rock = K.seg(u, 0.2, 0.52) * math.sin(u * 45) * 0.12
		eb.at(CFrame.new(0, 0.3, 0) * A(0, 0, rock) * CFrame.new(0, -0.3, 0))
		local hatch = K.seg(u, 0.54, 0.72)
		et.at(CFrame.new(0, 0.3, 0) * A(0, 0, rock) * CFrame.new(0, -0.3, 0) * CFrame.new(K.arc(V(), V(-4, -3, 2.5), 4, hatch)) * CFrame.new(0, 3.8, 0) * A(hatch * 2, 0, -hatch * 2.4) * CFrame.new(0, -3.8, 0))
		if hatch > 0 then once(S, "hit", function() S.boom(S.O + V(0, 4, 0)); K.puff(shell, 50) end) end
		K.prize(S, V(0, 3.4 + 1.4 * K.ss(u, 0.58, 0.78), 0), A(0, u * 5, 0), hatch > 0 and 1 or 0.01)
		local e, a = K.orbit(S, u, 13 - 5 * u, 6 - 1.5 * u, 0.2, 1.3, V(0, 3.8, 0))
		return e, a
	end
end

-- 61 Golden Grove: the golden goose waddles to her nest, settles with a honk and steps aside: a golden egg-ball
T[61] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 16.5, Brightness = 2.4 })
	K.prop(S, "Rv_t61_Nest")
	local goose = K.prop(S, "Rv_t61_Goose", 1.2)
	local glitter = K.fx(S, V(0, 2, 0), V(3, 1, 3), "stars", rgb(255, 230, 120), WHITE, 0)
	K.fx(S, V(0, 12, -8), V(30, 1, 16), "leaves", rgb(255, 220, 90), rgb(255, 190, 60), 8, { EmissionDirection = Enum.NormalId.Bottom })
	return function(u)
		local walk = K.ss(u, 0, 0.36)
		local sit = K.ss(u, 0.38, 0.46) * (1 - K.ss(u, 0.56, 0.62))
		local aside = K.ss(u, 0.6, 0.76)
		local p = V(-14, 0, -5):Lerp(V(0, 0.4, 0), walk):Lerp(V(-5, 0, -3), aside) - V(0, 0.9 * sit, 0)
		local face = walk < 1 and A(0, rad(70), 0) or A(0, rad(70) * (1 - K.ss(u, 0.36, 0.42)) + rad(-120) * aside, 0)
		local waddle = (walk > 0 and walk < 1 or (aside > 0 and aside < 1)) and math.sin(u * 60) * 0.12 or 0
		goose.at(CFrame.new(p) * face * A(0, 0, waddle))
		local honk = K.seg(u, 0.48, 0.54)
		goose.scale(1 + 0.12 * math.sin(honk * math.pi))
		if honk > 0 then once(S, "honk", function() S.sound("Hit") end) end
		if aside > 0.2 then once(S, "hit", function() S.boom(S.O + V(0, 2.2, 0)); K.puff(glitter, 50) end) end
		K.prize(S, V(0, 2.0 + 0.8 * K.ss(u, 0.7, 0.88), 0), A(0, u * 5, 0), aside > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(4, 6, 16), V(-8, 2, -3) }, { 0.4, V(6, 5, 12), V(0, 2, 0) }, { 0.62, V(5, 5, 10), V(0, 2.2, 0) }, { 1, V(2.5, 3.8, 7.5), V(0, 2.8, 0) } }, u)
	end
end

-- 62 Tidal Beacon: a huge wave rears up behind the rocks, crashes, and the lighthouse beam finds the ball left behind
T[62] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 19, Brightness = 1.1, Ambient = rgb(100, 110, 140) })
	K.prop(S, "Rv_t62_Light")
	K.prop(S, "Rv_t62_Rocks")
	local wave = K.prop(S, "Rv_t62_Wave")
	local spray = K.fx(S, V(0, 4, -1), V(20, 2, 4), "splash", WHITE, rgb(170, 220, 255), 0, { Speed = NumberRange.new(14, 26) })
	local beam = K.neon(S, V(2.4, 2.4, 1), V(), rgb(255, 240, 170))
	beam.Transparency = 1
	return function(u)
		local rear = K.ss(u, 0.05, 0.4)
		local crash = K.inQuad(K.seg(u, 0.4, 0.52))
		local sink = K.ss(u, 0.52, 0.7)
		wave.at(CFrame.new(0, -12 + 12 * rear - 14 * sink, -10 + 8 * rear) * CFrame.new(0, 0, -8) * A(rad(50) * crash, 0, 0) * CFrame.new(0, 0, 8))
		if crash >= 1 then once(S, "crash", function() K.puff(spray, 160); S.sound("Hit"); S.flash(WHITE, 0.2, 0.15) end) end
		local sweep = u * 3
		local target = u < 0.6 and V(math.cos(sweep) * 30, 0, math.sin(sweep) * 20 - 10) or V(0, 3, 0)
		local on = u > 0.12
		if on then K.beam(beam, S.O + V(-10, 15.7, -10), S.O + target, 1.4, 0.65) end
		if crash >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3 + 0.5 * K.ss(u, 0.62, 0.85), 0), A(0, u * 4, 0), crash >= 1 and 1 or 0.01)
		return K.path(S, { { 0, V(8, 5, 18), V(0, 6, -8) }, { 0.4, V(10, 6, 20), V(0, 10, -6) }, { 0.6, V(7, 5, 12), V(0, 3, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.2, 0) } }, u)
	end
end

-- 63 Sugar Comet: a candy comet streaks out of the sky trailing sprinkles and splashes into a frosted cake
T[63] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 20, Brightness = 1.2, Ambient = rgb(170, 130, 170) })
	K.ground(S, rgb(255, 220, 235), Enum.Material.SmoothPlastic)
	K.prop(S, "Rv_t63_Cake")
	local comet = K.prop(S, "Rv_t63_Comet")
	local trail, ta = K.fx(S, V(0, -30, 0), V(2, 2, 2), "confetti", rgb(255, 120, 180), rgb(140, 240, 210), 0, { Speed = NumberRange.new(1, 3), Acceleration = V(0, -4, 0) })
	local splat = K.fx(S, V(0, 2, 0), V(4, 0.5, 4), "splash", rgb(255, 230, 240), rgb(255, 170, 210), 0)
	local from, to = V(-50, 50, -60), V(0, 3, 0)
	return function(u)
		local fly = K.inQuad(K.seg(u, 0.12, 0.5))
		local p = from:Lerp(to, fly)
		local vel = (to - from).Unit
		comet.at(CFrame.lookAt(p, p + vel) * A(0, math.pi, 0) * A(0, 0, u * 8))
		comet.scale(fly >= 1 and math.max(0.01, 1 - K.seg(u, 0.5, 0.56)) or 1)
		ta.Position = S.O + p
		K.rate(trail, (fly > 0 and fly < 1) and 140 or 0)
		if fly >= 1 then once(S, "splat", function() K.puff(splat, 120); S.sound("Hit"); S.flash(rgb(255, 220, 240), 0.2, 0.12) end) end
		local hop = K.seg(u, 0.52, 0.7)
		local ball = fly < 1 and p or V(0, 3.1 + 4 * math.sin(hop * math.pi), 0)
		if hop >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3.1, 0)) end) end
		K.prize(S, ball, A(u * 9, 0, 0), 1)
		return K.path(S, { { 0, V(10, 6, 18), V(-30, 30, -40) }, { 0.45, V(9, 6, 15), V(0, 4, 0) }, { 0.6, V(6, 6, 11), V(0, 5, 0) }, { 1, V(2.5, 4.2, 8), V(0, 3.2, 0) } }, u)
	end
end

-- 64 Nautilus Crown: the nautilus rolls in and tips back, the ball rises from its pearly mouth and a crown settles on it
T[64] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 12, Brightness = 1.2, FogEnd = 120, FogColor = rgb(40, 120, 170) })
	K.ground(S, rgb(230, 210, 170), Enum.Material.Sand)
	for i = 1, 6 do S.mesh("LandCoral", CFrame.new(S.O + V(math.cos(i) * 14, 0, math.sin(i) * 8 - 10)), 1) end
	local shell, crown = K.prop(S, "Rv_t64_Shell"), K.prop(S, "Rv_t64_Crown")
	K.fx(S, V(0, 0.5, -3), V(20, 1, 12), "bubbles", rgb(210, 245, 255), WHITE, 14)
	local sparkle = K.fx(S, V(0, 5, 0), V(3, 1, 3), "stars", rgb(255, 230, 140), rgb(90, 220, 255), 0)
	return function(u)
		local roll = K.ss(u, 0, 0.38)
		local tip = K.ss(u, 0.38, 0.5)
		shell.at(CFrame.new(-20 * (1 - roll), 0, 0) * CFrame.new(-2.5, 5.5, -2.5) * A(-rad(20) * tip, 0, -6 * (1 - roll)) * CFrame.new(2.5, -5.5, 2.5))
		local rise = K.ss(u, 0.46, 0.6)
		local ball = V(0, 2.4 + 1.2 * rise, -1.2 + 1.2 * rise)
		local land = K.bounce(K.seg(u, 0.6, 0.74))
		crown.at(CFrame.new(ball + V(0, 0.3 + 18 * (1 - land), 0) - V(0, 3, 0)) * A(0, u * 4, 0))
		crown.fade(u < 0.58 and 1 or 0)
		if land >= 0.99 then once(S, "hit", function() S.boom(S.O + ball); K.puff(sparkle, 50) end) end
		K.prize(S, ball, A(0, u * 4, 0), math.max(0.01, rise))
		return K.path(S, { { 0, V(6, 6, 18), V(-10, 5, -2) }, { 0.4, V(6, 6, 14), V(-1, 5, -2) }, { 0.62, V(4, 7, 10), V(0, 4.5, 0) }, { 1, V(2.2, 5, 7.5), V(0, 4.2, 0) } }, u)
	end
end

-- 65 Sun Arch: the setting sun slides into the stone arch and its beam ignites the glyph disc on the altar
T[65] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 18.3, Brightness = 2.2 })
	K.prop(S, "Rv_t65_Arch")
	local altar = K.prop(S, "Rv_t65_Altar")
	local sun = S.ball(14, S.O + V(50, 30, -70), rgb(255, 200, 90), Enum.Material.Neon)
	local beam = K.neon(S, V(1, 1, 1), V(), rgb(255, 220, 120))
	beam.Transparency = 1
	local glyph = K.fx(S, V(0, 1.8, 0), V(5, 0.3, 5), "embers", rgb(255, 230, 120), rgb(255, 150, 60), 0)
	local spin = 0
	return function(u, dt)
		local slide = K.ss(u, 0, 0.38)
		sun.Position = S.O + V(50, 30, -70):Lerp(V(0, 17, -45), slide)
		local fire = K.ss(u, 0.38, 0.5)
		if fire > 0 then K.beam(beam, sun.Position, S.O + V(0, 1.6, 0), 0.5 + 2.5 * fire, 0.35) else beam.Transparency = 1 end
		spin += (0.5 + 10 * fire) * (dt or 0.016)
		altar.at(A(0, spin, 0))
		K.rate(glyph, fire > 0.5 and 50 or 0)
		local form = K.ss(u, 0.52, 0.64)
		if form > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3 + 0.8 * K.ss(u, 0.62, 0.82), 0), A(0, u * 5, 0), math.max(0.01, form))
		return K.path(S, { { 0, V(0, 4, 18), V(10, 20, -50) }, { 0.38, V(0, 5, 16), V(0, 14, -30) }, { 0.55, V(7, 5, 11), V(0, 3, 0) }, { 1, V(2.5, 4.6, 8), V(0, 3.6, 0) } }, u)
	end
end

-- 66 Polar Crown: the polar sea boils, a colossal ice crown rises out of it with the ball enthroned inside
T[66] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 23, Brightness = 1.1, Ambient = rgb(110, 140, 180) })
	K.prop(S, "Rv_t66_Floes")
	local crown = K.prop(S, "Rv_t66_Crown")
	local wave = ribbon(S, K, K.lite and 10 or 16, 28, -40, rgb(90, 255, 180), rgb(160, 120, 255))
	local cascade = K.fx(S, V(0, 1, 0), V(8, 1, 8), "splash", WHITE, rgb(160, 220, 255), 0)
	K.fx(S, V(0, 22, -4), V(40, 1, 30), "snow", WHITE, rgb(210, 240, 255), 14)
	return function(u)
		wave(u)
		local rise = K.outBack(K.seg(u, 0.12, 0.52))
		local y = -9 + 9 * rise
		crown.at(CFrame.new(0, y, 0) * A(0, u * 1.2, 0))
		K.rate(cascade, (rise > 0.2 and rise < 1) and 120 or 0)
		if rise >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		local lev = K.ss(u, 0.56, 0.76)
		K.prize(S, V(0, y + 3 + 1.8 * lev, 0), A(0, u * 5, 0), 1)
		return K.path(S, { { 0, V(0, 6, 22), V(0, 1, 0) }, { 0.45, V(10, 6, 16), V(0, 3, 0) }, { 0.62, V(6, 7, 11), V(0, 4, 0) }, { 1, V(2.5, 5.6, 8), V(0, 4.6, 0) } }, u)
	end
end

-- 67 Solar Furnace: a crescent of mirrors turns to the sun one by one and focuses it on the crucible
T[67] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 13, Brightness = 3 })
	K.prop(S, "Rv_t67_Crucible")
	local mirrors = {}
	local n = K.lite and 6 or 10
	for i = 1, n do
		local a = rad(200 + (i - 1) * 140 / (n - 1))
		local pos = V(math.cos(a) * 13, 0, math.sin(a) * 13 - 2)
		mirrors[i] = { P = K.prop(S, "Rv_t67_Mirror"), pos = pos, t = 0.08 + (i - 1) * 0.03, beam = K.neon(S, V(0.3, 0.3, 1), V(), rgb(255, 220, 120)) }
		mirrors[i].beam.Transparency = 1
	end
	local heat = K.fx(S, V(0, 1.6, 0), V(3, 0.5, 3), "embers", rgb(255, 220, 120), rgb(255, 120, 30), 0)
	local glow = S.light(K.anchor(S, V(0, 3, 0)), rgb(255, 180, 80), 0, 18)
	return function(u)
		local lit = 0
		for i, m in mirrors do
			local turn = K.ss(u, m.t, m.t + 0.12)
			local look = (V(0, 3, 0) - (m.pos + V(0, 3.4, 0))).Unit
			local face = CFrame.lookAt(V(), V(look.X, 0.6, look.Z)):Lerp(CFrame.lookAt(V(), look + V(0, 0.8, 0)), turn)
			m.P.at(CFrame.new(m.pos) * CFrame.new(0, 3, 0) * face * A(0, math.pi, 0) * CFrame.new(0, -3, 0))
			local on = turn >= 1 and u < 0.7
			if on then K.beam(m.beam, S.O + m.pos + V(0, 3.4, 0), S.O + V(0, 2, 0), 0.3, 0.2); lit += 1 else m.beam.Transparency = 1 end
		end
		glow.Brightness = 6 * lit / n
		K.rate(heat, lit > 0 and 60 * lit / n or 0)
		local form = K.ss(u, 0.56, 0.7)
		if form > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 1.6 + 1.8 * form, 0), A(0, u * 5, 0), math.max(0.01, form))
		return K.path(S, { { 0, V(0, 16, 20), V(0, 2, -6) }, { 0.45, V(10, 8, 14), V(0, 2, 0) }, { 0.65, V(6, 5, 10), V(0, 3, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.2, 0) } }, u)
	end
end

-- 68 Jade Pagoda: the pagoda roofs lift off one after another, the gong sounds and the ball rises from the shrine
T[68] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 19.5, Brightness = 1.2, Ambient = rgb(120, 110, 140) })
	K.ground(S, rgb(170, 160, 130), Enum.Material.Cobblestone)
	K.prop(S, "Rv_t68_Base")
	K.prop(S, "Rv_t68_Gong")
	local tiers = {}
	for i = 1, 3 do tiers[i] = { P = K.prop(S, "Rv_t68_Tier", 1.1 - i * 0.18), y = 5.6 + (i - 1) * 2.4, t = 0.12 + (i - 1) * 0.1 } end
	local ring = K.neon(S, V(0.2, 5, 5), V(8, 4, -1.8), rgb(255, 220, 120))
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 1
	K.fx(S, V(0, 1, 0), V(8, 0.5, 8), "glow", rgb(150, 255, 200), WHITE, 8, { EmissionDirection = Enum.NormalId.Top })
	return function(u)
		for i, t in tiers do
			local lift = K.outBack(K.seg(u, t.t, t.t + 0.12))
			t.P.at(CFrame.new(0, t.y + (4 + i * 4) * lift + math.sin(u * 5 + i) * 0.2 * lift, 0) * A(0, rad(45) * lift * (i % 2 == 0 and -1 or 1), 0))
		end
		local gong = K.seg(u, 0.48, 0.6)
		if gong > 0 then once(S, "gong", function() S.sound("Hit"); S.flash(rgb(255, 230, 160), 0.15, 0.15) end) end
		ring.Size = V(0.2, 4 + 18 * gong, 4 + 18 * gong)
		ring.CFrame = CFrame.new(S.O + V(8, 4, -1.6)) * A(0, rad(90), 0)
		ring.Transparency = gong > 0 and gong < 1 and 0.3 + 0.7 * gong or 1
		local rise = K.ss(u, 0.52, 0.72)
		if rise > 0 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 2.2 + 1.6 * rise, 0), A(0, u * 5, 0), math.max(0.01, rise))
		return K.path(S, { { 0, V(10, 8, 16), V(0, 7, 0) }, { 0.42, V(8, 10, 14), V(0, 12, 0) }, { 0.58, V(9, 5, 11), V(3, 3, 0) }, { 1, V(2.5, 5, 8), V(0, 3.8, 0) } }, u)
	end
end

-- 69 Eclipse Temple: the moon slides over the sun, a ring of fire blazes and the temple doors grind open
T[69] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 14, Brightness = 2 })
	K.ground(S, rgb(120, 110, 130), Enum.Material.Slate)
	local temple, dl, dr = K.prop(S, "Rv_t69_Temple"), K.prop(S, "Rv_t69_DoorL"), K.prop(S, "Rv_t69_DoorR")
	local sun = S.ball(14, S.O + V(0, 34, -60), rgb(255, 230, 150), Enum.Material.Neon)
	local moon = S.ball(13.6, S.O + V(-24, 34, -58), rgb(20, 18, 30), Enum.Material.SmoothPlastic)
	local light = K.neon(S, V(6, 7, 1), V(0, 4.9, -5.6), rgb(255, 200, 120))
	light.Transparency = 1
	return function(u)
		local cover = K.ss(u, 0, 0.36)
		moon.Position = S.O + V(-24 + 24 * cover, 34, -58)
		local dark = K.ss(u, 0.2, 0.36) * (1 - K.ss(u, 0.75, 0.95))
		game:GetService("Lighting").Brightness = 2 - 1.4 * dark
		temple.slot("Glow", { Color = rgb(255, 140, 60):Lerp(rgb(255, 240, 200), dark) })
		local open = K.ss(u, 0.4, 0.56)
		dl.at(CFrame.new(-3 * open, 0, 0))
		dr.at(CFrame.new(3 * open, 0, 0))
		light.Transparency = 1 - 0.6 * open * (1 - K.ss(u, 0.7, 0.8))
		if open > 0.1 then once(S, "rumble", function() S.sound("Hit") end) end
		local float = K.ss(u, 0.56, 0.74)
		local ball = V(0, 4.9, -6.5):Lerp(V(0, 3, 0), float)
		if float > 0.9 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, ball, A(0, u * 5, 0), math.max(0.01, K.ss(u, 0.5, 0.6)))
		return K.path(S, { { 0, V(0, 6, 24), V(0, 30, -50) }, { 0.36, V(0, 6, 20), V(0, 16, -30) }, { 0.55, V(5, 6, 14), V(0, 5, -5) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

-- 70 Astral Clock: the astrolabe's three rings whirl on every axis, snap into line, and the ball shines in the centre
T[70] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1, Ambient = rgb(110, 110, 170) })
	K.prop(S, "Rv_t70_Base")
	local rings = { K.prop(S, "Rv_t70_Ring1"), K.prop(S, "Rv_t70_Ring2"), K.prop(S, "Rv_t70_Ring3") }
	local flare = K.fx(S, V(0, 3, 0), V(2, 2, 2), "stars", rgb(255, 240, 180), rgb(130, 170, 255), 0)
	return function(u)
		local slow = K.ss(u, 0.4, 0.56)
		for i, r in ipairs(rings) do
			local spin = u * (8 + i * 3) * (1 - slow)
			local axis = i == 1 and A(spin, 0, 0) or i == 2 and A(0, spin, 0) or A(spin, spin * 0.6, 0)
			r.hinge(V(0, 3, 0), axis:Lerp(CFrame.identity, slow))
		end
		if slow >= 1 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)); K.puff(flare, 60); S.sound("Hit") end) end
		K.prize(S, V(0, 3, 0), A(0, u * 5, 0), math.max(0.01, K.ss(u, 0.52, 0.62)))
		local e, a = K.orbit(S, u, 13 - 5 * u, 5 - 1.5 * u, -0.6, 1.4, V(0, 3, 0))
		return e, a
	end
end

-- 71 Tempest Eye: inside the hurricane the wall of cloud widens, the eye goes calm and the ball floats down to the isle
T[71] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 15, Brightness = 1.4, Ambient = rgb(110, 120, 150) })
	K.prop(S, "Rv_t71_Isle")
	local funnel = K.prop(S, "Rv_t71_Funnel")
	local debris = {}
	local rnd = Random.new(71)
	for i = 1, (K.lite and 14 or 26) do
		local p = S.part(V(0.6, 0.6, 0.6), CFrame.new(S.O), i % 2 == 0 and rgb(120, 90, 60) or rgb(80, 150, 70), Enum.Material.SmoothPlastic)
		debris[i] = { p = p, a = rnd:NextNumber(0, 6.28), h = rnd:NextNumber(2, 22), r = rnd:NextNumber(9, 16) }
	end
	local calm = S.light(K.anchor(S, V(0, 20, 0)), rgb(255, 240, 200), 0, 40)
	local ang = 0
	return function(u, dt)
		local widen = K.ss(u, 0.05, 0.45)
		ang += (2 + 2 * widen) * (dt or 0.016)
		funnel.grow(V(0, 0, 0), 0.6 + 0.6 * widen, A(0, ang, 0))
		for _, d in debris do
			local a = d.a + u * 10
			d.p.CFrame = CFrame.new(S.O + V(math.cos(a) * d.r * (0.6 + 0.6 * widen), d.h, math.sin(a) * d.r * (0.6 + 0.6 * widen))) * A(a, a, 0)
		end
		calm.Brightness = 4 * widen
		local down = K.ss(u, 0.4, 0.72)
		local ball = V(0, 26, 0):Lerp(V(1.2, 1.6, 1), down)
		if down >= 1 then once(S, "hit", function() S.boom(S.O + V(1.2, 2, 1)) end) end
		K.prize(S, ball, A(0, u * 4, 0), 1)
		return K.path(S, { { 0, V(0, 3, 9), V(0, 20, 0) }, { 0.4, V(3, 4, 9), V(0, 18, 0) }, { 0.65, V(5, 4, 9), V(1, 3, 1) }, { 1, V(3.5, 3.2, 7.5), V(1.2, 2.2, 1) } }, u)
	end
end

-- 72 Bloom Sanctuary: bees buzz around a giant bud, it swells and bursts open in a cloud of pollen
T[72] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 10, Brightness = 2.5 })
	K.prop(S, "Rv_t72_Garden")
	local ba, bb = K.prop(S, "Rv_t72_BudA"), K.prop(S, "Rv_t72_BudB")
	local bees = {}
	for i = 1, (K.lite and 3 or 6) do bees[i] = K.prop(S, "Rv_t72_Bee", 1.3) end
	local pollen = K.fx(S, V(0, 4, 0), V(3, 1, 3), "stars", rgb(255, 230, 90), WHITE, 0)
	return function(u)
		for i, b in bees do
			local a = u * 7 + i * math.pi * 2 / #bees
			local r = 5 + math.sin(u * 5 + i) + 10 * K.inQuad(K.seg(u, 0.62, 1))
			local p = V(math.cos(a) * r, 4 + math.sin(u * 9 + i) * 1.4, math.sin(a) * r)
			b.at(CFrame.lookAt(p, p + V(-math.sin(a), 0, math.cos(a))) * A(0, math.pi, 0))
		end
		local swell = 1 + 0.08 * K.seg(u, 0.2, 0.5) * math.sin(u * 40)
		local open = K.outBack(K.seg(u, 0.5, 0.66))
		ba.grow(V(0, 0.9, 0), swell, CFrame.new(0, 0.9, 0) * A(0, 0, rad(55) * open) * CFrame.new(0, -0.9, 0))
		bb.grow(V(0, 0.9, 0), swell, CFrame.new(0, 0.9, 0) * A(0, 0, -rad(55) * open) * CFrame.new(0, -0.9, 0))
		if open > 0.05 then once(S, "hit", function() S.boom(S.O + V(0, 3.4, 0)); K.puff(pollen, 80) end) end
		K.prize(S, V(0, 3 + 1 * K.ss(u, 0.6, 0.8), 0), A(0, u * 5, 0), open > 0 and 1 or 0.01)
		return K.path(S, { { 0, V(10, 6, 14), V(0, 3, 0) }, { 0.45, V(6, 5, 11), V(0, 3.5, 0) }, { 0.65, V(5, 7, 10), V(0, 4, 0) }, { 1, V(2.5, 5, 8), V(0, 4, 0) } }, u)
	end
end

-- 73 Prism Circuit: a white beam hits the prism, splits into a rainbow and the coloured beams converge on the ball
T[73] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1, Ambient = rgb(80, 120, 110) })
	K.prop(S, "Rv_t73_Board")
	K.prop(S, "Rv_t73_Prism")
	local white = K.neon(S, V(0.5, 0.5, 1), V(), WHITE)
	white.Transparency = 1
	local hues = { rgb(255, 60, 60), rgb(255, 150, 40), rgb(255, 230, 60), rgb(80, 230, 90), rgb(60, 180, 255), rgb(90, 90, 255), rgb(190, 80, 255) }
	local rays = {}
	for i, c in hues do rays[i] = K.neon(S, V(0.3, 0.3, 1), V(), c); rays[i].Transparency = 1 end
	local core = S.ball(1, S.O + V(0, 3, 0), WHITE, Enum.Material.Neon)
	core.Transparency = 1
	return function(u)
		local inb = K.ss(u, 0.08, 0.24)
		if inb > 0 then K.beam(white, S.O + V(-34, 6, -7), S.O + V(-34, 6, -7):Lerp(S.O + V(0, 6, -7), inb), 0.5) end
		local fan = K.ss(u, 0.24, 0.36)
		local meet = K.ss(u, 0.36, 0.58)
		for i, r in rays do
			local spread = V(-12 + i * 3.4, 0.1, 10)
			local target = spread:Lerp(V(0, 3, 0), meet)
			local from = V(0, 6, -5.6)
			if fan > 0 and u < 0.66 then K.beam(r, S.O + from, S.O + from:Lerp(target, fan), 0.3) else r.Transparency = 1 end
		end
		core.Size = V(1, 1, 1) * (0.5 + 2.5 * meet)
		core.Transparency = (meet > 0 and u < 0.62) and 0.2 or 1
		if u > 0.62 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, V(0, 3 + 0.6 * K.ss(u, 0.64, 0.84), 0), A(0, u * 5, 0), u > 0.62 and 1 or 0.01)
		return K.path(S, { { 0, V(-10, 8, 14), V(-6, 6, -7) }, { 0.3, V(6, 10, 14), V(0, 5, -4) }, { 0.6, V(6, 6, 11), V(0, 3, 0) }, { 1, V(2.5, 4.4, 8), V(0, 3.3, 0) } }, u)
	end
end

-- 74 Galaxy Gate: the gate's glyph ring spins up, the wormhole bursts open and the ball sails out of it
T[74] = function(S, it, k, col, K)
	K.sky(S, { ClockTime = 0, Brightness = 1, Ambient = rgb(110, 100, 170) })
	K.ground(S, rgb(60, 60, 90), Enum.Material.Slate)
	local gate, inner = K.prop(S, "Rv_t74_Gate"), K.prop(S, "Rv_t74_Inner")
	local hole = S.part(V(0.4, 11.5, 11.5), CFrame.new(S.O + V(0, 8, -6)) * A(0, rad(90), 0), rgb(90, 160, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
	hole.Transparency = 1
	local swirl = K.fx(S, V(0, 8, -6), V(10, 10, 0.5), "glow", rgb(150, 200, 255), rgb(120, 90, 255), 0, { Speed = NumberRange.new(0.5, 2) })
	K.fx(S, V(0, 40, -40), V(90, 1, 30), "stars", WHITE, rgb(180, 160, 255), 10)
	local ang = 0
	return function(u, dt)
		local spinUp = K.ss(u, 0.0, 0.45)
		ang += (0.5 + 9 * spinUp) * (dt or 0.016)
		inner.hinge(V(0, 8, -6), A(0, 0, ang))
		gate.slot("Glow", { Color = (math.floor(u * 9 * spinUp) % 2 == 0) and rgb(255, 120, 60) or rgb(255, 220, 160) })
		local open = K.seg(u, 0.4, 0.52)
		local kawoosh = math.sin(open * math.pi)
		hole.Size = V(0.4 + 10 * kawoosh, 11.5, 11.5)
		hole.CFrame = CFrame.new(S.O + V(0, 8, -6 + 5 * kawoosh)) * A(0, rad(90), 0)
		hole.Transparency = open > 0 and 0.35 or 1
		K.rate(swirl, open > 0 and 50 or 0)
		if open > 0.3 then once(S, "whoosh", function() S.flash(rgb(150, 200, 255), 0.2, 0.15); S.sound("Hit") end) end
		local sail = K.ss(u, 0.54, 0.74)
		local ball = V(0, 8, -6):Lerp(V(0, 3, 0), sail)
		if sail > 0.9 then once(S, "hit", function() S.boom(S.O + V(0, 3, 0)) end) end
		K.prize(S, ball, A(sail * 6, u * 4, 0), math.max(0.01, K.ss(u, 0.5, 0.58)))
		return K.path(S, { { 0, V(0, 7, 20), V(0, 8, -6) }, { 0.45, V(-6, 6, 16), V(0, 8, -6) }, { 0.6, V(6, 6, 12), V(0, 5, -2) }, { 1, V(2.5, 4.2, 8), V(0, 3, 0) } }, u)
	end
end

return T
