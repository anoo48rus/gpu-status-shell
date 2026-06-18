#!/usr/bin/env bash
set -u

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/gpu.sh
source "$root/lib/gpu.sh"

fail=0
assert_eq() {
  local expected=$1 actual=$2 label=$3
  if [ "$expected" != "$actual" ]; then
    printf 'not ok - %s: expected %s, got %s\n' "$label" "$expected" "$actual"
    fail=1
  else
    printf 'ok - %s\n' "$label"
  fi
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

config=$tmp/gpu-status.toml
cat > "$config" <<'TOML'
mem_warn_mb = 4096
mem_crit_mb = 7000
temp_warn_c = 70
temp_crit_c = 85
interval_s = 2
TOML

gpu_load_config "$config"
assert_eq "$GPU_MEM_WARN_MB" 4096 "config mem warn"
assert_eq "$GPU_MEM_CRIT_MB" 7000 "config mem crit"
assert_eq "$GPU_TEMP_WARN_C" 70 "config temp warn"
assert_eq "$GPU_TEMP_CRIT_C" 85 "config temp crit"

mkdir -p "$tmp/sys/class/drm/card0/device/hwmon/hwmon0"
printf '4294967296\n' > "$tmp/sys/class/drm/card0/device/mem_info_vram_used"
printf '8589934592\n' > "$tmp/sys/class/drm/card0/device/mem_info_vram_total"
printf '72000\n' > "$tmp/sys/class/drm/card0/device/hwmon/hwmon0/temp1_input"

gpu_detect_sysfs "$tmp/sys"
assert_eq "$GPU_MEM_USED_PATH" "$tmp/sys/class/drm/card0/device/mem_info_vram_used" "detect used path"
assert_eq "$GPU_TEMP_INPUT_PATH" "$tmp/sys/class/drm/card0/device/hwmon/hwmon0/temp1_input" "detect temp path"
assert_eq "$(gpu_read_uint "$GPU_MEM_USED_PATH")" 4294967296 "read used bytes"
assert_eq "$(gpu_classify 4096 8192 72)" warn "memory warning boundary"
assert_eq "$(gpu_classify 7100 8192 60)" crit "memory critical boundary"
assert_eq "$(gpu_classify 100 8192 90)" crit "temperature critical boundary"
assert_eq "$(gpu_classify 100 8192 '')" ok "missing temperature is neutral"

mkdir -p "$tmp/sys2/class/drm/card0/device"
printf '1048576\n' > "$tmp/sys2/class/drm/card0/device/mem_info_vram_used"
printf '8589934592\n' > "$tmp/sys2/class/drm/card0/device/mem_info_vram_total"
gpu_detect_sysfs "$tmp/sys2"
assert_eq "$GPU_TEMP_INPUT_PATH" '' "missing temp path"
assert_eq "$(gpu_classify 100 8192 '')" ok "missing temp still ok"

if python3 - "$config" <<'PY'
import sys
import tomllib
with open(sys.argv[1], 'rb') as handle:
    data = tomllib.load(handle)
assert data['mem_warn_mb'] == 4096
assert data['temp_crit_c'] == 85
PY
then
  printf 'ok - toml parses\n'
else
  printf 'not ok - toml parses\n'
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  exit 1
fi
printf 'all checks passed\n'
