"""Parametric CAD for the X1 PRO prototype (3D-printable parts).
Run: pip install manifold3d trimesh numpy && python make_parts.py  -> stl/*.stl
Print in ASA or PETG (UV and heat in the cab), 4 walls, 40 % infill."""
import pathlib
import numpy as np
import trimesh
from manifold3d import Manifold

OUT = pathlib.Path(__file__).parent / 'stl'
OUT.mkdir(exist_ok=True)
SEG = 64


def cyl(h, r, x=0, y=0, z=0):
    return Manifold.cylinder(h, r, r, SEG).translate([x, y, z])


def box(x, y, z, ox=0, oy=0, oz=0):
    return Manifold.cube([x, y, z]).translate([ox, oy, oz])


def rbox(x, y, z, r, ox=0, oy=0, oz=0):
    """Box with vertical rounded edges."""
    cs = [cyl(z, r, ox + r, oy + r, oz), cyl(z, r, ox + x - r, oy + r, oz),
          cyl(z, r, ox + r, oy + y - r, oz), cyl(z, r, ox + x - r, oy + y - r, oz)]
    return Manifold.batch_hull(cs)


def side_hole(r, x, z, y0, depth):
    """Horizontal hole through a wall parallel to the XZ plane (along Y)."""
    return Manifold.cylinder(depth, r, r, SEG).rotate([-90, 0, 0]).translate([x, y0, z])


def end_hole(r, y, z, x0, depth):
    """Horizontal hole through a wall parallel to the YZ plane (along X)."""
    return Manifold.cylinder(depth, r, r, SEG).rotate([0, 90, 0]).translate([x0, y, z])


def save(m, name):
    mesh = m.to_mesh()
    t = trimesh.Trimesh(vertices=np.asarray(mesh.vert_properties)[:, :3], faces=np.asarray(mesh.tri_verts))
    t.export(OUT / f'{name}.stl')
    ext = t.bounds[1] - t.bounds[0]
    print(f'{name:28s} {ext[0]:6.1f} x {ext[1]:6.1f} x {ext[2]:5.1f} mm  volume {t.volume / 1000:6.1f} cm3  watertight={t.is_watertight}')
    return t


# ------------------------------------------------------------ controller box
L, W, H, LID_H, R, WALL, FLOOR = 190.0, 120.0, 55.0, 16.0, 8.0, 3.0, 3.0
BOSS = [(R + 2, R + 2), (L - R - 2, R + 2), (R + 2, W - R - 2), (L - R - 2, W - R - 2)]

base = rbox(L, W, H, R) - rbox(L - 2 * WALL, W - 2 * WALL, H, R - WALL, WALL, WALL, FLOOR)
for (bx, by) in BOSS:                                   # corner screw bosses, M4 heat-set inserts
    base = base + cyl(H - FLOOR, 6, bx, by, FLOOR)
    base = base - cyl(14, 2.8, bx, by, H - 14)
pcb = [(45, 25), (145, 25), (45, 95), (145, 95)]        # carrier PCB 100 x 70 mm, M3 standoffs
for (px, py) in pcb:
    base = base + cyl(8, 3.5, px, py, FLOOR) - cyl(8, 1.3, px, py, FLOOR)
# Cable glands: 2 x M20 (power, motor) on the left end, 3 x M16 (antenna, angle sensor, e-stop) on the front
base = base - end_hole(10.25, 40, 26, -1, WALL + 2) - end_hole(10.25, 80, 26, -1, WALL + 2)
for gx in (60, 95, 130):
    base = base - side_hole(8.25, gx, 26, -1, WALL + 2)
base = base - end_hole(11.1, 60, 30, L - WALL - 1, WALL + 2)   # panel-mount waterproof USB-C, 22 mm
base = base - side_hole(6.1, 165, 30, W - WALL - 1, WALL + 2)  # buzzer / vent with Gore patch, 12 mm
# Mounting lugs at both ends
for (lx, ly) in [(-18, 20), (-18, W - 50), (L, 20), (L, W - 50)]:
    lug = box(18, 30, 6, lx, ly, 0) - cyl(6, 3.25, lx + 9, ly + 15, 0)
    base = base + lug
save(base, 'controller-box-base')

