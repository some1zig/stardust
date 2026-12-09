//! Detects the active shell via parent process tree walk and SHELL fallback.

const std = @import("std");
const builtin = @import("builtin");
const processTree = @import("processTree.zig");
const queryPackages = @import("queryPackages.zig");

pub const ShellInfo = struct {
    name: []const u8,
    path: []const u8,
    version: ?[]const u8 = null,
};

pub fn sdDetectShellName(init: std.process.Init) ?[]const u8 {
    const raw = init.environ_map.get("SHELL") orelse return null;
    const trimmed = std.mem.trim(u8, raw, " \t\r\n/");
    if (trimmed.len == 0) return null;

    const base = std.fs.path.basename(trimmed);
    const clean = std.mem.trimStart(u8, base, "-");
    if (clean.len == 0) return null;

    return clean;
}

pub fn sdDetectShellString(exeOut: []u8) ?[]const u8 {
    if (comptime builtin.os.tag == .windows) return null;
    const root = @import("../../root.zig");

    if (root.initHandle) |init| {
        if (sdDetectShellName(init)) |name| {
            return name;
        }
    }

    const io = root.ioHandle orelse return null;
    if (processTree.sdShellWalkProc(io, exeOut)) |procShell| {
        return procShell.name;
    }

    return null;
}

pub fn sdDetectShellVersion(exeOut: []u8) ?[]const u8 {
    if (comptime builtin.os.tag == .windows) return null;
    const root = @import("../../root.zig");
    const Static = struct {
        threadlocal var verBuf: [64]u8 = undefined;
    };

    if (root.initHandle) |init| {
        if (sdDetectShellName(init)) |name| {
            if (queryPackages.detectWithDpkg(init, name, &Static.verBuf)) |ver| {
                return ver;
            }
        }
    }

    const io = root.ioHandle orelse return null;
    if (processTree.sdShellWalkProc(io, exeOut)) |procShell| {
        return processTree.sdDetectShellVersion(procShell.name, procShell.path, &Static.verBuf);
    }

    return null;
}

test "sdDetectShellString returns null when uninitialized" {
    const root = @import("../../root.zig");
    const prevIo = root.ioHandle;
    const prevInit = root.initHandle;
    defer {
        root.ioHandle = prevIo;
        root.initHandle = prevInit;
    }

    root.ioHandle = null;
    root.initHandle = null;

    var exeOut: [std.fs.max_path_bytes]u8 = undefined;
    try std.testing.expectEqual(@as(?[]const u8, null), sdDetectShellString(&exeOut));
    try std.testing.expectEqual(@as(?[]const u8, null), sdDetectShellVersion(&exeOut));
}

test "sdDetectShellString with testing io" {
    const root = @import("../../root.zig");
    const prevIo = root.ioHandle;
    const prevInit = root.initHandle;
    defer {
        root.ioHandle = prevIo;
        root.initHandle = prevInit;
    }

    root.ioHandle = std.testing.io;
    root.initHandle = null;

    var exeOut: [std.fs.max_path_bytes]u8 = undefined;
    if (sdDetectShellString(&exeOut)) |name| {
        try std.testing.expect(name.len > 0);
    }
    if (sdDetectShellVersion(&exeOut)) |ver| {
        try std.testing.expect(ver.len > 0);
    }
}
