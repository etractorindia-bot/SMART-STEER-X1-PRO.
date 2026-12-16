// RT Smart Steer X1 PRO — steering controller firmware v0.1 (PROTOTYPE).
//
// Not approved for use on public roads or near people. Test only in an open
// field, at walking speed, with an operator in the seat who can take the wheel
// and reach the e-stop. See the design pack, sections Safety and Test plan.

#include <Arduino.h>
#include <Wire.h>
#include <WiFi.h>
#include <Preferences.h>
#include <ArduinoJson.h>
#include <Adafruit_ADS1X15.h>
#include <SparkFun_BNO08x_Arduino_Library.h>
#include <esp_task_wdt.h>

#include "pins.h"
#include "guidance.h"
#include "safety.h"
#include "ubx.h"
#include "motor.h"
#include "ntrip.h"

using namespace guidance;

static constexpr const char* kFirmware = "0.1.0";
static constexpr uint32_t kControlPeriodMs = 20;   // 50 Hz control loop
static constexpr uint32_t kStatusPeriodMs = 100;   // 10 Hz status to tablet

// ----------------------------------------------------------------- settings
struct Settings {
  // Vehicle geometry
  float antennaAhead = 1.2f;    // m, antenna ahead of rear axle
  float antennaHeight = 2.6f;   // m, antenna above ground
  float wheelbase = 2.1f;       // m (used for logs / future pure-pursuit)
  // Wheel angle sensor (ADS1115 counts)
  float wasZero = 13200;        // counts with wheels straight
  float wasCountsPerDeg = 120;  // counts per degree, signed (+ = right)
  float wasMinCounts = 800, wasMaxCounts = 25600;  // outside = sensor/cable fault
  // Control
  float stanleyK = 1.2f, softening = 1.0f, maxSteerDeg = 30;
  float kp = 4.0f, ki = 0.5f, kd = 0.05f;
  bool allowFloat = false;      // engage on RTK float (less accurate)
  bool useKeya = true;          // false = BTS7960 brushed motor
  // Connectivity
  String wifiSsid, wifiPass, ntripHost, ntripMount, ntripUser, ntripPass;
  uint16_t ntripPort = 2101;
};

static Settings cfg;
static Preferences prefs;

static void loadSettings() {
  prefs.begin("x1pro", true);
  cfg.antennaAhead = prefs.getFloat("antAhead", cfg.antennaAhead);
  cfg.antennaHeight = prefs.getFloat("antHeight", cfg.antennaHeight);
  cfg.wheelbase = prefs.getFloat("wheelbase", cfg.wheelbase);
  cfg.wasZero = prefs.getFloat("wasZero", cfg.wasZero);
  cfg.wasCountsPerDeg = prefs.getFloat("wasCpd", cfg.wasCountsPerDeg);
  cfg.stanleyK = prefs.getFloat("k", cfg.stanleyK);
  cfg.softening = prefs.getFloat("soft", cfg.softening);
  cfg.maxSteerDeg = prefs.getFloat("maxSteer", cfg.maxSteerDeg);
  cfg.kp = prefs.getFloat("kp", cfg.kp);
  cfg.ki = prefs.getFloat("ki", cfg.ki);
  cfg.kd = prefs.getFloat("kd", cfg.kd);
  cfg.allowFloat = prefs.getBool("float", cfg.allowFloat);
  cfg.useKeya = prefs.getBool("keya", cfg.useKeya);
  cfg.wifiSsid = prefs.getString("ssid", "");
  cfg.wifiPass = prefs.getString("wpass", "");
  cfg.ntripHost = prefs.getString("nHost", "");
  cfg.ntripPort = prefs.getUShort("nPort", 2101);
  cfg.ntripMount = prefs.getString("nMount", "");
  cfg.ntripUser = prefs.getString("nUser", "");
  cfg.ntripPass = prefs.getString("nPass", "");
  prefs.end();
}

// ------------------------------------------------------------------ devices
static ubx::Parser gnssParser;
static Adafruit_ADS1115 ads;
static BNO08x imu;
static bool adsOk = false, imuOk = false;
static KeyaCanMotor keyaMotor;
static PwmMotor pwmMotor;
static SteeringMotor* motor = &keyaMotor;
static NtripClient ntrip;
static safety::Supervisor supervisor;
static Pid wheelPid;

