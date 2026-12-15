import json
import math
from dataclasses import dataclass, field
from .geometry import (MIN_WIDTH, MAX_WIDTH, validate_polygon, polygon_area_m2, scanline_intervals,
                       point_in_polygon, to_latlon, m2_to_acres, m2_to_hectares)


@dataclass
class PlanConfig:
    implement_width: float = 2.0
    overlap: float = 0.0            # metres overlapped between adjacent passes
    headland: float = 0.0           # clearance from boundary, metres
    min_turn_radius: float = 3.0    # measured tractor geometry required before real use
    speed_ms: float = 1.5
    heading_deg: float = 0.0        # A+ heading: pass direction, 0 = north (+y), 90 = east
    obstacles: list = field(default_factory=list)  # polygons in local metres

    def validate(self):
        if not (MIN_WIDTH <= self.implement_width <= MAX_WIDTH):
            raise ValueError("implement width must be 0.6-6 m")
        if not (0 <= self.overlap < self.implement_width):
            raise ValueError("overlap must be >=0 and < implement width")
        if self.headland < 0 or self.speed_ms <= 0 or self.min_turn_radius <= 0:
            raise ValueError("invalid headland/speed/turn radius")

    @property
    def spacing(self):
        return self.implement_width - self.overlap


def _rotate(pts, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [(x * c - y * s, x * s + y * c) for x, y in pts]


def plan_ab_passes(boundary, cfg):
    """Parallel boustrophedon passes along cfg.heading_deg inside boundary (local metres).

    Returns list of passes; each pass is a list of segments [(p0, p1)] (obstacles split passes),
    ordered in zigzag. Headland is an inset by `headland` metres (exact for convex fields).
    """
    cfg.validate()
    validate_polygon(boundary)
    for o in cfg.obstacles:
        validate_polygon(o)
    # rotate so pass direction is +y: pass direction heading h (from north, cw) -> rotate by +h
    rot = cfg.heading_deg
    poly = _rotate(boundary, rot)
    obs = [_rotate(o, rot) for o in cfg.obstacles]
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    x = min(xs) + cfg.headland + cfg.implement_width / 2
    xmax = max(xs) - cfg.headland - cfg.implement_width / 2
    passes = []
    flip = False
    # scan with horizontal-like lines is for y; passes run along y so swap axes
    swapped = [(py, px) for px, py in poly]
    swapped_obs = [[(py, px) for px, py in o] for o in obs]
    while x <= xmax + 1e-9:
        segs = []
        for a, b in scanline_intervals(swapped, x):
            a += cfg.headland
            b -= cfg.headland
            if b <= a:
                continue
            pieces = [(a, b)]
            for o in swapped_obs:
                half = cfg.implement_width / 2
                for oa, ob in scanline_intervals(o, x):
                    new = []
                    for pa, pb in pieces:
                        if ob + half <= pa or oa - half >= pb:
                            new.append((pa, pb))
                        else:
                            if oa - half > pa:
                                new.append((pa, oa - half))
                            if ob + half < pb:
                                new.append((ob + half, pb))
                    pieces = new
            segs += [(pa, pb) for pa, pb in pieces if pb - pa > 1e-6]
        if segs:
            segs = [((x, b), (x, a)) for a, b in reversed(segs)] if flip else [((x, a), (x, b)) for a, b in segs]
            back = lambda p: _rotate([p], -rot)[0]
            passes.append([(back(p0), back(p1)) for p0, p1 in segs])
            flip = not flip
        x += cfg.spacing
    return passes


def _len(p0, p1):
    return math.hypot(p1[0] - p0[0], p1[1] - p0[1])


def turn_feasible(cfg):
    """Adjacent-pass U-turn needs spacing >= 2R; otherwise a bulb/omega turn is required."""
    return cfg.spacing >= 2 * cfg.min_turn_radius


def estimate(passes, cfg, boundary):
    work = sum(_len(a, b) for p in passes for a, b in p)
    turns = 0.0
    for p, q in zip(passes, passes[1:]):
        end, start = p[-1][1], q[0][0]
        turns += max(_len(end, start), math.pi * min(cfg.spacing / 2, cfg.min_turn_radius))
    total = work + turns
    area = polygon_area_m2(boundary)
    covered = min(area, work * cfg.implement_width)
    return {
        "field_area_m2": area, "acres": m2_to_acres(area), "hectares": m2_to_hectares(area),
        "pass_count": len(passes), "work_distance_m": work, "turn_distance_m": turns,
        "travel_distance_m": total, "time_s": total / cfg.speed_ms,
        "coverage_fraction": covered / area if area else 0.0,
        "u_turn_feasible": turn_feasible(cfg),
        "real_world_suitable": False,  # never true until measured geometry + validation
    }


def export_geojson(passes, origin):
    feats = []
    for i, p in enumerate(passes):
        for a, b in p:
            ll = to_latlon([a, b], origin)
            feats.append({"type": "Feature", "properties": {"pass": i},
                          "geometry": {"type": "LineString",
                                       "coordinates": [[lon, lat] for lat, lon in ll]}})
    return {"type": "FeatureCollection", "features": feats}


def export_json(passes, cfg, boundary, origin):
    return json.dumps({"mode": "simulation-only", "origin": origin,
                       "config": {"implement_width": cfg.implement_width, "overlap": cfg.overlap,
                                  "headland": cfg.headland},
                       "estimate": estimate(passes, cfg, boundary),
                       "passes": passes}, indent=2)
