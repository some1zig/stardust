//! Detects the active shell via parent process tree walk and SHELL fallback.

const std = @import("std");
const builtin = @import("builtin");
const processTree = @import("processTree.zig");

pub const ShellInfo = struct {
    name: []const u8,
    path: []const u8,
};

pub fn sdDetectShellString(io: std.Io, exeOut: *[std.fs.max_path_bytes]u8) ?ShellInfo {
    if (comptime builtin.os.tag == .windows) return null;

    if (processTree.sdShellWalkProc(io, exeOut)) |procShell| {
        return .{
            .name = procShell.name,
            .path = procShell.path,
        };
    }

    const root = @import("../../root.zig");
    const init = root.initHandle orelse return null;
    const shellPath = init.environ_map.get("SHELL") orelse return null;
    if (shellPath.len == 0) return null;

    return .{
        .name = processTree.sdShellPathToName(shellPath),
        .path = shellPath,
    };
}
