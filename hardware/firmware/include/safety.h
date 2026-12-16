// Engage/disengage rules. Pure C++ so every rule is unit-tested on a PC.
#pragma once
#include <cstdint>

namespace safety {

enum class Reason : uint8_t {
  None = 0, NotRequested, EStop, NoRtk, SpeedLow, SpeedHigh, TabletLost, WasFault,
  Override, XteTooLarge, MotorFault,
};

inline const char* reasonText(Reason r) {
  switch (r) {
    case Reason::None: return "";
    case Reason::NotRequested: return "off";
    case Reason::EStop: return "e-stop pressed";
    case Reason::NoRtk: return "no RTK fix";
    case Reason::SpeedLow: return "speed below minimum";
    case Reason::SpeedHigh: return "speed above maximum";
    case Reason::TabletLost: return "tablet link lost";
    case Reason::WasFault: return "wheel angle sensor fault";
    case Reason::Override: return "driver turned the wheel";
    case Reason::XteTooLarge: return "too far from line";
    case Reason::MotorFault: return "motor fault";
  }
  return "?";
}

struct Limits {
  double minSpeedKmh = 0.8, maxSpeedKmh = 15.0;
  double maxXteM = 2.0;              // larger error = not on the line, refuse/stop
  uint32_t tabletTimeoutMs = 500;
  uint32_t rtkLossGraceMs = 1000;    // ride through a short loss of fix
  double overrideCurrentA = 8.0;     // motor current that means the driver is fighting it
  uint32_t overrideHoldMs = 150;
};

struct Inputs {
  bool engageRequested = false;
  bool eStopOk = false;              // NC loop closed = OK
  bool rtkFixed = false;             // carrier solution fixed (or float if allowed)
  uint32_t msSinceRtk = 0;
  double speedKmh = 0;
  uint32_t msSinceTablet = 0;
  bool wasValid = false;
  double motorCurrentA = 0;
  bool motorFault = false;
  double xteM = 0;
};

/// Latched decision: once disengaged for a fault, the operator must request again.
class Supervisor {
 public:
  explicit Supervisor(Limits l = {}) : lim_(l) {}

  /// Call every control cycle. Returns the reason steering is NOT allowed (None = allowed).
  Reason update(const Inputs& in, uint32_t dtMs) {
    if (!in.eStopOk) return trip(Reason::EStop);
    if (in.motorFault) return trip(Reason::MotorFault);
    if (!in.wasValid) return trip(Reason::WasFault);
    if (in.msSinceTablet > lim_.tabletTimeoutMs) return trip(Reason::TabletLost);
    if (!in.engageRequested) { latched_ = false; engaged_ = false; overMs_ = 0; return Reason::NotRequested; }
    if (latched_) return last_;
    if (!in.rtkFixed && in.msSinceRtk > lim_.rtkLossGraceMs) return trip(Reason::NoRtk);
    if (in.speedKmh < lim_.minSpeedKmh) { engaged_ = false; return Reason::SpeedLow; }  // pauses, no latch
    if (in.speedKmh > lim_.maxSpeedKmh) return trip(Reason::SpeedHigh);
    if (in.xteM > lim_.maxXteM || in.xteM < -lim_.maxXteM) return trip(Reason::XteTooLarge);
    overMs_ = (in.motorCurrentA > lim_.overrideCurrentA) ? overMs_ + dtMs : 0;
    if (overMs_ >= lim_.overrideHoldMs) return trip(Reason::Override);
    engaged_ = true;
    last_ = Reason::None;
    return Reason::None;
  }

  bool engaged() const { return engaged_; }
  bool latched() const { return latched_; }

 private:
  Reason trip(Reason r) {
    engaged_ = false;
    latched_ = true;
    last_ = r;
    return r;
  }
  Limits lim_;
  bool engaged_ = false, latched_ = false;
  uint32_t overMs_ = 0;
  Reason last_ = Reason::NotRequested;
};

}  // namespace safety