lid = rbox(L, W, LID_H, R) - rbox(L - 2 * WALL, W - 2 * WALL, LID_H - 3, R - WALL, WALL, WALL, 0)
for (bx, by) in BOSS:
    lid = lid + cyl(LID_H - 3, 6, bx, by, 0)
    lid = lid - cyl(LID_H, 2.25, bx, by, 0) - cyl(4, 4.2, bx, by, LID_H - 4)   # M4 clearance + head recess
# O-ring groove (2 mm cord) on the lid rim
groove = rbox(L - 2 * WALL + 2.4, W - 2 * WALL + 2.4, 1.6, R - WALL + 1.2, WALL - 1.2, WALL - 1.2, 0) - \
    rbox(L - 2 * WALL - 1.6, W - 2 * WALL - 1.6, 1.6, R - WALL - 0.8, WALL + 0.8, WALL + 0.8, 0)
lid = lid - groove
# E-stop hole (22.5 mm, standard push button) and engage button (16 mm) on the lid top
lid = lid - cyl(LID_H, 11.25, 150, 60, 0) - cyl(LID_H, 8.1, 112, 60, 0)
save(lid, 'controller-box-lid')

# -------------------------------------------------------- antenna roof mount
P = 140.0
ant = rbox(P, P, 6, 10) - cyl(6, 8.1, P / 2, P / 2, 0)      # 5/8"-11 antenna stud
for (mx, my) in [(25, 25), (P - 25, 25), (25, P - 25), (P - 25, P - 25)]:
    ant = ant - cyl(4.5, 16.25, mx, my, 0)                 # 32 x 4 mm neodymium pot magnets, glued
    ant = ant - cyl(6, 2.2, mx, my, 0)                     # M4 screw through the magnet pot
ant = ant - box(10, 40, 6, P / 2 - 5, P / 2 + 10, 0)       # cable exit slot
save(ant, 'antenna-roof-mount')

# ------------------------------------------------- wheel-angle sensor bracket
plate = box(90, 50, 6)
for sx in (18, 72):                                         # slots for M10 bolts / U-bolt to the axle beam
    plate = plate - Manifold.batch_hull([cyl(6, 5.5, sx, 15, 0), cyl(6, 5.5, sx, 35, 0)])
upright = box(60, 6, 55, 15, 0, 6)
upright = upright - side_hole(5.1, 45, 38, -1, 8)          # 10 mm sensor bush (M10 thread)
upright = upright - side_hole(2.2, 31, 38, -1, 8) - side_hole(2.2, 59, 38, -1, 8)  # M4 flange holes, 28 mm pitch
gus = Manifold.batch_hull([box(6, 1, 1, 15, 6, 6), box(6, 24, 1, 15, 6, 6), box(6, 1, 30, 15, 6, 6)])
gus2 = gus.translate([54, 0, 0])
was = plate + upright + gus + gus2
save(was, 'wheel-angle-sensor-bracket')

# Link arm from sensor shaft to steering knuckle (adjust length on the tractor)
arm = Manifold.batch_hull([cyl(6, 9, 0, 0, 0), cyl(6, 9, 110, 0, 0)])
arm = arm - cyl(6, 3.1, 0, 0, 0)                            # 6 mm D-shaft (file flat), clamp with M3 grub
arm = arm - Manifold.batch_hull([cyl(6, 3.2, 70, 0, 0), cyl(6, 3.2, 104, 0, 0)])  # slot for M6 ball joint
save(arm, 'wheel-angle-sensor-link-arm')

# ----------------------------------------------------------- tablet adapter
T = rbox(110, 90, 5, 8)
cx, cy = 55, 45
for (dx, dy) in [(-15, -19), (15, -19), (-15, 19), (15, 19)]:     # AMPS pattern 30 x 38 mm
    T = T - cyl(5, 2.3, cx + dx, cy + dy, 0)
for (dx, dy) in [(-37.5, -37.5), (37.5, -37.5), (-37.5, 37.5), (37.5, 37.5)]:  # VESA 75
    T = T - cyl(5, 2.3, cx + dx, cy + dy, 0)
T = T - cyl(5, 12, cx, cy, 0)                                     # weight-saving / cable pass
save(T, 'tablet-mount-adapter-amps-vesa75')
