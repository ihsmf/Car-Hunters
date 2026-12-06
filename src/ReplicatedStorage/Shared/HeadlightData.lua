-- Hand-placed headlight positions for the car reveal (UI.ShowReveal -> RevealFx.FindHeadlights).
-- car id -> { R = right lamp, L = left lamp }, each a Vector3 of FRACTIONS of the car's body box
-- (the box without wheels / mirrors / spoilers), so it survives ScaleTo and a 180 degree nose fix:
--   X = forward (0.5 = the nose face), Y = up (0 = middle, -0.5 = bottom), Z = the car's right (+) / left (-)
-- Read from front-view renders (tools/headlight_audit.luau --dump + tools/headlight_views.py). An entry wins over
-- the automatic finder; cars without one use the finder (and its guesses are listed by the audit).
return {
}
