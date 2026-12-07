// astrom: ROM detection from Android properties.

const std = @import("std");
const nyx = @import("nyx");
const root = @import("../root.zig");

var romBuf: [92]u8 = undefined;

pub const Rom = struct {
    name: ?[]const u8 = null,
    version: ?[]const u8 = null,
};

fn trimZeros(version: []const u8) []const u8 {
    var result = version;
    while (result.len > 2 and result[result.len - 2] == '.' and result[result.len - 1] == '0') {
        result = result[0 .. result.len - 2];
    }
    return result;
}

pub fn detect(_: std.Io, buf: *[92]u8) Rom {
    const raw = nyx.readProp("ro.build.version.oplusrom.display", buf) catch {
        // TEMP DEBUG
        //std.debug.print("oplusrom.display error: {s}\n", .{@errorName(e)});
        return .{};
    };
    //std.debug.print("oplusrom.display raw: '{s}' len={d}\n", .{ raw, raw.len });
    const ver = trimZeros(raw);
    //std.debug.print("trimmed: '{s}' len={d}\n", .{ ver, ver.len });
    if (ver.len > 0) return .{ .name = "ColorOS", .version = ver };
    return .{};
}

fn detectRom() Rom {
    const io = root.ioHandle orelse return .{};
    return detect(io, &romBuf);
}

pub fn sdDetectRomString() ?[]const u8 {
    return detectRom().name orelse null;
}

pub fn sdDetectRomVersion() ?usize {
    return std.fmt.parseInt(usize, detectRom().version orelse "", 10) catch return null;
}
