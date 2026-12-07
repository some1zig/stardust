//! Detects the active shell via parent process tree walk and SHELL fallback.

const std = @import("std");
const builtin = @import("builtin");
const processTree = @import("processTree.zig");

pub const ShellInfo = struct {
    name: []const u8,
    path: []const u8,
    version: ?[]const u8 = null,
};

pub fn sdDetectShellString(exeOut: *[std.fs.max_path_bytes]u8) ?ShellInfo {
    if (comptime builtin.os.tag == .windows) return null;
    const root = @import("../../root.zig");
    const io = root.ioHandle orelse return null;
    if (processTree.sdShellWalkProc(io, exeOut)) |procShell| {
        const Static = struct {
            threadlocal var verBuf: [64]u8 = undefined;
        };
        return .{
            .name = procShell.name,
            .path = procShell.path,
            .version = processTree.sdDetectShellVersion(procShell.name, procShell.path, &Static.verBuf),
        };
    }
    const init = root.initHandle orelse return null;
    const shellPath = init.environ_map.get("SHELL") orelse return null;
    if (shellPath.len == 0) return null;

    return .{
        .name = processTree.sdShellPathToName(shellPath),
        .path = shellPath,
    };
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
    try std.testing.expectEqual(@as(?ShellInfo, null), sdDetectShellString(&exeOut));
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
    if (sdDetectShellString(&exeOut)) |info| {
        try std.testing.expect(info.name.len > 0);
        try std.testing.expect(info.path.len > 0);
    }
}
