#include <unity.h>
#include "guidance.h"
#include "safety.h"
#include "ubx.h"

using namespace guidance;

void setUp() {}
void tearDown() {}

static void test_local_frame_metres() {
  LocalFrame f;
  f.setOrigin(19.8762, 75.3433);  // Chhatrapati Sambhajinagar area
  Vec2 p = f.toLocal(19.8762 + 0.001, 75.3433);  // ~111 m north
  TEST_ASSERT_DOUBLE_WITHIN(0.5, 111.3, p.n);
  TEST_ASSERT_DOUBLE_WITHIN(0.01, 0.0, p.e);
}

static void test_on_line_no_steer() {
  Vec2 a{0, 0}, b{0, 100};  // line pointing North
  LineResult l = nearestLine(a, b, 3.0, {0, 50}, 0.0);
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, 0.0, l.xte);
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, 0.0, stanleySteerDeg(l, 1.25, {}));
}

static void test_right_of_line_steers_left() {
  Vec2 a{0, 0}, b{0, 100};
  LineResult l = nearestLine(a, b, 3.0, {0.5, 50}, 0.0);  // 0.5 m east = right when heading north
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, 0.5, l.xte);
  TEST_ASSERT_TRUE(stanleySteerDeg(l, 1.25, {}) < 0);
}

static void test_parallel_pass_and_reverse() {
  Vec2 a{0, 0}, b{0, 100};
  // Third pass to the right (x = 9 m), driving South, 0.2 m east of that pass.
  LineResult l = nearestLine(a, b, 3.0, {9.2, 50}, kPi);
  TEST_ASSERT_EQUAL_INT(3, l.passIndex);
  TEST_ASSERT_TRUE(l.reversed);
  // Driving south, east is the vehicle's LEFT, so xte is negative → steer right.
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, -0.2, l.xte);
  TEST_ASSERT_TRUE(stanleySteerDeg(l, 1.25, {}) > 0);
}

static void test_heading_error_sign() {
  Vec2 a{0, 0}, b{0, 100};
  // Vehicle on the line but pointing 10° left (west of north): line is to the right → steer right.
  LineResult l = nearestLine(a, b, 3.0, {0, 50}, deg2rad(-10));
  TEST_ASSERT_DOUBLE_WITHIN(1e-6, deg2rad(10), l.headingError);
  TEST_ASSERT_TRUE(stanleySteerDeg(l, 1.25, {}) > 0);
}

static void test_steer_clamped() {
  LineResult l; l.xte = 50; l.headingError = 0;
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, -35.0, stanleySteerDeg(l, 0.5, {}));
}

static void test_antenna_offset() {
  // Heading north, antenna 1.5 m ahead of axle, level ground.
  Vec2 axle = antennaToAxle({0, 10}, 0.0, 0.0, 1.5, 2.8);
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, 8.5, axle.n);
  // Rolled 5° right: antenna sits right (east) of the axle, so the axle is west of it.
  Vec2 tilted = antennaToAxle({0, 10}, 0.0, deg2rad(5), 0.0, 2.8);
  TEST_ASSERT_DOUBLE_WITHIN(1e-3, -2.8 * std::sin(deg2rad(5)), tilted.e);
}

static safety::Inputs okInputs() {
  safety::Inputs in;
  in.engageRequested = true; in.eStopOk = true; in.rtkFixed = true; in.speedKmh = 5;
  in.msSinceTablet = 50; in.wasValid = true; in.motorCurrentA = 2; in.xteM = 0.1;
  return in;
}

static void test_safety_engages_when_all_ok() {
  safety::Supervisor s;
  TEST_ASSERT_EQUAL(safety::Reason::None, s.update(okInputs(), 20));
  TEST_ASSERT_TRUE(s.engaged());
}

static void test_safety_estop_latches_until_rerequested() {
  safety::Supervisor s;
  auto in = okInputs();
  s.update(in, 20);
  in.eStopOk = false;
  TEST_ASSERT_EQUAL(safety::Reason::EStop, s.update(in, 20));
  in.eStopOk = true;  // released, but operator has not asked again
  TEST_ASSERT_EQUAL(safety::Reason::EStop, s.update(in, 20));
  in.engageRequested = false;
  s.update(in, 20);
  in.engageRequested = true;
  TEST_ASSERT_EQUAL(safety::Reason::None, s.update(in, 20));
}

