# Stardust

Hardware and OS detection engine for **Astrelis**, written in Zig for Android/Termux.

Stardust reads system information directly from `/proc`, `/sys`, and Android's `/dev/__properties__/` (via **nyx** and **vxrt**), returning raw optional values for frontends to format.

## Usage

Call `stardust.init(i: std.process.Init)` once at startup, then call any `detect*` function exported from `src/root.zig`. Each function returns `null` when the value cannot be detected (or if `init` was not called). Sizes are in bytes and frequencies are in kHz.

## Modules

- `src/root.zig`: Public API (`init` and `detect*` exports).
- `src/detect/soc/cores.zig`: CPU core count and frequency cluster detection (`detectTotalCoreCount`, `detectClusters`).
- `src/detect/host.zig`: Device model and marketing name detection (`detectDeviceModelString`, `detectDeviceMarketingString`).
- `src/detect/kernel.zig`: Kernel release string (`detectKernelReleaseString`).
- `src/detect/memory.zig`: `/proc/meminfo` parser (`detectTotalMem`, `detectAvailableMem`, `detectUsedMem`).
- `src/detect/name.zig`: Username and hostname detection (`detectUsername`, `detectHostname`).
- `src/detect/packages.zig`: Package count detection (`detectPackagesCount`).
- `src/detect/rom.zig`: Android ROM name and version detection (`detectRomString`, `detectRomVersion`).
- `src/detect/shell/`: Shell detection (`shell.zig`, `processTree.zig` — `detectShellString`).
- `src/detect/soc/`: SoC / Processor detection (`soc.zig`, `map.zon` — `detectSocString`).
- `src/detect/terminal.zig`: Terminal detection (`detectTerminalString`).
- `src/detect/uptime.zig`: System uptime in seconds (`detectUptimeSeconds`).
- `src/detect/storage.zig`: Storage detection (DetectDiskUsage).

## Testing

```bash
zig build test
```
