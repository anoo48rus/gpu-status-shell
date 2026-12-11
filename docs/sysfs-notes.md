# sysfs notes

The probe follows the Linux DRM sysfs layout rather than vendor libraries.

## Memory nodes

- `mem_info_vram_used` and `mem_info_vram_total` are read as bytes.
- The first `card[0-9]*` with a readable used node wins.
- Values are divided by 1048576 before threshold comparison.

## Temperature nodes

- `temp1_input` is read from the first `hwmon/hwmon*` under the selected device.
- Millidegrees Celsius are divided by 1000.
- A missing temperature node is reported as unavailable and does not affect status.

## Kernel variation

Some drivers expose only `mem_info_gtt_used` or omit the VRAM nodes. The entry
point treats a missing memory node as exit code 3 rather than guessing.

## Threshold semantics

- Memory thresholds use MiB, not percentage.
- Temperature thresholds use whole degrees Celsius.
- Critical checks run before warning checks.
- Exit status is the highest severity: 2 for critical, 1 for warning, 0 otherwise.

## Test fixture assumptions

`tests/run-tests.sh` builds a temporary sysfs tree with one card and one hwmon
node. The fixture keeps byte values small enough for portable shell arithmetic.
