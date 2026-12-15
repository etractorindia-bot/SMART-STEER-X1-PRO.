import json, math, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import pytest
from autopath import *
from autopath.geometry import point_in_polygon

RECT = [(0, 0), (100, 0), (100, 50), (0, 50)]
L = [(0, 0), (100, 0), (100, 40), (50, 40), (50, 100), (0, 100)]


def test_area_units():
    a = polygon_area_m2(RECT)
    assert a == 5000
    assert m2_to_hectares(a) == 0.5
    assert m2_to_acres(10000) == pytest.approx(2.4711, abs=1e-3)


def test_latlon_roundtrip_and_scale():
    o = (18.5, 73.8)
    pts = [(18.5, 73.8), (18.501, 73.8), (18.5, 73.801)]
    loc = to_local(pts, o)
    assert loc[1][1] == pytest.approx(111.3, abs=0.5)
    back = to_latlon(loc, o)
    assert back[2][1] == pytest.approx(73.801, abs=1e-9)


@pytest.mark.parametrize("poly", [[(0, 0), (1, 1)], [(0, 0), (1, 1), (2, 2)],
                                  [(0, 0), (10, 10), (10, 0), (0, 10)],
                                  [(0, 0), (float("nan"), 1), (1, 0)]])
def test_invalid_boundaries(poly):
    with pytest.raises(ValueError):
        plan_ab_passes(poly, PlanConfig())


@pytest.mark.parametrize("w", [0.5, 6.1, 0, -1])
def test_invalid_width(w):
    with pytest.raises(ValueError):
        plan_ab_passes(RECT, PlanConfig(implement_width=w))


def test_invalid_overlap():
    with pytest.raises(ValueError):
        plan_ab_passes(RECT, PlanConfig(implement_width=2, overlap=2))


def test_pass_count_and_zigzag():
    cfg = PlanConfig(implement_width=5)
    p = plan_ab_passes(RECT, cfg)
    assert len(p) == 20
    assert p[0][0][0][1] < p[0][0][1][1] and p[1][0][0][1] > p[1][0][1][1]


def test_overlap_increases_passes():
    n0 = len(plan_ab_passes(RECT, PlanConfig(implement_width=4)))
    n1 = len(plan_ab_passes(RECT, PlanConfig(implement_width=4, overlap=1)))
    assert n1 > n0


def test_headland_shrinks_work():
    a = estimate(plan_ab_passes(RECT, PlanConfig(implement_width=2)), PlanConfig(implement_width=2), RECT)
    c = PlanConfig(implement_width=2, headland=5)
    b = estimate(plan_ab_passes(RECT, c), c, RECT)
    assert b["work_distance_m"] < a["work_distance_m"]


def test_irregular_L_shape_inside():
    cfg = PlanConfig(implement_width=3)
    for p in plan_ab_passes(L, cfg):
        for a, b in p:
            assert point_in_polygon(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + 1e-6), L)


def test_obstacle_splits_passes():
    ob = [(40, 20), (60, 20), (60, 30), (40, 30)]
    cfg = PlanConfig(implement_width=5, obstacles=[ob])
    p = plan_ab_passes(RECT, cfg)
    assert any(len(x) == 2 for x in p)
    for x in p:
        for a, b in x:
            for t in (0.25, 0.5, 0.75):
                assert not (40 < a[0] + 0 < 60 and 20 < a[1] + t * (b[1] - a[1]) < 30)


def test_heading_rotation_stays_in_field():
    cfg = PlanConfig(implement_width=4, heading_deg=90)
    p = plan_ab_passes(RECT, cfg)
    assert p and abs(p[0][0][0][1] - p[0][0][1][1]) < 1e-6  # east-west passes


def test_estimates_and_turn_feasibility():
    cfg = PlanConfig(implement_width=2, min_turn_radius=3)
    e = estimate(plan_ab_passes(RECT, cfg), cfg, RECT)
    assert e["coverage_fraction"] == pytest.approx(1.0, abs=0.05)
    assert e["time_s"] == pytest.approx(e["travel_distance_m"] / 1.5)
    assert e["u_turn_feasible"] is False
    assert e["real_world_suitable"] is False


def test_exports():
    cfg = PlanConfig(implement_width=5)
    p = plan_ab_passes(RECT, cfg)
    g = export_geojson(p, (18.5, 73.8))
    assert g["type"] == "FeatureCollection" and len(g["features"]) == 20
    assert json.loads(export_json(p, cfg, RECT, (18.5, 73.8)))["mode"] == "simulation-only"


def _sim():
    cfg = PlanConfig(implement_width=5)
    return TractorSimulator(plan_ab_passes(RECT, cfg), speed=10)


def test_sim_transitions():
    s = _sim()
    with pytest.raises(ValueError):
        s.pause()
    s.start(); s.pause(); s.resume()
    with pytest.raises(ValueError):
        s.start()
    s.fault(); s.reset()
    assert s.state is SimState.IDLE


def test_sim_completes_and_labels_simulated():
    s = _sim(); s.start()
    t = 0.0
    while s.state is SimState.RUNNING:
        t += 0.5; s.step(0.5, t)
    assert s.state is SimState.COMPLETE and s.progress() == pytest.approx(1.0)
    assert s.source == "SIMULATED"


def test_telemetry_timeout():
    s = _sim()
    assert s.telemetry_status(0) == "UNAVAILABLE"
    s.start(); s.step(0.1, 1.0)
    assert s.telemetry_status(1.5) == "SIMULATED"
    assert s.telemetry_status(3.0) == "STALE"


def _gga(body):
    x = 0
    for c in body:
        x ^= ord(c)
    return f"${body}*{x:02X}"


def test_nmea_parse_and_checksum():
    g = _gga("GPGGA,123519,1830.000,N,07348.000,E,4,12,0.8,550.0,M,0,M,,")
    r = parse_gga(g)
    assert r["fix"] == "RTK_FIX" and r["lat"] == pytest.approx(18.5) and r["lon"] == pytest.approx(73.8)
    with pytest.raises(ValueError):
        parse_gga(g[:-2] + "00")


def test_gnss_signal_loss():
    m = GnssMonitor(timeout_s=1)
    assert m.signal_lost(0)
    m.update(0, parse_gga(_gga("GPGGA,1,1830.000,N,07348.000,E,5,10,1.0,5,M,0,M,,")))
    assert m.status(0.5) == "LIVE" and not m.signal_lost(0.5)
    assert m.status(2) == "STALE" and m.signal_lost(2)
    m.update(3, parse_gga(_gga("GPGGA,1,,,,,0,00,,,M,0,M,,")))
    assert m.status(3.1) == "NO_FIX"


def test_safety_lockout():
    s = SafetyController()
    assert s.can_actuate() is False
    assert s.request_engage(operator_present=True, rtk_fix=True) is False
    s.fault("estop")
    assert s.state is SafetyState.FAULT and s.can_actuate() is False
