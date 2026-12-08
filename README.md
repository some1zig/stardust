# Stardust

Hardware and OS detection engine for **Astrelis**, written in Zig for Android/Termux.

Stardust reads system information directly from `/proc`, `/sys`, and Android's `/dev/__properties__/` (via **nyx** and **vxrt**), returning raw optional values for frontends to format.

## Usage

Call `stardust.init(i: std.process.Init)` once at startup, then call any `detect*` function exported from `src/root.zig`. Each function returns `null` when the value cannot be detected (or if `init` was not called). Sizes are in bytes and frequencies are in kHz.

## File Tree

```text
src/
├── root.zig                  # Public API & library initialization
└── detect/
    ├── host.zig              # Device model & marketing name
    ├── kernel.zig            # Kernel release string
    ├── memory.zig            # /proc/meminfo parser (total, available, used)
    ├── name.zig              # Username & hostname
    ├── packages.zig          # Installed package count
    ├── rom.zig               # Android ROM name & version
    ├── storage.zig           # Disk usage
    ├── uptime.zig            # System uptime in seconds
    ├── shell/
    │   ├── shell.zig         # Shell detection (env + dpkg + process tree fallback)
    │   ├── queryPackages.zig # Package manager queries (dpkg, pacman)
    │   └── processTree.zig   # /proc parent PID walk & version detection
    ├── soc/
    │   ├── soc.zig           # SoC / processor detection
    │   ├── cores.zig         # CPU core count & frequency clusters
    │   ├── graphics.zig      # GPU / graphics detection
    │   └── map.zon           # SoC mapping data
    └── terminal/
        └── terminal.zig      # Terminal emulator & version detection
```

## Public ABI (`src/root.zig`)

All public symbols are exported from `src/root.zig`.

### Initialization

- `pub fn init(i: std.process.Init) void`
  Stores `i.io` (`ioHandle`) and `i` (`initHandle`) globally. Must be called once before any `detect*` function.

### Exports

| Export | Underlying Implementation | Description |
| --- | --- | --- |
| `detectSocString` | `sdsoc.sdDetectSocString` | SoC / processor name |
| `detectGraphics` | `sdgfx.sdDetectGraphicsString` | GPU / graphics string |
| `detectTotalCoreCount` | `sdcores.sdDetectTotalCoreCount` | Total CPU core count |
| `detectClusters` | `sdcores.sdDetectClusters` | CPU frequency clusters (frequencies in kHz) |
| `detectUsername` | `sdname.sdDetectUsername` | Current username |
| `detectHostname` | `sdname.sdDetectHostname` | System hostname |
| `detectDeviceModelString` | `sdhost.sdDetectDeviceModelString` | Device model string |
| `detectDeviceMarketingString` | `sdhost.sdDetectDeviceMarketingString` | Device marketing name |
| `detectKernelReleaseString` | `sdkernel.sdDetectKernelReleaseString` | Kernel release string |
| `detectUptimeSeconds` | `sdtime.sdDetectUptimeSeconds` | System uptime in seconds |
| `detectRomString` | `sdrom.sdDetectRomString` | Android ROM name |
| `detectRomVersion` | `sdrom.sdDetectRomVersion` | Android ROM version |
| `detectPackagesCount` | `sdpkg.sdDetectPackagesCount` | Installed package count |
| `detectTerminalString` | `sderm.sdDetectTerminalString` | Terminal emulator name |
| `detectTerminalVersion` | `sderm.sdDetectTerminalVersion` | Terminal emulator version |
| `detectTotalMem` | `sdmem.sdDetectTotalMem` | Total memory in bytes |
| `detectAvailableMem` | `sdmem.sdDetectAvailableMem` | Available memory in bytes |
| `detectUsedMem` | `sdmem.sdDetectUsedMem` | Used memory in bytes |
| `detectShellString` | `sdshell.sdDetectShellString` | Active shell (`ShellInfo`: `name`, `path`, `version`) via `SHELL` + `dpkg`, `/proc` walk fallback, or `SHELL` fallback |
| `detectDiskUsage` | `sdstorage.sdDetectDiskUsage` | Disk usage |

## Testing

```bash
zig build test
```
