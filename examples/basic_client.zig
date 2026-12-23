const std = @import("std");
const steam = @import("steamworks");

pub fn main() !void {
    var err_msg_buf: [1024]u8 = @splat(0);

    var client = steam.Client.init(.{
        .app_id = .fromInt(480),
        .restart_if_necessary = true,
        .hook_warnings_to_log = true,
        .err_msg_buf = &err_msg_buf,
    }) catch |err| {
        const msg = std.mem.sliceTo(&err_msg_buf, 0);
        std.log.err("Steam initialization failed ({s}): {s}", .{ @errorName(err), msg });
        return;
    };
    defer client.deinit();

    const user = client.user();
    const friends = client.friends();

    std.log.info(
        "Logged on as {s} ({f}), level {d}",
        .{ friends.getPersonaName(), user.getSteamId(), user.getPlayerSteamLevel() },
    );

    var ticket_buf: [1024]u8 = undefined;
    const ticket = try user.getAuthSessionTicket(&ticket_buf, null);
    defer user.cancelAuthTicket(ticket.handle);

    std.log.info("Acquired auth ticket ({d} bytes)", .{ticket.bytes.len});
}