// -------------------------------------------------------------------- state
static LocalFrame frame;
static Vec2 lineA, lineB;
static bool haveLine = false;
static double spacing = 0;
static bool engageRequested = false;
static uint32_t lastTabletMs = 0, lastRtkMs = 0, lastPvtMs = 0;
static double rollRad = 0;
static double wasDeg = 0;
static bool wasValid = false;
static double targetDeg = 0;
static LineResult line;
static safety::Reason why = safety::Reason::NotRequested;
static String ggaSentence;

// ------------------------------------------------------------------ helpers
static void sendJson(JsonDocument& doc) {
  serializeJson(doc, Serial);
  Serial.print('\n');
}

static void reply(const char* cmd, bool ok, const char* msg = "") {
  JsonDocument d;
  d["t"] = "ack";
  d["cmd"] = cmd;
  d["ok"] = ok;
  if (msg[0]) d["msg"] = msg;
  sendJson(d);
}

static String nmeaChecksum(const String& body) {
  uint8_t c = 0;
  for (size_t i = 0; i < body.length(); i++) c ^= (uint8_t)body[i];
  char hex[3];
  snprintf(hex, sizeof hex, "%02X", c);
  return String(hex);
}

/// Minimal GGA for NTRIP network (VRS) casters, built from NAV-PVT.
static String makeGga(const ubx::Pvt& p) {
  const double alat = fabs(p.latDeg), alon = fabs(p.lonDeg);
  const int latD = (int)alat, lonD = (int)alon;
  const double latM = (alat - latD) * 60, lonM = (alon - lonD) * 60;
  const uint32_t s = (p.iTow / 1000) % 86400;
  const int q = p.carrSoln == 2 ? 4 : p.carrSoln == 1 ? 5 : (p.fixType >= 2 ? 1 : 0);
  char b[100];
  snprintf(b, sizeof b, "GPGGA,%02lu%02lu%02lu.00,%02d%08.5f,%c,%03d%08.5f,%c,%d,%02d,1.0,0.0,M,0.0,M,,",
           (unsigned long)(s / 3600), (unsigned long)((s / 60) % 60), (unsigned long)(s % 60),
           latD, latM, p.latDeg >= 0 ? 'N' : 'S', lonD, lonM, p.lonDeg >= 0 ? 'E' : 'W', q, p.numSV);
  String body(b);
  return "$" + body + "*" + nmeaChecksum(body);
}

static void readWheelAngle() {
  if (!adsOk) { wasValid = false; return; }
  const int16_t raw = ads.readADC_SingleEnded(0);
  wasValid = raw > cfg.wasMinCounts && raw < cfg.wasMaxCounts;
  wasDeg = (raw - cfg.wasZero) / cfg.wasCountsPerDeg;
}

static void readImu() {
  if (!imuOk) return;
  if (imu.getSensorEvent() && imu.getSensorEventID() == SENSOR_REPORTID_GAME_ROTATION_VECTOR) {
    rollRad = imu.getRoll();
  }
}

static void applyWifi() {
  if (cfg.wifiSsid.length()) {
    WiFi.mode(WIFI_STA);
    WiFi.begin(cfg.wifiSsid.c_str(), cfg.wifiPass.c_str());
  }
  ntrip.host = cfg.ntripHost;
  ntrip.port = cfg.ntripPort;
  ntrip.mount = cfg.ntripMount;
  ntrip.user = cfg.ntripUser;
  ntrip.pass = cfg.ntripPass;
}

