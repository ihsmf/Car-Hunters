-- Installs real car models from the Roblox Creator Store (free models) into ReplicatedStorage.CarModels.
-- Run in Studio (edit mode), View > Command Bar:
--   require(game.ServerStorage.Tools.CarStoreTool).InstallAll()
--   require(game.ServerStorage.Tools.CarStoreTool).Install("bmv_m3", 2629351758)   -- any other asset id
-- Every model is stripped of scripts, sounds, GUIs, seats logic, welds and constraints before it is used.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local WheelKit = require(Shared:WaitForChild("WheelKit"))

local Tool = {}

-- candidates are tried in order until one loads and looks like a car
Tool.Candidates = {
	bmv_x5 = { 8279706011, 16433029079, 12921108207 },
	astin_db11 = { 126653195676594, 1622500043, 4650221396 },
	lamborgini_sian = { 3028907177, 9978931772, 2514843993 },
	astin_valkyry = { 112712673059901, 8898530010, 15912387566 },
	golden_magnat_gt = { 3755485353, 6433330180, 113680197852489 },
	lamborgini_uroos = { 10175247739, 14439525651, 5145872883 },
	ferarri_romma = { 8861089923, 8406803980, 17151937207 },
	rimak_nevara = { 8012562725, 7241154110, 10294081115 },
	hunda_jazzy = { 17727814860, 11152313525, 13200015838 },
	toyoda_korolla = { 15260961760, 17061648891, 12744369162 },
	nisan_mikra = { 9109933681, 15600763990, 8030335411 },
	kia_soal = { 3825123259, 17354859552, 4461667186 },
	hyunday_elantro = { 3781334527, 15795666461, 16199951681 },
	skodda_oktavia = { 4782998363, 14543674593, 3468009642 },
	shevy_spork = { 9854985826, 110188707393448, 3864018536 }, -- brand strip swap: no grille bowtie
	volvoo_240 = { 16317978924, 8651913823, 12766089627 },
	toyoda_takoma = { 16618504690, 15783188346, 3631732489 },
	furd_brongo = { 9040766098, 2830914971, 1347328851 }, -- brand strip swap: no oval in the grille
	hunda_akkord = { 9104808136, 13168066800, 3721631739 },
	volksvagen_bitle = { 136697663661166, 5202507457, 8091992065 },
	awdi_tt = { 17387944029, 5182430700, 15046501880 },
	lexxus_is = { 4385685394, 15234918018, 12970780356 },
	dodje_ramm = { 4049059151, 4555527998, 1498064912 },
	mitsubishy_evo = { 4595734476, 11399473372, 2993228252 },
	nisan_350z = { 5232405704, 4994755989, 1898218413 },
	kadillak_eskalade = { 85724115853594, 17583780803, 123373084236456 },
	toyoda_landkruiser = { 116150803764919, 17300567937, 16431614375 },
	shelbi_kobra = { 17630914968, 1944900459, 17247353591 },
	pontiak_firebyrd = { 15623579806, 5193928724, 13032299607 }, -- brand strip swap: no hood bird decal
	porshe_kayen = { 6724192900, 11065956984, 11051340414 },
	mursides_amg = { 5530022267, 17502702727, 14610943608 },
	porshe_taykun = { 10941247427, 8623478043, 17458737315 },
	maklaren_720 = { 9462000605, 8033912611, 3045988749 },
	awdi_rs6 = { 13226858497, 13688270910, 13776674951 },
	bentli_bentaiga = { 16267027001, 5524902514, 1491636091 },
	mursides_maibah = { 5696256322, 5978695098, 18898395160 },
	bugati_veiron = { 2524280322, 15192203018, 14160369856 },
	konigseg_jesko = { 18183642086, 121354826754403, 4746949741 },
	ferarri_sf90 = { 8155772981, 5004337547, 125623543046525 },
	maklaren_senna = { 10561892435, 8990440873, 5242568472 },
	pagany_huayrar = { 17183547478, 7904060729, 1096332974 },
	furd_fiasta = { 9715203503, 7206982828, 11843888914 },
	dodje_caravon = { 2189496554, 1474163019, 5009107092 },
	furd_f150 = { 2684990975, 2553769670, 5019282828 },
	awdi_a4 = { 925913083, 5608247129, 3596184530 },
	bmv_m3 = { 5345483943, 1246154957, 91350607811717 },
	mursides_e = { 8983899769, 17291252516, 3831215190 },
	tezla_model3 = { 14187840055, 5533424135, 9636897495 },
	jagwar_xe = { 1342440736, 4773975824, 1168793222 },
	furd_mustank = { 121253153949633, 80783119829510, 2434393319 },
	dodje_chalenjer = { 17452916832, 138405532655179, 87504685753483 },
	ranje_rover = { 14494942334, 10346868084, 14363800640 },
	bmv_m4 = { 13675389090, 120350527834673, 137153302707012 },
	mursides_g = { 130141881679290, 5141153317, 2919583384 },
	awdi_r8 = { 6460842628, 8602130629, 12852987735 },
	jagwar_ftype = { 913087698, 1001533863, 2530172512 },
	mazeratti_gt = { 4441217343, 4677306825, 4568311415 },
	lamborgini_hurakan = { 2787411651, 4672696631, 17211618342 },
	tezla_cybertrak = { 4821106773, 4589880300, 16169776439 },
	mazeratti_mc20 = { 9186839859, 7064512139, 5526504712 },
	lamborgini_aventadoor = { 2787504744, 4451439162, 16168398017 },
	fiat_500 = { 1446854762, 4055888782, 10975634300 },
	mini_kooper = { 5617171401, 2741110996, 14465164281 },
	volksvagen_gulf = { 16006083480, 10295038865, 12542198125 },
	hunda_civik = { 2571079042, 1915618441, 10139279759 }, -- brand strip swap: no grille badge
	jeap_rangler = { 2748312119, 122764043739196, 2927641114 },
	mazta_miyata = { 9118871604, 5095053688, 2699421199 },
	subaroo_wrx = { 2301685918, 10122044621, 1953105410 },
	chevy_kamaro = { 86007030654126, 1276268362, 361548474 },
	toyoda_supera = { 1853520893, 2571329549, 12786329366 },
	chevy_korvette = { 10583574430, 4886088618, 604889148 },
	nisan_gtr = { 596656603, 4708295832, 2376988254 },
	porshe_911 = { 6819942574, 1904824296, 4624884815 },
	bentli_kontinental = { 119003203375239, 10920415502, 2405967537 },
	rolz_fantom = { 8732726268, 5491060188, 9096963664 },
	maklaren_p1 = { 8695066469, 5690976603, 12219544955 },
	ferarri_488 = { 4831160779, 92939196915701, 454327510 },
	ferarri_laferarri = { 337455034, 6837694408, 6310233502 },
	pagany_wyra = { 7963925341, 15431885468, 187020840 },
	konigseg_agera = { 3011730839, 9296419444, 1499460631 },
	bugati_shiron = { 84178602199680, 5498081110, 931219474 },
	-- wave 4
	toyoda_priuz = { 9354214987, 9891766234, 12248805393 },
	hunda_odysee = { 2556839721, 5470286198, 121925920168145 },
	furd_fokus = { 3841263983, 1407660477, 6932540239 },
	toyoda_kamry = { 10678160273, 2226547035, 5344573434 },
	toyoda_rav4 = { 10175411410, 3454105269, 8126320645 },
	furd_eksplorer = { 10969346804, 112214845666206, 117180270110941 },
	hunda_s2000 = { 11296572878, 10950046322, 8107837647 },
	kia_stingar = { 10188001697, 14588475281, 17610165680 },
	dodje_chardjer = { 132188269204843, 6533999624, 9896058394 },
	mazta_rx7 = { 6638022559, 3470019189, 15995825480 },
	nisan_skylain = { 10641469392, 5253885523, 16923799743 },
	hunda_nsx = { 1994435794, 3147090491, 5145024933 },
	mursides_sls = { 8730246035, 3977768419, 4495998179 },
	lexxus_lfa = { 12243147019, 2128963122, 13762294268 },
	dodje_vipur = { 1280454288, 2466701542, 6529880624 },
	ferarri_f40 = { 102630549366790, 16381977424, 11119271077 },
	porshe_918 = { 18239611522, 16055465616, 8196073984 },
	ferarri_enzo = { 2609127143, 4783818216, 15313991411 },
	lamborgini_revuelto = { 14141792426, 17068220637, 13829524499 },
	konigseg_regera = { 4632386508, 5202971943, 4615975697 },
	-- v27 Mythic (picked by eye from build/store_cars_mythic)
	lotos_evija = { 12901465157, 9814003181, 10855508903 },
	czinjer_21c = { 4930546338, 16787744431, 5074601448 },
	ssc_tuatarra = { 5368244407, 2647806260, 5324655647 },
	ferarri_daytona_sp3 = { 3886694596, 1797086115, 9011194367 },
	gordon_t50 = { 4587991855, 10152533899, 4655678708 },
	maklaren_speedtayl = { 2488837242, 4838308349, 3159179859 },
	rimak_konsept1 = { 8838121922, 14841343731, 14242335134 },
	lamborgini_tsentenario = { 2530170780, 3101879224, 18569871751 },
	bugati_diwo = { 3731919034, 2942945965, 10573015615 },
	henessy_venom_f5 = { 4679373814, 9278649271, 5622574465 },
	konigseg_cc850 = { 12461945841, 14245445145, 13762418095 },
	ferarri_fxxk = { 114760727486751, 5117625929, 13514764952 },
	pagany_zonda_r = { 5773451585, 11497597477, 9784126917 },
	mursides_amg_won = { 2774399179, 3282402048, 3761441190 },
	pagany_utopya = { 4649507287, 11892402406, 11290116768 },
	lamborgini_venenno = { 5078562277, 15329912318, 4994185125 },
	konigseg_one1 = { 16955181914, 5917218266, 13581934353 },
	bugati_tsentodieci = { 1072890803, 2148790476, 6105588637 },
	bugati_bolid = { 11767883602, 9389906948, 3750651489 },
	bugati_shiron_ss = { 2611644902, 4552507561, 3369309990 },
}

