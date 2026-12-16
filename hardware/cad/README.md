# X1 PRO prototype — mechanical parts

`make_parts.py` is the parametric source (Python + manifold3d); it writes the
STL files in `stl/`. Change a dimension at the top of a section and run it again.

| Part | Size (mm) | Notes |
|---|---|---|
| controller-box-base | 226 × 120 × 55 | 3 mm walls, M4 heat-set inserts in corner bosses, M3 standoffs for a 100 × 70 carrier PCB, 2× M20 + 3× M16 cable glands, 22 mm waterproof USB-C, 12 mm vent (fit a Gore patch), 4 mounting lugs |
| controller-box-lid | 190 × 120 × 16 | 2 mm O-ring cord groove, 22 mm e-stop hole, 16 mm engage button hole |
| antenna-roof-mount | 140 × 140 × 6 | 5/8"-11 antenna stud, 4× 32 mm pot magnets (M4), cable slot |
| wheel-angle-sensor-bracket | 90 × 50 × 61 | slots for M10 bolts or a U-bolt on the axle beam; 10 mm bush + 2× M4 at 28 mm pitch |
| wheel-angle-sensor-link-arm | 128 × 18 × 6 | 6 mm D-shaft clamp; slot for an M6 ball joint to the knuckle |
| tablet-mount-adapter-amps-vesa75 | 110 × 90 × 5 | AMPS 30 × 38 and VESA 75 holes for standard arm mounts |

Print in **ASA** (best in sun and heat) or PETG, 4 walls, 40 % gyroid infill,
0.2 mm layers. The sensor bracket and link arm see vibration and stones: for
field use, make them from 5 mm mild steel using the same drawings.
