# SLOP / Studio Control
A responsive, public-source GitHub Pages frontend with staff-only stats backed by Supabase. No demo numbers. View total gross reported Robux, UTC daily revenue, active players/servers, a 14-day revenue chart and individual games. Refreshes every 30 seconds.
Deploy with [SETUP.md](SETUP.md); connect Roblox games using [ROBLOX.md](ROBLOX.md).
Security: individual Auth accounts + database staff allowlist, deny direct table access, service-role-only ingest RPC, hashed per-game keys, bounded request bodies, per-game valid-event rate cap, duplicate-receipt protection, memory-only sessions, CSP and no third-party frontend scripts. Public source is not a security boundary. Deployment and live verification remain necessary.
