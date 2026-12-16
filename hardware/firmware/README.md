# X1 PRO steering controller firmware (prototype v0.1)

ESP32-S3 firmware that reads RTK positions from a u-blox ZED-F9P, follows the
tablet's AB line with a Stanley steering law, and drives the steering motor
(Keya CAN motor, or a brushed motor through a BTS7960) with layered safety
interlocks.

| Folder | What |
|---|---|
| `include/guidance.h` | AB-line geometry, Stanley law, antenna offset, PID (unit-tested) |
| `include/safety.h` | engage/disengage rules with latching (unit-tested) |
| `include/ubx.h` | NAV-PVT parser (unit-tested) |
| `include/motor.h` | Keya CAN motor + BTS7960 PWM driver |
| `include/ntrip.h` | NTRIP client for RTK corrections over Wi-Fi |
| `src/main.cpp` | 50 Hz control loop, tablet JSON protocol, settings |

Build: `pio run -e controller` · Tests on a PC: `pio test -e native`
(GitHub Actions runs both on every change: workflow **Firmware**).

**Prototype only.** Test in an open field at walking speed with an operator
seated and the e-stop in reach. Verify the Keya CAN constants in
`include/motor.h` against the motor's manual on the bench first.

## Tablet protocol (USB serial, 115200, one JSON object per line)

Tablet → controller: `{"cmd":"hello"}`, `{"cmd":"ab","a":[lat,lon],"b":[lat,lon],"spacing":2.28}`,
`{"cmd":"engage","on":true}`, `{"cmd":"hb"}` (every ≤ 200 ms), `{"cmd":"was_zero"}`,
`{"cmd":"cfg","antAhead":1.2,"antHeight":2.6,"wasCpd":120,"k":1.2}`,
`{"cmd":"wifi","ssid":"…","pass":"…"}`, `{"cmd":"ntrip","host":"…","port":2101,"mount":"…","user":"…","pass":"…"}`

Controller → tablet (10 Hz): `{"t":"st","fix":2,"sv":24,"hacc":0.014,"lat":…,"lon":…,"spd":4.5,"hdg":91.2,
"roll":1.1,"xte":0.03,"pass":7,"was":-2.4,"tgt":-2.1,"eng":true,"why":"","ntrip":true,"amp":3.2}`
