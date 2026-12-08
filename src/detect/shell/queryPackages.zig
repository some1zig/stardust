const std = @import("std");

pub fn detectWithDpkg(init: std.process.Init, name: []const u8, outBuf: []u8) ?[]const u8 {
    const prefix = init.environ_map.get("PREFIX").?;
    const pkgManager = "dpkg"; // Termux defaults to dpkg (pkg).
    // but im gonna add pacman for edge cases and since i use pacman myself..
    var pathBuf: [128]u8 = undefined;
    const filePath = std.fmt.bufPrint(&pathBuf, "{s}/{s}/{s}/status", .{ prefix, "var/lib", pkgManager }) catch unreachable;
    const status = std.Io.Dir.cwd().openFile(init.io, filePath, .{}) catch unreachable;
    defer status.close(init.io);
    var inTarget = false;
    var readBuf: [1024 * 64]u8 = undefined;
    var fileReader = status.reader(init.io, &readBuf);
    const reader = &fileReader.interface;
    var shellBuf: [30]u8 = undefined;
    if (std.mem.eql(u8, pkgManager, "dpkg")) {
        while (reader.takeDelimiter('\n') catch null) |currentLine| {
            if (std.mem.startsWith(u8, currentLine, std.fmt.bufPrint(&shellBuf, "Package: {s}", .{name}) catch unreachable)) {
                inTarget = true;
            }
            if (std.mem.startsWith(u8, currentLine, "Version") and inTarget) {
                const versionString = std.mem.trimStart(u8, currentLine, "Version: ");
                const trimmed = std.mem.trim(u8, versionString, "\n\r\t ");
                if (trimmed.len > outBuf.len) return null;
                @memcpy(outBuf[0..trimmed.len], trimmed);
                return outBuf[0..trimmed.len];
            }
        }
    }
    return null;
}
pub fn detectWithPacman(init: std.process.Init, name: []const u8) ?[]const u8 {
    const prefix = init.environ_map.get("PREFIX") orelse return null;
    var pathBuf: [256]u8 = undefined;
    const localPath = std.fmt.bufPrint(&pathBuf, "{s}/var/lib/pacman/local", .{prefix}) catch return null;
    var localDir = std.Io.Dir.cwd().openDir(init.io, localPath, .{ .iterate = true }) catch return null;
    defer localDir.close(init.io);

    var iter = localDir.iterate();
    while (iter.next(init.io) catch return null) |entry| {
        if (entry.kind != .directory) continue;
        if (!std.mem.startsWith(u8, entry.name, name)) continue;
        if (entry.name.len <= name.len or entry.name[name.len] != '-') continue;

        var descPathBuf: [512]u8 = undefined;
        const descPath = std.fmt.bufPrint(&descPathBuf, "{s}/{s}/desc", .{ localPath, entry.name }) catch continue;
        const descFile = std.Io.Dir.cwd().openFile(init.io, descPath, .{}) catch continue;
        defer descFile.close(init.io);

        var readBuf: [4096]u8 = undefined;
        var fileReader = descFile.reader(init.io, &readBuf);
        const reader = &fileReader.interface;

        var readingName = false;
        var readingVersion = false;
        var nameMatched = false;

        while (reader.takeDelimiter('\n') catch null) |line| {
            const trimmed = std.mem.trim(u8, line, "\r\t ");
            if (readingName) {
                nameMatched = std.mem.eql(u8, trimmed, name);
                readingName = false;
            } else if (readingVersion) {
                if (nameMatched) {
                    std.debug.print("{s} -> {s}\n", .{ name, trimmed });
                    return null;
                }
                readingVersion = false;
            } else if (std.mem.eql(u8, trimmed, "%NAME%")) {
                readingName = true;
            } else if (std.mem.eql(u8, trimmed, "%VERSION%")) {
                readingVersion = true;
            }
        }
    }
    return null;
}
