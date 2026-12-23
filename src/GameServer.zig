const raw = @import("raw");
const handles = @import("handles.zig");
const errors = @import("errors.zig");
const backend_mod = @import("backend.zig");
const dispatch = @import("Dispatch.zig");

const Utils = @import("interfaces/Utils.zig").Utils;
const NetworkingSockets = @import("interfaces/NetworkingSockets.zig").NetworkingSockets;
const NetworkingUtils = @import("interfaces/NetworkingUtils.zig").NetworkingUtils;
const NetworkingMessages = @import("interfaces/NetworkingMessages.zig").NetworkingMessages;
const GameServerApi = @import("interfaces/GameServerApi.zig").GameServerApi;
const GameServerStats = @import("interfaces/GameServerStats.zig").GameServerStats;

pub const Backend = backend_mod.Backend;

pub const InitOptions = struct {
    ip: u32 = 0,
    game_port: u16 = 27015,
    query_port: u16 = 27016,
    server_mode: raw.EServerMode = .eServerModeAuthenticationAndSecure,
    version_string: [:0]const u8 = "1.0.0.0",
    err_msg_buf: ?[]u8 = null,
    backend: ?*const Backend = null,
    dynlib_path: ?[]const u8 = null,
};

pub const GameServer = struct {
    owned_backend: ?Backend = null,
    external_backend: ?*const Backend = null,
    pipe: handles.SteamPipe,
    user_handle: handles.SteamUserHandle,
    steam_client: *raw.ISteamClient,
    warnings_hooked: bool = false,
    deinitialized: bool = false,

    /// Initializes the Steamworks dedicated server runtime and enables ManualDispatch on the server pipe.
    /// Caller must call deinit() to shut down the dedicated server cleanly.
    pub fn init(options: InitOptions) errors.InitError!GameServer {
        var owned_backend: ?Backend = null;
        errdefer if (owned_backend) |*b| b.deinit();

        const active: *const Backend = if (options.backend) |ext|
            ext
        else if (raw.has_extern_links and options.dynlib_path == null) blk: {
            owned_backend = Backend.linked();
            break :blk &owned_backend.?;
        } else blk: {
            owned_backend = Backend.openDynLib(options.dynlib_path) catch |err| switch (err) {
                error.SteamNotFound => return error.SteamNotFound,
                error.MissingSymbol => return error.MissingSymbol,
            };
            break :blk &owned_backend.?;
        };

        const init_fn = try active.requireInitFn("SteamInternal_GameServer_Init_V2");
        var err_msg: raw.SteamErrMsg = @splat(0);
        const init_result = init_fn(
            options.ip,
            options.game_port,
            options.query_port,
            options.server_mode,
            options.version_string.ptr,
            game_server_check_interface_versions.ptr,
            &err_msg,
        );

        if (options.err_msg_buf) |buf| {
            _ = errors.copyErrMsg(&err_msg, buf);
        }

        try errors.initResultToError(init_result);

        errdefer {
            if (active.vtable.SteamGameServer_Shutdown) |shutdown_fn| {
                shutdown_fn();
            }
        }

        const manual_init = try active.requireInitFn("SteamAPI_ManualDispatch_Init");
        manual_init();

        const get_pipe = try active.requireInitFn("SteamGameServer_GetHSteamPipe");
        const get_user = try active.requireInitFn("SteamGameServer_GetHSteamUser");
        const pipe = handles.SteamPipe.fromInt(get_pipe());
        const user_handle = handles.SteamUserHandle.fromInt(get_user());

        const create_interface = try active.requireInitFn("SteamInternal_CreateInterface");
        const client_ptr = create_interface(raw.ISteamClient.interface_version.ptr) orelse {
            return error.VersionMismatch;
        };
        const steam_client: *raw.ISteamClient = @ptrCast(client_ptr);

        return .{
            .owned_backend = owned_backend,
            .external_backend = options.backend,
            .pipe = pipe,
            .user_handle = user_handle,
            .steam_client = steam_client,
        };
    }

    pub fn deinit(self: *GameServer) void {
        if (self.deinitialized) return;
        self.deinitialized = true;
        const active = self.backend();

        if (self.warnings_hooked) {
            if (active.vtable.SteamAPI_ISteamClient_SetWarningMessageHook) |set_hook| {
                set_hook(self.steam_client, null);
            }
            self.warnings_hooked = false;
        }

        if (active.vtable.SteamGameServer_Shutdown) |shutdown_fn| {
            shutdown_fn();
        }

        if (self.owned_backend) |*b| {
            b.deinit();
            self.owned_backend = null;
        }
    }

    pub fn setWarningMessageHook(self: *GameServer, hook: raw.SteamAPIWarningMessageHook_t) void {
        const active = self.backend();
        const set_hook = active.vtable.SteamAPI_ISteamClient_SetWarningMessageHook orelse return;
        set_hook(self.steam_client, hook);
        self.warnings_hooked = hook != null;
    }

    pub fn backend(self: *const GameServer) *const Backend {
        if (self.external_backend) |ext| return ext;
        return &self.owned_backend.?;
    }

    pub fn pollCallbacks(self: *const GameServer) dispatch.CallbackIterator {
        return dispatch.CallbackIterator.init(self.backend(), self.pipe);
    }

    pub fn pump(self: *const GameServer, handler: anytype) errors.SteamError!usize {
        return dispatch.pump(self.backend(), self.pipe, handler);
    }

    pub fn getUtils(self: *const GameServer) ?Utils {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamUtils orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.pipe.toInt(),
            raw.ISteamUtils.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn utils(self: *const GameServer) Utils {
        return self.getUtils().?;
    }

    pub fn getNetworkingSockets(self: *const GameServer) ?NetworkingSockets {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamNetworkingSockets.gameserver_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn networkingSockets(self: *const GameServer) NetworkingSockets {
        return self.getNetworkingSockets().?;
    }

    pub fn getNetworkingUtils(self: *const GameServer) ?NetworkingUtils {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamNetworkingUtils.global_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn networkingUtils(self: *const GameServer) NetworkingUtils {
        return self.getNetworkingUtils().?;
    }

    pub fn getNetworkingMessages(self: *const GameServer) ?NetworkingMessages {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamNetworkingMessages.gameserver_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn networkingMessages(self: *const GameServer) NetworkingMessages {
        return self.getNetworkingMessages().?;
    }

    pub fn getGameServer(self: *const GameServer) ?GameServerApi {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamGameServer.gameserver_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn gameServer(self: *const GameServer) GameServerApi {
        return self.getGameServer().?;
    }

    pub fn getGameServerStats(self: *const GameServer) ?GameServerStats {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamGameServerStats.gameserver_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn gameServerStats(self: *const GameServer) GameServerStats {
        return self.getGameServerStats().?;
    }
};

const game_server_check_interface_versions: [:0]const u8 = blk: {
    const names = [_][]const u8{
        "ISteamUtils",
        "ISteamNetworkingUtils",
        "ISteamGameServer",
        "ISteamGameServerStats",
        "ISteamHTTP",
        "ISteamInventory",
        "ISteamNetworking",
        "ISteamNetworkingMessages",
        "ISteamNetworkingSockets",
        "ISteamUGC",
    };
    var out: [:0]const u8 = "";
    for (names) |name| {
        if (@hasDecl(raw, name)) {
            const Iface = @field(raw, name);
            if (@hasDecl(Iface, "interface_version")) {
                out = out ++ Iface.interface_version ++ "\x00";
            }
        }
    }
    break :blk out;
};
