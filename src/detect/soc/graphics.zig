const std = @import("std");
const root = @import("../../root.zig");
const nyx = root.nyx;

var out: [92]u8 = undefined;
var buf: [200]u8 = undefined; // 200 bytes should be enough since its a small string "Andreno840v2"

pub fn sdDetectGraphicsString() []const u8 {
    // /sys/class/kgsl/kgsl-3d0/gpu_model
    // is Snapdragon specific
    const io = root.ioHandle.?;
    const graphics = "Integrated Graphics";<F10>
    if (std.mem.eql(u8, nyx.readProp("ro.soc.manufacturer", &out), "QTI")) {
        const read = std.Io.Dir.cwd().readFile(io, "/sys/class/kgsl/kgsl-3d0/gpu_model", &buf);
        if (read) |gfx| {
            return gfx;
        }
    }
    return graphics;
}
