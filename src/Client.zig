const std = @import("std");
const raw = @import("raw");
const handles = @import("handles.zig");
const errors = @import("errors.zig");
const backend_mod = @import("backend.zig");
const dispatch = @import("Dispatch.zig");

const User = @import("interfaces/User.zig").User;
const Friends = @import("interfaces/Friends.zig").Friends;
const UserStats = @import("interfaces/UserStats.zig").UserStats;
const Apps = @import("interfaces/Apps.zig").Apps;
const RemoteStorage = @import("interfaces/RemoteStorage.zig").RemoteStorage;
const Utils = @import("interfaces/Utils.zig").Utils;
const Matchmaking = @import("interfaces/Matchmaking.zig").Matchmaking;
const NetworkingSockets = @import("interfaces/NetworkingSockets.zig").NetworkingSockets;
const NetworkingMessages = @import("interfaces/NetworkingMessages.zig").NetworkingMessages;
const NetworkingUtils = @import("interfaces/NetworkingUtils.zig").NetworkingUtils;
const Input = @import("interfaces/Input.zig").Input;
const UGC = @import("interfaces/UGC.zig").UGC;
const Screenshots = @import("interfaces/Screenshots.zig").Screenshots;
const Timeline = @import("interfaces/Timeline.zig").Timeline;
const RemotePlay = @import("interfaces/RemotePlay.zig").RemotePlay;
const Inventory = @import("interfaces/Inventory.zig").Inventory;

pub const Backend = backend_mod.Backend;

const steam_log = std.log.scoped(.steam);

pub const InitOptions = struct {
    app_id: ?handles.AppId = null,
    restart_if_necessary: bool = false,
    hook_warnings_to_log: bool = false,
    err_msg_buf: ?[]u8 = null,
    backend: ?*const Backend = null,
    dynlib_path: ?[]const u8 = null,
};

