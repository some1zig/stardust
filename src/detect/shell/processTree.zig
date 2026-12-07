//! Walks /proc parent PIDs to detect an active shell process.

const std = @import("std");
const builtin = @import("builtin");
const linux = std.os.linux;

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
                    .name = sdShellPathToName(exePath),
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

/// Scans a buffer for fish 4.x's rodata layout: "package_name<ver>version".
/// Copies the version into `out` and returns the slice, or null.
fn scanFishVersion(buf: []const u8, out: *[64]u8) ?[]const u8 {
    const lead = "package_name";
    const tail = "version";
    var from: usize = 0;
    while (std.mem.indexOfPos(u8, buf, from, lead)) |p| {
        from = p + 1;
        const s = p + lead.len;
        if (s >= buf.len or !std.ascii.isDigit(buf[s])) continue;

        const window = buf[s..@min(buf.len, s + out.len + tail.len)];
        const e = std.mem.indexOf(u8, window, tail) orelse continue;
        if (e < 5 or e > out.len) continue; // "4.9.3" minimum

        // everything before "version" must look like a version string
        for (window[0..e]) |c| {
            if (!(std.ascii.isAlphanumeric(c) or c == '.' or c == '-' or c == '+' or c == '_'))
                break;
        } else {
            @memcpy(out[0..e], window[0..e]);
            return out[0..e];
        }
    }
    return null;
}

fn scanBashVersion(buf: []const u8, out: *[64]u8) ?[]const u8 {
    const lead = "@(#)Bash version ";
    var from: usize = 0;
    while (std.mem.indexOfPos(u8, buf, from, lead)) |p| {
        from = p + 1;
        const s = p + lead.len;
        if (s >= buf.len or !std.ascii.isDigit(buf[s])) continue;

        var e: usize = 0;
        while (s + e < buf.len and e < out.len) : (e += 1) {
            const c = buf[s + e];
            if (!(std.ascii.isAlphanumeric(c) or c == '.' or c == '-' or c == '+' or c == '_')) break;
        }
        if (e < 3) continue;
        @memcpy(out[0..e], buf[s .. s + e]);
        return out[0..e];
    }
    return null;
}

fn scanZshVersion(buf: []const u8, out: *[64]u8) ?[]const u8 {
    const leads = [_][]const u8{ "zsh-", "zsh " };
    for (leads) |lead| {
        var from: usize = 0;
        while (std.mem.indexOfPos(u8, buf, from, lead)) |p| {
            from = p + 1;
            const s = p + lead.len;
            if (s >= buf.len or !std.ascii.isDigit(buf[s])) continue;

            var e: usize = 0;
            var hasDot = false;
            while (s + e < buf.len and e < out.len) : (e += 1) {
                const c = buf[s + e];
                if (c == '.') hasDot = true;
                if (!(std.ascii.isAlphanumeric(c) or c == '.' or c == '-' or c == '+' or c == '_')) break;
            }
            if (e < 3 or !hasDot) continue;
            @memcpy(out[0..e], buf[s .. s + e]);
            return out[0..e];
        }
    }
    return null;
}

fn scanMkshVersion(buf: []const u8, out: *[64]u8) ?[]const u8 {
    const lead = "@(#)MIRBSD KSH ";
    var from: usize = 0;
    while (std.mem.indexOfPos(u8, buf, from, lead)) |p| {
        from = p + 1;
        const s = p + lead.len;
        if (s >= buf.len) continue;

        var e: usize = 0;
        while (s + e < buf.len and e < out.len) : (e += 1) {
            const c = buf[s + e];
            if (!(std.ascii.isAlphanumeric(c) or c == '.' or c == '-' or c == '+' or c == '_')) break;
        }
        if (e < 2) continue;
        @memcpy(out[0..e], buf[s .. s + e]);
        return out[0..e];
    }
    return null;
}

fn preadExact(fd: i32, buf: []u8, off: usize) bool {
    var done: usize = 0;
    while (done < buf.len) {
        const rc = linux.pread(fd, buf[done..].ptr, buf.len - done, @intCast(off + done));
        if (linux.errno(rc) != .SUCCESS or rc == 0) return false;
        done += rc;
    }
    return true;
}

