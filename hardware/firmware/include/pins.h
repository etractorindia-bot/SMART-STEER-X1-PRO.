// ESP32-S3-DevKitC-1 pin map for the X1 PRO controller board (prototype).
#pragma once

// GNSS (u-blox ZED-F9P) on UART1
constexpr int PIN_GNSS_RX = 18;   // ESP RX  <- F9P TX1
constexpr int PIN_GNSS_TX = 17;   // ESP TX  -> F9P RX1 (RTCM corrections in)
constexpr long GNSS_BAUD = 460800;

// CAN bus (SN65HVD230) to the Keya steering motor
constexpr int PIN_CAN_TX = 5;
constexpr int PIN_CAN_RX = 4;

// I2C: ADS1115 (wheel-angle sensor) + BNO085 (IMU)
constexpr int PIN_SDA = 8;
constexpr int PIN_SCL = 9;

// Safety
constexpr int PIN_ESTOP = 10;        // NC e-stop loop to GND; HIGH (pulled up) = pressed or cable cut
constexpr int PIN_MOTOR_RELAY = 11;  // HIGH = motor power relay closed
constexpr int PIN_ENGAGE_BTN = 12;   // optional cab button, to GND
constexpr int PIN_BUZZER = 13;
constexpr int PIN_STATUS_LED = 48;   // on-board RGB (simple on/off use)

// Optional brushed-DC alternative (BTS7960) instead of the Keya CAN motor
constexpr int PIN_PWM_R = 14;
constexpr int PIN_PWM_L = 15;
constexpr int PIN_PWM_EN = 16;
