-- Hand-placed headlight positions for the car reveal (UI.ShowReveal -> RevealFx.FindHeadlights).
-- car id -> { R = right lamp, L = left lamp }, each a Vector3 of FRACTIONS of the car's body box
-- (the box without wheels / mirrors / spoilers), so it survives ScaleTo and a 180 degree nose fix:
--   X = forward (0.5 = the nose face), Y = up (0 = middle, -0.5 = bottom), Z = the car's right (+) / left (-)
-- Read from front-view renders (tools/headlight_audit.luau --dump + tools/headlight_views.py). An entry wins over
-- the automatic finder; cars without one use the finder (and its guesses are listed by the audit).
return {
	astin_valkyry = { R = Vector3.new(0.388, 0.020, 0.440), L = Vector3.new(0.388, 0.020, -0.440) },
	awdi_rs6 = { R = Vector3.new(0.434, -0.080, 0.360), L = Vector3.new(0.434, -0.080, -0.360) },
	bmv_m4 = { R = Vector3.new(0.344, -0.070, 0.320), L = Vector3.new(0.346, -0.070, -0.320) },
	bugati_tsentodieci = { R = Vector3.new(0.400, 0.030, 0.310), L = Vector3.new(0.400, 0.030, -0.310) },
	bugati_veiron = { R = Vector3.new(0.434, -0.060, 0.310), L = Vector3.new(0.434, -0.060, -0.310) },
	dodje_chalenjer = { R = Vector3.new(0.451, -0.040, 0.320), L = Vector3.new(0.451, -0.040, -0.320) },
	dodje_vipur = { R = Vector3.new(0.408, -0.020, 0.360), L = Vector3.new(0.408, -0.020, -0.360) },
	ferarri_enzo = { R = Vector3.new(0.372, -0.040, 0.360), L = Vector3.new(0.370, -0.040, -0.360) },
	ferarri_fxxk = { R = Vector3.new(0.384, -0.050, 0.330), L = Vector3.new(0.384, -0.050, -0.330) },
	gordon_t50 = { R = Vector3.new(0.401, -0.030, 0.330), L = Vector3.new(0.401, -0.030, -0.330) },
	henessy_venom_f5 = { R = Vector3.new(0.375, 0.000, 0.410), L = Vector3.new(0.375, 0.000, -0.410) },
	konigseg_agera = { R = Vector3.new(0.395, 0.040, 0.360), L = Vector3.new(0.395, 0.040, -0.360) },
	konigseg_cc850 = { R = Vector3.new(0.472, 0.040, 0.340), L = Vector3.new(0.472, 0.040, -0.340) },
	konigseg_jesko = { R = Vector3.new(0.321, -0.040, 0.330), L = Vector3.new(0.319, -0.040, -0.330) },
	lamborgini_revuelto = { R = Vector3.new(0.393, -0.080, 0.380), L = Vector3.new(0.393, -0.080, -0.380) },
	lamborgini_sian = { R = Vector3.new(0.372, -0.050, 0.350), L = Vector3.new(0.375, -0.050, -0.350) },
	lamborgini_tsentenario = { R = Vector3.new(0.405, -0.080, 0.310), L = Vector3.new(0.405, -0.080, -0.310) },
	lamborgini_uroos = { R = Vector3.new(0.410, -0.020, 0.360), L = Vector3.new(0.412, -0.020, -0.360) },
	lamborgini_venenno = { R = Vector3.new(0.375, -0.060, 0.360), L = Vector3.new(0.377, -0.060, -0.360) },
	lexxus_lfa = { R = Vector3.new(0.404, -0.020, 0.370), L = Vector3.new(0.404, -0.020, -0.370) },
	maklaren_senna = { R = Vector3.new(0.348, -0.070, 0.360), L = Vector3.new(0.348, -0.070, -0.360) },
	maklaren_speedtayl = { R = Vector3.new(0.398, -0.050, 0.370), L = Vector3.new(0.399, -0.050, -0.370) },
	mazeratti_gt = { R = Vector3.new(0.419, -0.110, 0.350), L = Vector3.new(0.419, -0.110, -0.350) },
	mazeratti_mc20 = { R = Vector3.new(0.398, 0.000, 0.380), L = Vector3.new(0.398, 0.000, -0.380) },
	mursides_amg_won = { R = Vector3.new(0.388, -0.030, 0.360), L = Vector3.new(0.388, -0.030, -0.360) },
	mursides_maibah = { R = Vector3.new(0.442, -0.060, 0.360), L = Vector3.new(0.442, -0.060, -0.360) },
	nisan_gtr = { R = Vector3.new(0.419, 0.000, 0.350), L = Vector3.new(0.419, 0.000, -0.350) },
	nisan_skylain = { R = Vector3.new(0.453, -0.060, 0.310), L = Vector3.new(0.454, -0.060, -0.310) },
	pagany_huayrar = { R = Vector3.new(0.373, 0.050, 0.320), L = Vector3.new(0.373, 0.050, -0.320) },
	pagany_utopya = { R = Vector3.new(0.360, 0.070, 0.310), L = Vector3.new(0.360, 0.070, -0.310) },
	pagany_wyra = { R = Vector3.new(0.398, -0.070, 0.310), L = Vector3.new(0.398, -0.070, -0.310) },
	porshe_911 = { R = Vector3.new(0.387, 0.050, 0.350), L = Vector3.new(0.387, 0.050, -0.350) },
	rimak_nevara = { R = Vector3.new(0.400, -0.060, 0.380), L = Vector3.new(0.400, -0.060, -0.380) },
	shelbi_kobra = { R = Vector3.new(0.466, -0.090, 0.330), L = Vector3.new(0.466, -0.090, -0.330) },
	ssc_tuatarra = { R = Vector3.new(0.335, 0.000, 0.390), L = Vector3.new(0.336, 0.000, -0.390) },
	toyoda_supera = { R = Vector3.new(0.443, -0.070, 0.310), L = Vector3.new(0.443, -0.070, -0.310) },
}
