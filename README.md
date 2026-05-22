# gpu-status-shell

A small sysfs probe for discrete and integrated GPUs. It reports VRAM use and
hwmon temperature, compares both against TOML thresholds, and exits with a
status suitable for shell prompts or cron wrappers.

## Quick start

```sh
install -m 0755 bin/gpu-status ~/.local/bin/gpu-status
gpu-status --config config/gpu-status.toml
```

The default configuration path is `$XDG_CONFIG_HOME/gpu-status/config.toml`
falling back to `$HOME/.config/gpu-status/config.toml`.

## Flags

| flag | argument | effect |
| --- | --- | --- |
| `-c`, `--config` | path | read thresholds from a TOML file |
| `-r`, `--sysfs-root` | path | override `/sys` for tests or containers |
| `-j`, `--json` | none | emit one JSON object |
| `-q`, `--quiet` | none | suppress text output, keep exit status |
| `-h`, `--help` | none | print usage |

## Configuration

```toml
mem_warn_mb = 6144
mem_crit_mb = 7680
temp_warn_c = 75
temp_crit_c = 88
interval_s = 5
```

Values are integer thresholds. `interval_s` is reserved for watch loops; the
current entry point runs one probe per invocation.

## Exit codes

| code | meaning |
| --- | --- |
| 0 | all readings below warning thresholds |
| 1 | warning threshold crossed |
| 2 | critical threshold crossed |
| 3 | no readable GPU memory node, or bad arguments |

## Sample output

```text
gpu-status: 5120/8192 MiB (62%), 71 C, status=ok
```

JSON mode returns the same fields as numbers plus a `status` string.

## Tests

```sh
bash tests/run-tests.sh
```

The suite builds a temporary sysfs tree and checks threshold transitions,
missing temperature handling, and TOML parsing with Python's standard library.
