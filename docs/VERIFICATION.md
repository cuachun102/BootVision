# Verification report

Legend: build = Linux Theos roothide compile+link (no errors, known arm64e ld warnings only). Device = never tested. No .deb is delivered (needs macOS).

| Item | Status | Static validation | Build | Device |
|---|---|---|---|---|
| 2.1 Collector | FIXED BUT NOT RUNTIME-TESTED | code review of lock/drop paths | pass | not tested |
| 2.2 Safety lifecycle | FIXED BUT NOT RUNTIME-TESTED | review; crash-report heuristic unverified on device | pass | not tested |
| 2.3 Activity stream SPI | PARTIALLY FIXED (safe by default, validated; ABI NOT verified) | `_Static_assert` vs lldb-derived layout only | pass | not tested |
| 2.4 Kernel timestamps | FIXED BUT NOT RUNTIME-TESTED | no `[NSDate date]` in source | pass | not tested |
| 2.5 Process baseline/classification | FIXED BUT NOT RUNTIME-TESTED | review | pass | not tested |
| 3.1 icon.png | FIXED (file present, validator checks it); display BLOCKED BY MISSING ENVIRONMENT | validate-package.py (also negative test) | pass | not tested |
| 3.2 Prefs validation | FIXED BUT NOT RUNTIME-TESTED | review | pass | not tested |
| 3.3 Reset separation | FIXED BUT NOT RUNTIME-TESTED | check-config.py, validator checks actions exist in binary | pass | not tested |
| 4 Renderer | PARTIALLY FIXED (safe defaults; level/secure behaviour BLOCKED BY MISSING ENVIRONMENT) | review | pass | not tested |
| 5 CI | FIXED BUT NOT RUNTIME-TESTED on macOS; validator run locally: 98 ok, 2 FAIL (old ABI, expected); negative test catches missing icon and wrong Architecture | | n/a | n/a |
| .deb | BLOCKED BY MISSING ENVIRONMENT (macOS/Xcode ld64) | | | |

Original problem, root cause and exact fix per item: see `CHANGELOG.md` and the source diff against the first delivery. BootVision has NOT been tested on iOS 18.5 or Dopamine RootHide.
