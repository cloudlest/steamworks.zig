const std = @import("std");
const raw = @import("raw");

pub const Universe = enum(u8) {
    invalid = 0,
    public = 1,
    beta = 2,
    internal = 3,
    dev = 4,
    _,
};

pub const AccountType = enum(u4) {
    invalid = 0,
    individual = 1,
    multiseat = 2,
    game_server = 3,
    anon_game_server = 4,
    pending = 5,
    content_server = 6,
    clan = 7,
    chat = 8,
    console_user = 9,
    anon_user = 10,
    _,
};

pub const chat_instance_flag_clan: u20 = 0x80000;
pub const chat_instance_flag_lobby: u20 = 0x40000;
pub const chat_instance_flag_mms_lobby: u20 = 0x20000;

pub const GameIdType = enum(u8) {
    app = 0,
    game_mod = 1,
    shortcut = 2,
    _,
};

pub const SteamId = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) SteamId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: SteamId) u64 {
        return @backingInt(self);
    }

    pub fn init(
        account_id: u32,
        instance_val: u20,
        account_type: AccountType,
        universe_val: Universe,
    ) SteamId {
        const raw_val: u64 = @as(u64, account_id) |
            (@as(u64, instance_val) << 32) |
            (@as(u64, @backingInt(account_type)) << 52) |
            (@as(u64, @backingInt(universe_val)) << 56);
        return @fromBackingInt(@intCast(raw_val));
    }

    pub fn accountId(self: SteamId) u32 {
        return @truncate(self.toInt());
    }

    pub fn instance(self: SteamId) u20 {
        return @truncate(self.toInt() >> 32);
    }

    pub fn accountType(self: SteamId) AccountType {
        const bits: u4 = @truncate(self.toInt() >> 52);
        return @fromBackingInt(@intCast(bits));
    }

    pub fn universe(self: SteamId) Universe {
        const bits: u8 = @truncate(self.toInt() >> 56);
        return @fromBackingInt(@intCast(bits));
    }

    pub fn isValid(self: SteamId) bool {
        const account_type = self.accountType();
        const universe_value = self.universe();

        if (@backingInt(account_type) == 0 or @backingInt(account_type) >= 11) return false;
        if (@backingInt(universe_value) == 0 or @backingInt(universe_value) >= 5) return false;

        switch (account_type) {
            .individual => return self.accountId() != 0 and self.instance() == 1,
            .clan => return self.accountId() != 0 and self.instance() == 0,
            .game_server => return self.accountId() != 0,
            else => return true,
        }
    }

    pub fn isIndividual(self: SteamId) bool {
        return self.isValid() and self.accountType() == .individual;
    }

    pub fn isLobby(self: SteamId) bool {
        if (!self.isValid()) return false;
        if (self.accountType() != .chat) return false;
        const inst = self.instance();
        return (inst & (chat_instance_flag_lobby | chat_instance_flag_mms_lobby)) != 0;
    }

    pub fn format(self: SteamId, w: *std.Io.Writer) std.Io.Writer.Error!void {
        if (!self.isValid()) {
            return w.writeAll("SteamId(invalid)");
        }

        const type_char: u8 = if (self.isLobby())
            'L'
        else switch (self.accountType()) {
            .individual => 'U',
            .multiseat => 'M',
            .game_server => 'G',
            .anon_game_server => 'A',
            .pending => 'P',
            .content_server => 'C',
            .clan => 'g',
            .chat => 'T',
            .anon_user => 'a',
            else => 'I',
        };

        return w.print("[{c}:{d}:{d}]", .{
            type_char,
            @backingInt(self.universe()),
            self.accountId(),
        });
    }
};

