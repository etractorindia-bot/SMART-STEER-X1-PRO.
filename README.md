# ROBOTRAC SMART STEER X1 PRO

*ROBOTRAC — Drive Smart. Farm Smart.*

Monorepo for the SMART STEER X1 PRO (RT270 EV) precision-agriculture app. **Simulation-only: physical steering actuation is locked.**

## Status
See [docs/STATUS.md](docs/STATUS.md) for what exists and what does not.

## Layout
`path-engine/` AUTOPATH engine + simulator (Python, tested) · `mobile/` Flutter app (pending) · `backend/` Laravel (pending) · `firmware/`, `hardware-interface/`, `database/`, `deployment/`, `docs/`.

## Run tests
```
pip install pytest==8.3.4
cd path-engine && python -m pytest -v
```
