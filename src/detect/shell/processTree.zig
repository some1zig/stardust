//! Walks /proc parent PIDs to detect an active shell process.

const std = @import("std");
const builtin = @import("builtin");

pub const FoundShell = struct {
    name: []const u8,
    path: []const u8,
};

pub fn sdShellPathToName(shellPath: []const u8) []const u8 {
    if (shellPath.len == 0) return "unknown";
    const base = std.fs.path.basename(shellPath);
    if (base.len == 0) return "unknown";
    if (base[0] == '-') return base[1..];
    return base;
}

pub fn isKnownShellName(name: []const u8) bool {
    const clean = sdShellPathToName(name);
    return std.mem.eql(u8, clean, "fish") or
        std.mem.eql(u8, clean, "zsh") or
        std.mem.eql(u8, clean, "bash") or
        std.mem.eql(u8, clean, "ash") or
        std.mem.eql(u8, clean, "dash") or
        std.mem.eql(u8, clean, "ksh") or
        std.mem.eql(u8, clean, "mksh") or
        std.mem.eql(u8, clean, "nu") or
        std.mem.eql(u8, clean, "elvish") or
        std.mem.eql(u8, clean, "xonsh") or
        std.mem.eql(u8, clean, "tcsh") or
        std.mem.eql(u8, clean, "csh");
}

fn readProcStatParent(io: std.Io, pid: i32, commOut: *[64]u8) ?struct { ppid: i32, comm: []const u8 } {
    var pathBuf: [64]u8 = undefined;
    const statPath = std.fmt.bufPrint(&pathBuf, "/proc/{d}/stat", .{pid}) catch return null;

    var fileBuf: [512]u8 = undefined;
    const content = std.Io.Dir.cwd().readFile(io, statPath, &fileBuf) catch return null;

    const openParen = std.mem.indexOfScalar(u8, content, '(') orelse return null;
    const closeParen = std.mem.lastIndexOfScalar(u8, content, ')') orelse return null;
    if (closeParen <= openParen + 1 or closeParen + 2 >= content.len) return null;

    const rawComm = content[openParen + 1 .. closeParen];
    const commLen = @min(rawComm.len, commOut.len);
    @memcpy(commOut[0..commLen], rawComm[0..commLen]);

    const rest = std.mem.trimStart(u8, content[closeParen + 1 ..], " ");
    var iter = std.mem.tokenizeScalar(u8, rest, ' ');
    _ = iter.next() orelse return null;
    const ppidStr = iter.next() orelse return null;
    const ppid = std.fmt.parseInt(i32, ppidStr, 10) catch return null;

    return .{
        .ppid = ppid,
        .comm = commOut[0..commLen],
    };
}

fn readProcExe(io: std.Io, pid: i32, exeOut: *[std.fs.max_path_bytes]u8) ?[]const u8 {
    var linkBuf: [64]u8 = undefined;
    const linkPath = std.fmt.bufPrint(&linkBuf, "/proc/{d}/exe", .{pid}) catch return null;
    const len = std.Io.Dir.cwd().readLink(io, linkPath, exeOut) catch return null;
    if (len == 0) return null;
    return exeOut[0..len];
}

pub fn sdShellWalkProc(io: std.Io, exeOut: *[std.fs.max_path_bytes]u8) ?FoundShell {
    if (comptime builtin.os.tag != .linux) return null;

    var curPid: i32 = @intCast(std.os.linux.getppid());
    var depth: usize = 0;

    while (curPid > 1 and depth < 32) : (depth += 1) {
        var commBuf: [64]u8 = undefined;
        const statInfo = readProcStatParent(io, curPid, &commBuf) orelse break;

        if (isKnownShellName(statInfo.comm)) {
            if (readProcExe(io, curPid, exeOut)) |exePath| {
                return .{
                    .name = sdShellPathToName(statInfo.comm),
                    .path = exePath,
                };
            }
            return .{
                .name = sdShellPathToName(statInfo.comm),
                .path = statInfo.comm,
            };
        }

        if (statInfo.ppid <= 1 or statInfo.ppid == curPid) break;
        curPid = statInfo.ppid;
    }

    return null;
}

test "sdShellPathToName strips leading dash and extracts basename" {
    try std.testing.expectEqualStrings("fish", sdShellPathToName("/usr/bin/fish"));
    try std.testing.expectEqualStrings("fish", sdShellPathToName("-fish"));
    try std.testing.expectEqualStrings("zsh", sdShellPathToName("/data/data/com.termux/files/usr/bin/zsh"));
    try std.testing.expectEqualStrings("unknown", sdShellPathToName(""));
}

test "isKnownShellName matches shells and rejects non-shells" {
    try std.testing.expect(isKnownShellName("fish"));
    try std.testing.expect(isKnownShellName("-fish"));
    try std.testing.expect(isKnownShellName("zsh"));
    try std.testing.expect(isKnownShellName("bash"));
    try std.testing.expect(!isKnownShellName("nvim"));
    try std.testing.expect(!isKnownShellName("proot"));
}

test "readProcStatParent parses current process stat on linux" {
    if (comptime builtin.os.tag != .linux) return;

    var gpa = std.heap.DebugAllocator(.{}){};
    defer _ = gpa.deinit();
    var threadedIo = std.Io.Threaded.init(gpa.allocator(), .{});
    defer threadedIo.deinit();

    const selfPid: i32 = @intCast(std.os.linux.getpid());
    var commBuf: [64]u8 = undefined;
    const statInfo = readProcStatParent(threadedIo.io(), selfPid, &commBuf) orelse return error.TestExpectedEqual;
    try std.testing.expect(statInfo.ppid > 0);
    try std.testing.expect(statInfo.comm.len > 0);
}
