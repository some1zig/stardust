const std = @import("std");
const root = @import("../../root.zig");
const nyx = root.nyx;

var out: [92]u8 = undefined;
var buf: [200]u8 = undefined; // 200 bytes should be enough since its a small string "Andreno840v2"

pub fn sdDetectGraphicsString() ?[]const u8 {
    // /sys/class/kgsl/kgsl-3d0/gpu_model
    // is Snapdragon specific
    const io = root.ioHandle.?;
    var manufacturer: []const u8 = "Something";
    if (nyx.readProp("ro.soc.manufacturer", &out)) |manufac| {
        manufacturer = manufac;
    } else |_| {
        @panic("HOW IS THIS EVEN POSSIBLE");
    }
    if (std.mem.eql(u8, manufacturer, "QTI")) {
        const read = std.Io.Dir.cwd().readFile(io, "/sys/class/kgsl/kgsl-3d0/gpu_model", &buf);
        if (read) |gfx| {
            return std.mem.trimEnd(u8, gfx, "\r\n\t ");
        } else |_| {
            return null;
        }
    }
    return null;
}