Tool.MaxParts = 450

local KEEP = { "BasePart", "Model", "Folder", "DataModelMesh", "Decal", "Texture", "SurfaceAppearance" }

local function keep(inst)
	for _, class in ipairs(KEEP) do
		if inst:IsA(class) then
			return true
		end
	end
	return false
end

-- assets embedded into the place by tools/bake_models.luau: ServerStorage.Embedded.Assets.A<id>
local function embedded(id)
	local e = game:GetService("ServerStorage"):FindFirstChild("Embedded")
	local a = e and e:FindFirstChild("Assets")
	return a and a:FindFirstChild("A" .. tostring(id))
end
Tool.Embedded = embedded

local function load(id)
	local emb = embedded(id)
	if emb then
		local out = {}
		for _, c in ipairs(emb:GetChildren()) do
			table.insert(out, c:Clone())
		end
		if #out > 0 then
			return out
		end
	end
	local ok, res = pcall(function()
		return game:GetObjects("rbxassetid://" .. id)
	end)
	if ok and res and #res > 0 then
		return res
	end
	local ok2, res2 = pcall(function()
		return InsertService:LoadAsset(id)
	end)
	if ok2 and res2 then
		return res2:GetChildren()
	end
	return nil, tostring(ok and res2 or res)
end

-- the car = top-level model that contains a VehicleSeat; otherwise everything that was loaded
local function pickCar(objs)
	local holder = Instance.new("Model")
	for _, o in ipairs(objs) do
		o.Parent = holder
	end
	local seat = holder:FindFirstChildWhichIsA("VehicleSeat", true)
	local car = holder
	if seat then
		local top = seat
		while top.Parent ~= holder do
			top = top.Parent
		end
		if top:IsA("Model") then
			car = top
		end
	end
	return car, seat, holder
end

local function hasVisibleDescendant(d)
	for _, x in ipairs(d:GetDescendants()) do
		if x:IsA("BasePart") and x.Transparency < 0.99 then
			return true
		end
	end
	return false
end

