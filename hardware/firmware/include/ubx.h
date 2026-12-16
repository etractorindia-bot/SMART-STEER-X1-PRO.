// Minimal u-blox UBX parser for NAV-PVT (ZED-F9P). Pure C++ for PC unit tests.
#pragma once
#include <cstdint>
#include <cstring>

namespace ubx {

struct Pvt {
  uint32_t iTow = 0;
  uint8_t fixType = 0;    // 3 = 3D
  bool gnssFixOk = false;
  uint8_t carrSoln = 0;   // 0 none, 1 RTK float, 2 RTK fixed
  uint8_t numSV = 0;
  double latDeg = 0, lonDeg = 0;
  double hAccM = 99;
  double speedMps = 0;    // ground speed
  double headingDeg = 0;  // heading of motion, 0 = North
};

class Parser {
 public:
  Pvt pvt;

  /// Feed one byte; returns true when a complete, valid NAV-PVT was decoded.
  bool feed(uint8_t c) {
    switch (state_) {
      case 0: if (c == 0xB5) state_ = 1; return false;
      case 1: state_ = (c == 0x62) ? 2 : 0; return false;
      case 2: cls_ = c; ckA_ = c; ckB_ = c; state_ = 3; return false;
      case 3: id_ = c; add(c); state_ = 4; return false;
      case 4: len_ = c; add(c); state_ = 5; return false;
      case 5:
        len_ |= static_cast<uint16_t>(c) << 8; add(c); pos_ = 0;
        if (len_ > sizeof(buf_)) { state_ = 0; return false; }
        state_ = len_ ? 6 : 7; return false;
      case 6: buf_[pos_++] = c; add(c); if (pos_ >= len_) state_ = 7; return false;
      case 7: state_ = (c == ckA_) ? 8 : 0; return false;
      case 8:
        state_ = 0;
        if (c != ckB_) return false;
        if (cls_ == 0x01 && id_ == 0x07 && len_ >= 92) { decodePvt(); return true; }
        return false;
    }
    state_ = 0;
    return false;
  }

 private:
  void add(uint8_t c) { ckA_ += c; ckB_ += ckA_; }
  int32_t i32(int o) const { int32_t v; std::memcpy(&v, buf_ + o, 4); return v; }
  uint32_t u32(int o) const { uint32_t v; std::memcpy(&v, buf_ + o, 4); return v; }
  void decodePvt() {
    pvt.iTow = u32(0);
    pvt.fixType = buf_[20];
    pvt.gnssFixOk = buf_[21] & 0x01;
    pvt.carrSoln = (buf_[21] >> 6) & 0x03;
    pvt.numSV = buf_[23];
    pvt.lonDeg = i32(24) * 1e-7;
    pvt.latDeg = i32(28) * 1e-7;
    pvt.hAccM = u32(40) / 1000.0;
    pvt.speedMps = i32(60) / 1000.0;
    pvt.headingDeg = i32(64) * 1e-5;
  }

  uint8_t state_ = 0, cls_ = 0, id_ = 0, ckA_ = 0, ckB_ = 0;
  uint16_t len_ = 0, pos_ = 0;
  uint8_t buf_[128] = {0};
};

}  // namespace ubx
