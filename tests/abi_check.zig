const std = @import("std");
const raw = @import("raw");

const abi_targets = [_]struct { triple: []const u8, pack: usize }{
    .{ .triple = "x86_64-linux-gnu", .pack = 4 },
    .{ .triple = "aarch64-macos", .pack = 4 },
    .{ .triple = "x86_64-windows-gnu", .pack = 8 },
};

const checked_structs = [_]struct { name: []const u8, T: type, uses_platform_pack: bool }{
    .{ .name = "CallbackMsg_t", .T = raw.CallbackMsg_t, .uses_platform_pack = true },
    .{ .name = "ValvePackingSentinel_t", .T = raw.ValvePackingSentinel_t, .uses_platform_pack = true },
    .{ .name = "SteamNetworkingIPAddr", .T = raw.SteamNetworkingIPAddr, .uses_platform_pack = false },
    .{ .name = "SteamNetworkingIdentity", .T = raw.SteamNetworkingIdentity, .uses_platform_pack = false },
    .{ .name = "SteamIPAddress_t", .T = raw.SteamIPAddress_t, .uses_platform_pack = false },
    .{ .name = "InputDigitalActionData_t", .T = raw.InputDigitalActionData_t, .uses_platform_pack = false },
    .{ .name = "InputAnalogActionData_t", .T = raw.InputAnalogActionData_t, .uses_platform_pack = false },
    .{ .name = "GameOverlayActivated_t", .T = raw.GameOverlayActivated_t, .uses_platform_pack = true },
    .{ .name = "LobbyCreated_t", .T = raw.LobbyCreated_t, .uses_platform_pack = true },
    .{ .name = "LobbyEnter_t", .T = raw.LobbyEnter_t, .uses_platform_pack = true },
    .{ .name = "SteamAPICallCompleted_t", .T = raw.SteamAPICallCompleted_t, .uses_platform_pack = true },
    .{ .name = "UserStatsReceived_t", .T = raw.UserStatsReceived_t, .uses_platform_pack = true },
    .{ .name = "SteamUGCQueryCompleted_t", .T = raw.SteamUGCQueryCompleted_t, .uses_platform_pack = true },
    .{ .name = "SteamNetworkingMessage_t", .T = raw.SteamNetworkingMessage_t, .uses_platform_pack = false },
    .{ .name = "LeaderboardEntry_t", .T = raw.LeaderboardEntry_t, .uses_platform_pack = true },
    .{ .name = "SteamPartyBeaconLocation_t", .T = raw.SteamPartyBeaconLocation_t, .uses_platform_pack = true },
    .{ .name = "SteamUGCDetails_t", .T = raw.SteamUGCDetails_t, .uses_platform_pack = true },
    .{ .name = "SteamParamStringArray_t", .T = raw.SteamParamStringArray_t, .uses_platform_pack = true },
    .{ .name = "P2PSessionConnectFail_t", .T = raw.P2PSessionConnectFail_t, .uses_platform_pack = true },
    .{ .name = "GameConnectedChatLeave_t", .T = raw.GameConnectedChatLeave_t, .uses_platform_pack = true },
    .{ .name = "GSClientGroupStatus_t", .T = raw.GSClientGroupStatus_t, .uses_platform_pack = true },
    .{ .name = "SteamNetConnectionStatusChangedCallback_t", .T = raw.SteamNetConnectionStatusChangedCallback_t, .uses_platform_pack = true },
    .{ .name = "SteamNetworkingMessagesSessionRequest_t", .T = raw.SteamNetworkingMessagesSessionRequest_t, .uses_platform_pack = false },
    .{ .name = "SteamNetworkingMessagesSessionFailed_t", .T = raw.SteamNetworkingMessagesSessionFailed_t, .uses_platform_pack = false },
    .{ .name = "LobbyChatMsg_t", .T = raw.LobbyChatMsg_t, .uses_platform_pack = true },
    .{ .name = "LobbyMatchList_t", .T = raw.LobbyMatchList_t, .uses_platform_pack = true },
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;

    var args = try init.minimal.args.iterateAllocator(gpa);
    defer args.deinit();
    _ = args.next();

    const sdk_root = args.next() orelse {
        std.log.info(
            "Skipping C++ ABI check because -Dsteamworks_sdk=/path/to/sdk was not provided.",
            .{},
        );
        return;
    };

    const include_dir = try std.fs.path.join(gpa, &.{ sdk_root, "public" });
    defer gpa.free(include_dir);

    const include_flag = try gpa.print("-I{s}", .{include_dir});
    defer gpa.free(include_flag);

    const cwd = std.Io.Dir.cwd();

    for (abi_targets) |target| {
        const cpp_src = try emitStaticAssertCpp(gpa, target.pack);
        defer gpa.free(cpp_src);

        const out_path = try gpa.print(".zig-cache/steamworks_abi_check_{s}.cpp", .{target.triple});
        defer gpa.free(out_path);
        const obj_path = try gpa.print(".zig-cache/steamworks_abi_check_{s}.o", .{target.triple});
        defer gpa.free(obj_path);

        try cwd.writeFile(io, .{ .sub_path = out_path, .data = cpp_src });

        const result = try std.process.run(gpa, io, .{
            .argv = &.{
                "zig",
                "c++",
                "-std=c++17",
                "-c",
                "-target",
                target.triple,
                include_flag,
                out_path,
                "-o",
                obj_path,
            },
        });
        defer gpa.free(result.stdout);
        defer gpa.free(result.stderr);

        switch (result.term) {
            .exited => |code| if (code != 0) {
                std.log.err("ABI check failed for target {s}:\n{s}", .{ target.triple, result.stderr });
                return error.AbiCheckFailed;
            },
            else => {
                std.log.err("ABI check terminated abnormally for target {s}", .{target.triple});
                return error.AbiCheckFailed;
            },
        }
    }
}

