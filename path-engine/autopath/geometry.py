import math

R = 6378137.0
MIN_WIDTH, MAX_WIDTH = 0.6, 6.0


def to_local(points, origin):
    """(lat, lon) degrees -> (x east, y north) metres, equirectangular about origin."""
    lat0, lon0 = origin
    k = math.cos(math.radians(lat0))
    return [(math.radians(lon - lon0) * R * k, math.radians(lat - lat0) * R) for lat, lon in points]


def to_latlon(points, origin):
    lat0, lon0 = origin
    k = math.cos(math.radians(lat0))
    return [(lat0 + math.degrees(y / R), lon0 + math.degrees(x / (R * k))) for x, y in points]


def polygon_area_m2(poly):
    s = 0.0
    for i, (x1, y1) in enumerate(poly):
        x2, y2 = poly[(i + 1) % len(poly)]
        s += x1 * y2 - x2 * y1
    return abs(s) / 2.0


def m2_to_acres(a):
    return a / 4046.8564224


def m2_to_hectares(a):
    return a / 10000.0


def _seg_intersect(a, b, c, d):
    def o(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    return o(a, b, c) * o(a, b, d) < 0 and o(c, d, a) * o(c, d, b) < 0


def validate_polygon(poly):
    """Raise ValueError for invalid field boundaries."""
    if len(poly) < 3:
        raise ValueError("boundary needs at least 3 points")
    if any(not all(map(math.isfinite, p)) for p in poly):
        raise ValueError("non-finite coordinate")
    if polygon_area_m2(poly) <= 0:
        raise ValueError("zero-area boundary")
    n = len(poly)
    for i in range(n):
        for j in range(i + 1, n):
            if abs(i - j) in (1, n - 1):
                continue
            if _seg_intersect(poly[i], poly[(i + 1) % n], poly[j], poly[(j + 1) % n]):
                raise ValueError("self-intersecting boundary")


def inset_rect_bounds(poly, clearance):
    xs, ys = [p[0] for p in poly], [p[1] for p in poly]
    return min(xs) + clearance, min(ys) + clearance, max(xs) - clearance, max(ys) - clearance


def scanline_intervals(poly, y):
    """x-intervals of polygon inside at height y (even-odd)."""
    xs = []
    n = len(poly)
    for i in range(n):
        (x1, y1), (x2, y2) = poly[i], poly[(i + 1) % n]
        if (y1 <= y < y2) or (y2 <= y < y1):
            xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
    xs.sort()
    return [(xs[i], xs[i + 1]) for i in range(0, len(xs) - 1, 2)]


def point_in_polygon(pt, poly):
    return any(a <= pt[0] <= b for a, b in scanline_intervals(poly, pt[1]))
