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

const RomProp = struct {
    prop: [:0]const u8,
    name: []const u8,
};

const romProps = [_]RomProp{
    .{ .prop = "ro.mi.os.version.name", .name = "HyperOS" },
    .{ .prop = "ro.miui.ui.version.name", .name = "MIUI" },
    .{ .prop = "ro.oxygen.version", .name = "OxygenOS" },
    .{ .prop = "ro.build.version.oneui", .name = "One UI" },
    .{ .prop = "ro.build.version.magic", .name = "MagicOS" },
    .{ .prop = "hw_sc.build.platform.version", .name = "HarmonyOS" },
    .{ .prop = "ro.build.version.emui", .name = "EMUI" },
    .{ .prop = "ro.lineage.version", .name = "LineageOS" },
    .{ .prop = "ro.build.version.release", .name = "Android" },
};

fn detectOplusName(brandBuf: *[92]u8, ver: []const u8) []const u8 {
    const brand = nyx.readProp("ro.product.brand", brandBuf) catch return "ColorOS";
    if (std.ascii.eqlIgnoreCase(brand, "realme")) return "realme UI";
    if (std.ascii.eqlIgnoreCase(brand, "OnePlus")) {
        // OxygenOS ended at 16, 17+ is ColorOS
        if (parseMajorVersion(ver) orelse 0 > 16) return "ColorOS";
        return "OxygenOS";
    }
    return "ColorOS";
}
pub fn detect(_: std.Io, buf: *[92]u8) Rom {
    if (nyx.readProp("ro.build.version.oplusrom.display", buf)) |raw| {
        const ver = trimZeros(raw);
        if (ver.len > 0) {
            var brandBuf: [92]u8 = undefined;
            return .{ .name = detectOplusName(&brandBuf, ver), .version = ver };
        }
    } else |_| {}

    for (romProps) |entry| {
        if (nyx.readProp(entry.prop, buf)) |raw| {
            const ver = trimZeros(raw);
            if (ver.len > 0) return .{ .name = entry.name, .version = ver };
        } else |_| {}
    }

    return .{};
}

fn detectRom() Rom {
    const io = root.ioHandle orelse return .{};
    return detect(io, &romBuf);
}

pub fn sdDetectRomString() ?[]const u8 {
    return detectRom().name orelse null;
}

fn parseMajorVersion(ver: []const u8) ?usize {
    var i: usize = 0;
    while (i < ver.len and !std.ascii.isDigit(ver[i])) : (i += 1) {}
    if (i == ver.len) return null;
    var j = i;
    while (j < ver.len and std.ascii.isDigit(ver[j])) : (j += 1) {}
    return std.fmt.parseInt(usize, ver[i..j], 10) catch null;
}

pub fn sdDetectRomVersion() ?usize {
    const ver = detectRom().version orelse return null;
    return parseMajorVersion(ver);
}

test "parseMajorVersion" {
    try std.testing.expectEqual(@as(?usize, 3), parseMajorVersion("HyperOS 3"));
    try std.testing.expectEqual(@as(?usize, 2), parseMajorVersion("OS2.0"));
    try std.testing.expectEqual(@as(?usize, 15), parseMajorVersion("15"));
    try std.testing.expectEqual(@as(?usize, null), parseMajorVersion(""));
}
