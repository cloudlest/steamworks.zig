const std = @import("std");
const steam = @import("steamworks");

const GameHandler = struct {
    paused: bool = false,
    shutdown_requested: bool = false,

    pub fn onOverlayActivated(self: *GameHandler, payload: steam.raw.GameOverlayActivated_t) void {
        self.paused = payload.m_bActive != 0;
    }

    pub fn onShutdown(self: *GameHandler, _: steam.raw.SteamShutdown_t) void {
        self.shutdown_requested = true;
    }
};

pub fn main() !void {
    var client = try steam.Client.init(.{
        .app_id = .fromInt(480),
        .hook_warnings_to_log = true,
    });
    defer client.deinit();

    var handler: GameHandler = .{};

    var events = client.pollCallbacks();
    defer events.deinit();

    while (events.next()) |event| {
        if (event.id == .game_overlay_activated) {
            const overlay = try event.decode(steam.raw.GameOverlayActivated_t);
            handler.paused = overlay.m_bActive != 0;
        }
    }

    _ = try client.pump(&handler);
    std.log.info("Paused: {}, Shutdown: {}", .{ handler.paused, handler.shutdown_requested });
}
