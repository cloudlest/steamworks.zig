const std = @import("std");
const raw = @import("raw");
const abi_options = @import("abi_options");

const abi_targets = [_][]const u8{
    "x86_64-linux-gnu",
    "aarch64-macos",
    "x86_64-windows-msvc",
};

const checked_structs = [_]struct { name: []const u8, T: type }{
    .{ .name = "CallbackMsg_t", .T = raw.CallbackMsg_t },
    .{ .name = "ValvePackingSentinel_t", .T = raw.ValvePackingSentinel_t },
    .{ .name = "SteamNetworkingIPAddr", .T = raw.SteamNetworkingIPAddr },
    .{ .name = "SteamNetworkingIdentity", .T = raw.SteamNetworkingIdentity },
    .{ .name = "SteamIPAddress_t", .T = raw.SteamIPAddress_t },
    .{ .name = "InputDigitalActionData_t", .T = raw.InputDigitalActionData_t },
    .{ .name = "InputAnalogActionData_t", .T = raw.InputAnalogActionData_t },
    .{ .name = "GameOverlayActivated_t", .T = raw.GameOverlayActivated_t },
    .{ .name = "LobbyCreated_t", .T = raw.LobbyCreated_t },
    .{ .name = "LobbyEnter_t", .T = raw.LobbyEnter_t },
    .{ .name = "SteamAPICallCompleted_t", .T = raw.SteamAPICallCompleted_t },
    .{ .name = "UserStatsReceived_t", .T = raw.UserStatsReceived_t },
    .{ .name = "SteamUGCQueryCompleted_t", .T = raw.SteamUGCQueryCompleted_t },
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;

    const sdk_root = abi_options.steamworks_sdk orelse {
        std.log.info(
            "Skipping C++ ABI check because -Dsteamworks_sdk=/path/to/sdk was not provided.",
            .{},
        );
        return;
    };

    const include_dir = try std.fs.path.join(gpa, &.{ sdk_root, "public" });
    defer gpa.free(include_dir);

    const cpp_src = try emitStaticAssertCpp(gpa);
    defer gpa.free(cpp_src);

    const cwd = std.Io.Dir.cwd();
    const out_path = ".zig-cache/steamworks_abi_check.cpp";
    try cwd.writeFile(io, .{ .sub_path = out_path, .data = cpp_src });

    for (abi_targets) |triple| {
        const target_flag = try gpa.print("-target", .{});
        defer gpa.free(target_flag);

        const include_flag = try gpa.print("-I{s}", .{include_dir});
        defer gpa.free(include_flag);

        const result = try std.process.run(gpa, io, .{
            .argv = &.{
                "zig",
                "c++",
                "-std=c++17",
                "-fsyntax-only",
                target_flag,
                triple,
                include_flag,
                out_path,
            },
        });
        defer gpa.free(result.stdout);
        defer gpa.free(result.stderr);

        switch (result.term) {
            .exited => |code| if (code != 0) {
                std.log.err("ABI check failed for target {s}:\n{s}", .{ triple, result.stderr });
                return error.AbiCheckFailed;
            },
            else => {
                std.log.err("ABI check terminated abnormally for target {s}", .{triple});
                return error.AbiCheckFailed;
            },
        }
    }
}

fn emitStaticAssertCpp(gpa: std.mem.Allocator) ![]u8 {
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    const w = &out.writer;

    try w.writeAll("#include <cstddef>\n");
    try w.writeAll("#include <cstdint>\n");
    try w.writeAll("#include \"steam/steam_api.h\"\n\n");

    inline for (checked_structs) |entry| {
        const T = entry.T;
        const size = @sizeOf(T);
        try w.print(
            "static_assert(sizeof({s}) == {d}, \"sizeof({s}) mismatch\");\n",
            .{ entry.name, size, entry.name },
        );

        const struct_info = @typeInfo(T).@"struct";
        inline for (struct_info.field_names) |field_name| {
            const offset = @offsetOf(T, field_name);
            try w.print(
                "static_assert(offsetof({s}, {s}) == {d}, \"offsetof({s}, {s}) mismatch\");\n",
                .{ entry.name, field_name, offset, entry.name, field_name },
            );
        }
    }

    return out.toOwnedSlice();
}