// ------------------------------------------------------- tablet commands
static void handleCommand(const String& lineText) {
  JsonDocument doc;
  if (deserializeJson(doc, lineText)) { reply("?", false, "bad json"); return; }
  lastTabletMs = millis();
  const char* cmd = doc["cmd"] | "";

  if (!strcmp(cmd, "hb")) return;  // heartbeat only

  if (!strcmp(cmd, "hello")) {
    JsonDocument d;
    d["t"] = "hello";
    d["fw"] = kFirmware;
    d["motor"] = cfg.useKeya ? "keya-can" : "pwm";
    d["imu"] = imuOk;
    d["was"] = adsOk;
    sendJson(d);
    return;
  }
  if (!strcmp(cmd, "ab")) {
    // {"cmd":"ab","a":[lat,lon],"b":[lat,lon],"spacing":2.28}
    const double aLat = doc["a"][0], aLon = doc["a"][1], bLat = doc["b"][0], bLon = doc["b"][1];
    spacing = doc["spacing"] | 0.0;
    if (spacing <= 0.1 || (aLat == bLat && aLon == bLon)) { reply(cmd, false, "invalid line"); return; }
    frame.setOrigin(aLat, aLon);
    lineA = frame.toLocal(aLat, aLon);
    lineB = frame.toLocal(bLat, bLon);
    haveLine = true;
    reply(cmd, true);
    return;
  }
  if (!strcmp(cmd, "engage")) {
    engageRequested = doc["on"] | false;
    if (engageRequested && !haveLine) { engageRequested = false; reply(cmd, false, "no AB line"); return; }
    reply(cmd, true);
    return;
  }
  if (!strcmp(cmd, "was_zero")) {
    if (!adsOk) { reply(cmd, false, "no sensor"); return; }
    cfg.wasZero = ads.readADC_SingleEnded(0);
    prefs.begin("x1pro", false); prefs.putFloat("wasZero", cfg.wasZero); prefs.end();
    reply(cmd, true);
    return;
  }
  if (!strcmp(cmd, "cfg")) {
    // Any subset of: antAhead, antHeight, wheelbase, wasCpd, k, soft, maxSteer, kp, ki, kd, float, keya
    prefs.begin("x1pro", false);
    for (JsonPair kv : doc.as<JsonObject>()) {
      const char* k = kv.key().c_str();
      if (!strcmp(k, "cmd")) continue;
      if (!strcmp(k, "float") || !strcmp(k, "keya")) prefs.putBool(k, kv.value().as<bool>());
      else prefs.putFloat(k, kv.value().as<float>());
    }
    prefs.end();
    loadSettings();
    wheelPid.kp = cfg.kp; wheelPid.ki = cfg.ki; wheelPid.kd = cfg.kd;
    reply(cmd, true, "saved; motor type applies after restart");
    return;
  }
  if (!strcmp(cmd, "wifi") || !strcmp(cmd, "ntrip")) {
    prefs.begin("x1pro", false);
    if (!strcmp(cmd, "wifi")) {
      prefs.putString("ssid", doc["ssid"] | "");
      prefs.putString("wpass", doc["pass"] | "");
    } else {
      prefs.putString("nHost", doc["host"] | "");
      prefs.putUShort("nPort", doc["port"] | 2101);
      prefs.putString("nMount", doc["mount"] | "");
      prefs.putString("nUser", doc["user"] | "");
      prefs.putString("nPass", doc["pass"] | "");
    }
    prefs.end();
    loadSettings();
    applyWifi();
    reply(cmd, true);
    return;
  }
  reply(cmd, false, "unknown command");
}

static void readTablet() {
  static String buf;
  while (Serial.available()) {
    const char c = Serial.read();
    if (c == '\n') { if (buf.length()) handleCommand(buf); buf = ""; }
    else if (c != '\r' && buf.length() < 512) buf += c;
  }
}

// --------------------------------------------------------------- control
static void controlStep(uint32_t dtMs) {
  readWheelAngle();
  readImu();
  motor->poll();

  const ubx::Pvt& p = gnssParser.pvt;
  const bool rtk = p.gnssFixOk && (p.carrSoln == 2 || (cfg.allowFloat && p.carrSoln == 1));
  if (rtk) lastRtkMs = millis();
  const double speedKmh = p.speedMps * 3.6;

  if (haveLine && millis() - lastPvtMs < 500) {
    const double hdg = deg2rad(p.headingDeg);
    const Vec2 ant = frame.toLocal(p.latDeg, p.lonDeg);
    const Vec2 axle = antennaToAxle(ant, hdg, rollRad, cfg.antennaAhead, cfg.antennaHeight);
    line = nearestLine(lineA, lineB, spacing, axle, hdg);
    StanleyGains g;
    g.k = cfg.stanleyK; g.softening = cfg.softening; g.maxSteerDeg = cfg.maxSteerDeg;
    targetDeg = stanleySteerDeg(line, p.speedMps, g);
  }

  safety::Inputs in;
  in.engageRequested = engageRequested && haveLine;
  in.eStopOk = digitalRead(PIN_ESTOP) == LOW;  // NC loop pulls to GND when intact
  in.rtkFixed = rtk;
  in.msSinceRtk = millis() - lastRtkMs;
  in.speedKmh = speedKmh;
  in.msSinceTablet = millis() - lastTabletMs;
  in.wasValid = wasValid;
  in.motorCurrentA = motor->currentA();
  in.motorFault = motor->fault() || (cfg.useKeya && engageRequested && !motor->alive());
  in.xteM = line.xte;
  why = supervisor.update(in, dtMs);

  const bool steer = why == safety::Reason::None;
  digitalWrite(PIN_MOTOR_RELAY, (in.eStopOk && engageRequested) ? HIGH : LOW);
  if (steer) {
    motor->enable(true);
    motor->command((float)wheelPid.step(targetDeg - wasDeg, dtMs / 1000.0));
  } else {
    wheelPid.reset();
    motor->command(0);
    motor->enable(false);
  }
  digitalWrite(PIN_STATUS_LED, steer ? HIGH : LOW);
  // Short beep when steering drops out for a fault while it was requested.
  static bool wasSteering = false;
  digitalWrite(PIN_BUZZER, (wasSteering && !steer && supervisor.latched()) ? HIGH : LOW);
  wasSteering = steer;
}

