//! Reads an Android system property straight from /dev/__properties__.

const std = @import("std");
const nyx = @import("nyx");
const root = @import("../../root.zig");

const socMapBytes = @embedFile("map.zon");

pub const SocInfo = struct {
    nameCn: []const u8,
    nameEn: []const u8,
};

const SocMapFile = struct {
    processors: std.StringHashMapUnmanaged(SocInfo) = .{},
};

pub const Error = error{
    CannotOpenPropertyInfo,
    CannotMapPropertyInfo,
    UnknownPropertyInfoFormat,
    PropertyNotInTrie,
    ContextOutOfRange,
    ContextNameTooLong,
    CannotOpenContextFile,
    CannotMapContextFile,
    NotAPropArea,
    PropertyNotFound,
};

const socMap = blk: {
    @setEvalBranchQuota(100_000);
    const parsed = std.zon.parse.fromSlice(
        SocMapFile,
        std.heap.page_allocator,
        socMapBytes,
        null,
        .{},
    ) catch @compileError("Failed to parse map.zon");

    var kvsBuf: [256]struct { []const u8, SocInfo } = undefined;
    var count: usize = 0;
    var it = parsed.processors.iterator();
    while (it.next()) |entry| {
        kvsBuf[count] = .{ entry.key_ptr.*, entry.value_ptr.* };
        count += 1;
    }
    break :blk std.StaticStringMap(SocInfo).initComptime(kvsBuf[0..count]);
};

pub fn sdSocModelToInfo(modelName: []const u8) ?SocInfo {
    return socMap.get(modelName);
}

pub fn sdSocModelToName(modelName: []const u8) ?[]const u8 {
    const info = socMap.get(modelName) orelse return null;
    return info.nameEn;
}

/// Reads SoC info via /dev/__properties__ and returns marketing name.
/// Falls back to the raw property value if not found in map.zon.
pub fn sdDetectSocString() ?[]const u8 {
    _ = root.ioHandle orelse return null;
    const S = struct {
        var buf: [92]u8 = undefined;
    };
    const out = &S.buf;
    if (nyx.readProp("ro.product.oplus.cpuinfo", out)) |raw| {
        if (sdSocModelToName(raw)) |mapped| return mapped;
        return raw;
    } else |_| {}

    const raw2 = nyx.readProp("ro.soc.model", out) catch return null;
    var clean = raw2;
    if (clean.len > 0 and clean[clean.len - 1] == 'P') {
        clean = clean[0 .. clean.len - 1];
    }
    if (sdSocModelToName(clean)) |mapped| return mapped;
    return clean;
}