fn findRodataRange(fd: i32) ?struct { off: usize, size: usize } {
    var ehdr: std.elf.Elf64_Ehdr = undefined;
    if (!preadExact(fd, std.mem.asBytes(&ehdr), 0)) return null;
    if (!std.mem.eql(u8, ehdr.e_ident[0..4], "\x7fELF")) return null;
    if (ehdr.e_ident[std.elf.EI_CLASS] != std.elf.ELFCLASS64) return null;
    if (ehdr.e_shoff == 0 or ehdr.e_shnum == 0) return null;
    if (ehdr.e_shentsize != @sizeOf(std.elf.Elf64_Shdr)) return null;
    if (ehdr.e_shstrndx >= ehdr.e_shnum) return null;

    var shstrHdr: std.elf.Elf64_Shdr = undefined;
    const shstrHdrOff: usize = @intCast(ehdr.e_shoff + @as(u64, ehdr.e_shstrndx) * ehdr.e_shentsize);
    if (!preadExact(fd, std.mem.asBytes(&shstrHdr), shstrHdrOff)) return null;
    if (shstrHdr.sh_size == 0 or shstrHdr.sh_size > 16 * 1024) return null;

    var shstrBuf: [16 * 1024]u8 = undefined;
    const shstrLen: usize = @intCast(shstrHdr.sh_size);
    if (!preadExact(fd, shstrBuf[0..shstrLen], @intCast(shstrHdr.sh_offset))) return null;

    var i: u16 = 0;
    while (i < ehdr.e_shnum) : (i += 1) {
        var shdr: std.elf.Elf64_Shdr = undefined;
        const shdrOff: usize = @intCast(ehdr.e_shoff + @as(u64, i) * ehdr.e_shentsize);
        if (!preadExact(fd, std.mem.asBytes(&shdr), shdrOff)) return null;
        if (shdr.sh_name >= shstrLen) continue;
        const nameEnd = std.mem.indexOfScalarPos(u8, shstrBuf[0..shstrLen], shdr.sh_name, 0) orelse continue;
        if (std.mem.eql(u8, shstrBuf[shdr.sh_name..nameEnd], ".rodata")) {
            return .{ .off = @intCast(shdr.sh_offset), .size = @intCast(shdr.sh_size) };
        }
    }
    return null;
}

fn scanRange(
    fd: i32,
    startOff: usize,
    maxBytes: usize,
    out: *[64]u8,
    scanner: *const fn ([]const u8, *[64]u8) ?[]const u8,
) ?[]const u8 {
    const chunk = 256 * 1024;
    const overlap = 96; // > lead + 64 + tail boundary slack
    var buf: [chunk]u8 = undefined;
    var off: usize = startOff;
    var remaining: usize = maxBytes;

    while (remaining > 0) {
        const toRead = @min(buf.len, remaining);
        const rc = linux.pread(fd, &buf, toRead, @intCast(off));
        if (linux.errno(rc) != .SUCCESS) return null;
        const n: usize = rc;
        if (n == 0) return null;

        if (scanner(buf[0..n], out)) |v| return v;

        if (n < toRead or n <= overlap or remaining <= n) return null;
        const step = n - overlap;
        off += step;
        remaining -= step;
    }
    return null;
}

fn scanExeVersion(
    exePath: []const u8,
    out: *[64]u8,
    scanner: *const fn ([]const u8, *[64]u8) ?[]const u8,
) ?[]const u8 {
    if (comptime builtin.os.tag != .linux) return null;

    var pathZ: [std.fs.max_path_bytes + 1]u8 = undefined;
    if (exePath.len == 0 or exePath.len >= pathZ.len) return null;
    @memcpy(pathZ[0..exePath.len], exePath);
    pathZ[exePath.len] = 0;

    const orc = linux.open(@ptrCast(&pathZ), .{ .ACCMODE = .RDONLY, .CLOEXEC = true }, 0);
    if (linux.errno(orc) != .SUCCESS) return null;
    const fd: i32 = @intCast(orc);
    defer _ = linux.close(fd);

    if (findRodataRange(fd)) |ro| {
        return scanRange(fd, ro.off, ro.size, out, scanner);
    }
    return scanRange(fd, 0, std.math.maxInt(usize), out, scanner);
}

/// Reads the shell version straight out of the shell binary's rodata (no exec).
/// Returns null if the shell or layout isn't recognised.
pub fn sdDetectShellVersion(shellName: []const u8, exePath: []const u8, out: *[64]u8) ?[]const u8 {
    if (std.mem.eql(u8, shellName, "fish")) return scanExeVersion(exePath, out, scanFishVersion);
    if (std.mem.eql(u8, shellName, "bash")) return scanExeVersion(exePath, out, scanBashVersion);
    if (std.mem.eql(u8, shellName, "zsh")) return scanExeVersion(exePath, out, scanZshVersion);
    if (std.mem.eql(u8, shellName, "mksh") or std.mem.eql(u8, shellName, "sh")) {
        return scanExeVersion(exePath, out, scanMkshVersion);
    }
    return null;
}

/// Reads the fish version straight out of the shell binary's rodata (no exec).
/// `exePath` is FoundShell.path. Returns null if the layout isn't recognised,
/// in which case fall back to running `<exe> --version`.
pub fn sdDetectFishVersion(exePath: []const u8, out: *[64]u8) ?[]const u8 {
    return scanExeVersion(exePath, out, scanFishVersion);
}

test "scanFishVersion finds fish 4.x rodata layout" {
    var out: [64]u8 = undefined;
    const blob = "xxBadArgTypeFmtpackage_name4.9.3versionfish-versionyy";
    const v = scanFishVersion(blob, &out) orelse return error.TestExpectedEqual;
    try std.testing.expectEqualStrings("4.9.3", v);

    const git = "package_name4.0.2-12-gabc123version";
    try std.testing.expectEqualStrings("4.0.2-12-gabc123", scanFishVersion(git, &out).?);

    try std.testing.expect(scanFishVersion("package_namefoo", &out) == null);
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