pub const Client = struct {
    owned_backend: ?Backend = null,
    external_backend: ?*const Backend = null,
    pipe: handles.SteamPipe,
    user_handle: handles.SteamUserHandle,
    steam_client: *raw.ISteamClient,
    warnings_hooked: bool = false,
    deinitialized: bool = false,

    /// Initializes the Steamworks client, enables ManualDispatch, and resolves ISteamClient directly via SteamInternal_CreateInterface.
    /// Caller must call deinit() to shut down the Steamworks API cleanly.
    pub fn init(options: InitOptions) errors.InitError!Client {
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

        if (options.restart_if_necessary) {
            if (options.app_id) |app_id| {
                if (active.vtable.SteamAPI_RestartAppIfNecessary) |restart_fn| {
                    if (restart_fn(app_id.toInt())) {
                        return error.RestartRequired;
                    }
                }
            }
        }

        const init_flat = try active.requireInitFn("SteamAPI_InitFlat");
        var err_msg: raw.SteamErrMsg = @splat(0);
        const init_result = init_flat(&err_msg);

        if (options.err_msg_buf) |buf| {
            _ = errors.copyErrMsg(&err_msg, buf);
        }

        try errors.initResultToError(init_result);

        errdefer {
            if (active.vtable.SteamAPI_Shutdown) |shutdown_fn| {
                shutdown_fn();
            }
        }

        const manual_init = try active.requireInitFn("SteamAPI_ManualDispatch_Init");
        manual_init();

        const get_pipe = try active.requireInitFn("SteamAPI_GetHSteamPipe");
        const get_user = try active.requireInitFn("SteamAPI_GetHSteamUser");
        const pipe = handles.SteamPipe.fromInt(get_pipe());
        const user_handle = handles.SteamUserHandle.fromInt(get_user());

        // Obtain ISteamClient directly through the exported C symbol without any C++ shim.
        const create_interface = try active.requireInitFn("SteamInternal_CreateInterface");
        const client_ptr = create_interface(raw.ISteamClient.interface_version.ptr) orelse {
            return error.VersionMismatch;
        };
        const steam_client: *raw.ISteamClient = @ptrCast(client_ptr);

        var warnings_hooked = false;
        if (options.hook_warnings_to_log) {
            if (active.vtable.SteamAPI_ISteamClient_SetWarningMessageHook) |set_hook| {
                set_hook(steam_client, &defaultWarningHook);
                warnings_hooked = true;
            }
        }

        return .{
            .owned_backend = owned_backend,
            .external_backend = options.backend,
            .pipe = pipe,
            .user_handle = user_handle,
            .steam_client = steam_client,
            .warnings_hooked = warnings_hooked,
        };
    }

    pub fn deinit(self: *Client) void {
        if (self.deinitialized) return;
        self.deinitialized = true;
        const active = self.backend();

        if (self.warnings_hooked) {
            if (active.vtable.SteamAPI_ISteamClient_SetWarningMessageHook) |set_hook| {
                set_hook(self.steam_client, null);
            }
            self.warnings_hooked = false;
        }

        if (active.vtable.SteamAPI_Shutdown) |shutdown_fn| {
            shutdown_fn();
        }

        if (self.owned_backend) |*b| {
            b.deinit();
            self.owned_backend = null;
        }
    }

    pub fn setWarningMessageHook(self: *Client, hook: raw.SteamAPIWarningMessageHook_t) void {
        const active = self.backend();
        const set_hook = active.vtable.SteamAPI_ISteamClient_SetWarningMessageHook orelse return;
        set_hook(self.steam_client, hook);
        self.warnings_hooked = hook != null;
    }

    pub fn backend(self: *const Client) *const Backend {
        if (self.external_backend) |ext| return ext;
        return &self.owned_backend.?;
    }

    pub fn pollCallbacks(self: *const Client) dispatch.CallbackIterator {
        return dispatch.CallbackIterator.init(self.backend(), self.pipe);
    }

    pub fn pump(self: *const Client, handler: anytype) errors.SteamError!usize {
        return dispatch.pump(self.backend(), self.pipe, handler);
    }

    pub fn getUser(self: *const Client) ?User {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamUser orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamUser.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn user(self: *const Client) User {
        return self.getUser().?;
    }

    pub fn getFriends(self: *const Client) ?Friends {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamFriends orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamFriends.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn friends(self: *const Client) Friends {
        return self.getFriends().?;
    }

    pub fn getUserStats(self: *const Client) ?UserStats {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamUserStats orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamUserStats.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn userStats(self: *const Client) UserStats {
        return self.getUserStats().?;
    }

    pub fn getApps(self: *const Client) ?Apps {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamApps orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamApps.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn apps(self: *const Client) Apps {
        return self.getApps().?;
    }

    pub fn getRemoteStorage(self: *const Client) ?RemoteStorage {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamRemoteStorage orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamRemoteStorage.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn remoteStorage(self: *const Client) RemoteStorage {
        return self.getRemoteStorage().?;
    }

    pub fn getUtils(self: *const Client) ?Utils {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamUtils orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.pipe.toInt(),
            raw.ISteamUtils.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn utils(self: *const Client) Utils {
        return self.getUtils().?;
    }

    pub fn getMatchmaking(self: *const Client) ?Matchmaking {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamMatchmaking orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamMatchmaking.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn matchmaking(self: *const Client) Matchmaking {
        return self.getMatchmaking().?;
    }

    pub fn getNetworkingSockets(self: *const Client) ?NetworkingSockets {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamNetworkingSockets.user_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn networkingSockets(self: *const Client) NetworkingSockets {
        return self.getNetworkingSockets().?;
    }

    pub fn getNetworkingMessages(self: *const Client) ?NetworkingMessages {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamNetworkingMessages.user_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn networkingMessages(self: *const Client) NetworkingMessages {
        return self.getNetworkingMessages().?;
    }

    pub fn getNetworkingUtils(self: *const Client) ?NetworkingUtils {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamNetworkingUtils.global_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn networkingUtils(self: *const Client) NetworkingUtils {
        return self.getNetworkingUtils().?;
    }

    pub fn getInput(self: *const Client) ?Input {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamInput orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamInput.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn input(self: *const Client) Input {
        return self.getInput().?;
    }

    pub fn getUgc(self: *const Client) ?UGC {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamUGC orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamUGC.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn ugc(self: *const Client) UGC {
        return self.getUgc().?;
    }

    pub fn getScreenshots(self: *const Client) ?Screenshots {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamScreenshots orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamScreenshots.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn screenshots(self: *const Client) Screenshots {
        return self.getScreenshots().?;
    }

    pub fn getTimeline(self: *const Client) ?Timeline {
        const active = self.backend();
        const get_fn = @field(active.vtable, raw.ISteamTimeline.user_accessor_name) orelse return null;
        const ptr = get_fn() orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn timeline(self: *const Client) Timeline {
        return self.getTimeline().?;
    }

    pub fn getRemotePlay(self: *const Client) ?RemotePlay {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamRemotePlay orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamRemotePlay.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn remotePlay(self: *const Client) RemotePlay {
        return self.getRemotePlay().?;
    }

    pub fn getInventory(self: *const Client) ?Inventory {
        const active = self.backend();
        const get_fn = active.vtable.SteamAPI_ISteamClient_GetISteamInventory orelse return null;
        const ptr = get_fn(
            self.steam_client,
            self.user_handle.toInt(),
            self.pipe.toInt(),
            raw.ISteamInventory.interface_version.ptr,
        ) orelse return null;
        return .{ .raw = ptr, .backend = active };
    }

    pub fn inventory(self: *const Client) Inventory {
        return self.getInventory().?;
    }
};

fn defaultWarningHook(severity: c_int, message: ?[*:0]const u8) callconv(.c) void {
    const text = if (message) |ptr| std.mem.span(ptr) else "";
    if (severity >= 1) {
        steam_log.warn("{s}", .{text});
    } else {
        steam_log.info("{s}", .{text});
    }
}
