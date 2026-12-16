// Guidance maths: AB line geometry and the Stanley steering law.
// Pure C++ (no Arduino), so it is unit-tested on a PC (pio test -e native).
#pragma once
#include <cmath>

namespace guidance {

constexpr double kPi = 3.14159265358979323846;
constexpr double kEarthRadius = 6378137.0;  // WGS-84 semi-major axis, m

inline double deg2rad(double d) { return d * kPi / 180.0; }
inline double rad2deg(double r) { return r * 180.0 / kPi; }

/// Wraps an angle to (-pi, pi].
inline double wrapPi(double a) {
  while (a > kPi) a -= 2 * kPi;
  while (a <= -kPi) a += 2 * kPi;
  return a;
}

struct Vec2 { double e = 0, n = 0; };  // local East/North, metres

/// Local tangent-plane projection around an origin (good to ~10 km).
struct LocalFrame {
  double lat0 = 0, lon0 = 0, cosLat0 = 1;
  bool valid = false;
  void setOrigin(double latDeg, double lonDeg) {
    lat0 = latDeg; lon0 = lonDeg; cosLat0 = std::cos(deg2rad(latDeg)); valid = true;
  }
  Vec2 toLocal(double latDeg, double lonDeg) const {
    return {deg2rad(lonDeg - lon0) * kEarthRadius * cosLat0, deg2rad(latDeg - lat0) * kEarthRadius};
  }
};

/// Heading in radians from North, clockwise (compass), to the maths angle of the AB line frame.
/// We keep everything in compass convention: 0 = North, +pi/2 = East.
inline double bearing(const Vec2& a, const Vec2& b) { return std::atan2(b.e - a.e, b.n - a.n); }

struct LineResult {
  double xte = 0;          // signed cross-track error to the nearest parallel pass, m (+ = right of line)
  double headingError = 0; // line heading minus vehicle heading, rad (+ = line points right of vehicle)
  int passIndex = 0;       // which parallel pass (0 = AB itself, +1 = one spacing to the right…)
  bool reversed = false;   // driving B→A on this pass
};

/// Finds the nearest parallel guidance line to `p` and the errors relative to it.
/// `spacing` = pass-to-pass distance (implement width minus overlap).
inline LineResult nearestLine(const Vec2& a, const Vec2& b, double spacing, const Vec2& p, double vehHeading) {
  LineResult r;
  const double hAB = bearing(a, b);
  // Unit vector along AB and to its right (compass convention).
  const double ue = std::sin(hAB), un = std::cos(hAB);
  const double re = un, rn = -ue;  // right-hand normal
  const double dx = p.e - a.e, dn = p.n - a.n;
  const double offset = dx * re + dn * rn;  // signed distance right of AB
  r.passIndex = spacing > 0 ? static_cast<int>(std::lround(offset / spacing)) : 0;
  const double lineOffset = r.passIndex * spacing;
  double xte = offset - lineOffset;
  double lineHeading = hAB;
  // Follow the line in whichever direction the vehicle is already going.
  if (std::fabs(wrapPi(hAB - vehHeading)) > kPi / 2) {
    lineHeading = wrapPi(hAB + kPi);
    r.reversed = true;
    xte = -xte;  // "right of line" flips with direction of travel
  }
  r.xte = xte;
  r.headingError = wrapPi(lineHeading - vehHeading);
  return r;
}

struct StanleyGains {
  double k = 1.2;          // cross-track gain
  double softening = 1.0;  // m/s, keeps the law sane at low speed
  double maxSteerDeg = 35; // wheel angle limit
};

/// Stanley law: steer = heading error + atan(k * -xte / (v + soft)).
/// Positive result = steer right (clockwise). Returns degrees, clamped.
inline double stanleySteerDeg(const LineResult& l, double speedMps, const StanleyGains& g) {
  const double delta = l.headingError + std::atan2(-g.k * l.xte, speedMps + g.softening);
  double d = rad2deg(delta);
  if (d > g.maxSteerDeg) d = g.maxSteerDeg;
  if (d < -g.maxSteerDeg) d = -g.maxSteerDeg;
  return d;
}

/// Moves a GNSS antenna position to the rear-axle centre using heading and roll.
/// `ahead` = antenna distance ahead of the rear axle (m), `height` = antenna height (m).
inline Vec2 antennaToAxle(const Vec2& ant, double headingRad, double rollRad, double ahead, double height) {
  const double lateral = height * std::sin(rollRad);  // tilt to the right moves antenna right
  Vec2 p;
  p.e = ant.e - ahead * std::sin(headingRad) - lateral * std::cos(headingRad);
  p.n = ant.n - ahead * std::cos(headingRad) + lateral * std::sin(headingRad);
  return p;
}

/// Simple PID with integrator clamp, for wheel-angle tracking.
struct Pid {
  double kp = 4.0, ki = 0.5, kd = 0.05, iLimit = 20, outLimit = 100;
  double integ = 0, prevErr = 0;
  bool first = true;
  void reset() { integ = 0; prevErr = 0; first = true; }
  double step(double err, double dt) {
    if (dt <= 0) return 0;
    integ += err * dt;
    if (integ > iLimit) integ = iLimit;
    if (integ < -iLimit) integ = -iLimit;
    const double deriv = first ? 0 : (err - prevErr) / dt;
    first = false;
    prevErr = err;
    double out = kp * err + ki * integ + kd * deriv;
    if (out > outLimit) out = outLimit;
    if (out < -outLimit) out = -outLimit;
    return out;
  }
};

}  // namespace guidance
