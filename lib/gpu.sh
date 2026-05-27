# shellcheck shell=bash
# Shared sysfs and threshold helpers for bin/gpu-status.

GPU_DEFAULT_CONFIG=${GPU_DEFAULT_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/gpu-status/config.toml}
GPU_SYSFS_ROOT=${GPU_SYSFS_ROOT:-/sys}
GPU_MEM_WARN_MB=${GPU_MEM_WARN_MB:-6144}
GPU_MEM_CRIT_MB=${GPU_MEM_CRIT_MB:-7680}
GPU_TEMP_WARN_C=${GPU_TEMP_WARN_C:-75}
GPU_TEMP_CRIT_C=${GPU_TEMP_CRIT_C:-88}
GPU_INTERVAL_S=${GPU_INTERVAL_S:-5}
GPU_MEM_USED_PATH=''
GPU_MEM_TOTAL_PATH=''
GPU_TEMP_INPUT_PATH=''

gpu_is_uint() {
  case "${1:-}" in
    ''|*[!0-9]*) return 1 ;;
    *) return 0 ;;
  esac
}

gpu_trim() {
  local value=$1
  value=${value#"${value%%[![:space:]]*}"}
  value=${value%"${value##*[![:space:]]}"}
  printf '%s' "$value"
}

gpu_load_config() {
  local file=${1:-}
  if [ -z "$file" ] || [ ! -r "$file" ]; then
    return 0
  fi
  local line key value
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%%#*}
    line=$(gpu_trim "$line")
    [ -n "$line" ] || continue
    case "$line" in
      *=*) ;;
      *) continue ;;
    esac
    key=$(gpu_trim "${line%%=*}")
    value=$(gpu_trim "${line#*=}")
    case "$key" in
      mem_warn_mb) gpu_is_uint "$value" && GPU_MEM_WARN_MB=$value ;;
      mem_crit_mb) gpu_is_uint "$value" && GPU_MEM_CRIT_MB=$value ;;
      temp_warn_c) gpu_is_uint "$value" && GPU_TEMP_WARN_C=$value ;;
      temp_crit_c) gpu_is_uint "$value" && GPU_TEMP_CRIT_C=$value ;;
      interval_s) gpu_is_uint "$value" && GPU_INTERVAL_S=$value ;;
    esac
  done < "$file"
}

gpu_detect_sysfs() {
  local root=${1:-/sys}
  GPU_SYSFS_ROOT=$root
  GPU_MEM_USED_PATH=''
  GPU_MEM_TOTAL_PATH=''
  GPU_TEMP_INPUT_PATH=''
  local card device hwmon
  for card in "$root"/class/drm/card[0-9]*; do
    [ -d "$card/device" ] || continue
    device=$card/device
    if [ -r "$device/mem_info_vram_used" ]; then
      GPU_MEM_USED_PATH=$device/mem_info_vram_used
      GPU_MEM_TOTAL_PATH=$device/mem_info_vram_total
      break
    fi
  done
  if [ -n "$GPU_MEM_USED_PATH" ]; then
    device=${GPU_MEM_USED_PATH%/mem_info_vram_used}
    for hwmon in "$device"/hwmon/hwmon*; do
      if [ -r "$hwmon/temp1_input" ]; then
        GPU_TEMP_INPUT_PATH=$hwmon/temp1_input
        break
      fi
    done
  fi
}

gpu_read_uint() {
  local file=${1:-} raw
  if [ -z "$file" ] || [ ! -r "$file" ]; then
    return 1
  fi
  raw=$(head -n 1 -- "$file" 2>/dev/null) || return 1
  raw=$(gpu_trim "$raw")
  gpu_is_uint "$raw" || return 1
  printf '%s' "$raw"
}

gpu_classify() {
  local used_mb=$1 total_mb=$2 temp_c=${3:-}
  local mem_state=ok temp_state=ok
  if [ "$used_mb" -ge "$GPU_MEM_CRIT_MB" ]; then
    mem_state=crit
  elif [ "$used_mb" -ge "$GPU_MEM_WARN_MB" ]; then
    mem_state=warn
  fi
  if [ -n "$temp_c" ]; then
    if [ "$temp_c" -ge "$GPU_TEMP_CRIT_C" ]; then
      temp_state=crit
    elif [ "$temp_c" -ge "$GPU_TEMP_WARN_C" ]; then
      temp_state=warn
    fi
  fi
  if [ "$mem_state" = crit ] || [ "$temp_state" = crit ]; then
    printf 'crit'
  elif [ "$mem_state" = warn ] || [ "$temp_state" = warn ]; then
    printf 'warn'
  else
    printf 'ok'
  fi
}
