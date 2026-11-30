"""Meshes of the "Void Strike" shot (studio/src/Throw.luau):
  ShotOctant - one eighth of the cue ball shell (diameter 1, origin = ball centre, the +X+Y+Z octant). Eight copies,
               rotated, fly in and assemble the ball. Slots: Shell (white; gold for the Golden Ball), Glow (the cut
               faces: they shine while the ball is assembling).
  ShotVoid   - an inside-out black dome (diameter 1, faces point inward, slot Glow = black neon) the shooter stands in
               while the screen is "switched off"."""
import bpy, bmesh
from build_models import sphere
from themes import mats
from reveal_props import cut


def octant():
    M = mats(Shell=(250, 248, 240), Glow=(255, 230, 150))
    sphere(1.0, (0, 0, 0), M["Shell"], 32, 16)
    for n in ((1, 0, 0), (0, 1, 0), (0, 0, 1)):
        cut((0, 0, 0), n, M["Glow"])


def void():
    M = mats(Glow=(0, 0, 0))
    o = sphere(1.0, (0, 0, 0), M["Glow"], 40, 20)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(o.data)
    bm.free()


def kit():
    return [("ShotOctant", octant), ("ShotVoid", void)]
