# Changelog 1.0.1 (audit fixes)

- **BVLogCollector**: overflow counted and shown in UI; `lastActivity` updated for every event, independent of retention; no allocation when queue (cap 5000) is full; `os_unfair_lock`-protected state; parsing on a serial queue.
- **BVSafetyManager**: lifecycle phases (starting/visible/finishing/completed) persisted with boot session; normal termination vs crash evidence (CrashReporter) vs unknown; genuine crash-loop protection kept; `resetFailsafe` only clears safety state.
- **BVActivityStreamSPI / BVSourceStream**: off by default (Settings → Experimental); compile-time size/offset asserts; `dlsym` checks; `vm_read_overwrite` pointer validation; field validation; rate limit before work; self-disable after 3 bad entries.
- **BVSourceKernel**: no `[NSDate date]` for historical lines; own `[secs]` prefix -> boot+secs; otherwise undated (`????`, `[+ ?]`).
- **BVSourceProcess**: baseline scan (no fake start events), path-based classification, unknown marked, polling 2 s.
- **Prefs**: `logoImageData` validated (type, <=3 MB, decodable, <=4096 px); recovered values counted (logo, text length, language).
- **Settings**: `icon.png` added; "Reset fail-safe…" and "Reset settings to defaults…" separated with confirmations and explanations.
- **BVBootRenderer/Controller**: default level `Alert+1`; `_setSecure:` and 1e7 level optional; cleanup removes animations/subviews/observers; `UIApplicationWillTerminate` observer.
- **CI**: `scripts/validate-package.py` replaces `check-abi.py` (Mach-O, arm64e new ABI, platform, deployment target, load commands, frameworks, RootHide paths, code signature, control metadata, layout, PreferenceLoader resources, localization, actions). Workflow and `build-macos.sh` fail on any error.
