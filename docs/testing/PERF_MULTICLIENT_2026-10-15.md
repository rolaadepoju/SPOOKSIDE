# Multi-client snapshot: production-test, 4 clients (2026-10-15)

Studio "Server & Clients" with 4 clients on `production-test.project.json` (`integration/full-production`, 2c1e8c7) on one Windows PC. This is a Studio measurement on one machine. It is not a device benchmark: PC, console, mobile and low-end phone performance remain UNPROVEN.

| Measure | Value |
|---|---|
| Server heartbeat | 59.9 Hz, 4 players, through Live → Closed → Scoreboard |
| Focused client (Player1), Live | 59.8 fps, ≈ 979 MB process |
| Focused client, results (Top 3 + 4 Mastery shrine viewports) | 60.0 fps, worst frame 20 ms, ≈ 1,027 MB, 4 ViewportFrames, 4 WorldModels |
| Unfocused clients (Player2, Player4) | 15 fps (Studio throttles background windows), ≈ 1 GB each |
| Next Live phase (lifecycle check) | 0 ViewportFrames, 0 WorldModels, ≈ 968 MB: the 3D results presentation tears down |

## Not done

- **8 clients:** not run. With 4 clients plus the server open, about 0.9 GB of RAM was free. Each Studio client uses about 1 GB, so 8 clients do not fit on this machine.
- **16 players:** never tested. Do not claim it.
- Frame timing on unfocused clients is Studio throttling, not game cost.
