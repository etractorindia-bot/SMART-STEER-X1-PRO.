// NTRIP client: pulls RTCM3 corrections (Survey of India CORS or a commercial caster)
// over Wi-Fi (tablet hotspot) and forwards them to the ZED-F9P.
#pragma once
#include <Arduino.h>
#include <WiFi.h>
#include "base64.h"

class NtripClient {
 public:
  String host, mount, user, pass;
  uint16_t port = 2101;

  bool configured() const { return host.length() && mount.length(); }
  bool connected() { return client_.connected() && streaming_; }
  uint32_t bytes() const { return bytes_; }

  /// Call often. `gga` = latest NMEA GGA sentence (needed by VRS/network casters).
  void loop(Stream& gnss, const String& gga) {
    if (!configured() || WiFi.status() != WL_CONNECTED) return;
    if (!client_.connected()) {
      streaming_ = false;
      if (millis() - lastTry_ < 5000) return;
      lastTry_ = millis();
      if (!client_.connect(host.c_str(), port)) return;
      String auth = base64::encode(user + ":" + pass);
      client_.printf("GET /%s HTTP/1.1\r\nHost: %s\r\nNtrip-Version: Ntrip/2.0\r\n"
                     "User-Agent: NTRIP RT-SmartSteer-X1PRO/1.0\r\nAuthorization: Basic %s\r\n"
                     "Connection: close\r\n\r\n",
                     mount.c_str(), host.c_str(), auth.c_str());
      header_ = "";
      return;
    }
    if (!streaming_) {
      while (client_.available()) {
        char c = client_.read();
        header_ += c;
        if (header_.endsWith("\r\n\r\n") || header_.startsWith("ICY 200 OK\r\n")) {
          if (header_.indexOf(" 200 ") < 0) { client_.stop(); return; }
          streaming_ = true;
          lastGga_ = 0;
          break;
        }
        if (header_.length() > 1024) { client_.stop(); return; }
      }
      return;
    }
    uint8_t buf[256];
    while (client_.available()) {
      const int n = client_.read(buf, sizeof(buf));
      if (n <= 0) break;
      gnss.write(buf, n);
      bytes_ += n;
    }
    if (gga.length() && millis() - lastGga_ > 10000) {
      client_.print(gga);
      client_.print("\r\n");
      lastGga_ = millis();
    }
  }

 private:
  WiFiClient client_;
  bool streaming_ = false;
  String header_;
  uint32_t lastTry_ = 0, lastGga_ = 0, bytes_ = 0;
};
