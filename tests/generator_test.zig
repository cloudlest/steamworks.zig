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

test "generator handles signed hex constants, nested enums, and struct methods" {
    const allocator = std.testing.allocator;

    const sample_json =
        \\{
        \\  "typedefs": [],
        \\  "consts": [
        \\    { "constname": "HSERVERQUERY_INVALID", "consttype": "int", "constval": "0xffffffff" }
        \\  ],
        \\  "enums": [],
        \\  "structs": [
        \\    {
        \\      "struct": "SteamNetworkingIPAddr",
        \\      "consts": [
        \\        { "constname": "k_cchMaxString", "consttype": "int", "constval": "48" }
        \\      ],
        \\      "fields": [
        \\        { "fieldname": "m_ipv6", "fieldtype": "uint8 [16]" },
        \\        { "fieldname": "m_port", "fieldtype": "uint16" }
        \\      ],
        \\      "methods": [
        \\        {
        \\          "methodname": "Clear",
        \\          "methodname_flat": "SteamAPI_SteamNetworkingIPAddr_Clear",
        \\          "params": [],
        \\          "returntype": "void"
        \\        }
        \\      ]
        \\    }
        \\  ],
        \\  "callback_structs": [
        \\    {
        \\      "struct": "IPCFailure_t",
        \\      "callback_id": 117,
        \\      "fields": [
        \\        { "fieldname": "m_eFailureType", "fieldtype": "uint8" }
        \\      ],
        \\      "enums": [
        \\        {
        \\          "enumname": "EFailureType",
        \\          "values": [
        \\            { "name": "k_EFailureFlushedCallbackQueue", "value": "0" },
        \\            { "name": "k_EFailurePipeFail", "value": "1" }
        \\          ]
        \\        }
        \\      ]
        \\    }
        \\  ],
        \\  "interfaces": [
        \\    {
        \\      "classname": "ISteamHTMLSurface",
        \\      "enums": [
        \\        {
        \\          "enumname": "EHTMLMouseCursor",
        \\          "values": [
        \\            { "name": "dc_user", "value": "0" },
        \\            { "name": "dc_none", "value": "1" }
        \\          ]
        \\        }
        \\      ],
        \\      "methods": []
        \\    }
        \\  ]
        \\}
    ;

    const output = try gen.generateRawZig(allocator, sample_json, .{ .mode = .vtable_only });
    defer allocator.free(output);

    try std.testing.expect(std.mem.indexOf(u8, output, "pub const HSERVERQUERY_INVALID: c_int = @bitCast(@as(u32, 0xffffffff));") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "pub const IPCFailure_t_EFailureType = enum(c_int) {") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "pub const ISteamHTMLSurface_EHTMLMouseCursor = enum(c_int) {") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "SteamAPI_SteamNetworkingIPAddr_Clear: ?*const fn (self: *SteamNetworkingIPAddr) callconv(.c) void = null,") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "    pub const k_cchMaxString: c_int = 48;") != null);

    const pack_array_json =
        \\{
        \\  "typedefs": [],
        \\  "consts": [],
        \\  "enums": [],
        \\  "structs": [],
        \\  "callback_structs": [
        \\    {
        \\      "struct": "FriendsEnumerateFollowingList_t",
        \\      "callback_id": 346,
        \\      "fields": [
        \\        { "fieldname": "m_eResult", "fieldtype": "EResult" },
        \\        { "fieldname": "m_rgSteamID", "fieldtype": "CSteamID [50]" }
        \\      ]
        \\    }
        \\  ],
        \\  "interfaces": []
        \\}
    ;
    const pack_out = try gen.generateRawZig(allocator, pack_array_json, .{ .mode = .vtable_only });
    defer allocator.free(pack_out);
    try std.testing.expect(std.mem.indexOf(u8, pack_out, "m_rgSteamID: [50]CSteamID align(1),") != null);
}

fn touchDecls(comptime T: type, comptime depth: usize) void {
    @setEvalBranchQuota(1_000_000);
    if (depth == 0) return;
    const raw = @import("raw");
    const ti = @typeInfo(T);
    switch (ti) {
        .@"struct" => |s| {
            inline for (s.decl_names) |name| {
                if (!raw.has_extern_links and std.mem.eql(u8, name, "linked")) continue;
                const val = @field(T, name);
                _ = &val;
                if (@TypeOf(val) == type and @typeInfo(val) == .@"struct") {
                    touchDecls(val, depth - 1);
                }
            }
        },
        else => {},
    }
}

test "all public declarations in raw and steamworks compile cleanly" {
    const raw = @import("raw");
    const steamworks = @import("steamworks");
    comptime {
        touchDecls(raw, 2);
        touchDecls(steamworks, 3);
    }
}
