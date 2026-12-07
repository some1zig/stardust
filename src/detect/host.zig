const std = @import("std");
const nyx = @import("nyx");
const root = @import("../root.zig");

var modelBuf: [92]u8 = undefined;
var marketBuf: [92]u8 = undefined;

pub const Device = struct {
    model: ?[]const u8 = null,
    marketingName: ?[]const u8 = null,
};

pub fn detectDevice(_: std.Io, marketOut: *[92]u8, modelOut: *[92]u8) Device {
    var d: Device = .{};
    if (nyx.readProp("ro.vendor.oplus.market.name", marketOut)) |raw| {
        d.marketingName = raw;
    } else |_| {
        if (nyx.readProp("ro.vendor.oplus.market.enname", marketOut)) |raw| {
            d.marketingName = raw;
        } else |_| {}
    }
    if (nyx.readProp("ro.product.model", modelOut)) |raw| {
        d.model = raw;
    } else |_| {
        if (nyx.readProp("ro.product.name", modelOut)) |raw| {
            d.model = raw;
        } else |_| {}
    }
    return d;
}

fn getDevice() Device {
    const io = root.ioHandle orelse return .{};
    return detectDevice(io, &marketBuf, &modelBuf);
}

pub fn sdDetectDeviceModelString() ?[]const u8 {
    return getDevice().model orelse null;
}

pub fn sdDetectDeviceMarketingString() ?[]const u8 {
    return getDevice().marketingName orelse null;
}
