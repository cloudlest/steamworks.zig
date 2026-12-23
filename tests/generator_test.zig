const std = @import("std");
const gen = @import("gen");

const fixture_json = @embedFile("fixtures/mini_steam_api.json");

test "generator maps size_t to usize and deduplicates enum aliases" {
    const allocator = std.testing.allocator;

    const output = try gen.generateRawZig(allocator, fixture_json, .{ .mode = .extern_link });
    defer allocator.free(output);

    try std.testing.expect(std.mem.indexOf(u8, output, "pub const size_t = usize;") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "pub const size_t = isize;") == null);

    try std.testing.expect(std.mem.indexOf(u8, output, "k_EResultOK = 1,") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "pub const k_EResultOKAlias: @This() = .k_EResultOK;") != null);
}

test "generator emits opaque interfaces and explicit packing alignment" {
    const allocator = std.testing.allocator;

    const output = try gen.generateRawZig(allocator, fixture_json, .{ .mode = .extern_link });
    defer allocator.free(output);

    try std.testing.expect(std.mem.indexOf(u8, output, "pub const ISteamUser = opaque {") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "pub const interface_version: [:0]const u8 = \"SteamUser023\";") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "pub const ISteamClient = opaque {") != null);

    try std.testing.expect(std.mem.indexOf(u8, output, "m_port: uint16 align(fieldAlign(uint16, 1)),") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "m_u64: uint64 align(fieldAlign(uint64, platform_pack)),") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "m_ulSteamIDLobby: uint64 align(fieldAlign(uint64, platform_pack)),") != null);
}

test "generator supports vtable-only mode without extern declarations" {
    const allocator = std.testing.allocator;

    const vtable_out = try gen.generateRawZig(allocator, fixture_json, .{ .mode = .vtable_only });
    defer allocator.free(vtable_out);

    try std.testing.expect(std.mem.indexOf(u8, vtable_out, "pub const has_extern_links: bool = false;") != null);
    try std.testing.expect(std.mem.indexOf(u8, vtable_out, "pub const VTable = struct {") != null);
    try std.testing.expect(std.mem.indexOf(u8, vtable_out, "pub extern \"c\" fn") == null);

    const extern_out = try gen.generateRawZig(allocator, fixture_json, .{ .mode = .extern_link });
    defer allocator.free(extern_out);

    try std.testing.expect(std.mem.indexOf(u8, extern_out, "pub const has_extern_links: bool = true;") != null);
    try std.testing.expect(std.mem.indexOf(u8, extern_out, "pub extern \"c\" fn SteamAPI_InitFlat(") != null);
    try std.testing.expect(std.mem.indexOf(u8, extern_out, "pub fn linkedVTable() VTable") != null);
}

test "generator output is byte-for-byte deterministic" {
    const allocator = std.testing.allocator;

    const first = try gen.generateRawZig(allocator, fixture_json, .{ .mode = .extern_link });
    defer allocator.free(first);

    const second = try gen.generateRawZig(allocator, fixture_json, .{ .mode = .extern_link });
    defer allocator.free(second);

    try std.testing.expectEqualStrings(first, second);
}

test "header scanner detects pragma pack(push, 1) structs" {
    const allocator = std.testing.allocator;

    const sample_header =
        \\#pragma pack(push, 1)
        \\struct CustomPackedPacket_t {
        \\    uint8 kind;
        \\    uint64 value;
        \\};
        \\#pragma pack(pop)
        \\struct NaturallyAligned_t {
        \\    uint8 kind;
        \\    uint64 value;
        \\};
    ;

    var found: std.ArrayList([]const u8) = .empty;
    defer {
        for (found.items) |name| allocator.free(name);
        found.deinit(allocator);
    }

    try gen.scanPackOneHeader(allocator, sample_header, &found);

    try std.testing.expectEqual(@as(usize, 1), found.items.len);
    try std.testing.expectEqualStrings("CustomPackedPacket_t", found.items[0]);
}