static void sendStatus() {
  const ubx::Pvt& p = gnssParser.pvt;
  JsonDocument d;
  d["t"] = "st";
  d["fix"] = p.carrSoln;           // 0 none, 1 float, 2 fixed
  d["sv"] = p.numSV;
  d["hacc"] = p.hAccM;
  d["lat"] = serialized(String(p.latDeg, 8));
  d["lon"] = serialized(String(p.lonDeg, 8));
  d["spd"] = p.speedMps * 3.6;
  d["hdg"] = p.headingDeg;
  d["roll"] = rad2deg(rollRad);
  d["xte"] = line.xte;
  d["pass"] = line.passIndex;
  d["was"] = wasDeg;
  d["tgt"] = targetDeg;
  d["eng"] = supervisor.engaged();
  d["why"] = safety::reasonText(why);
  d["ntrip"] = ntrip.connected();
  d["amp"] = motor->currentA();
  sendJson(d);
}

// ------------------------------------------------------------------ setup
void setup() {
  Serial.begin(115200);
  Serial1.begin(GNSS_BAUD, SERIAL_8N1, PIN_GNSS_RX, PIN_GNSS_TX);
  pinMode(PIN_ESTOP, INPUT_PULLUP);
  pinMode(PIN_ENGAGE_BTN, INPUT_PULLUP);
  pinMode(PIN_MOTOR_RELAY, OUTPUT);
  pinMode(PIN_BUZZER, OUTPUT);
  pinMode(PIN_STATUS_LED, OUTPUT);
  digitalWrite(PIN_MOTOR_RELAY, LOW);

  loadSettings();
  wheelPid.kp = cfg.kp; wheelPid.ki = cfg.ki; wheelPid.kd = cfg.kd;

  Wire.begin(PIN_SDA, PIN_SCL, 400000);
  adsOk = ads.begin(0x48, &Wire);
  if (adsOk) { ads.setGain(GAIN_ONE); ads.setDataRate(RATE_ADS1115_860SPS); }
  imuOk = imu.begin(0x4B, Wire);
  if (imuOk) imu.enableGameRotationVector(20);

  motor = cfg.useKeya ? static_cast<SteeringMotor*>(&keyaMotor) : static_cast<SteeringMotor*>(&pwmMotor);
  motor->begin();
  motor->enable(false);

  applyWifi();

  // Reboot (motor off) if the loop ever hangs for more than 2 s.
#if ESP_IDF_VERSION_MAJOR >= 5
  const esp_task_wdt_config_t wdt = {.timeout_ms = 2000, .idle_core_mask = 0, .trigger_panic = true};
  esp_task_wdt_reconfigure(&wdt);
#else
  esp_task_wdt_init(2, true);
#endif
  esp_task_wdt_add(nullptr);
}

void loop() {
  esp_task_wdt_reset();
  readTablet();

  while (Serial1.available()) {
    if (gnssParser.feed(Serial1.read())) {
      lastPvtMs = millis();
      ggaSentence = makeGga(gnssParser.pvt);
    }
  }
  ntrip.loop(Serial1, ggaSentence);

  // Cab button toggles engage (debounced on release).
  static bool btnPrev = true;
  const bool btn = digitalRead(PIN_ENGAGE_BTN);
  if (btnPrev == LOW && btn == HIGH && haveLine) engageRequested = !engageRequested;
  btnPrev = btn;

  static uint32_t lastCtl = 0, lastStatus = 0;
  const uint32_t now = millis();
  if (now - lastCtl >= kControlPeriodMs) { controlStep(now - lastCtl); lastCtl = now; }
  if (now - lastStatus >= kStatusPeriodMs) { sendStatus(); lastStatus = now; }
}