pub const GameId = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) GameId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: GameId) u64 {
        return @backingInt(self);
    }

    pub fn appId(self: GameId) AppId {
        return if (self.isShortcut())
            AppId.fromInt(@truncate(self.toInt() >> 32))
        else
            AppId.fromInt(@truncate(self.toInt() & 0x00FF_FFFF));
    }

    pub fn gameIdType(self: GameId) GameIdType {
        return @fromBackingInt(@intCast(@as(u8, @truncate(self.toInt() >> 24))));
    }

    pub fn modId(self: GameId) u32 {
        if (self.isShortcut()) return 0;
        return @truncate(self.toInt() >> 32);
    }

    pub fn isMod(self: GameId) bool {
        return self.gameIdType() == .game_mod;
    }

    pub fn isShortcut(self: GameId) bool {
        return self.gameIdType() == .shortcut;
    }

    pub fn isSteamApp(self: GameId) bool {
        return self.gameIdType() == .app;
    }

    pub fn isValid(self: GameId) bool {
        const app_id = @as(u32, @truncate(self.toInt() & 0x00FF_FFFF));
        const mod_id = @as(u32, @truncate(self.toInt() >> 32));

        return switch (self.gameIdType()) {
            .app => app_id != 0,
            .game_mod => app_id != 0 and (mod_id & 0x8000_0000) != 0,
            .shortcut => app_id == 0 and
                (mod_id & 0x8000_0000) != 0 and
                mod_id >= (0x8000_0000 | 5000),
            _ => false,
        };
    }
};

pub const AppId = enum(u32) {
    invalid = 0,
    _,

    pub fn fromInt(value: u32) AppId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: AppId) u32 {
        return @backingInt(self);
    }

    pub fn isValid(self: AppId) bool {
        return self != .invalid;
    }
};

pub const DepotId = enum(u32) {
    invalid = 0,
    _,

    pub fn fromInt(value: u32) DepotId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: DepotId) u32 {
        return @backingInt(self);
    }

    pub fn isValid(self: DepotId) bool {
        return self != .invalid;
    }
};

pub const LobbyId = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) LobbyId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: LobbyId) u64 {
        return @backingInt(self);
    }

    pub fn toSteamId(self: LobbyId) SteamId {
        return SteamId.fromInt(self.toInt());
    }

    pub fn isValid(self: LobbyId) bool {
        return self != .invalid;
    }
};

pub const PublishedFileId = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) PublishedFileId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: PublishedFileId) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: PublishedFileId) bool {
        return self != .invalid;
    }
};

pub const AuthTicket = enum(u32) {
    invalid = 0,
    _,

    pub fn fromInt(value: u32) AuthTicket {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: AuthTicket) u32 {
        return @backingInt(self);
    }

    pub fn isValid(self: AuthTicket) bool {
        return self != .invalid;
    }
};

pub const NetConnection = enum(u32) {
    invalid = 0,
    _,

    pub fn fromInt(value: u32) NetConnection {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: NetConnection) u32 {
        return @backingInt(self);
    }

    pub fn isValid(self: NetConnection) bool {
        return self != .invalid;
    }
};

pub const ListenSocket = enum(u32) {
    invalid = 0,
    _,

    pub fn fromInt(value: u32) ListenSocket {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: ListenSocket) u32 {
        return @backingInt(self);
    }

    pub fn isValid(self: ListenSocket) bool {
        return self != .invalid;
    }
};

pub const PollGroup = enum(u32) {
    invalid = 0,
    _,

    pub fn fromInt(value: u32) PollGroup {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: PollGroup) u32 {
        return @backingInt(self);
    }

    pub fn isValid(self: PollGroup) bool {
        return self != .invalid;
    }
};

pub const InputHandle = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) InputHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: InputHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: InputHandle) bool {
        return self != .invalid;
    }
};

pub const ActionSetHandle = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) ActionSetHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: ActionSetHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: ActionSetHandle) bool {
        return self != .invalid;
    }
};

pub const DigitalActionHandle = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) DigitalActionHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: DigitalActionHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: DigitalActionHandle) bool {
        return self != .invalid;
    }
};

pub const AnalogActionHandle = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) AnalogActionHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: AnalogActionHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: AnalogActionHandle) bool {
        return self != .invalid;
    }
};

pub const UgcQueryHandle = enum(u64) {
    invalid = std.math.maxInt(u64),
    _,

    pub fn fromInt(value: u64) UgcQueryHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: UgcQueryHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: UgcQueryHandle) bool {
        return self != .invalid;
    }
};

pub const UgcUpdateHandle = enum(u64) {
    invalid = std.math.maxInt(u64),
    _,

    pub fn fromInt(value: u64) UgcUpdateHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: UgcUpdateHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: UgcUpdateHandle) bool {
        return self != .invalid;
    }
};