fn emitStaticAssertCpp(gpa: std.mem.Allocator, pack: usize) ![]u8 {
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    const w = &out.writer;

    try w.writeAll("#include <cstddef>\n");
    try w.writeAll("#include <cstdint>\n");
    try w.writeAll("#include \"steam/steam_api.h\"\n");
    try w.writeAll("#include \"steam/steam_gameserver.h\"\n");
    try w.writeAll("#include \"steam/isteamnetworkingsockets.h\"\n");
    try w.writeAll("#include \"steam/isteamnetworkingmessages.h\"\n\n");

    inline for (checked_structs) |entry| {
        const T = entry.T;
        const struct_info = @typeInfo(T).@"struct";
        if (!entry.uses_platform_pack or pack == raw.platform_pack) {
            const size = @sizeOf(T);
            try w.print(
                "static_assert(sizeof({s}) == {d}, \"sizeof({s}) mismatch\");\n",
                .{ entry.name, size, entry.name },
            );

            inline for (struct_info.field_names) |field_name| {
                const offset = @offsetOf(T, field_name);
                try w.print(
                    "static_assert(offsetof({s}, {s}) == {d}, \"offsetof({s}, {s}) mismatch\");\n",
                    .{ entry.name, field_name, offset, entry.name, field_name },
                );
            }
        } else {
            // Recompute layout using target pack boundary while preserving per-field align(1) overrides.
            var offset: usize = 0;
            var max_align: usize = 1;
            inline for (struct_info.field_names, struct_info.field_types, 0..) |field_name, F, i| {
                const existing_align = struct_info.field_attrs[i].@"align" orelse @alignOf(F);
                const field_align = if (existing_align == 1) 1 else @min(@alignOf(F), pack);
                if (field_align > max_align) max_align = field_align;
                offset = std.mem.alignForward(usize, offset, field_align);
                try w.print(
                    "static_assert(offsetof({s}, {s}) == {d}, \"offsetof({s}, {s}) mismatch\");\n",
                    .{ entry.name, field_name, offset, entry.name, field_name },
                );
                offset += @sizeOf(F);
            }
            const total_size = std.mem.alignForward(usize, offset, max_align);
            try w.print(
                "static_assert(sizeof({s}) == {d}, \"sizeof({s}) mismatch\");\n",
                .{ entry.name, total_size, entry.name },
            );
        }
    }

    return out.toOwnedSlice();
}
