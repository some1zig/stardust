//! stardust: hardware detection engine.
//!
//! Call stardust.init(io) once at startup. After that, each fetchX() returns
//! the raw value, or null when it can't be detected (or init was never called).
//! Sizes are in bytes, frequencies in kHz. Frontends do the formatting.

pub const std = @import("std");
pub const vxrt = @import("vxrt");
pub const nyx = @import("nyx");

const sdsoc = @import("detect/soc/soc.zig");
const sdgfx = @import("detect/soc/graphics.zig");
const sdmem = @import("detect/memory.zig");
const sdcores = @import("detect/soc/cores.zig");
const sdname = @import("detect/name.zig");
const sdhost = @import("detect/host.zig");
const sdkernel = @import("detect/kernel.zig");
const sdrom = @import("detect/rom.zig");
const sdtime = @import("detect/uptime.zig");
const sdpkg = @import("detect/packages.zig");
const sderm = @import("detect/terminal/terminal.zig");
const sdshell = @import("detect/shell/shell.zig");
const sdstorage = @import("detect/storage.zig");

pub var ioHandle: ?std.Io = null;
pub var initHandle: ?std.process.Init = null;

pub fn init(i: std.process.Init) void {
    ioHandle = i.io;
    initHandle = i;
}

pub const detectSocString = sdsoc.sdDetectSocString;
pub const detectUsername = sdname.sdDetectUsername;
pub const detectHostname = sdname.sdDetectHostname;
pub const detectDeviceModelString = sdhost.sdDetectDeviceModelString;
pub const detectDeviceMarketingString = sdhost.sdDetectDeviceMarketingString;
pub const detectKernelReleaseString = sdkernel.sdDetectKernelReleaseString;
pub const detectUptimeSeconds = sdtime.sdDetectUptimeSeconds;
pub const detectRomString = sdrom.sdDetectRomString;
pub const detectRomVersion = sdrom.sdDetectRomVersion;
pub const detectPackagesCount = sdpkg.sdDetectPackagesCount;
pub const detectTerminalString = sderm.sdDetectTerminalString;
pub const detectTerminalVersion = sderm.sdDetectTerminalVersion;
pub const detectTotalCoreCount = sdcores.sdDetectTotalCoreCount;
pub const detectClusters = sdcores.sdDetectClusters;
pub const detectTotalMem = sdmem.sdDetectTotalMem;
pub const detectAvailableMem = sdmem.sdDetectAvailableMem;
pub const detectUsedMem = sdmem.sdDetectUsedMem;
pub const detectShellString = sdshell.sdDetectShellString;
pub const detectDiskUsage = sdstorage.sdDetectDiskUsage;
pub const detectGraphics = sdgfx.sdDetectGraphicsString();

// Files only run their tests if something references them.
test {
    _ = @This();
    _ = vxrt;
    _ = @import("nyx");
    _ = sdsoc;
    _ = sdmem;
    _ = sdcores;
    _ = sdname;
    _ = sdhost;
    _ = sdkernel;
    _ = sdrom;
    _ = sdtime;
    _ = sdpkg;
    _ = sderm;
    _ = sdshell;
}
