from dataclasses import dataclass

FIX = {0: "NONE", 1: "STANDALONE", 2: "DGPS", 4: "RTK_FIX", 5: "RTK_FLOAT"}


def _nmea_ok(s):
    s = s.strip()
    if not s.startswith("$") or "*" not in s:
        return False
    body, cs = s[1:].split("*", 1)
    x = 0
    for ch in body:
        x ^= ord(ch)
    try:
        return x == int(cs[:2], 16)
    except ValueError:
        return False


def parse_gga(sentence):
    """Parse a checksummed GGA sentence. Raises ValueError if invalid. Values are LIVE only if
    caller sourced them from a receiver."""
    if not _nmea_ok(sentence):
        raise ValueError("bad NMEA checksum")
    f = sentence.strip()[1:].split("*")[0].split(",")
    if not f[0].endswith("GGA") or len(f) < 10:
        raise ValueError("not GGA")

    def coord(v, h, deg):
        d = float(v[:deg]) + float(v[deg:]) / 60.0
        return -d if h in "SW" else d
    q = int(f[6] or 0)
    if q == 0 or not f[2]:
        return {"fix": "NONE", "sats": int(f[7] or 0)}
    return {"fix": FIX.get(q, "UNKNOWN"), "lat": coord(f[2], f[3], 2), "lon": coord(f[4], f[5], 3),
            "sats": int(f[7] or 0), "hdop": float(f[8] or 0)}


@dataclass
class GnssMonitor:
    timeout_s: float = 1.0
    last_t: float = None
    last: dict = None

    def update(self, t, fix):
        self.last_t, self.last = t, fix

    def status(self, now):
        if self.last_t is None:
            return "UNAVAILABLE"
        if now - self.last_t > self.timeout_s:
            return "STALE"
        return "LIVE" if self.last["fix"] != "NONE" else "NO_FIX"

    def signal_lost(self, now):
        return self.status(now) in ("UNAVAILABLE", "STALE", "NO_FIX")