static void test_safety_override_needs_sustained_current() {
  safety::Supervisor s;
  auto in = okInputs();
  in.motorCurrentA = 12;
  TEST_ASSERT_EQUAL(safety::Reason::None, s.update(in, 100));    // 100 ms: still allowed
  TEST_ASSERT_EQUAL(safety::Reason::Override, s.update(in, 100)); // 200 ms: driver override
}

static void test_safety_slow_pauses_without_latch() {
  safety::Supervisor s;
  auto in = okInputs();
  in.speedKmh = 0.3;
  TEST_ASSERT_EQUAL(safety::Reason::SpeedLow, s.update(in, 20));
  in.speedKmh = 4;
  TEST_ASSERT_EQUAL(safety::Reason::None, s.update(in, 20));
}

static void test_safety_rtk_grace() {
  safety::Supervisor s;
  auto in = okInputs();
  in.rtkFixed = false; in.msSinceRtk = 400;
  TEST_ASSERT_EQUAL(safety::Reason::None, s.update(in, 20));
  in.msSinceRtk = 1500;
  TEST_ASSERT_EQUAL(safety::Reason::NoRtk, s.update(in, 20));
}

static void test_ubx_nav_pvt_parse() {
  // Build a NAV-PVT frame: fixType 3, carrSoln fixed, 20 sats, 19.8762 N 75.3433 E, 1.25 m/s, heading 90°.
  uint8_t pl[92] = {0};
  auto put32 = [&](int off, int32_t v) { for (int i = 0; i < 4; i++) pl[off + i] = (v >> (8 * i)) & 0xFF; };
  pl[20] = 3; pl[21] = 0x01 | (2 << 6); pl[23] = 20;
  put32(24, 753433000); put32(28, 198762000); put32(40, 14); put32(60, 1250); put32(64, 9000000);
  ubx::Parser p;
  uint8_t frame[100] = {0xB5, 0x62, 0x01, 0x07, 92, 0};
  for (int i = 0; i < 92; i++) frame[6 + i] = pl[i];
  uint8_t a = 0, b = 0;
  for (int i = 2; i < 98; i++) { a += frame[i]; b += a; }
  frame[98] = a; frame[99] = b;
  bool got = false;
  for (int i = 0; i < 100; i++) got |= p.feed(frame[i]);
  TEST_ASSERT_TRUE(got);
  TEST_ASSERT_EQUAL_INT(2, p.pvt.carrSoln);
  TEST_ASSERT_EQUAL_INT(20, p.pvt.numSV);
  TEST_ASSERT_DOUBLE_WITHIN(1e-7, 19.8762, p.pvt.latDeg);
  TEST_ASSERT_DOUBLE_WITHIN(1e-7, 75.3433, p.pvt.lonDeg);
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, 1.25, p.pvt.speedMps);
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, 90.0, p.pvt.headingDeg);
  TEST_ASSERT_DOUBLE_WITHIN(1e-9, 0.014, p.pvt.hAccM);
}

static void test_ubx_rejects_bad_checksum() {
  ubx::Parser p;
  uint8_t frame[100] = {0xB5, 0x62, 0x01, 0x07, 92, 0};
  frame[98] = 0x12; frame[99] = 0x34;
  bool got = false;
  for (int i = 0; i < 100; i++) got |= p.feed(frame[i]);
  TEST_ASSERT_FALSE(got);
}

int main(int, char**) {
  UNITY_BEGIN();
  RUN_TEST(test_local_frame_metres);
  RUN_TEST(test_on_line_no_steer);
  RUN_TEST(test_right_of_line_steers_left);
  RUN_TEST(test_parallel_pass_and_reverse);
  RUN_TEST(test_heading_error_sign);
  RUN_TEST(test_steer_clamped);
  RUN_TEST(test_antenna_offset);
  RUN_TEST(test_safety_engages_when_all_ok);
  RUN_TEST(test_safety_estop_latches_until_rerequested);
  RUN_TEST(test_safety_override_needs_sustained_current);
  RUN_TEST(test_safety_slow_pauses_without_latch);
  RUN_TEST(test_safety_rtk_grace);
  RUN_TEST(test_ubx_nav_pvt_parse);
  RUN_TEST(test_ubx_rejects_bad_checksum);
  return UNITY_END();
}
