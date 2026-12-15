import math
from enum import Enum


class SimState(Enum):
    IDLE = "IDLE"
    RUNNING = "RUNNING"
    PAUSED = "PAUSED"
    COMPLETE = "COMPLETE"
    FAULT = "FAULT"


_ALLOWED = {
    SimState.IDLE: {SimState.RUNNING},
    SimState.RUNNING: {SimState.PAUSED, SimState.COMPLETE, SimState.FAULT},
    SimState.PAUSED: {SimState.RUNNING, SimState.FAULT},
    SimState.COMPLETE: {SimState.IDLE},
    SimState.FAULT: {SimState.IDLE},
}


class TractorSimulator:
    """Moves a simulated tractor along planned passes. Telemetry source is always 'SIMULATED'."""
    source = "SIMULATED"

    def __init__(self, passes, speed=1.5, width=2.0, telemetry_timeout=1.0):
        self.pts = []
        for p in passes:
            for a, b in p:
                self.pts += [a, b]
        self.speed, self.width = speed, width
        self.state = SimState.IDLE
        self.i, self.frac, self.dist = 0, 0.0, 0.0
        self.total = sum(math.dist(self.pts[k], self.pts[k + 1]) for k in range(len(self.pts) - 1))
        self.timeout, self.last_tel = telemetry_timeout, None

    def _go(self, s):
        if s not in _ALLOWED[self.state]:
            raise ValueError(f"illegal transition {self.state.value}->{s.value}")
        self.state = s

    def start(self):
        if len(self.pts) < 2:
            raise ValueError("no path")
        self._go(SimState.RUNNING)

    def pause(self): self._go(SimState.PAUSED)
    def resume(self): self._go(SimState.RUNNING)
    def fault(self): self._go(SimState.FAULT)
    def reset(self):
        self._go(SimState.IDLE)
        self.i, self.frac, self.dist = 0, 0.0, 0.0

    def position(self):
        if self.i >= len(self.pts) - 1:
            return self.pts[-1]
        a, b = self.pts[self.i], self.pts[self.i + 1]
        return (a[0] + (b[0] - a[0]) * self.frac, a[1] + (b[1] - a[1]) * self.frac)

    def step(self, dt, now=0.0):
        if self.state is not SimState.RUNNING:
            return
        self.last_tel = now
        remaining = self.speed * dt
        while remaining > 0 and self.i < len(self.pts) - 1:
            seg = math.dist(self.pts[self.i], self.pts[self.i + 1])
            left = seg * (1 - self.frac)
            if remaining >= left:
                remaining -= left
                self.dist += left
                self.i += 1
                self.frac = 0.0
            else:
                self.frac += remaining / seg if seg else 1
                self.dist += remaining
                remaining = 0
        if self.i >= len(self.pts) - 1:
            self._go(SimState.COMPLETE)

    def telemetry_status(self, now):
        if self.last_tel is None:
            return "UNAVAILABLE"
        return "STALE" if now - self.last_tel > self.timeout else "SIMULATED"

    def progress(self):
        return self.dist / self.total if self.total else 0.0