-- keeps only what is drawn. An invisible part that carries visible parts (A-Chassis wheel hubs: Wheels/FL holds
-- the real tire + rim meshes) stays as an invisible holder - deleting it used to delete the real wheels.
-- Hidden parts are never made visible again (they are alternative rim sets, airbags, colliders).
local fidelityOk = nil
local function sanitize(car)
	local parts = 0
	local strip = Tool.StripBrand(car) -- before the class filter, so the GUIs it drops are counted
	for _, d in ipairs(car:GetDescendants()) do
		if not keep(d) then
			d:Destroy()
		end
	end
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") and d.Parent then
			local hidden = d.Transparency >= 0.99 and not d:FindFirstChildWhichIsA("Decal")
			if hidden and not hasVisibleDescendant(d) then
				d:Destroy() -- hitboxes, colliders, seat blocks, hidden alternative wheel sets
			else
				if hidden then
					d.Transparency = 1
				else
					parts = parts + 1
				end
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.Massless = true
				if math.max(d.Size.X, d.Size.Y, d.Size.Z) < 2 then
					d.CastShadow = false -- tiny detail parts: no shadow pass
				end
				if fidelityOk ~= false and d:IsA("MeshPart") then
					-- writable from the command bar / plugins only; a live server refuses it once and stops trying
					fidelityOk = pcall(function()
						d.CollisionFidelity = Enum.CollisionFidelity.Box
					end)
				end
				if d:IsA("Seat") or d:IsA("VehicleSeat") then
					d.Disabled = true
				end
			end
		end
	end
	return parts, strip
end

-- stray parts (v25): a single visible part that alone stretches the car's box by > 35 % on some axis (a ground
-- plate, a mis-scaled mesh, a forgotten prop far away) is dropped. Only used when the proportion check fails, so a
-- normal body shell that defines the car's length is never touched. Returns how many parts were dropped.
local function worldBox(p)
	local cf, h = p.CFrame, p.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local e = Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	)
	return cf.Position - e, cf.Position + e
end

