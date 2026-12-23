const std = @import("std");
const steam = @import("steamworks");

const LobbyState = struct {
    lobby_id: steam.LobbyId = .invalid,
    failed: bool = false,

    pub fn onLobbyCreated(self: *LobbyState, result: steam.SteamError!steam.raw.LobbyCreated_t) void {
        const created = result catch {
            self.failed = true;
            return;
        };
        if (created.m_eResult == .k_EResultOK) {
            self.lobby_id = steam.LobbyId.fromInt(created.m_ulSteamIDLobby);
        } else {
            self.failed = true;
        }
    }
};

pub fn main() !void {
    var client = try steam.Client.init(.{
        .app_id = .fromInt(480),
    });
    defer client.deinit();

    const matchmaking = client.matchmaking();
    const create_call = try matchmaking.createLobby(.k_ELobbyTypePublic, 4);

    var tracker = steam.FixedCallTracker(8).init();
    var state: LobbyState = .{};
    try tracker.register(steam.raw.LobbyCreated_t, create_call, &state, LobbyState.onLobbyCreated);

    var events = client.pollCallbacks();
    defer events.deinit();

    while (events.next()) |event| {
        if (event.id == .api_call_completed) {
            const completed = try event.decode(steam.raw.SteamAPICallCompleted_t);
            _ = tracker.handleCompleted(client.backend(), client.pipe, completed);
        }
    }

    if (state.lobby_id.isValid()) {
        try matchmaking.setLobbyData(state.lobby_id, "mode", "coop");
        var members = matchmaking.lobbyMembers(state.lobby_id);
        std.log.info("Lobby {d} has {d} members", .{ state.lobby_id.toInt(), members.len() });
        while (members.next()) |member_id| {
            std.log.info("  Member: {f}", .{member_id});
        }
        matchmaking.leaveLobby(state.lobby_id);
    }
}