pub const UgcHandle = enum(u64) {
    invalid = 0xFFFF_FFFF_FFFF_FFFF,
    _,

    pub fn fromInt(value: u64) UgcHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: UgcHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: UgcHandle) bool {
        return self != .invalid;
    }
};

pub const LeaderboardHandle = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) LeaderboardHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: LeaderboardHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: LeaderboardHandle) bool {
        return self != .invalid;
    }
};

pub const LeaderboardEntriesHandle = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) LeaderboardEntriesHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: LeaderboardEntriesHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: LeaderboardEntriesHandle) bool {
        return self != .invalid;
    }
};

pub const ImageHandle = enum(i32) {
    invalid = 0,
    _,

    pub fn fromInt(value: i32) ImageHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: ImageHandle) i32 {
        return @backingInt(self);
    }

    pub fn isValid(self: ImageHandle) bool {
        return @backingInt(self) > 0;
    }
};

pub const ScreenshotHandle = enum(u32) {
    invalid = 0,
    _,

    pub fn fromInt(value: u32) ScreenshotHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: ScreenshotHandle) u32 {
        return @backingInt(self);
    }

    pub fn isValid(self: ScreenshotHandle) bool {
        return self != .invalid;
    }
};

pub const TimelineEventHandle = enum(u64) {
    invalid = 0,
    _,

    pub fn fromInt(value: u64) TimelineEventHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: TimelineEventHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: TimelineEventHandle) bool {
        return self != .invalid;
    }
};

pub const RemotePlaySessionId = enum(u32) {
    invalid = 0,
    _,

    pub fn fromInt(value: u32) RemotePlaySessionId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: RemotePlaySessionId) u32 {
        return @backingInt(self);
    }

    pub fn isValid(self: RemotePlaySessionId) bool {
        return self != .invalid;
    }
};

pub const InventoryResult = enum(i32) {
    invalid = -1,
    _,

    pub fn fromInt(value: i32) InventoryResult {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: InventoryResult) i32 {
        return @backingInt(self);
    }

    pub fn isValid(self: InventoryResult) bool {
        return self != .invalid;
    }
};

pub const ItemDefId = enum(i32) {
    invalid = 0,
    _,

    pub fn fromInt(value: i32) ItemDefId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: ItemDefId) i32 {
        return @backingInt(self);
    }

    pub fn isValid(self: ItemDefId) bool {
        return self.toInt() >= 1 and self.toInt() <= 999_999_999;
    }
};

pub const ItemInstanceId = enum(u64) {
    invalid = std.math.maxInt(u64),
    _,

    pub fn fromInt(value: u64) ItemInstanceId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: ItemInstanceId) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: ItemInstanceId) bool {
        return self != .invalid;
    }
};

pub const InventoryUpdateHandle = enum(u64) {
    invalid = std.math.maxInt(u64),
    _,

    pub fn fromInt(value: u64) InventoryUpdateHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: InventoryUpdateHandle) u64 {
        return @backingInt(self);
    }

    pub fn isValid(self: InventoryUpdateHandle) bool {
        return self != .invalid;
    }
};

pub const SteamPipe = enum(i32) {
    invalid = 0,
    _,

    pub fn fromInt(value: i32) SteamPipe {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: SteamPipe) i32 {
        return @backingInt(self);
    }

    pub fn isValid(self: SteamPipe) bool {
        return self != .invalid;
    }
};

pub const SteamUserHandle = enum(i32) {
    invalid = 0,
    _,

    pub fn fromInt(value: i32) SteamUserHandle {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: SteamUserHandle) i32 {
        return @backingInt(self);
    }

    pub fn isValid(self: SteamUserHandle) bool {
        return self != .invalid;
    }
};

pub fn ApiCall(comptime ResultT: type) type {
    return enum(u64) {
        invalid = 0,
        _,

        pub const Result = ResultT;
        pub const callback_id: c_int = ResultT.callback_id;

        pub fn fromInt(value: raw.SteamAPICall_t) @This() {
            return @fromBackingInt(@intCast(value));
        }

        pub fn toInt(self: @This()) raw.SteamAPICall_t {
            return @backingInt(self);
        }

        pub fn isValid(self: @This()) bool {
            return self != .invalid;
        }
    };
}