function Tool.DropStrays(car)
	local dropped = 0
	for _ = 1, 4 do
		local list = {}
		for _, d in ipairs(car:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.99 then
				local mn, mx = worldBox(d)
				table.insert(list, { p = d, mn = { mn.X, mn.Y, mn.Z }, mx = { mx.X, mx.Y, mx.Z } })
			end
		end
		local n = #list
		if n < 6 then
			break
		end
		-- prefix / suffix min-max per axis: the box of all parts but one in O(n)
		local pre, suf = { [0] = nil }, {}
		local function merge(a, b)
			if not a then
				return { mn = { b.mn[1], b.mn[2], b.mn[3] }, mx = { b.mx[1], b.mx[2], b.mx[3] } }
			end
			local m = { mn = {}, mx = {} }
			for k = 1, 3 do
				m.mn[k], m.mx[k] = math.min(a.mn[k], b.mn[k]), math.max(a.mx[k], b.mx[k])
			end
			return m
		end
		for i = 1, n do
			pre[i] = merge(pre[i - 1], list[i])
		end
		for i = n, 1, -1 do
			suf[i] = merge(suf[i + 1], list[i])
		end
		local full = pre[n]
		local worst, worstRatio = nil, 1.35
		for i = 1, n do
			local rest = pre[i - 1]
			if suf[i + 1] then
				rest = rest and merge(rest, suf[i + 1]) or suf[i + 1]
			end
			for k = 1, 3 do
				local ef, er = full.mx[k] - full.mn[k], rest.mx[k] - rest.mn[k]
				local ratio = ef / math.max(er, 0.5)
				if ef - er > 1 and ratio > worstRatio then
					worst, worstRatio = list[i].p, ratio
				end
			end
		end
		if not worst then
			break
		end
		if hasVisibleDescendant(worst) then
			worst.Transparency = 1 -- a holder: keep its visible children
		else
			worst:Destroy()
		end
		dropped = dropped + 1
	end
	return dropped
end

local function proportionsOk(size, parts)
	local len, wid = size.Z, size.X
	local r = len / math.max(wid, 0.1)
	return r >= 1.4 and r <= 4.5 and len / math.max(size.Y, 0.1) >= 1.5 and parts <= Tool.MaxParts
end
Tool.ProportionsOk = proportionsOk

-- the car's OWN wheels (same rules as tools/wheel_report.luau). Returns source, count:
--   "achassis": Wheels/<FL,FR,RL,RR> hubs with visible wheel meshes inside
--   "named":    visible parts called wheel/tire/tyre/rim (no steering wheels, airbags, spares), grouped by position
--   "baked":    no separate wheel parts - the wheels are part of the body mesh
local EXCLUDE = { "steer", "airbag", "spare", "detector", "hitbox", "collider" }
local function wheelName(n)
	n = string.lower(n)
	for _, x in ipairs(EXCLUDE) do
		if string.find(n, x, 1, true) then
			return false
		end
	end
	return string.find(n, "wheel", 1, true) or string.find(n, "tire", 1, true) or string.find(n, "tyre", 1, true)
		or string.find(n, "rim", 1, true) or string.find(n, "llanta", 1, true) or string.find(n, "_whl", 1, true)
end

function Tool.DetectWheels(car)
	local wheels = car:FindFirstChild("Wheels", true)
	if wheels and (wheels:IsA("Model") or wheels:IsA("Folder")) then
		local n = 0
		for _, c in ipairs(wheels:GetChildren()) do
			if (c:IsA("BasePart") and c.Transparency < 0.99) or hasVisibleDescendant(c) then
				n = n + 1
			end
		end
		return "achassis", n
	end
	local clusters = {}
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 and (wheelName(d.Name) or (d.Parent and wheelName(d.Parent.Name))) then
			local found = false
			for _, c in ipairs(clusters) do
				if (c - d.Position).Magnitude < 2.5 then
					found = true
					break
				end
			end
			if not found then
				table.insert(clusters, d.Position)
			end
		end
	end
	if #clusters >= 3 then
		return "named", #clusters
	end
	-- unnamed wheel meshes: disc-shaped visible parts (two equal sides, one thin) in the lower half of the car
	local cf, size = car:GetBoundingBox()
	local bottom = cf.Position.Y - size.Y / 2
	local discs = 0
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local x, y, z = d.Size.X, d.Size.Y, d.Size.Z
			local a, b, c = math.max(x, y, z), math.min(x, y, z), x + y + z - math.max(x, y, z) - math.min(x, y, z)
			if a >= 1.2 and a <= 6 and c / a > 0.9 and b / a < 0.6 and d.Position.Y < bottom + size.Y * 0.5 then
				discs = discs + 1
			end
		end
	end
	if discs >= 4 then
		return "mesh", discs
	end
	return "baked", 0 -- one-piece body mesh (wheels modelled into it)
end

---------------------------------------------------------------- brand strip (badges, emblems, licence plates)
-- Store cars carry real brand badges and plate text. Removed at install: every GUI (plate / brand text), decals and
-- textures on emblem- or plate-sized parts, and small badge parts named like one. Large body textures (paint,
-- carbon, liveries) stay; wheels, lights and glass keep their decals unless the decal itself is named like a logo.
-- A logo baked into a body texture cannot be found here: tools/car_sheet.py is the eye check for those.
local BRAND = { "logo", "badge", "emblem", "plate", "brand", "decal", "sticker", "license", "licence", "number" }
-- real makes: a decal named after one ("Ferrari", "dodge logo") on a part up to twice the emblem size is a badge.
-- Not used on part names: mesh names often carry the model name ("Meshes/2005 pagani zonda f_Plane.030").
local MAKES = { "ferrari", "porsche", "lamborghini", "bmw", "mercedes", "benz", "amg", "toyota", "honda", "nissan",
	"ford", "dodge", "chevrolet", "chevy", "tesla", "mazda", "subaru", "mitsubishi", "lexus", "jaguar", "maserati",
	"bentley", "rolls", "mclaren", "bugatti", "koenigsegg", "pagani", "rimac", "aston", "volkswagen", "hyundai",
	"skoda", "volvo", "jeep", "cadillac", "shelby", "pontiac", "fiat", "abarth", "acura", "infiniti", "alfa romeo" }
local KEEP_PART = { "light", "lamp", "glass", "window", "windshield", "lens", "indicator", "signal", "mirror" }
Tool.SmallFraction = 0.12 -- "emblem / plate sized": largest side <= 12 % of the car length
Tool.StripStats = {} -- carId -> { decals, guis, parts, meshes } of the last successful install

local function anyIn(n, list, skip)
	n = string.lower(n)
	for _, w in ipairs(list) do
		if w ~= skip and string.find(n, w, 1, true) then
			return true
		end
	end
	return false
end

local function brandName(n)
	return anyIn(n, BRAND)
end

-- a decal's own name: the default "Decal" / "Texture" names say nothing, so the word "decal" is not used here
local function brandDecalName(n)
	return anyIn(n, BRAND, "decal")
end

local function makeName(n)
	n = string.lower(n)
	if string.find(n, "%f[%a]audi") and not string.find(n, "%f[%a]audio") then
		return true
	end
	for _, w in ipairs(MAKES) do
		if string.find(n, "%f[%a]" .. w) then
			return true
		end
	end
	return false
end

-- wheels (named, or an unnamed disc in the lower half like DetectWheels' "mesh" wheels), lights and glass
local function protectedPart(p, floorY, height)
	if WheelKit.IsWheelName(p.Name) or wheelName(p.Name) or anyIn(p.Name, KEEP_PART) then
		return true
	end
	local x, y, z = p.Size.X, p.Size.Y, p.Size.Z
	local a, b = math.max(x, y, z), math.min(x, y, z)
	local c = x + y + z - a - b
	local cf = p.CFrame
	return a >= 1.2 and c / a > 0.9 and b / a < 0.6 and cf.Position.Y < floorY + height * 0.5
end

local function longest(p)
	return math.max(p.Size.X, p.Size.Y, p.Size.Z)
end

local function hasPartDescendant(d)
	return d:FindFirstChildWhichIsA("BasePart", true) ~= nil
end

function Tool.StripBrand(car)
	local stats = { decals = 0, guis = 0, parts = 0, meshes = 0 }
	-- GUIs first (plate numbers, brand text); a TextLabel outside a SurfaceGui / BillboardGui counts on its own
	for _, d in ipairs(car:GetDescendants()) do
		if d.Parent and (d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("TextLabel")) then
			stats.guis = stats.guis + 1
			d:Destroy()
		end
	end
	-- the car length from the visible parts, clamped so a stray baseplate cannot make the body count as "small"
	local mn, mx = nil, nil
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local a, b = worldBox(d)
			mn = mn and Vector3.new(math.min(mn.X, a.X), math.min(mn.Y, a.Y), math.min(mn.Z, a.Z)) or a
			mx = mx and Vector3.new(math.max(mx.X, b.X), math.max(mx.Y, b.Y), math.max(mx.Z, b.Z)) or b
		end
	end
	local len = mn and math.max(mx.X - mn.X, mx.Z - mn.Z) or 16
	local floorY, height = mn and mn.Y or 0, mn and (mx.Y - mn.Y) or 6
	local small = math.clamp(len * Tool.SmallFraction, 0.8, 3.5)
	-- small parts named like a badge / plate: gone (a holder that carries other parts only loses its looks)
	for _, d in ipairs(car:GetDescendants()) do
		if d.Parent and d:IsA("BasePart") and longest(d) <= small and brandName(d.Name) then
			if hasPartDescendant(d) then
				for _, c in ipairs(d:GetChildren()) do
					if c:IsA("Decal") or c:IsA("SurfaceAppearance") then -- Decal covers Texture
						stats.decals = stats.decals + 1
						c:Destroy()
					end
				end
				if d:IsA("MeshPart") then
					pcall(function()
						d.TextureID = ""
					end)
					stats.meshes = stats.meshes + 1
				end
			else
				stats.parts = stats.parts + 1
				d:Destroy()
			end
		end
	end
	-- decals / textures: on emblem- or plate-sized parts, named like a logo, or on a mid-sized part named like a plate
	-- or named after a real make
	for _, d in ipairs(car:GetDescendants()) do
		if d.Parent and d:IsA("Decal") then
			local p = d.Parent
			local strip = brandDecalName(d.Name)
			if not strip and p:IsA("BasePart") and not protectedPart(p, floorY, height) then
				local l = longest(p)
				strip = l <= small or ((brandName(p.Name) or makeName(d.Name)) and l <= small * 2)
			end
			if strip then
				stats.decals = stats.decals + 1
				d:Destroy()
			end
		end
	end
	return stats
end

---------------------------------------------------------------- wheels (see Shared/WheelKit.lua)
local function ensureWheels(car, forward, known)
	return WheelKit.Ensure(car, forward, known)
end

local function flat(v)
	local f = Vector3.new(v.X, 0, v.Z)
	return f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
end

-- rotate so the nose points to -Z (VehicleFactory then maps the long axis to +X).
-- Returns the new size and the rigid move that was applied (old world -> new world).
local function normalize(car, forward)
	car.PrimaryPart = nil
	local bb = car:GetBoundingBox()
	local from = CFrame.lookAt(bb.Position, bb.Position + forward)
	car.WorldPivot = from
	local to = CFrame.new(0, 20, 0)
	car:PivotTo(to)
	local _, size = car:GetBoundingBox()
	return size, to * from:Inverse()
end

---------------------------------------------------------------- front / back vote (v29)
-- A VehicleSeat says where the driver looks, but seatless assets (and a few with a seat put in backwards) need the
-- model itself to say where its nose is. Evidence is collected on the RAW asset (before sanitize removes hidden lamp
-- parts and lights) as pairs of world points: "a is further forward than b". FrontScore then projects every pair on a
-- candidate forward axis. Per cue the votes (+1 / -1) are averaged and weighted, so 40 parts called "Headlight" count
-- as much as one. Score > 0: the axis is the front; |score| >= Tool.StrongVote: a strong signal.
-- Shared with tools/orient_audit.luau (the offline check of every store car).
Tool.StrongVote = 3
local CUE_WEIGHT = { wheels = 2, name = 1.5, redlamp = 1.5, whitelamp = 1, steer = 1, submesh = 1 }
local FRONT_WORDS = { "front", "headl", "headlamp", "grille", "grill", "bonnet", "hood", "windshield", "windscreen",
	"frontbumper", "fbumper", "splitter" }
local REAR_WORDS = { "tail", "brakel", "brakelight", "rear", "reverse", "exhaust", "trunk", "boot", "diffuser",
	"spoiler", "wing", "rearbumper", "rbumper", "muffler", "backlight", "backbumper", "backglass", "backwindow" }
-- these words contain a front / rear word but say nothing about the end of the car
local NAME_SKIP = { "mirror", "rearview", "headrest", "header", "headliner", "seat", "door", "swing", "booth",
	"steer", "dash", "detail", "cocktail" }
local WHEEL_FRONT = { fl = true, fr = true, lf = true, rf = true, frontleft = true, frontright = true,
	leftfront = true, rightfront = true, front = true, f = true }
local WHEEL_REAR = { rl = true, rr = true, lr = true, rearleft = true, rearright = true, leftrear = true,
	rightrear = true, rear = true, bl = true, br = true, backleft = true, backright = true, back = true }

local function squash(n)
	return (string.gsub(string.lower(n), "[%s_%-%.%(%)%d]", ""))
end

local function hasWord(n, list)
	for _, w in ipairs(list) do
		if string.find(n, w, 1, true) then
			return true
		end
	end
	return false
end

-- +1 front word, -1 rear word, 0 none / both / a word that only looks like one. "front" / "rear" themselves win
-- over the implicit words ("FrontSpoiler" is at the front).
local function nameSide(raw)
	local n = squash(raw)
	if n == "" or hasWord(n, NAME_SKIP) then
		return 0
	end
	local f, r = hasWord(n, FRONT_WORDS), hasWord(n, REAR_WORDS)
	if f and r then
		local ef, er = string.find(n, "front", 1, true) ~= nil, string.find(n, "rear", 1, true) ~= nil
		if ef ~= er then
			return ef and 1 or -1
		end
		return 0
	end
	return f and 1 or r and -1 or 0
end
Tool.NameSide = nameSide

-- A-Chassis hubs (Wheels/FL), "WheelFR", "RL_Tire": +1 front wheel, -1 rear wheel
local function wheelSide(raw)
	local n = squash(raw)
	local isWheel = string.find(n, "wheel", 1, true) or string.find(n, "tire", 1, true) or string.find(n, "tyre", 1, true)
	n = string.gsub(n, "wheels?", "")
	n = string.gsub(n, "tyres?", "")
	n = string.gsub(n, "tires?", "")
	if n == "f" or n == "front" or n == "rear" or n == "back" then
		if not isWheel then
			return 0 -- a bare "F" / "Front" part is not a wheel
		end
	end
	return WHEEL_FRONT[n] and 1 or WHEEL_REAR[n] and -1 or 0
end

local function isRed(c)
	return c.R >= 0.45 and c.G <= 0.45 * c.R and c.B <= 0.45 * c.R
end
local function isPale(c)
	return math.min(c.R, c.G, c.B) >= 0.7
end

local function visibleBox(car)
	local mn, mx = nil, nil
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local a, b = worldBox(d)
			mn = mn and Vector3.new(math.min(mn.X, a.X), math.min(mn.Y, a.Y), math.min(mn.Z, a.Z)) or a
			mx = mx and Vector3.new(math.max(mx.X, b.X), math.max(mx.Y, b.Y), math.max(mx.Z, b.Z)) or b
		end
	end
	return mn, mx
end

-- the axis a seatless car gets as its first guess: its long horizontal side (-Z, or +X when X is longer; the same
-- frame the pre-v29 installer used, so FRONT_YAW entries keep their meaning)
function Tool.FrontAxis(car, seat)
	if seat then
		return flat(seat.CFrame.LookVector)
	end
	local mn, mx = visibleBox(car)
	if mn and (mx.X - mn.X) > (mx.Z - mn.Z) then
		return Vector3.new(1, 0, 0)
	end
	return Vector3.new(0, 0, -1)
end

function Tool.FrontEvidence(car)
	local mn, mx = visibleBox(car)
	if not mn then
		return { items = {}, center = Vector3.new(), half = 1, length = 2 }
	end
	local center = (mn + mx) / 2
	local length = math.max(mx.X - mn.X, mx.Z - mn.Z, 1)
	local all = {}
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(all, d)
		end
	end
	-- a folder that holds most of the car ("Body", the car's own model name) says nothing about one end
	local bigCache = {}
	local function big(inst)
		if bigCache[inst] == nil then
			local n = 0
			for _, x in ipairs(inst:GetDescendants()) do
				if x:IsA("BasePart") then
					n = n + 1
				end
			end
			bigCache[inst] = n >= math.max(6, #all * 0.4)
		end
		return bigCache[inst]
	end
	local items = {}
	local function add(cue, a, b, cut, why)
		table.insert(items, { cue = cue, a = a, b = b or center, cut = cut, why = why })
	end
	local seats = {}
	for _, d in ipairs(all) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then
			table.insert(seats, d)
		end
	end
	for _, d in ipairs(all) do
		local cf = d.CFrame
		local pos = cf.Position
		-- name chain up to the car (big holders skipped): own name first
		local name, wheel, inWheel = 0, 0, false
		local x = d
		while x and x ~= car do
			local ws = wheelSide(x.Name)
			if ws ~= 0 and wheel == 0 then
				wheel = ws
			end
			if ws ~= 0 or wheelName(x.Name) then
				inWheel = true
			end
			if name == 0 and (x == d or not big(x)) then
				name = nameSide(x.Name)
			end
			x = x.Parent
		end
		local s = d.Size
		-- extent along the car's long side (axis-free: the larger horizontal extent of the part's world box)
		local lo, hi = worldBox(d)
		local along = math.max(hi.X - lo.X, hi.Z - lo.Z)
		local whole = d.Transparency < 0.99 and along >= length * 0.5
		if wheel ~= 0 then
			if wheel > 0 then
				add("wheels", pos, nil, 0.2, "front wheel " .. d.Name)
			else
				add("wheels", center, pos, 0.2, "rear wheel " .. d.Name)
			end
		elseif whole then
			-- a whole-car sub-mesh (Meshes/Grill., LED (6), Headlights): its centre sits just off the middle
			local n = squash(d.Name)
			local lamp = string.find(n, "led", 1, true) or string.find(n, "light", 1, true) or string.find(n, "lamp", 1, true)
			local side = 0
			if lamp and isRed(d.Color) then
				side = -1
			elseif nameSide(d.Name) ~= 0 then
				side = nameSide(d.Name)
			elseif lamp then
				side = 1
			end
			if side > 0 then
				add("submesh", pos, nil, 0.02, "sub-mesh " .. d.Name)
			elseif side < 0 then
				add("submesh", center, pos, 0.02, "sub-mesh " .. d.Name)
			end
		else
			if name > 0 then
				add("name", pos, nil, 0.25, d.Name)
			elseif name < 0 then
				add("name", center, pos, 0.25, d.Name)
			end
			if not inWheel and math.max(s.X, s.Y, s.Z) < length * 0.4 then
				local n = string.lower(d.Name)
				local mat = d.Material.Name
				local lampish = mat == "Neon" or mat == "Glass" or string.find(n, "light", 1, true) or string.find(n, "lamp", 1, true)
				if lampish and isRed(d.Color) then
					add("redlamp", center, pos, 0.3, "red " .. d.Name)
				elseif mat == "Neon" and isPale(d.Color) then
					add("whitelamp", pos, nil, 0.3, "white neon " .. d.Name)
				end
			end
		end
		-- steering wheel ahead of the nearest seat (the driver's)
		if string.find(string.lower(d.Name), "steer", 1, true) and #seats > 0 then
			local best, bd = nil, math.huge
			for _, st in ipairs(seats) do
				local sc = st.CFrame
				local dist = (sc.Position - pos).Magnitude
				if dist < bd then
					best, bd = sc.Position, dist
				end
			end
			if bd < length * 0.4 then
				add("steer", pos, best, 0.02, "steering " .. d.Name)
			end
		end
	end
	for _, l in ipairs(car:GetDescendants()) do
		if (l:IsA("SpotLight") or l:IsA("SurfaceLight") or l:IsA("PointLight")) and l.Parent and l.Parent:IsA("BasePart") then
			local inWheel = false
			local x = l.Parent
			while x and x ~= car do
				if wheelSide(x.Name) ~= 0 or wheelName(x.Name) then
					inWheel = true
				end
				x = x.Parent
			end
			local pcf = l.Parent.CFrame
			if not inWheel and isRed(l.Color) then
				add("redlamp", center, pcf.Position, 0.3, "red " .. l.ClassName)
			elseif not inWheel and not l:IsA("PointLight") then
				add("whitelamp", pcf.Position, nil, 0.3, l.ClassName)
			end
		end
	end
	return { items = items, center = center, half = length / 2, length = length }
end

-- score of `axis` being the front. xf: an optional rigid move applied to the evidence points (after normalize).
-- Returns the score and a short "cue:+1.0x3 ..." text.
function Tool.FrontScore(ev, axis, xf)
	local sums, counts = {}, {}
	for _, it in ipairs(ev.items) do
		local a, b = it.a, it.b
		if xf then
			a, b = xf * a, xf * b
		end
		local off = (a - b):Dot(axis) / ev.half
		if math.abs(off) > it.cut then
			sums[it.cue] = (sums[it.cue] or 0) + (off > 0 and 1 or -1)
			counts[it.cue] = (counts[it.cue] or 0) + 1
		end
	end
	local score, txt = 0, {}
	for _, cue in ipairs({ "wheels", "name", "redlamp", "whitelamp", "steer", "submesh" }) do
		if counts[cue] then
			local v = CUE_WEIGHT[cue] * sums[cue] / counts[cue]
			score = score + v
			table.insert(txt, string.format("%s:%+.1fx%d", cue, v, counts[cue]))
		end
	end
	return score, table.concat(txt, " ")
end

function Tool.FrontVote(car, axis)
	return Tool.FrontScore(Tool.FrontEvidence(car), axis)
end

-- the car = top-level model with the VehicleSeat (see pickCar); exported for tools/orient_audit.luau
Tool.PickCar = function(objs)
	return pickCar(objs)
end

-- Verified against front and rear meshes of these specific Store assets (relative to the seat's look direction).
-- An explicit override: wins over the vote. Other candidates for the same car can have a different orientation.
local FRONT_YAW = {
	[8730246035] = 180, -- SLS
	[119003203375239] = 180, -- Continental
	[12243147019] = 180, -- LFA
	[14141792426] = 180, -- Revuelto
	[1072890803] = 180, -- Centodieci: weak vote, the front render showed the tail light bar and exhausts
}
-- Keyed by CAR id, applied on top of the automatic front (seat / vote), so whichever candidate installs keeps the
-- fix. Checked by eye with tools/orient_audit.luau + tools/orient_view.py (build/orient/<carId>.png).
-- Tool.Flip prints the line to paste here.
local FRONT_YAW_BY_CAR = {}
Tool.FrontYaw, Tool.FrontYawByCar = FRONT_YAW, FRONT_YAW_BY_CAR
function Tool.Install(carId, assetId, yaw)
	local def = CarConfig.ById[carId]
	if not def then
		warn("[CarStore] unknown car id: " .. tostring(carId))
		return false
	end
	local objs, err = load(assetId)
	if not objs then
		warn(string.format("[CarStore] %s: asset %s did not load (%s)", carId, tostring(assetId), tostring(err)))
		return false
	end
	local car, seat, holder = pickCar(objs)
	-- wheels kept in a sibling model (outside the seat's model) belong to the car too
	if holder ~= car then
		for _, o in ipairs(holder:GetChildren()) do
			if o ~= car and (o.Name == "Wheels" or wheelName(o.Name)) then
				o.Parent = car
			end
		end
	end
	-- the front (v29): the seat's look direction, unless the model's own parts strongly say the other end; seatless
	-- cars take the vote along their long side. FRONT_YAW (by asset) is measured in the seat / long-side frame and
	-- wins; FRONT_YAW_BY_CAR turns the automatic result. The evidence is read before sanitize drops the lamp parts.
	local axis = Tool.FrontAxis(car, seat)
	local ev = Tool.FrontEvidence(car)
	local score = Tool.FrontScore(ev, axis)
	local assetYaw = FRONT_YAW[tonumber(assetId)]
	local forward, source = axis, seat and "seat" or "unknown"
	if assetYaw then
		source = "table"
	elseif seat then
		if score <= -Tool.StrongVote then
			forward, source = -axis, "vote"
		end
	elseif score ~= 0 then
		forward, source = score < 0 and -axis or axis, "vote"
	end
	local voted = source == "vote" -- kept for realign(): `source` below is only the FrontSource label
	local finalYaw = yaw or assetYaw or FRONT_YAW_BY_CAR[carId] or 0
	if yaw or FRONT_YAW_BY_CAR[carId] then
		source = "table"
	end
	local parts, strip = sanitize(car)
	if parts == 0 then
		holder:Destroy()
		warn(string.format("[CarStore] %s: asset %s has no visible parts", carId, tostring(assetId)))
		return false
	end
	local size, xf = normalize(car, forward)
	-- no seat and the long side came out across (hidden holders / strays moved the box): align the long side and,
	-- when the vote decided the front, ask it again along the new axis
	local function realign()
		local fwd = Vector3.new(1, 0, 0)
		if voted and Tool.FrontScore(ev, fwd, xf) < 0 then
			fwd = -fwd
		end
		local _, step = normalize(car, fwd)
		xf = step * xf
		local _, s = car:GetBoundingBox()
		return s
	end
	if not seat and size.X > size.Z then
		size = realign()
	end
	-- only the model's own wheels: nothing is guessed or added (that made duplicates and wrong sizes)
	local wheelSource, wheelCount = Tool.DetectWheels(car)
	if wheelSource == "baked" then
		-- the model is drawn without separate wheel parts: fine for one-piece meshes, but say so in Output
		warn(string.format("[CarStore] %s: asset %s has no separate wheel parts (one-piece mesh) - check it with CarModelTool.Preview()", carId, tostring(assetId)))
	end
	if wheelSource == "achassis" and wheelCount < 4 then
		holder:Destroy()
		warn(string.format("[CarStore] %s: asset %s rejected (only %d of 4 wheels)", carId, tostring(assetId), wheelCount))
		return false
	end
	if not proportionsOk(size, parts) then
		-- a stray prop / mis-scaled mesh can break an otherwise fine car: drop it and measure again
		local dropped = Tool.DropStrays(car)
		if dropped > 0 then
			parts = parts - dropped
			_, size = car:GetBoundingBox()
			if not seat and size.X > size.Z then
				size = realign()
			end
			print(string.format("[CarStore] %s: asset %s - dropped %d stray part(s)", carId, tostring(assetId), dropped))
		end
	end
	if not proportionsOk(size, parts) then
		holder:Destroy()
		warn(string.format("[CarStore] %s: asset %s rejected (%.0fx%.0fx%.0f studs, %d parts)", carId, tostring(assetId), size.Z, size.X, size.Y, parts))
		return false
	end
	local root = ReplicatedStorage:FindFirstChild("CarModels")
	if not root then
		root = Instance.new("Folder")
		root.Name = "CarModels"
		root.Parent = ReplicatedStorage
	end
	local old = root:FindFirstChild(carId)
	if old then
		old:Destroy()
	end
	car.Name = carId
	car:SetAttribute("Yaw", finalYaw)
	-- the vote measured along the nose the game will show (-Z turned by Yaw, see VehicleFactory.prepareTemplate)
	local r = math.rad(finalYaw)
	local noseScore, cues = Tool.FrontScore(ev, Vector3.new(-math.sin(r), 0, -math.cos(r)), xf)
	car:SetAttribute("FrontSource", source)
	car:SetAttribute("FrontScore", math.floor(noseScore * 10 + 0.5) / 10)
	car:SetAttribute("FrontCues", cues)
	car:SetAttribute("Recolor", false)
	car:SetAttribute("CarName", def.name)
	car:SetAttribute("Rarity", def.rarity)
	car:SetAttribute("StoreAssetId", tostring(assetId))
	car:SetAttribute("NoWheelFix", true) -- VehicleFactory must not add wheels: the model has its own
	car:SetAttribute("WheelSource", wheelSource)
	car:SetAttribute("WheelCount", wheelCount)
	car.Parent = root
	if holder ~= car then
		holder:Destroy()
	end
	Tool.StripStats[carId] = strip
	print(string.format("[CarStore] %-22s <- asset %s  (%d parts, own wheels: %s %d; stripped %d decals, %d guis, %d badge parts)", carId, tostring(assetId), parts, wheelSource, wheelCount, strip.decals, strip.guis, strip.parts))
	return true
end

local running = false

-- runs in the background: the Command Bar returns at once, progress is printed to Output
function Tool.InstallAll()
	if running then
		print("[CarStore] already running, watch the Output window")
		return
	end
	running = true
	print("[CarStore] started in background - this takes a few minutes, progress is in Output. Do not stop the play/edit session.")
	task.spawn(function()
		local ok, err = pcall(Tool.InstallAllNow)
		running = false
		if not ok then
			warn("[CarStore] failed: " .. tostring(err))
		end
	end)
end

-- server start: every car that has no model yet is installed from the assets embedded in the place
-- (no downloads, works in an unpublished place and in the live game)
-- every car the game can show: the trap list and the game-pass exclusives (Golden Magnat GT)
local function allCars()
	local t = table.clone(CarConfig.List)
	for _, def in ipairs(CarConfig.Exclusive or {}) do
		table.insert(t, def)
	end
	return t
end
Tool.AllCars = allCars

function Tool.InstallMissingEmbedded()
	local done, pending = 0, 0
	for _, def in ipairs(allCars()) do
		local root = ReplicatedStorage:FindFirstChild("CarModels")
		local cur = root and root:FindFirstChild(def.id)
		if not (cur and cur:FindFirstChildWhichIsA("BasePart", true)) then
			for _, id in ipairs(Tool.Candidates[def.id] or {}) do
				if embedded(id) and Tool.Install(def.id, id) then
					done = done + 1
					break
				end
			end
			pending += 1
			if pending == 4 then
				pending = 0
				task.wait()
			end
		end
	end
	return done
end

function Tool.InstallAllNow()
	local done, failed = 0, {}
	local cars = allCars()
	for _, def in ipairs(cars) do
		local ok = false
		for _, id in ipairs(Tool.Candidates[def.id] or {}) do
			ok = Tool.Install(def.id, id)
			if ok then
				break
			end
		end
		if ok then
			done = done + 1
		else
			table.insert(failed, def.id)
		end
		task.wait()
	end
	print(string.format("[CarStore] installed %d/%d store models", done, #cars))
	if #failed > 0 then
		print("[CarStore] kept the previous model for: " .. table.concat(failed, ", "))
	end
	print("[CarStore] check them: require(game.ServerStorage.Tools.CarModelTool).Preview()  - nose must point along +X.")
	print("[CarStore] wrong way round? require(game.ServerStorage.Tools.CarStoreTool).Flip('car_id')")
end

-- repair wheels on models that are already installed (store or Blender)
function Tool.FixWheels()
	local root = ReplicatedStorage:FindFirstChild("CarModels")
	if not root then
		return
	end
	local fixed = 0
	for _, m in ipairs(root:GetChildren()) do
		if m:IsA("Model") and CarConfig.ById[m.Name] then
			local old = m:FindFirstChild("AddedWheels")
			if old then
				old:Destroy()
			end
			if m:GetAttribute("NoWheelFix") then
				continue -- store model with its own wheels: never add a second set
			end
			local _, size = m:GetBoundingBox()
			local yaw = math.rad(m:GetAttribute("Yaw") or 0)
			local fwd = size.Z >= size.X and Vector3.new(0, 0, -1) or Vector3.new(1, 0, 0)
			fwd = (CFrame.Angles(0, yaw, 0) * CFrame.new(fwd)).Position
			local n = ensureWheels(m, flat(fwd), WheelKit.Load(m, 1))
			if n > 0 then
				fixed = fixed + 1
				print(string.format("[CarStore] %s: rebuilt %d wheels", m.Name, n))
			end
		end
	end
	print(string.format("[CarStore] FixWheels done, %d models repaired", fixed))
end

-- how many wheels each installed car shows (real + rebuilt)
function Tool.WheelReport()
	local root = ReplicatedStorage:FindFirstChild("CarModels")
	for _, m in ipairs(root and root:GetChildren() or {}) do
		if m:IsA("Model") and CarConfig.ById[m.Name] then
			local src, n = Tool.DetectWheels(m)
			local added = m:FindFirstChild("AddedWheels") and #m.AddedWheels:GetChildren() or 0
			print(string.format("[CarStore] %-22s own wheels: %s %d, added wheel parts %d", m.Name, src, n, added))
		end
	end
end

function Tool.Flip(carId)
	local root = ReplicatedStorage:FindFirstChild("CarModels")
	local m = root and root:FindFirstChild(carId)
	if m then
		local yaw = ((m:GetAttribute("Yaw") or 0) + 180) % 360
		m:SetAttribute("Yaw", yaw)
		print("[CarStore] " .. carId .. " Yaw = " .. yaw .. "  (lost at the next server start - paste the line below)")
		-- the store cars are reinstalled from the embedded assets at every start: the fix belongs in the source
		local asset = tonumber(m:GetAttribute("StoreAssetId"))
		if asset and FRONT_YAW[asset] then
			-- an asset entry wins over the car table: change that entry instead
			print(string.format("[CarStore] CarStoreTool.lua FRONT_YAW:  [%d] = %d, -- %s", asset, yaw, carId))
		else
			-- without an asset entry Yaw IS the car-table value (the automatic front has Yaw 0)
			local entry = yaw
			if entry == 0 then
				print(string.format("[CarStore] CarStoreTool.lua FRONT_YAW_BY_CAR: delete the line for %s", carId))
			else
				print(string.format("[CarStore] CarStoreTool.lua FRONT_YAW_BY_CAR:  %s = %d, -- asset %s", carId, entry, tostring(asset)))
			end
		end
	else
		warn("[CarStore] Flip: no installed model " .. tostring(carId))
	end
end

return Tool
