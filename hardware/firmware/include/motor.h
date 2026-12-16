// Steering motor drivers. Command = -100..+100 % (+ = turn the wheel clockwise / steer right).
#pragma once
#include <Arduino.h>
#include "driver/twai.h"
#include "pins.h"

class SteeringMotor {
 public:
  virtual ~SteeringMotor() = default;
  virtual bool begin() = 0;
  virtual void enable(bool on) = 0;
  virtual void command(float percent) = 0;
  virtual void poll() {}
  virtual float currentA() const { return 0; }
  virtual bool fault() const { return false; }
  virtual bool alive() const { return true; }
};

// ---------------------------------------------------------------------------
// Keya KY170DD01005-08 electric steering wheel motor over CAN (250 kbit/s,
// 29-bit IDs). The frame layout below follows the CANopen-style
// "write 4 bytes" (0x23) commands used by Keya's protocol.
// >>> VERIFY every constant against the CAN manual shipped with the motor
//     during bench test step B2 before fitting to a tractor. <<<
namespace keya {
constexpr uint32_t CMD_ID = 0x06000001;        // controller -> motor
constexpr uint32_t HEARTBEAT_ID = 0x07000001;  // motor -> controller
constexpr uint8_t ENABLE[8] = {0x23, 0x0D, 0x20, 0x01, 0, 0, 0, 0};
constexpr uint8_t DISABLE[8] = {0x23, 0x0C, 0x20, 0x01, 0, 0, 0, 0};
constexpr uint8_t SPEED_HDR[4] = {0x23, 0x00, 0x20, 0x01};  // + int32 speed, -1000..1000
constexpr int SPEED_FULL_SCALE = 1000;
}  // namespace keya

class KeyaCanMotor : public SteeringMotor {
 public:
  bool begin() override {
    twai_general_config_t g = TWAI_GENERAL_CONFIG_DEFAULT((gpio_num_t)PIN_CAN_TX, (gpio_num_t)PIN_CAN_RX, TWAI_MODE_NORMAL);
    twai_timing_config_t t = TWAI_TIMING_CONFIG_250KBITS();
    twai_filter_config_t f = TWAI_FILTER_CONFIG_ACCEPT_ALL();
    if (twai_driver_install(&g, &t, &f) != ESP_OK) return false;
    return twai_start() == ESP_OK;
  }

  void enable(bool on) override {
    if (on == enabled_) return;
    send(on ? keya::ENABLE : keya::DISABLE);
    enabled_ = on;
  }

  void command(float percent) override {
    if (!enabled_) return;
    if (percent > 100) percent = 100;
    if (percent < -100) percent = -100;
    const int32_t speed = (int32_t)(percent * keya::SPEED_FULL_SCALE / 100.0f);
    uint8_t d[8];
    memcpy(d, keya::SPEED_HDR, 4);
    d[4] = (speed >> 24) & 0xFF;  // byte order: VERIFY on bench (see note above)
    d[5] = (speed >> 16) & 0xFF;
    d[6] = (speed >> 8) & 0xFF;
    d[7] = speed & 0xFF;
    send(d);
  }

  void poll() override {
    twai_message_t m;
    while (twai_receive(&m, 0) == ESP_OK) {
      if (m.extd && m.identifier == keya::HEARTBEAT_ID && m.data_length_code >= 8) {
        lastBeat_ = millis();
        // Heartbeat bytes 4-5: current in 0.1 A; bytes 6-7: error flags (VERIFY).
        current_ = ((int16_t)((m.data[4] << 8) | m.data[5])) / 10.0f;
        fault_ = ((m.data[6] << 8) | m.data[7]) != 0;
      }
    }
  }

  float currentA() const override { return current_ < 0 ? -current_ : current_; }
  bool fault() const override { return fault_; }
  bool alive() const override { return millis() - lastBeat_ < 300; }

 private:
  void send(const uint8_t* data) {
    twai_message_t m = {};
    m.extd = 1;
    m.identifier = keya::CMD_ID;
    m.data_length_code = 8;
    memcpy(m.data, data, 8);
    twai_transmit(&m, pdMS_TO_TICKS(2));
  }
  bool enabled_ = false, fault_ = false;
  float current_ = 0;
  uint32_t lastBeat_ = 0;
};

// ---------------------------------------------------------------------------
// Low-cost alternative: 12 V brushed worm-gear motor driven by a BTS7960 board.
class PwmMotor : public SteeringMotor {
 public:
  bool begin() override {
#if ESP_ARDUINO_VERSION_MAJOR >= 3
    ledcAttach(PIN_PWM_R, 20000, 10);
    ledcAttach(PIN_PWM_L, 20000, 10);
#else
    ledcSetup(0, 20000, 10);
    ledcSetup(1, 20000, 10);
    ledcAttachPin(PIN_PWM_R, 0);
    ledcAttachPin(PIN_PWM_L, 1);
#endif
    pinMode(PIN_PWM_EN, OUTPUT);
    digitalWrite(PIN_PWM_EN, LOW);
    return true;
  }
  void enable(bool on) override {
    enabled_ = on;
    digitalWrite(PIN_PWM_EN, on ? HIGH : LOW);
    if (!on) { write(0, 0); }
  }
  void command(float percent) override {
    if (!enabled_) return;
    if (percent > 100) percent = 100;
    if (percent < -100) percent = -100;
    const uint32_t duty = (uint32_t)(fabsf(percent) * 1023 / 100);
    write(percent > 0 ? duty : 0, percent < 0 ? duty : 0);
  }

 private:
  static void write(uint32_t right, uint32_t left) {
#if ESP_ARDUINO_VERSION_MAJOR >= 3
    ledcWrite(PIN_PWM_R, right);
    ledcWrite(PIN_PWM_L, left);
#else
    ledcWrite(0, right);
    ledcWrite(1, left);
#endif
  }
  bool enabled_ = false;
};
