from enum import Enum


class SafetyState(Enum):
    LOCKED = "LOCKED"          # default; actuation impossible
    FAULT = "FAULT"


class SafetyController:
    """Software model of safety supervision. Physical actuation is ALWAYS locked in this release;
    real safety functions must live in independent hardware (ISO 25119 review pending)."""
    ACTUATION_ENABLED = False

    def __init__(self):
        self.state = SafetyState.LOCKED
        self.faults = []

    def request_engage(self, **_):
        self.faults.append("engage refused: steering actuation locked")
        return False

    def fault(self, reason):
        self.faults.append(reason)
        self.state = SafetyState.FAULT

    def can_actuate(self):
        return False
