const std = @import("std");
const steam = @import("steamworks");
const raw = @import("raw");

const MockState = struct {
    var init_result: raw.ESteamAPIInitResult = .k_ESteamAPIInitResult_OK;
    var init_err_text: []const u8 = "";
    var restart_required: bool = false;
    var shutdown_count: usize = 0;
    var gs_shutdown_count: usize = 0;
    var manual_dispatch_init_count: usize = 0;
    var warning_hook: raw.SteamAPIWarningMessageHook_t = null;

    var dummy_client: usize = 1;
    var dummy_user: usize = 2;
    var dummy_friends: usize = 3;
    var dummy_user_stats: usize = 4;
    var dummy_apps: usize = 5;
    var dummy_remote_storage: usize = 6;
    var dummy_utils: usize = 7;
    var dummy_matchmaking: usize = 8;
    var dummy_net_sockets: usize = 9;
    var dummy_net_utils: usize = 10;
    var dummy_input: usize = 11;
    var dummy_ugc: usize = 12;
    var dummy_screenshots: usize = 13;
    var dummy_timeline: usize = 14;
    var dummy_remote_play: usize = 15;
    var dummy_inventory: usize = 16;

    var friend_ids: [4]u64 = .{ 0, 0, 0, 0 };
    var friend_count: usize = 0;

    var stat_score: i32 = 10;
    var achievement_unlocked: bool = false;
    var stats_stored: bool = false;
    var ticket_canceled: u32 = 0;

    var cloud_data: [64]u8 = @splat(0);
    var cloud_len: usize = 0;
    var cloud_exists: bool = false;

    var gamepad_text: []const u8 = "PlayerOne";
    var lobby_value: [32]u8 = @splat(0);
    var lobby_value_len: usize = 0;
    var screenshots_hooked: bool = false;

    fn reset() void {
        init_result = .k_ESteamAPIInitResult_OK;
        init_err_text = "";
        restart_required = false;
        shutdown_count = 0;
        gs_shutdown_count = 0;
        manual_dispatch_init_count = 0;
        warning_hook = null;
        friend_count = 0;
        stat_score = 10;
        achievement_unlocked = false;
        stats_stored = false;
        ticket_canceled = 0;
        cloud_len = 0;
        cloud_exists = false;
        gamepad_text = "PlayerOne";
        lobby_value_len = 0;
        screenshots_hooked = false;
    }

    fn copyCString(dst: []u8, src: []const u8) void {
        const n = @min(src.len, dst.len - 1);
        @memcpy(dst[0..n], src[0..n]);
        dst[n] = 0;
    }

    fn initFlat(out_err: ?*raw.SteamErrMsg) callconv(.c) raw.ESteamAPIInitResult {
        if (out_err) |buf| {
            copyCString(buf, init_err_text);
        }
        return init_result;
    }

    fn shutdown() callconv(.c) void {
        shutdown_count += 1;
    }

    fn restartApp(_: raw.AppId_t) callconv(.c) bool {
        return restart_required;
    }

    fn getPipe() callconv(.c) raw.HSteamPipe {
        return 11;
    }

    fn getUserHandle() callconv(.c) raw.HSteamUser {
        return 22;
    }

    fn manualDispatchInit() callconv(.c) void {
        manual_dispatch_init_count += 1;
    }

    fn createInterface(ver: [*:0]const u8) callconv(.c) ?*anyopaque {
        if (std.mem.eql(u8, std.mem.span(ver), raw.ISteamClient.interface_version)) {
            return @ptrCast(&dummy_client);
        }
        return null;
    }

    fn gsInit(
        _: u32,
        _: u16,
        _: u16,
        _: raw.EServerMode,
        _: [*:0]const u8,
        check_versions: ?[*:0]const u8,
        out_err: ?*raw.SteamErrMsg,
    ) callconv(.c) raw.ESteamAPIInitResult {
        if (check_versions == null) return .k_ESteamAPIInitResult_VersionMismatch;
        if (out_err) |buf| {
            copyCString(buf, init_err_text);
        }
        return init_result;
    }

    fn gsShutdown() callconv(.c) void {
        gs_shutdown_count += 1;
    }

    fn gsGetPipe() callconv(.c) raw.HSteamPipe {
        return 33;
    }

    fn gsGetUser() callconv(.c) raw.HSteamUser {
        return 44;
    }

    fn setWarningHook(_: *raw.ISteamClient, hook: raw.SteamAPIWarningMessageHook_t) callconv(.c) void {
        warning_hook = hook;
    }

    fn getISteamUser(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamUser {
        return @ptrCast(&dummy_user);
    }
    fn getISteamFriends(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamFriends {
        return @ptrCast(&dummy_friends);
    }
    fn getISteamUserStats(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamUserStats {
        return @ptrCast(&dummy_user_stats);
    }
    fn getISteamApps(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamApps {
        return @ptrCast(&dummy_apps);
    }
    fn getISteamRemoteStorage(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamRemoteStorage {
        return @ptrCast(&dummy_remote_storage);
    }
    fn getISteamUtils(_: *raw.ISteamClient, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamUtils {
        return @ptrCast(&dummy_utils);
    }
    fn getISteamMatchmaking(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamMatchmaking {
        return @ptrCast(&dummy_matchmaking);
    }
    fn getNetSockets() callconv(.c) ?*raw.ISteamNetworkingSockets {
        return @ptrCast(&dummy_net_sockets);
    }
    fn getNetUtils() callconv(.c) ?*raw.ISteamNetworkingUtils {
        return @ptrCast(&dummy_net_utils);
    }
    fn getISteamInput(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamInput {
        return @ptrCast(&dummy_input);
    }
    fn getISteamUGC(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamUGC {
        return @ptrCast(&dummy_ugc);
    }
    fn getISteamScreenshots(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamScreenshots {
        return @ptrCast(&dummy_screenshots);
    }
    fn getTimeline() callconv(.c) ?*raw.ISteamTimeline {
        return @ptrCast(&dummy_timeline);
    }
    fn getISteamRemotePlay(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamRemotePlay {
        return @ptrCast(&dummy_remote_play);
    }
    fn getISteamInventory(_: *raw.ISteamClient, _: raw.HSteamUser, _: raw.HSteamPipe, _: ?[*:0]const u8) callconv(.c) ?*raw.ISteamInventory {
        return @ptrCast(&dummy_inventory);
    }

    // User mocks.
    fn userLoggedOn(_: *raw.ISteamUser) callconv(.c) bool {
        return true;
    }
    fn userSteamId(_: *raw.ISteamUser) callconv(.c) raw.CSteamID {
        return steam.SteamId.init(1001, 1, .individual, .public).toInt();
    }
    fn userLevel(_: *raw.ISteamUser) callconv(.c) c_int {
        return 42;
    }
    fn userGetAuthTicket(
        _: *raw.ISteamUser,
        buf_ptr: ?*anyopaque,
        max_len: c_int,
        out_len: ?*raw.uint32,
        _: ?*const raw.SteamNetworkingIdentity,
    ) callconv(.c) raw.HAuthTicket {
        const ticket_payload = "AUTH_TICKET_DATA";
        if (out_len) |p| p.* = ticket_payload.len;
        if (max_len < ticket_payload.len) return 0;
        const dst: [*]u8 = @ptrCast(buf_ptr.?);
        @memcpy(dst[0..ticket_payload.len], ticket_payload);
        return 77;
    }
    fn userCancelTicket(_: *raw.ISteamUser, handle: raw.HAuthTicket) callconv(.c) void {
        ticket_canceled = handle;
    }

    // Friends mocks.
    fn friendsPersonaName(_: *raw.ISteamFriends) callconv(.c) ?[*:0]const u8 {
        return "ZigPlayer";
    }
    fn friendsPersonaState(_: *raw.ISteamFriends) callconv(.c) raw.EPersonaState {
        return .k_EPersonaStateOnline;
    }
    fn friendsGetCount(_: *raw.ISteamFriends, _: c_int) callconv(.c) c_int {
        return @intCast(friend_count);
    }
    fn friendsGetByIndex(_: *raw.ISteamFriends, idx: c_int, _: c_int) callconv(.c) raw.CSteamID {
        return friend_ids[@intCast(idx)];
    }
    fn friendsGetFriendName(_: *raw.ISteamFriends, _: raw.CSteamID) callconv(.c) ?[*:0]const u8 {
        return "Buddy";
    }
    fn friendsSetRichPresence(_: *raw.ISteamFriends, _: ?[*:0]const u8, _: ?[*:0]const u8) callconv(.c) bool {
        return true;
    }
    fn friendsClearRichPresence(_: *raw.ISteamFriends) callconv(.c) void {}

    // UserStats mocks.
    fn statsGetInt(_: *raw.ISteamUserStats, _: ?[*:0]const u8, out: ?*raw.int32) callconv(.c) bool {
        out.?.* = stat_score;
        return true;
    }
    fn statsSetInt(_: *raw.ISteamUserStats, _: ?[*:0]const u8, val: raw.int32) callconv(.c) bool {
        stat_score = val;
        return true;
    }
    fn statsGetAch(_: *raw.ISteamUserStats, _: ?[*:0]const u8, out: ?*bool) callconv(.c) bool {
        out.?.* = achievement_unlocked;
        return true;
    }
    fn statsSetAch(_: *raw.ISteamUserStats, _: ?[*:0]const u8) callconv(.c) bool {
        achievement_unlocked = true;
        return true;
    }
    fn statsClearAch(_: *raw.ISteamUserStats, _: ?[*:0]const u8) callconv(.c) bool {
        achievement_unlocked = false;
        return true;
    }
    fn statsStore(_: *raw.ISteamUserStats) callconv(.c) bool {
        stats_stored = true;
        return true;
    }
    fn statsRequestUser(_: *raw.ISteamUserStats, _: raw.CSteamID) callconv(.c) raw.SteamAPICall_t {
        return 8080;
    }

    // Apps mocks.
    fn appsSubscribed(_: *raw.ISteamApps) callconv(.c) bool {
        return true;
    }
    fn appsDlcInstalled(_: *raw.ISteamApps, app_id: raw.AppId_t) callconv(.c) bool {
        return app_id == 900;
    }
    fn appsLanguage(_: *raw.ISteamApps) callconv(.c) ?[*:0]const u8 {
        return "english";
    }
    fn appsDlcCount(_: *raw.ISteamApps) callconv(.c) c_int {
        return 2;
    }
    fn appsDlcData(
        _: *raw.ISteamApps,
        idx: c_int,
        app_id: ?*raw.AppId_t,
        avail: ?*bool,
        name_buf: ?[*:0]u8,
        name_cap: c_int,
    ) callconv(.c) bool {
        const names = [_][]const u8{ "Soundtrack", "Expansion" };
        const ids = [_]u32{ 900, 901 };
        if (idx < 0 or idx >= 2) return false;
        const i: usize = @intCast(idx);
        app_id.?.* = ids[i];
        avail.?.* = true;
        const slice: []u8 = name_buf.?[0..@intCast(name_cap)];
        copyCString(slice, names[i]);
        return true;
    }
    fn appsBuildId(_: *raw.ISteamApps) callconv(.c) c_int {
        return 12345;
    }

    // RemoteStorage mocks.
    fn rsWrite(_: *raw.ISteamRemoteStorage, _: ?[*:0]const u8, data_ptr: ?*const anyopaque, len: raw.int32) callconv(.c) bool {
        const src: [*]const u8 = @ptrCast(data_ptr.?);
        const n: usize = @intCast(len);
        @memcpy(cloud_data[0..n], src[0..n]);
        cloud_len = n;
        cloud_exists = true;
        return true;
    }
    fn rsRead(_: *raw.ISteamRemoteStorage, _: ?[*:0]const u8, data_ptr: ?*anyopaque, len: raw.int32) callconv(.c) raw.int32 {
        if (!cloud_exists) return -1;
        const n = @min(cloud_len, @as(usize, @intCast(len)));
        const dst: [*]u8 = @ptrCast(data_ptr.?);
        @memcpy(dst[0..n], cloud_data[0..n]);
        return @intCast(n);
    }
    fn rsDelete(_: *raw.ISteamRemoteStorage, _: ?[*:0]const u8) callconv(.c) bool {
        cloud_exists = false;
        cloud_len = 0;
        return true;
    }
    fn rsExists(_: *raw.ISteamRemoteStorage, _: ?[*:0]const u8) callconv(.c) bool {
        return cloud_exists;
    }
    fn rsSize(_: *raw.ISteamRemoteStorage, _: ?[*:0]const u8) callconv(.c) raw.int32 {
        if (!cloud_exists) return -1;
        return @intCast(cloud_len);
    }
    fn rsCount(_: *raw.ISteamRemoteStorage) callconv(.c) raw.int32 {
        return if (cloud_exists) 1 else 0;
    }
    fn rsNameAndSize(_: *raw.ISteamRemoteStorage, _: c_int, size_out: ?*raw.int32) callconv(.c) ?[*:0]const u8 {
        size_out.?.* = @intCast(cloud_len);
        return "save.dat";
    }

    // Utils mocks.
    fn utilsAppId(_: *raw.ISteamUtils) callconv(.c) raw.uint32 {
        return 480;
    }
    fn utilsCountry(_: *raw.ISteamUtils) callconv(.c) ?[*:0]const u8 {
        return "DE";
    }
    fn utilsSteamHardware(_: *raw.ISteamUtils) callconv(.c) raw.ESteamHardwareType {
        return .k_ESteamHardwareTypeSteamDeck;
    }
    fn utilsShowText(
        _: *raw.ISteamUtils,
        _: raw.EGamepadTextInputMode,
        _: raw.EGamepadTextInputLineMode,
        _: ?[*:0]const u8,
        _: raw.uint32,
        _: ?[*:0]const u8,
    ) callconv(.c) bool {
        return true;
    }
    fn utilsTextLen(_: *raw.ISteamUtils) callconv(.c) raw.uint32 {
        return @intCast(gamepad_text.len + 1);
    }
    fn utilsTextInput(_: *raw.ISteamUtils, buf: ?[*:0]u8, cap: raw.uint32) callconv(.c) bool {
        if (cap < gamepad_text.len + 1) return false;
        copyCString(buf.?[0..@intCast(cap)], gamepad_text);
        return true;
    }

    // Matchmaking mocks.
    fn mmCreateLobby(_: *raw.ISteamMatchmaking, _: raw.ELobbyType, _: c_int) callconv(.c) raw.SteamAPICall_t {
        return 5130;
    }
    fn mmJoinLobby(_: *raw.ISteamMatchmaking, _: raw.CSteamID) callconv(.c) raw.SteamAPICall_t {
        return 5040;
    }
    fn mmLeaveLobby(_: *raw.ISteamMatchmaking, _: raw.CSteamID) callconv(.c) void {}
    fn mmNumMembers(_: *raw.ISteamMatchmaking, _: raw.CSteamID) callconv(.c) c_int {
        return 2;
    }
    fn mmMemberByIdx(_: *raw.ISteamMatchmaking, _: raw.CSteamID, idx: c_int) callconv(.c) raw.CSteamID {
        return steam.SteamId.init(@intCast(200 + idx), 1, .individual, .public).toInt();
    }
    fn mmGetData(_: *raw.ISteamMatchmaking, _: raw.CSteamID, _: ?[*:0]const u8) callconv(.c) ?[*:0]const u8 {
        return @ptrCast(&lobby_value);
    }
    fn mmSetData(_: *raw.ISteamMatchmaking, _: raw.CSteamID, _: ?[*:0]const u8, val: ?[*:0]const u8) callconv(.c) bool {
        const s = std.mem.span(val.?);
        copyCString(&lobby_value, s);
        lobby_value_len = s.len;
        return true;
    }

    // NetworkingSockets & NetworkingUtils mocks.
    fn nsListen(_: *raw.ISteamNetworkingSockets, _: ?*const raw.SteamNetworkingIPAddr, _: c_int, _: ?*const raw.SteamNetworkingConfigValue_t) callconv(.c) raw.HSteamListenSocket {
        return 10;
    }
    fn nsConnect(_: *raw.ISteamNetworkingSockets, _: ?*const raw.SteamNetworkingIPAddr, _: c_int, _: ?*const raw.SteamNetworkingConfigValue_t) callconv(.c) raw.HSteamNetConnection {
        return 20;
    }
    fn nsAccept(_: *raw.ISteamNetworkingSockets, _: raw.HSteamNetConnection) callconv(.c) raw.EResult {
        return .k_EResultOK;
    }
    fn nsCloseConn(_: *raw.ISteamNetworkingSockets, _: raw.HSteamNetConnection, _: c_int, _: ?[*:0]const u8, _: bool) callconv(.c) bool {
        return true;
    }
    fn nsCloseListen(_: *raw.ISteamNetworkingSockets, _: raw.HSteamListenSocket) callconv(.c) bool {
        return true;
    }
    fn nsSend(_: *raw.ISteamNetworkingSockets, _: raw.HSteamNetConnection, _: ?*const anyopaque, _: raw.uint32, _: c_int, out_num: ?*raw.int64) callconv(.c) raw.EResult {
        out_num.?.* = 999;
        return .k_EResultOK;
    }
    fn nsInfo(_: *raw.ISteamNetworkingSockets, _: raw.HSteamNetConnection, out: ?*raw.SteamNetConnectionInfo_t) callconv(.c) bool {
        out.?.* = std.mem.zeroes(raw.SteamNetConnectionInfo_t);
        out.?.m_eState = .k_ESteamNetworkingConnectionState_Connected;
        return true;
    }
    fn nuInitRelay(_: *raw.ISteamNetworkingUtils) callconv(.c) void {}
    fn nuTimestamp(_: *raw.ISteamNetworkingUtils) callconv(.c) raw.int64 {
        return 123456789;
    }
    fn nuPopCount(_: *raw.ISteamNetworkingUtils) callconv(.c) c_int {
        return 24;
    }

    // Input mocks.
    fn inputInit(_: *raw.ISteamInput, _: bool) callconv(.c) bool {
        return true;
    }
    fn inputShutdown(_: *raw.ISteamInput) callconv(.c) bool {
        return true;
    }
    fn inputRunFrame(_: *raw.ISteamInput, _: bool) callconv(.c) void {}
    fn inputControllers(_: *raw.ISteamInput, out: ?*raw.InputHandle_t) callconv(.c) c_int {
        const ptr: [*]raw.InputHandle_t = @ptrCast(out.?);
        ptr[0] = 0x101;
        ptr[1] = 0x102;
        return 2;
    }
    fn inputActionSet(_: *raw.ISteamInput, _: ?[*:0]const u8) callconv(.c) raw.InputActionSetHandle_t {
        return 1;
    }
    fn inputActivateSet(_: *raw.ISteamInput, _: raw.InputHandle_t, _: raw.InputActionSetHandle_t) callconv(.c) void {}
    fn inputDigitalHandle(_: *raw.ISteamInput, _: ?[*:0]const u8) callconv(.c) raw.InputDigitalActionHandle_t {
        return 2;
    }
    fn inputDigitalData(_: *raw.ISteamInput, _: raw.InputHandle_t, _: raw.InputDigitalActionHandle_t) callconv(.c) raw.InputDigitalActionData_t {
        return .{ .bState = true, .bActive = true };
    }
    fn inputAnalogHandle(_: *raw.ISteamInput, _: ?[*:0]const u8) callconv(.c) raw.InputAnalogActionHandle_t {
        return 3;
    }
    fn inputAnalogData(_: *raw.ISteamInput, _: raw.InputHandle_t, _: raw.InputAnalogActionHandle_t) callconv(.c) raw.InputAnalogActionData_t {
        return .{ .eMode = .k_EInputSourceMode_AbsoluteMouse, .x = 0.5, .y = -0.25, .bActive = true };
    }

    // UGC mocks.
    fn ugcCreateQuery(_: *raw.ISteamUGC, _: raw.EUGCQuery, _: raw.EUGCMatchingUGCType, _: raw.AppId_t, _: raw.AppId_t, _: raw.uint32) callconv(.c) raw.UGCQueryHandle_t {
        return 7001;
    }
    fn ugcSendQuery(_: *raw.ISteamUGC, _: raw.UGCQueryHandle_t) callconv(.c) raw.SteamAPICall_t {
        return 7002;
    }
    fn ugcReleaseQuery(_: *raw.ISteamUGC, _: raw.UGCQueryHandle_t) callconv(.c) bool {
        return true;
    }
    fn ugcNumSubscribed(_: *raw.ISteamUGC, _: bool) callconv(.c) raw.uint32 {
        return 2;
    }
    fn ugcGetSubscribed(_: *raw.ISteamUGC, out: ?*raw.PublishedFileId_t, max: raw.uint32, _: bool) callconv(.c) raw.uint32 {
        const ptr: [*]raw.PublishedFileId_t = @ptrCast(out.?);
        const count = @min(max, 2);
        if (count >= 1) ptr[0] = 9001;
        if (count >= 2) ptr[1] = 9002;
        return count;
    }

    // Screenshots mocks.
    fn ssTrigger(_: *raw.ISteamScreenshots) callconv(.c) void {}
    fn ssHook(_: *raw.ISteamScreenshots, hook: bool) callconv(.c) void {
        screenshots_hooked = hook;
    }
    fn ssIsHooked(_: *raw.ISteamScreenshots) callconv(.c) bool {
        return screenshots_hooked;
    }
    fn ssWrite(_: *raw.ISteamScreenshots, _: ?*anyopaque, _: raw.uint32, _: c_int, _: c_int) callconv(.c) raw.ScreenshotHandle {
        return 55;
    }
    fn ssSetLoc(_: *raw.ISteamScreenshots, _: raw.ScreenshotHandle, _: ?[*:0]const u8) callconv(.c) bool {
        return true;
    }

    // Timeline mocks.
    fn tlSetTooltip(_: *raw.ISteamTimeline, _: ?[*:0]const u8, _: f32) callconv(.c) void {}
    fn tlClearTooltip(_: *raw.ISteamTimeline, _: f32) callconv(.c) void {}
    fn tlSetMode(_: *raw.ISteamTimeline, _: raw.ETimelineGameMode) callconv(.c) void {}
    fn tlAddEvent(_: *raw.ISteamTimeline, _: ?[*:0]const u8, _: ?[*:0]const u8, _: ?[*:0]const u8, _: raw.uint32, _: f32, _: raw.ETimelineEventClipPriority) callconv(.c) raw.uint64 {
        return 888;
    }

    // RemotePlay mocks.
    fn rpSessionCount(_: *raw.ISteamRemotePlay) callconv(.c) raw.uint32 {
        return 1;
    }
    fn rpSessionId(_: *raw.ISteamRemotePlay, _: c_int) callconv(.c) raw.RemotePlaySessionID_t {
        return 301;
    }
    fn rpSessionSteamId(_: *raw.ISteamRemotePlay, _: raw.RemotePlaySessionID_t) callconv(.c) raw.CSteamID {
        return steam.SteamId.init(301, 1, .individual, .public).toInt();
    }
    fn rpClientName(_: *raw.ISteamRemotePlay, _: raw.RemotePlaySessionID_t) callconv(.c) ?[*:0]const u8 {
        return "SteamDeck";
    }
    fn rpInvite(_: *raw.ISteamRemotePlay, _: raw.CSteamID) callconv(.c) bool {
        return true;
    }

    // Inventory mocks.
    fn invStatus(_: *raw.ISteamInventory, _: raw.SteamInventoryResult_t) callconv(.c) raw.EResult {
        return .k_EResultOK;
    }
    fn invGetAll(_: *raw.ISteamInventory, out: ?*raw.SteamInventoryResult_t) callconv(.c) bool {
        out.?.* = 12;
        return true;
    }
    fn invDestroy(_: *raw.ISteamInventory, _: raw.SteamInventoryResult_t) callconv(.c) void {}
    fn invLoadDefs(_: *raw.ISteamInventory) callconv(.c) bool {
        return true;
    }
    fn invGetDefs(_: *raw.ISteamInventory, out: ?*raw.SteamItemDef_t, count_ptr: ?*raw.uint32) callconv(.c) bool {
        const defs = [_]raw.SteamItemDef_t{ 100, 200, 300 };
        if (out == null) {
            count_ptr.?.* = defs.len;
            return true;
        }
        if (count_ptr.?.* < defs.len) {
            count_ptr.?.* = defs.len;
            return false;
        }
        const ptr: [*]raw.SteamItemDef_t = @ptrCast(out.?);
        for (defs, 0..) |d, i| ptr[i] = d;
        count_ptr.?.* = defs.len;
        return true;
    }

    fn backend() steam.Backend {
        return steam.Backend.fromVTable(.{
            .SteamAPI_InitFlat = &initFlat,
            .SteamAPI_Shutdown = &shutdown,
            .SteamAPI_RestartAppIfNecessary = &restartApp,
            .SteamAPI_GetHSteamPipe = &getPipe,
            .SteamAPI_GetHSteamUser = &getUserHandle,
            .SteamAPI_ManualDispatch_Init = &manualDispatchInit,
            .SteamInternal_CreateInterface = &createInterface,
            .SteamInternal_GameServer_Init_V2 = &gsInit,
            .SteamGameServer_Shutdown = &gsShutdown,
            .SteamGameServer_GetHSteamPipe = &gsGetPipe,
            .SteamGameServer_GetHSteamUser = &gsGetUser,
            .SteamAPI_SteamNetworkingSockets_SteamAPI_v013 = &getNetSockets,
            .SteamAPI_SteamNetworkingUtils_SteamAPI_v004 = &getNetUtils,
            .SteamAPI_SteamTimeline_v004 = &getTimeline,
            .SteamAPI_ISteamClient_SetWarningMessageHook = &setWarningHook,
            .SteamAPI_ISteamClient_GetISteamUser = &getISteamUser,
            .SteamAPI_ISteamClient_GetISteamFriends = &getISteamFriends,
            .SteamAPI_ISteamClient_GetISteamUserStats = &getISteamUserStats,
            .SteamAPI_ISteamClient_GetISteamApps = &getISteamApps,
            .SteamAPI_ISteamClient_GetISteamRemoteStorage = &getISteamRemoteStorage,
            .SteamAPI_ISteamClient_GetISteamUtils = &getISteamUtils,
            .SteamAPI_ISteamClient_GetISteamMatchmaking = &getISteamMatchmaking,
            .SteamAPI_ISteamClient_GetISteamInput = &getISteamInput,
            .SteamAPI_ISteamClient_GetISteamUGC = &getISteamUGC,
            .SteamAPI_ISteamClient_GetISteamScreenshots = &getISteamScreenshots,
            .SteamAPI_ISteamClient_GetISteamRemotePlay = &getISteamRemotePlay,
            .SteamAPI_ISteamClient_GetISteamInventory = &getISteamInventory,
            .SteamAPI_ISteamUser_BLoggedOn = &userLoggedOn,
            .SteamAPI_ISteamUser_GetSteamID = &userSteamId,
            .SteamAPI_ISteamUser_GetPlayerSteamLevel = &userLevel,
            .SteamAPI_ISteamUser_GetAuthSessionTicket = &userGetAuthTicket,
            .SteamAPI_ISteamUser_CancelAuthTicket = &userCancelTicket,
            .SteamAPI_ISteamFriends_GetPersonaName = &friendsPersonaName,
            .SteamAPI_ISteamFriends_GetPersonaState = &friendsPersonaState,
            .SteamAPI_ISteamFriends_GetFriendCount = &friendsGetCount,
            .SteamAPI_ISteamFriends_GetFriendByIndex = &friendsGetByIndex,
            .SteamAPI_ISteamFriends_GetFriendPersonaName = &friendsGetFriendName,
            .SteamAPI_ISteamFriends_SetRichPresence = &friendsSetRichPresence,
            .SteamAPI_ISteamFriends_ClearRichPresence = &friendsClearRichPresence,
            .SteamAPI_ISteamUserStats_GetStatInt32 = &statsGetInt,
            .SteamAPI_ISteamUserStats_SetStatInt32 = &statsSetInt,
            .SteamAPI_ISteamUserStats_GetAchievement = &statsGetAch,
            .SteamAPI_ISteamUserStats_SetAchievement = &statsSetAch,
            .SteamAPI_ISteamUserStats_ClearAchievement = &statsClearAch,
            .SteamAPI_ISteamUserStats_StoreStats = &statsStore,
            .SteamAPI_ISteamUserStats_RequestUserStats = &statsRequestUser,
            .SteamAPI_ISteamApps_BIsSubscribed = &appsSubscribed,
            .SteamAPI_ISteamApps_BIsDlcInstalled = &appsDlcInstalled,
            .SteamAPI_ISteamApps_GetCurrentGameLanguage = &appsLanguage,
            .SteamAPI_ISteamApps_GetDLCCount = &appsDlcCount,
            .SteamAPI_ISteamApps_BGetDLCDataByIndex = &appsDlcData,
            .SteamAPI_ISteamApps_GetAppBuildId = &appsBuildId,
            .SteamAPI_ISteamRemoteStorage_FileWrite = &rsWrite,
            .SteamAPI_ISteamRemoteStorage_FileRead = &rsRead,
            .SteamAPI_ISteamRemoteStorage_FileDelete = &rsDelete,
            .SteamAPI_ISteamRemoteStorage_FileExists = &rsExists,
            .SteamAPI_ISteamRemoteStorage_GetFileSize = &rsSize,
            .SteamAPI_ISteamRemoteStorage_GetFileCount = &rsCount,
            .SteamAPI_ISteamRemoteStorage_GetFileNameAndSize = &rsNameAndSize,
            .SteamAPI_ISteamUtils_GetAppID = &utilsAppId,
            .SteamAPI_ISteamUtils_GetIPCountry = &utilsCountry,
            .SteamAPI_ISteamUtils_IsRunningOnSteamHardware = &utilsSteamHardware,
            .SteamAPI_ISteamUtils_ShowGamepadTextInput = &utilsShowText,
            .SteamAPI_ISteamUtils_GetEnteredGamepadTextLength = &utilsTextLen,
            .SteamAPI_ISteamUtils_GetEnteredGamepadTextInput = &utilsTextInput,
            .SteamAPI_ISteamMatchmaking_CreateLobby = &mmCreateLobby,
            .SteamAPI_ISteamMatchmaking_JoinLobby = &mmJoinLobby,
            .SteamAPI_ISteamMatchmaking_LeaveLobby = &mmLeaveLobby,
            .SteamAPI_ISteamMatchmaking_GetNumLobbyMembers = &mmNumMembers,
            .SteamAPI_ISteamMatchmaking_GetLobbyMemberByIndex = &mmMemberByIdx,
            .SteamAPI_ISteamMatchmaking_GetLobbyData = &mmGetData,
            .SteamAPI_ISteamMatchmaking_SetLobbyData = &mmSetData,
            .SteamAPI_ISteamNetworkingSockets_CreateListenSocketIP = &nsListen,
            .SteamAPI_ISteamNetworkingSockets_ConnectByIPAddress = &nsConnect,
            .SteamAPI_ISteamNetworkingSockets_AcceptConnection = &nsAccept,
            .SteamAPI_ISteamNetworkingSockets_CloseConnection = &nsCloseConn,
            .SteamAPI_ISteamNetworkingSockets_CloseListenSocket = &nsCloseListen,
            .SteamAPI_ISteamNetworkingSockets_SendMessageToConnection = &nsSend,
            .SteamAPI_ISteamNetworkingSockets_GetConnectionInfo = &nsInfo,
            .SteamAPI_ISteamNetworkingUtils_InitRelayNetworkAccess = &nuInitRelay,
            .SteamAPI_ISteamNetworkingUtils_GetLocalTimestamp = &nuTimestamp,
            .SteamAPI_ISteamNetworkingUtils_GetPOPCount = &nuPopCount,
            .SteamAPI_ISteamInput_Init = &inputInit,
            .SteamAPI_ISteamInput_Shutdown = &inputShutdown,
            .SteamAPI_ISteamInput_RunFrame = &inputRunFrame,
            .SteamAPI_ISteamInput_GetConnectedControllers = &inputControllers,
            .SteamAPI_ISteamInput_GetActionSetHandle = &inputActionSet,
            .SteamAPI_ISteamInput_ActivateActionSet = &inputActivateSet,
            .SteamAPI_ISteamInput_GetDigitalActionHandle = &inputDigitalHandle,
            .SteamAPI_ISteamInput_GetDigitalActionData = &inputDigitalData,
            .SteamAPI_ISteamInput_GetAnalogActionHandle = &inputAnalogHandle,
            .SteamAPI_ISteamInput_GetAnalogActionData = &inputAnalogData,
            .SteamAPI_ISteamUGC_CreateQueryAllUGCRequestPage = &ugcCreateQuery,
            .SteamAPI_ISteamUGC_SendQueryUGCRequest = &ugcSendQuery,
            .SteamAPI_ISteamUGC_ReleaseQueryUGCRequest = &ugcReleaseQuery,
            .SteamAPI_ISteamUGC_GetNumSubscribedItems = &ugcNumSubscribed,
            .SteamAPI_ISteamUGC_GetSubscribedItems = &ugcGetSubscribed,
            .SteamAPI_ISteamScreenshots_TriggerScreenshot = &ssTrigger,
            .SteamAPI_ISteamScreenshots_HookScreenshots = &ssHook,
            .SteamAPI_ISteamScreenshots_IsScreenshotsHooked = &ssIsHooked,
            .SteamAPI_ISteamScreenshots_WriteScreenshot = &ssWrite,
            .SteamAPI_ISteamScreenshots_SetLocation = &ssSetLoc,
            .SteamAPI_ISteamTimeline_SetTimelineTooltip = &tlSetTooltip,
            .SteamAPI_ISteamTimeline_ClearTimelineTooltip = &tlClearTooltip,
            .SteamAPI_ISteamTimeline_SetTimelineGameMode = &tlSetMode,
            .SteamAPI_ISteamTimeline_AddInstantaneousTimelineEvent = &tlAddEvent,
            .SteamAPI_ISteamRemotePlay_GetSessionCount = &rpSessionCount,
            .SteamAPI_ISteamRemotePlay_GetSessionID = &rpSessionId,
            .SteamAPI_ISteamRemotePlay_GetSessionSteamID = &rpSessionSteamId,
            .SteamAPI_ISteamRemotePlay_GetSessionClientName = &rpClientName,
            .SteamAPI_ISteamRemotePlay_BSendRemotePlayTogetherInvite = &rpInvite,
            .SteamAPI_ISteamInventory_GetResultStatus = &invStatus,
            .SteamAPI_ISteamInventory_GetAllItems = &invGetAll,
            .SteamAPI_ISteamInventory_DestroyResult = &invDestroy,
            .SteamAPI_ISteamInventory_LoadItemDefinitions = &invLoadDefs,
            .SteamAPI_ISteamInventory_GetItemDefinitionIDs = &invGetDefs,
        });
    }
};

test "Client lifecycle handles RestartRequired, NoSteamClient, SteamErrMsg, warning hook, and deinit" {
    MockState.reset();
    const backend = MockState.backend();

    MockState.restart_required = true;
    try std.testing.expectError(
        error.RestartRequired,
        steam.Client.init(.{
            .app_id = .fromInt(480),
            .restart_if_necessary = true,
            .backend = &backend,
        }),
    );

    MockState.restart_required = false;
    MockState.init_result = .k_ESteamAPIInitResult_NoSteamClient;
    MockState.init_err_text = "Steam client is not running";
    var err_buf: [128]u8 = @splat(0);
    try std.testing.expectError(
        error.NoSteamClient,
        steam.Client.init(.{
            .err_msg_buf = &err_buf,
            .backend = &backend,
        }),
    );
    try std.testing.expectEqualStrings("Steam client is not running", std.mem.sliceTo(&err_buf, 0));

    MockState.init_result = .k_ESteamAPIInitResult_OK;
    var client = try steam.Client.init(.{
        .hook_warnings_to_log = true,
        .backend = &backend,
    });
    try std.testing.expectEqual(@as(usize, 1), MockState.manual_dispatch_init_count);
    try std.testing.expect(MockState.warning_hook != null);

    client.deinit();
    client.deinit();
    try std.testing.expectEqual(@as(usize, 1), MockState.shutdown_count);
    try std.testing.expect(MockState.warning_hook == null);
}

test "GameServer lifecycle initializes pipe and shuts down cleanly" {
    MockState.reset();
    const backend = MockState.backend();

    var server = try steam.GameServer.init(.{
        .game_port = 27015,
        .query_port = 27016,
        .backend = &backend,
    });
    try std.testing.expectEqual(@as(i32, 33), server.pipe.toInt());
    try std.testing.expectEqual(@as(i32, 44), server.user_handle.toInt());
    try std.testing.expectEqual(@as(u32, 480), server.utils().getAppId().toInt());

    server.deinit();
    server.deinit();
    try std.testing.expectEqual(@as(usize, 1), MockState.gs_shutdown_count);
}

test "Tier 1 interfaces: User, Friends, UserStats, Apps, RemoteStorage, Utils" {
    MockState.reset();
    const allocator = std.testing.allocator;
    const backend = MockState.backend();

    var client = try steam.Client.init(.{ .backend = &backend });
    defer client.deinit();

    // User
    const user = client.user();
    try std.testing.expect(user.isLoggedOn());
    try std.testing.expectEqual(@as(u32, 1001), user.getSteamId().accountId());
    try std.testing.expectEqual(@as(i32, 42), user.getPlayerSteamLevel());

    var tiny_buf: [4]u8 = undefined;
    try std.testing.expectError(error.BufferTooSmall, user.getAuthSessionTicket(&tiny_buf, null));

    var fit_buf: [16]u8 = undefined;
    const ticket = try user.getAuthSessionTicket(&fit_buf, null);
    try std.testing.expectEqual(@as(u32, 77), ticket.handle.toInt());
    try std.testing.expectEqualStrings("AUTH_TICKET_DATA", ticket.bytes);
    user.cancelAuthTicket(ticket.handle);
    try std.testing.expectEqual(@as(u32, 77), MockState.ticket_canceled);

    const alloc_ticket = try user.getAuthSessionTicketAlloc(allocator, 64, null);
    defer allocator.free(alloc_ticket.bytes);
    try std.testing.expectEqualStrings("AUTH_TICKET_DATA", alloc_ticket.bytes);

    // Friends: 0, 1, and N friends + reset
    const friends = client.friends();
    try std.testing.expectEqualStrings("ZigPlayer", friends.getPersonaName());
    try std.testing.expectEqual(raw.EPersonaState.k_EPersonaStateOnline, friends.getPersonaState());

    MockState.friend_count = 0;
    var empty_it = friends.friends(.k_EFriendFlagImmediate);
    try std.testing.expectEqual(@as(usize, 0), empty_it.len());
    try std.testing.expect(empty_it.next() == null);

    MockState.friend_count = 1;
    MockState.friend_ids[0] = steam.SteamId.init(50, 1, .individual, .public).toInt();
    var one_it = friends.friends(.k_EFriendFlagImmediate);
    try std.testing.expectEqual(@as(usize, 1), one_it.len());
    try std.testing.expectEqual(@as(u32, 50), one_it.next().?.accountId());
    try std.testing.expect(one_it.next() == null);

    MockState.friend_count = 3;
    MockState.friend_ids[1] = steam.SteamId.init(51, 1, .individual, .public).toInt();
    MockState.friend_ids[2] = steam.SteamId.init(52, 1, .individual, .public).toInt();
    var multi_it = friends.friends(.k_EFriendFlagImmediate);
    try std.testing.expectEqual(@as(usize, 3), multi_it.len());
    try std.testing.expectEqual(@as(u32, 50), multi_it.next().?.accountId());
    try std.testing.expectEqual(@as(u32, 51), multi_it.next().?.accountId());
    multi_it.reset();
    try std.testing.expectEqual(@as(u32, 50), multi_it.next().?.accountId());
    try std.testing.expectEqualStrings("Buddy", friends.getFriendPersonaName(steam.SteamId.fromInt(MockState.friend_ids[0])));
    try friends.setRichPresence("status", "Playing");
    friends.clearRichPresence();

    // UserStats
    const stats = client.userStats();
    try std.testing.expectEqual(@as(i32, 10), try stats.getStatInt32("score"));
    try stats.setStatInt32("score", 99);
    try std.testing.expectEqual(@as(i32, 99), try stats.getStatInt32("score"));
    try std.testing.expect(!(try stats.getAchievement("FIRST_WIN")));
    try stats.setAchievement("FIRST_WIN");
    try std.testing.expect(try stats.getAchievement("FIRST_WIN"));
    try stats.storeStats();
    try std.testing.expect(MockState.stats_stored);
    try stats.clearAchievement("FIRST_WIN");
    try std.testing.expect(!(try stats.getAchievement("FIRST_WIN")));
    const stats_call = try stats.requestUserStats(user.getSteamId());
    try std.testing.expectEqual(@as(u64, 8080), stats_call.toInt());

    // Apps
    const apps = client.apps();
    try std.testing.expect(apps.isSubscribed());
    try std.testing.expect(apps.isDlcInstalled(.fromInt(900)));
    try std.testing.expect(!apps.isDlcInstalled(.fromInt(999)));
    try std.testing.expectEqualStrings("english", apps.getCurrentGameLanguage());
    try std.testing.expectEqual(@as(i32, 12345), apps.getAppBuildId());

    var dlc_it = apps.dlcs();
    try std.testing.expectEqual(@as(usize, 2), dlc_it.len());
    const dlc0 = dlc_it.next().?;
    try std.testing.expectEqual(@as(u32, 900), dlc0.app_id.toInt());
    try std.testing.expectEqualStrings("Soundtrack", dlc0.name());
    dlc_it.reset();
    try std.testing.expectEqual(@as(u32, 900), dlc_it.next().?.app_id.toInt());

    // RemoteStorage
    const rs = client.remoteStorage();
    try rs.fileWrite("save.dat", "hello-cloud");
    try std.testing.expect(rs.fileExists("save.dat"));
    try std.testing.expectEqual(@as(usize, 11), rs.getFileSize("save.dat"));

    var small_rs_buf: [4]u8 = undefined;
    try std.testing.expectEqualStrings("hell", try rs.fileRead("save.dat", &small_rs_buf));

    var rs_buf: [32]u8 = undefined;
    const read_slice = try rs.fileRead("save.dat", &rs_buf);
    try std.testing.expectEqualStrings("hello-cloud", read_slice);

    const alloc_slice = try rs.fileReadAlloc(allocator, "save.dat");
    defer allocator.free(alloc_slice);
    try std.testing.expectEqualStrings("hello-cloud", alloc_slice);

    var file_it = rs.files();
    try std.testing.expectEqual(@as(usize, 1), file_it.len());
    const file0 = file_it.next().?;
    try std.testing.expectEqualStrings("save.dat", file0.name);
    try std.testing.expectEqual(@as(usize, 11), file0.size_bytes);
    try rs.fileDelete("save.dat");
    try std.testing.expect(!rs.fileExists("save.dat"));

    // Utils
    const utils = client.utils();
    try std.testing.expectEqual(@as(u32, 480), utils.getAppId().toInt());
    try std.testing.expectEqualStrings("DE", utils.getIpCountry());
    try std.testing.expectEqual(raw.ESteamHardwareType.k_ESteamHardwareTypeSteamDeck, utils.isRunningOnSteamHardware());
    try utils.showGamepadTextInput(.k_EGamepadTextInputModeNormal, .k_EGamepadTextInputLineModeSingleLine, "Enter name", 64, null);

    var text_buf: [32]u8 = undefined;
    const entered = try utils.getEnteredGamepadTextInput(&text_buf);
    try std.testing.expectEqualStrings("PlayerOne", entered);

    const entered_alloc = try utils.getEnteredGamepadTextInputAlloc(allocator);
    defer allocator.free(entered_alloc);
    try std.testing.expectEqualStrings("PlayerOne", entered_alloc);
}

test "Tier 2 interfaces: Matchmaking, Networking, Input, UGC, Screenshots, Timeline, RemotePlay, Inventory" {
    MockState.reset();
    const allocator = std.testing.allocator;
    const backend = MockState.backend();

    var client = try steam.Client.init(.{ .backend = &backend });
    defer client.deinit();

    // Matchmaking
    const mm = client.matchmaking();
    const create_call = try mm.createLobby(.k_ELobbyTypePublic, 4);
    try std.testing.expectEqual(@as(u64, 5130), create_call.toInt());
    try std.testing.expectEqual(raw.LobbyCreated_t.callback_id, @TypeOf(create_call).callback_id);

    const lobby_id = steam.LobbyId.fromInt(900001);
    const join_call = try mm.joinLobby(lobby_id);
    try std.testing.expectEqual(@as(u64, 5040), join_call.toInt());
    try mm.setLobbyData(lobby_id, "map", "arena");
    try std.testing.expectEqualStrings("arena", mm.getLobbyData(lobby_id, "map"));

    var member_it = mm.lobbyMembers(lobby_id);
    try std.testing.expectEqual(@as(usize, 2), member_it.len());
    try std.testing.expectEqual(@as(u32, 200), member_it.next().?.accountId());
    try std.testing.expectEqual(@as(u32, 201), member_it.next().?.accountId());
    mm.leaveLobby(lobby_id);

    // NetworkingSockets & NetworkingUtils
    const sockets = client.networkingSockets();
    const addr: raw.SteamNetworkingIPAddr = .{ .m_ipv6 = @splat(0), .m_port = 27015 };
    const listen = try sockets.createListenSocketIp(&addr, &.{});
    const conn = try sockets.connectByIpAddress(&addr, &.{});
    try sockets.acceptConnection(conn);
    const msg_num = try sockets.sendMessageToConnection(conn, "ping", 0);
    try std.testing.expectEqual(@as(i64, 999), msg_num);
    try std.testing.expectEqual(raw.ESteamNetworkingConnectionState.k_ESteamNetworkingConnectionState_Connected, (try sockets.getConnectionInfo(conn)).m_eState);
    try sockets.closeConnection(conn, 0, "done", false);
    try sockets.closeListenSocket(listen);

    const net_utils = client.networkingUtils();
    net_utils.initRelayNetworkAccess();
    try std.testing.expectEqual(@as(i64, 123456789), net_utils.getLocalTimestamp());
    try std.testing.expectEqual(@as(usize, 24), net_utils.getPopCount());

    // Input
    const input = client.input();
    try input.init(true);
    input.runFrame();
    var short_ctrl: [4]steam.InputHandle = undefined;
    try std.testing.expectError(error.BufferTooSmall, input.getConnectedControllers(&short_ctrl));

    var ctrl_buf: [steam.interfaces.Input.max_controllers]steam.InputHandle = undefined;
    const controllers = try input.getConnectedControllers(&ctrl_buf);
    try std.testing.expectEqual(@as(usize, 2), controllers.len);
    const set_h = input.getActionSetHandle("InGame");
    input.activateActionSet(controllers[0], set_h);
    const dig_h = input.getDigitalActionHandle("Jump");
    try std.testing.expect(input.getDigitalActionData(controllers[0], dig_h).bState);
    const ana_h = input.getAnalogActionHandle("Move");
    try std.testing.expectApproxEqAbs(@as(f32, 0.5), input.getAnalogActionData(controllers[0], ana_h).x, 0.001);
    try input.shutdown();

    // UGC
    const ugc = client.ugc();
    const query = try ugc.createQueryAllUgcRequestPage(.k_EUGCQuery_RankedByVote, .k_EUGCMatchingUGCType_Items, .fromInt(480), .fromInt(480), 1);
    const query_call = try ugc.sendQueryUgcRequest(query);
    try std.testing.expectEqual(@as(u64, 7002), query_call.toInt());
    try ugc.releaseQueryUgcRequest(query);
    const sub_items = try ugc.getSubscribedItemsAlloc(allocator);
    defer allocator.free(sub_items);
    try std.testing.expectEqual(@as(usize, 2), sub_items.len);
    try std.testing.expectEqual(@as(u64, 9001), sub_items[0].toInt());
    var no_space: [0]steam.PublishedFileId = .{};
    try std.testing.expectError(error.BufferTooSmall, ugc.getSubscribedItems(&no_space));

    // Screenshots
    const ss = client.screenshots();
    ss.triggerScreenshot();
    ss.hookScreenshots(true);
    try std.testing.expect(ss.isScreenshotsHooked());
    const shot = try ss.writeScreenshot(&.{ 255, 0, 0 }, 1, 1);
    try std.testing.expectEqual(@as(u32, 55), shot.toInt());
    try ss.setLocation(shot, "Level 1");

    // Timeline
    const tl = client.timeline();
    tl.setTimelineTooltip("Boss fight", 0.0);
    tl.setTimelineGameMode(.k_ETimelineGameMode_Playing);
    const event_id = try tl.addInstantaneousTimelineEvent(
        "Victory",
        "Defeated boss",
        "steam_trophy",
        10,
        0.0,
        .k_ETimelineEventClipPriority_Standard,
    );
    try std.testing.expectEqual(@as(u64, 888), event_id.toInt());
    tl.clearTimelineTooltip(0.0);

    // RemotePlay
    const rp = client.remotePlay();
    var sess_it = rp.sessions();
    try std.testing.expectEqual(@as(usize, 1), sess_it.len());
    const sess = sess_it.next().?;
    try std.testing.expectEqual(@as(u32, 301), rp.getSessionSteamId(sess).accountId());
    try std.testing.expectEqualStrings("SteamDeck", rp.getSessionClientName(sess));
    try rp.sendRemotePlayTogetherInvite(rp.getSessionSteamId(sess));

    // Inventory
    const inv = client.inventory();
    try inv.loadItemDefinitions();
    const inv_res = try inv.getAllItems();
    try inv.getResultStatus(inv_res);
    const defs = try inv.getItemDefinitionIdsAlloc(allocator);
    defer allocator.free(defs);
    try std.testing.expectEqual(@as(usize, 3), defs.len);
    try std.testing.expectEqual(@as(i32, 200), defs[1].toInt());
    inv.destroyResult(inv_res);
}

test "Full-coverage API surface across all 15 interfaces" {
    const allocator = std.testing.allocator;
    const Mocks = struct {
        fn getWebAuth(_: *raw.ISteamUser, _: ?[*:0]const u8) callconv(.c) raw.HAuthTicket {
            return 321;
        }
        fn beginAuth(_: *raw.ISteamUser, _: ?*const anyopaque, _: c_int, _: raw.CSteamID) callconv(.c) raw.EBeginAuthSessionResult {
            return .k_EBeginAuthSessionResultOK;
        }
        fn voiceRate(_: *raw.ISteamUser) callconv(.c) u32 {
            return 24000;
        }
        fn getAvatar(_: *raw.ISteamFriends, _: raw.CSteamID) callconv(.c) c_int {
            return 7;
        }
        fn findLb(_: *raw.ISteamUserStats, _: ?[*:0]const u8) callconv(.c) raw.SteamAPICall_t {
            return 9001;
        }
        fn uploadScore(
            _: *raw.ISteamUserStats,
            _: raw.SteamLeaderboard_t,
            _: raw.ELeaderboardUploadScoreMethod,
            _: c_int,
            _: ?*const c_int,
            _: c_int,
        ) callconv(.c) raw.SteamAPICall_t {
            return 9002;
        }
        fn getBetaName(_: *raw.ISteamApps, buf: ?[*:0]u8, len: c_int) callconv(.c) bool {
            const name = "public-beta";
            if (len <= name.len) return false;
            const dst = buf.?[0..@intCast(len)];
            @memcpy(dst[0..name.len], name);
            dst[name.len] = 0;
            return true;
        }
        fn getQuota(_: *raw.ISteamRemoteStorage, total: ?*u64, avail: ?*u64) callconv(.c) bool {
            total.?.* = 100_000;
            avail.?.* = 80_000;
            return true;
        }
        fn getImageSize(_: *raw.ISteamUtils, _: c_int, w: ?*u32, h: ?*u32) callconv(.c) bool {
            w.?.* = 2;
            h.?.* = 2;
            return true;
        }
        fn getImageRgba(_: *raw.ISteamUtils, _: c_int, dest: ?[*]u8, len: c_int) callconv(.c) bool {
            if (len < 16) return false;
            @memset(@as([*]u8, @ptrCast(dest.?))[0..16], 0xAA);
            return true;
        }
        fn filterText(
            _: *raw.ISteamUtils,
            _: raw.ETextFilteringContext,
            _: raw.CSteamID,
            _: ?[*:0]const u8,
            out_buf: ?[*:0]u8,
            out_len: u32,
        ) callconv(.c) c_int {
            const clean = "hello";
            if (out_len <= clean.len) return -1;
            const dst = out_buf.?[0..out_len];
            @memcpy(dst[0..clean.len], clean);
            dst[clean.len] = 0;
            return 0;
        }
        fn reqLobbyList(_: *raw.ISteamMatchmaking) callconv(.c) raw.SteamAPICall_t {
            return 5100;
        }
        fn sendLobbyChat(_: *raw.ISteamMatchmaking, _: raw.CSteamID, _: ?*const anyopaque, _: c_int) callconv(.c) bool {
            return true;
        }
        fn createPollGroup(_: *raw.ISteamNetworkingSockets) callconv(.c) raw.HSteamNetPollGroup {
            return 42;
        }
        fn getFakeIp(_: *raw.ISteamNetworkingSockets, _: c_int, info: ?*raw.SteamNetworkingFakeIPResult_t) callconv(.c) void {
            info.?.* = std.mem.zeroes(raw.SteamNetworkingFakeIPResult_t);
            info.?.m_eResult = .k_EResultOK;
            info.?.m_unIP = 0xA9FE0102;
            info.?.m_identity.m_eType = .k_ESteamNetworkingIdentityType_SteamID;
            info.?.m_identity.m_cbSize = 8;
        }
        fn getAuthStatus(_: *raw.ISteamNetworkingSockets, details: ?*raw.SteamNetAuthenticationStatus_t) callconv(.c) raw.ESteamNetworkingAvailability {
            details.?.* = std.mem.zeroes(raw.SteamNetAuthenticationStatus_t);
            details.?.m_eAvail = .k_ESteamNetworkingAvailability_Current;
            return .k_ESteamNetworkingAvailability_Current;
        }
        fn getIdentity(_: *raw.ISteamNetworkingSockets, id: ?*raw.SteamNetworkingIdentity) callconv(.c) bool {
            id.?.* = std.mem.zeroes(raw.SteamNetworkingIdentity);
            id.?.m_eType = .k_ESteamNetworkingIdentityType_SteamID;
            id.?.m_cbSize = 8;
            return true;
        }
        fn getRelayStatus(_: *raw.ISteamNetworkingUtils, details: ?*raw.SteamRelayNetworkStatus_t) callconv(.c) raw.ESteamNetworkingAvailability {
            details.?.* = std.mem.zeroes(raw.SteamRelayNetworkStatus_t);
            details.?.m_eAvail = .k_ESteamNetworkingAvailability_Current;
            return .k_ESteamNetworkingAvailability_Current;
        }
        fn getMotion(_: *raw.ISteamInput, _: raw.InputHandle_t) callconv(.c) raw.InputMotionData_t {
            var m = std.mem.zeroes(raw.InputMotionData_t);
            m.rotQuatW = 1.0;
            return m;
        }
        fn createItem(_: *raw.ISteamUGC, _: raw.AppId_t, _: raw.EWorkshopFileType) callconv(.c) raw.SteamAPICall_t {
            return 3403;
        }
        fn addVrShot(_: *raw.ISteamScreenshots, _: raw.EVRScreenshotType, _: ?[*:0]const u8, _: ?[*:0]const u8) callconv(.c) raw.ScreenshotHandle {
            return 99;
        }
        fn startRangeEvent(
            _: *raw.ISteamTimeline,
            _: ?[*:0]const u8,
            _: ?[*:0]const u8,
            _: ?[*:0]const u8,
            _: u32,
            _: f32,
            _: raw.ETimelineEventClipPriority,
        ) callconv(.c) raw.TimelineEventHandle_t {
            return 777;
        }
        fn getRpRes(_: *raw.ISteamRemotePlay, _: raw.RemotePlaySessionID_t, x: ?*c_int, y: ?*c_int) callconv(.c) bool {
            x.?.* = 1920;
            y.?.* = 1080;
            return true;
        }
        fn reqPrices(_: *raw.ISteamInventory) callconv(.c) raw.SteamAPICall_t {
            return 4705;
        }
        fn getPrice(_: *raw.ISteamInventory, _: raw.SteamItemDef_t, cur: ?*u64, base: ?*u64) callconv(.c) bool {
            cur.?.* = 499;
            base.?.* = 999;
            return true;
        }
    };

    MockState.reset();
    var vtable = MockState.backend().vtable;
    vtable.SteamAPI_ISteamUser_GetAuthTicketForWebApi = &Mocks.getWebAuth;
    vtable.SteamAPI_ISteamUser_BeginAuthSession = &Mocks.beginAuth;
    vtable.SteamAPI_ISteamUser_GetVoiceOptimalSampleRate = &Mocks.voiceRate;
    vtable.SteamAPI_ISteamFriends_GetSmallFriendAvatar = &Mocks.getAvatar;
    vtable.SteamAPI_ISteamUserStats_FindLeaderboard = &Mocks.findLb;
    vtable.SteamAPI_ISteamUserStats_UploadLeaderboardScore = &Mocks.uploadScore;
    vtable.SteamAPI_ISteamApps_GetCurrentBetaName = &Mocks.getBetaName;
    vtable.SteamAPI_ISteamRemoteStorage_GetQuota = &Mocks.getQuota;
    vtable.SteamAPI_ISteamUtils_GetImageSize = &Mocks.getImageSize;
    vtable.SteamAPI_ISteamUtils_GetImageRGBA = &Mocks.getImageRgba;
    vtable.SteamAPI_ISteamUtils_FilterText = &Mocks.filterText;
    vtable.SteamAPI_ISteamMatchmaking_RequestLobbyList = &Mocks.reqLobbyList;
    vtable.SteamAPI_ISteamMatchmaking_SendLobbyChatMsg = &Mocks.sendLobbyChat;
    vtable.SteamAPI_ISteamNetworkingSockets_CreatePollGroup = &Mocks.createPollGroup;
    vtable.SteamAPI_ISteamNetworkingSockets_GetFakeIP = &Mocks.getFakeIp;
    vtable.SteamAPI_ISteamNetworkingSockets_GetAuthenticationStatus = &Mocks.getAuthStatus;
    vtable.SteamAPI_ISteamNetworkingSockets_GetIdentity = &Mocks.getIdentity;
    vtable.SteamAPI_ISteamNetworkingUtils_GetRelayNetworkStatus = &Mocks.getRelayStatus;
    vtable.SteamAPI_ISteamInput_GetMotionData = &Mocks.getMotion;
    vtable.SteamAPI_ISteamUGC_CreateItem = &Mocks.createItem;
    vtable.SteamAPI_ISteamScreenshots_AddVRScreenshotToLibrary = &Mocks.addVrShot;
    vtable.SteamAPI_ISteamTimeline_StartRangeTimelineEvent = &Mocks.startRangeEvent;
    vtable.SteamAPI_ISteamRemotePlay_BGetSessionClientResolution = &Mocks.getRpRes;
    vtable.SteamAPI_ISteamInventory_RequestPrices = &Mocks.reqPrices;
    vtable.SteamAPI_ISteamInventory_GetItemPrice = &Mocks.getPrice;

    const backend = steam.Backend.fromVTable(vtable);
    var client = try steam.Client.init(.{ .backend = &backend });
    defer client.deinit();

    // User expanded
    try std.testing.expectEqual(@as(u32, 321), (try client.user().getAuthTicketForWebApi("service")).toInt());
    try std.testing.expectEqual(raw.EBeginAuthSessionResult.k_EBeginAuthSessionResultOK, try client.user().beginAuthSession("tok", client.user().getSteamId()));
    try std.testing.expectEqual(@as(u32, 24000), client.user().getVoiceOptimalSampleRate());

    // Friends expanded
    try std.testing.expectEqual(@as(i32, 7), client.friends().getSmallFriendAvatar(client.user().getSteamId()).toInt());

    // UserStats expanded
    try std.testing.expectEqual(@as(u64, 9001), (try client.userStats().findLeaderboard("HighScores")).toInt());
    try std.testing.expectEqual(@as(u64, 9002), (try client.userStats().uploadLeaderboardScore(.fromInt(1), .k_ELeaderboardUploadScoreMethodKeepBest, 500, &.{ 1, 2 })).toInt());

    // Apps expanded
    var beta_buf: [32]u8 = undefined;
    try std.testing.expectEqualStrings("public-beta", (try client.apps().getCurrentBetaName(&beta_buf)).?);

    // RemoteStorage expanded
    const quota = try client.remoteStorage().getQuota();
    try std.testing.expectEqual(@as(u64, 100_000), quota.total_bytes);
    try std.testing.expectEqual(@as(u64, 80_000), quota.available_bytes);

    // Utils expanded
    const rgba = try client.utils().getImageRgbaAlloc(allocator, .fromInt(7));
    defer allocator.free(rgba);
    try std.testing.expectEqual(@as(usize, 16), rgba.len);
    var filter_buf: [32]u8 = undefined;
    try std.testing.expectEqualStrings("hello", try client.utils().filterText(.k_ETextFilteringContextChat, client.user().getSteamId(), "hello", &filter_buf));
    var undersized_filter_buf: [5]u8 = undefined;
    try std.testing.expectError(
        error.BufferTooSmall,
        client.utils().filterText(.k_ETextFilteringContextChat, client.user().getSteamId(), "hello", &undersized_filter_buf),
    );

    // Matchmaking expanded
    try std.testing.expectEqual(@as(u64, 5100), (try client.matchmaking().requestLobbyList()).toInt());
    try client.matchmaking().sendLobbyChatMsg(.fromInt(900001), "hi");

    // NetworkingSockets expanded
    const sockets = client.networkingSockets();
    try std.testing.expectEqual(@as(u32, 42), (try sockets.createPollGroup()).toInt());
    const fake_ip = try sockets.getFakeIp(0);
    try std.testing.expectEqual(@as(u32, 0xA9FE0102), fake_ip.m_unIP);
    try std.testing.expect(steam.interfaces.NetworkingSockets.identityEql(&fake_ip.m_identity, &fake_ip.m_identity));
    const auth_status = try sockets.getAuthenticationStatus();
    try std.testing.expectEqual(raw.ESteamNetworkingAvailability.k_ESteamNetworkingAvailability_Current, auth_status.availability);
    const local_id = try sockets.getIdentity();
    try std.testing.expect(steam.interfaces.NetworkingSockets.identityEql(&local_id, &fake_ip.m_identity));

    // NetworkingUtils expanded
    const relay = try client.networkingUtils().getRelayNetworkStatus();
    try std.testing.expectEqual(raw.ESteamNetworkingAvailability.k_ESteamNetworkingAvailability_Current, relay.availability);

    // Input expanded
    try std.testing.expectApproxEqAbs(@as(f32, 1.0), client.input().getMotionData(.fromInt(1)).rotQuatW, 0.001);

    // UGC expanded
    try std.testing.expectEqual(@as(u64, 3403), (try client.ugc().createItem(.fromInt(480), .k_EWorkshopFileTypeCommunity)).toInt());

    // Screenshots expanded
    try std.testing.expectEqual(@as(u32, 99), (try client.screenshots().addVrScreenshotToLibrary(.k_EVRScreenshotType_Stereo, "a.png", "b.png")).toInt());

    // Timeline expanded
    try std.testing.expectEqual(@as(u64, 777), (try client.timeline().startRangeTimelineEvent("Match", "Ranked", "icon", 1, 0.0, .k_ETimelineEventClipPriority_Standard)).toInt());

    // RemotePlay expanded
    const res = client.remotePlay().getSessionClientResolution(.fromInt(1)).?;
    try std.testing.expectEqual(@as(i32, 1920), res.width);
    try std.testing.expectEqual(@as(i32, 1080), res.height);

    // Inventory expanded
    try std.testing.expectEqual(@as(u64, 4705), (try client.inventory().requestPrices()).toInt());
    const price = try client.inventory().getItemPrice(.fromInt(100));
    try std.testing.expectEqual(@as(u64, 499), price.current_price);
    try std.testing.expectEqual(@as(u64, 999), price.base_price);
}

test "All public methods across all 15 interface wrappers compile cleanly" {
    const ifaces = [_]type{
        steam.interfaces.User,
        steam.interfaces.Friends,
        steam.interfaces.UserStats,
        steam.interfaces.Apps,
        steam.interfaces.RemoteStorage,
        steam.interfaces.Utils,
        steam.interfaces.Matchmaking,
        steam.interfaces.NetworkingSockets,
        steam.interfaces.NetworkingUtils,
        steam.interfaces.Input,
        steam.interfaces.UGC,
        steam.interfaces.Screenshots,
        steam.interfaces.Timeline,
        steam.interfaces.RemotePlay,
        steam.interfaces.Inventory,
    };
    comptime var total_methods: usize = 0;
    inline for (ifaces) |Iface| {
        inline for (@typeInfo(Iface).@"struct".decl_names) |decl_name| {
            const d = @field(Iface, decl_name);
            _ = &d;
            if (@typeInfo(@TypeOf(d)) == .@"fn") {
                total_methods += 1;
            }
        }
    }
    try std.testing.expect(total_methods >= 380);
}

test "boundary checks reject impossible payloads and preserve async read compatibility" {
    const Mocks = struct {
        fn zeroGamepadTextLength(_: *raw.ISteamUtils) callconv(.c) u32 {
            return 0;
        }

        fn oversizedImage(_: *raw.ISteamUtils, _: c_int, width: ?*u32, height: ?*u32) callconv(.c) bool {
            width.?.* = std.math.maxInt(u32);
            height.?.* = 2;
            return true;
        }

        fn oversizedResultProperty(
            _: *raw.ISteamInventory,
            _: raw.SteamInventoryResult_t,
            _: u32,
            _: ?[*:0]const u8,
            _: ?[*:0]u8,
            size: ?*u32,
        ) callconv(.c) bool {
            size.?.* = 64;
            return true;
        }

        fn oversizedDefinitionProperty(
            _: *raw.ISteamInventory,
            _: raw.SteamItemDef_t,
            _: ?[*:0]const u8,
            _: ?[*:0]u8,
            size: ?*u32,
        ) callconv(.c) bool {
            size.?.* = 64;
            return true;
        }

        fn readAsyncComplete(
            _: *raw.ISteamRemoteStorage,
            call: raw.SteamAPICall_t,
            buffer: ?*anyopaque,
            count: u32,
        ) callconv(.c) bool {
            if (call != 77 or count != 3 or buffer == null) return false;
            @memcpy(@as([*]u8, @ptrCast(buffer.?))[0..3], "abc");
            return true;
        }
    };

    MockState.reset();
    var vtable = MockState.backend().vtable;
    vtable.SteamAPI_ISteamUtils_GetEnteredGamepadTextLength = &Mocks.zeroGamepadTextLength;
    vtable.SteamAPI_ISteamUtils_GetImageSize = &Mocks.oversizedImage;
    vtable.SteamAPI_ISteamInventory_GetResultItemProperty = &Mocks.oversizedResultProperty;
    vtable.SteamAPI_ISteamInventory_GetItemDefinitionProperty = &Mocks.oversizedDefinitionProperty;
    vtable.SteamAPI_ISteamRemoteStorage_FileReadAsyncComplete = &Mocks.readAsyncComplete;

    const backend = steam.Backend.fromVTable(vtable);
    var client = try steam.Client.init(.{ .backend = &backend });
    defer client.deinit();

    var empty_text: [0]u8 = .{};
    try std.testing.expectEqualSlices(u8, &.{}, try client.utils().getEnteredGamepadTextInput(&empty_text));
    try std.testing.expectError(error.ValueOutOfRange, client.utils().getImageRgbaAlloc(std.testing.allocator, .fromInt(1)));

    var property_buf: [8]u8 = undefined;
    try std.testing.expectError(
        error.TruncatedPayload,
        client.inventory().getResultItemProperty(.fromInt(1), 0, "name", &property_buf),
    );
    try std.testing.expectError(
        error.TruncatedPayload,
        client.inventory().getItemDefinitionProperty(.fromInt(1), "name", &property_buf),
    );

    const read_call = steam.ApiCall(raw.RemoteStorageFileReadAsyncComplete_t).fromInt(77);
    var read_buf: [3]u8 = undefined;
    try std.testing.expectEqualStrings("abc", try client.remoteStorage().fileReadAsyncComplete(read_call, &read_buf));

    const completion: raw.RemoteStorageFileReadAsyncComplete_t = .{
        .m_hFileReadAsync = 77,
        .m_eResult = .k_EResultOK,
        .m_nOffset = 0,
        .m_cubRead = 3,
    };
    try std.testing.expectEqualStrings(
        "abc",
        try client.remoteStorage().fileReadAsyncCompleteResult(read_call, completion, &read_buf),
    );
    try std.testing.expectError(
        error.InvalidParam,
        client.remoteStorage().fileReadAsyncCompleteResult(
            steam.ApiCall(raw.RemoteStorageFileReadAsyncComplete_t).fromInt(78),
            completion,
            &read_buf,
        ),
    );
    try std.testing.expectError(
        error.Fail,
        client.remoteStorage().fileReadAsyncCompleteResult(read_call, .{
            .m_hFileReadAsync = 77,
            .m_eResult = .k_EResultFail,
            .m_nOffset = 0,
            .m_cubRead = 3,
        }, &read_buf),
    );
    var short_read_buf: [2]u8 = undefined;
    try std.testing.expectError(
        error.BufferTooSmall,
        client.remoteStorage().fileReadAsyncCompleteResult(read_call, completion, &short_read_buf),
    );
}

test "screenshot writes validate RGB payload size and dimensions" {
    const Mocks = struct {
        fn addScreenshotToLibrary(
            _: *raw.ISteamScreenshots,
            _: ?[*:0]const u8,
            _: ?[*:0]const u8,
            _: c_int,
            _: c_int,
        ) callconv(.c) raw.ScreenshotHandle {
            return 1;
        }
    };

    MockState.reset();
    var vtable = MockState.backend().vtable;
    vtable.SteamAPI_ISteamScreenshots_AddScreenshotToLibrary = &Mocks.addScreenshotToLibrary;
    const backend = steam.Backend.fromVTable(vtable);
    var client = try steam.Client.init(.{ .backend = &backend });
    defer client.deinit();

    try std.testing.expectError(error.BufferTooSmall, client.screenshots().writeScreenshot(&.{ 1, 2 }, 1, 1));
    try std.testing.expectError(error.InvalidParam, client.screenshots().writeScreenshot(&.{ 1, 2, 3, 4 }, 1, 1));
    try std.testing.expectError(
        error.ValueOutOfRange,
        client.screenshots().writeScreenshot(&.{}, std.math.maxInt(u32), std.math.maxInt(u32)),
    );
    try std.testing.expectError(
        error.ValueOutOfRange,
        client.screenshots().addScreenshotToLibrary("shot.png", null, std.math.maxInt(u32), 1),
    );
}

test "public index and count conversions reject values outside Steam's int range" {
    const Mocks = struct {
        fn getLobbyDataByIndex(
            _: *raw.ISteamMatchmaking,
            _: raw.CSteamID,
            _: c_int,
            _: ?[*:0]u8,
            _: c_int,
            _: ?[*:0]u8,
            _: c_int,
        ) callconv(.c) bool {
            return true;
        }
    };

    MockState.reset();
    var vtable = MockState.backend().vtable;
    vtable.SteamAPI_ISteamMatchmaking_GetLobbyDataByIndex = &Mocks.getLobbyDataByIndex;
    const backend = steam.Backend.fromVTable(vtable);
    var client = try steam.Client.init(.{ .backend = &backend });
    defer client.deinit();

    const oversized_index = std.math.maxInt(usize);
    try std.testing.expectEqual(.invalid, client.friends().getFriendByIndex(oversized_index, .k_EFriendFlagImmediate));
    try std.testing.expectEqualStrings("", client.friends().getFriendPersonaNameHistory(.fromInt(1), oversized_index));
    try std.testing.expectEqualStrings("", client.friends().getFriendRichPresenceKeyByIndex(.fromInt(1), oversized_index));
    try std.testing.expectEqual(.invalid, client.friends().getCoplayFriend(oversized_index));
    try std.testing.expectEqual(.invalid, client.friends().getClanByIndex(oversized_index));

    try std.testing.expectEqual(.invalid, client.matchmaking().getLobbyByIndex(oversized_index));
    try std.testing.expectEqual(.invalid, client.matchmaking().getLobbyMemberByIndex(.fromInt(1), oversized_index));
    var key_buf: [8]u8 = undefined;
    var value_buf: [8]u8 = undefined;
    try std.testing.expectError(
        error.ValueOutOfRange,
        client.matchmaking().getLobbyDataByIndex(.fromInt(1), oversized_index, &key_buf, &value_buf),
    );

    try std.testing.expectEqual(.invalid, client.remotePlay().getSessionId(oversized_index));
    try std.testing.expect(client.remoteStorage().getFileNameAndSize(oversized_index) == null);
    try std.testing.expectError(error.ValueOutOfRange, client.matchmaking().createLobby(.k_ELobbyTypePublic, std.math.maxInt(u32)));
}

test "NetMessage, identityEql dirty-union handling, NetworkingMessages, and GameServer interfaces" {
    const State = struct {
        var released_via_fn_ptr: usize = 0;
        var released_via_vtable: usize = 0;
        var sent_messages: usize = 0;
        var dummy_nm: u8 = 0;
        var dummy_gs: u8 = 0;
        var dummy_gs_stats: u8 = 0;
        var dummy_msg: raw.SteamNetworkingMessage_t = undefined;
        var last_server_name: ?[]const u8 = null;

        fn msgReleaseFnPtr(_: ?*raw.SteamNetworkingMessage_t) callconv(.c) void {
            released_via_fn_ptr += 1;
        }
        fn msgReleaseVtable(_: *raw.SteamNetworkingMessage_t) callconv(.c) void {
            released_via_vtable += 1;
        }
        fn getNetMessages() callconv(.c) ?*raw.ISteamNetworkingMessages {
            return @ptrCast(&dummy_nm);
        }
        fn nmSend(
            _: *raw.ISteamNetworkingMessages,
            _: ?*const raw.SteamNetworkingIdentity,
            _: ?*const anyopaque,
            _: raw.uint32,
            _: c_int,
            _: c_int,
        ) callconv(.c) raw.EResult {
            sent_messages += 1;
            return .k_EResultOK;
        }
        fn nmRecv(
            _: *raw.ISteamNetworkingMessages,
            _: c_int,
            out: ?[*]?*raw.SteamNetworkingMessage_t,
            max: c_int,
        ) callconv(.c) c_int {
            if (max <= 0) return 0;
            out.?[0] = &dummy_msg;
            return 1;
        }
        fn nmAccept(_: *raw.ISteamNetworkingMessages, _: ?*const raw.SteamNetworkingIdentity) callconv(.c) bool {
            return true;
        }
        fn nmClose(_: *raw.ISteamNetworkingMessages, _: ?*const raw.SteamNetworkingIdentity) callconv(.c) bool {
            return true;
        }
        fn nmCloseChan(_: *raw.ISteamNetworkingMessages, _: ?*const raw.SteamNetworkingIdentity, _: c_int) callconv(.c) bool {
            return true;
        }
        fn nmInfo(
            _: *raw.ISteamNetworkingMessages,
            _: ?*const raw.SteamNetworkingIdentity,
            info: ?*raw.SteamNetConnectionInfo_t,
            quick: ?*raw.SteamNetConnectionRealTimeStatus_t,
        ) callconv(.c) raw.ESteamNetworkingConnectionState {
            info.?.* = std.mem.zeroes(raw.SteamNetConnectionInfo_t);
            @memcpy(info.?.m_szConnectionDescription[0..4], "peer");
            @memcpy(info.?.m_szEndDebug[0..2], "ok");
            quick.?.* = std.mem.zeroes(raw.SteamNetConnectionRealTimeStatus_t);
            return .k_ESteamNetworkingConnectionState_Connected;
        }

        fn getGameServer() callconv(.c) ?*raw.ISteamGameServer {
            return @ptrCast(&dummy_gs);
        }
        fn gsSetServerName(_: *raw.ISteamGameServer, name: ?[*:0]const u8) callconv(.c) void {
            last_server_name = std.mem.span(name.?);
        }
        fn gsLoggedOn(_: *raw.ISteamGameServer) callconv(.c) bool {
            return true;
        }
        fn gsSteamId(_: *raw.ISteamGameServer) callconv(.c) raw.CSteamID {
            return 76561198000000777;
        }
        fn getGameServerStats() callconv(.c) ?*raw.ISteamGameServerStats {
            return @ptrCast(&dummy_gs_stats);
        }
        fn gsStatsReq(_: *raw.ISteamGameServerStats, _: raw.CSteamID) callconv(.c) raw.SteamAPICall_t {
            return 4242;
        }
        fn gsStatsGetInt(_: *raw.ISteamGameServerStats, _: raw.CSteamID, _: ?[*:0]const u8, out: ?*raw.int32) callconv(.c) bool {
            out.?.* = 99;
            return true;
        }
        fn gsStatsStore(_: *raw.ISteamGameServerStats, _: raw.CSteamID) callconv(.c) raw.SteamAPICall_t {
            return 4243;
        }
    };

    State.released_via_fn_ptr = 0;
    State.released_via_vtable = 0;
    State.sent_messages = 0;
    State.last_server_name = null;

    var base = MockState.backend();
    base.vtable.SteamAPI_SteamNetworkingMessage_t_Release = &State.msgReleaseVtable;
    base.vtable.SteamAPI_SteamNetworkingMessages_SteamAPI_v002 = &State.getNetMessages;
    base.vtable.SteamAPI_SteamGameServerNetworkingMessages_SteamAPI_v002 = &State.getNetMessages;
    base.vtable.SteamAPI_ISteamNetworkingMessages_SendMessageToUser = &State.nmSend;
    base.vtable.SteamAPI_ISteamNetworkingMessages_ReceiveMessagesOnChannel = &State.nmRecv;
    base.vtable.SteamAPI_ISteamNetworkingMessages_AcceptSessionWithUser = &State.nmAccept;
    base.vtable.SteamAPI_ISteamNetworkingMessages_CloseSessionWithUser = &State.nmClose;
    base.vtable.SteamAPI_ISteamNetworkingMessages_CloseChannelWithUser = &State.nmCloseChan;
    base.vtable.SteamAPI_ISteamNetworkingMessages_GetSessionConnectionInfo = &State.nmInfo;
    base.vtable.SteamAPI_SteamGameServer_v015 = &State.getGameServer;
    base.vtable.SteamAPI_ISteamGameServer_SetServerName = &State.gsSetServerName;
    base.vtable.SteamAPI_ISteamGameServer_BLoggedOn = &State.gsLoggedOn;
    base.vtable.SteamAPI_ISteamGameServer_GetSteamID = &State.gsSteamId;
    base.vtable.SteamAPI_SteamGameServerStats_v001 = &State.getGameServerStats;
    base.vtable.SteamAPI_ISteamGameServerStats_RequestUserStats = &State.gsStatsReq;
    base.vtable.SteamAPI_ISteamGameServerStats_GetUserStatInt32 = &State.gsStatsGetInt;
    base.vtable.SteamAPI_ISteamGameServerStats_StoreUserStats = &State.gsStatsStore;

    var client = try steam.Client.init(.{ .backend = &base });
    defer client.deinit();

    // identityEql ignores uninitialized trailing union bytes beyond m_cbSize.
    const socks = client.networkingSockets();
    var id_a = socks.identityFromSteamId(steam.SteamId.fromInt(76561198000000123));
    var id_b = id_a;
    id_b.m_szUnknownRawString[64] = 0xAB;
    id_b.m_szUnknownRawString[120] = 0xCD;
    try std.testing.expect(steam.interfaces.NetworkingSockets.identityEql(&id_a, &id_b));
    try std.testing.expectEqual(@as(u64, 76561198000000123), socks.identityGetSteamId(&id_a).toInt());

    const addr = socks.ipAddrFromIpv4(0x7F000001, 27015);
    try std.testing.expectEqual(@as(u16, 27015), addr.m_port);

    // NetworkingMessages + NetMessage wrapper.
    const payload_data = "hello-p2p";
    State.dummy_msg = std.mem.zeroes(raw.SteamNetworkingMessage_t);
    State.dummy_msg.m_pData = @ptrCast(@constCast(payload_data.ptr));
    State.dummy_msg.m_cbSize = @intCast(payload_data.len);
    State.dummy_msg.m_nChannel = 2;
    State.dummy_msg.m_pfnRelease = &State.msgReleaseFnPtr;

    const nm = client.networkingMessages();
    try std.testing.expect(try nm.acceptSessionWithUser(&id_a));
    try nm.sendMessageToUser(&id_a, payload_data, steam.SendFlags.reliable, 2);
    try std.testing.expectEqual(@as(usize, 1), State.sent_messages);

    var recv_buf: [4]?*raw.SteamNetworkingMessage_t = @splat(null);
    const received = try nm.receiveMessagesOnChannel(2, &recv_buf);
    try std.testing.expectEqual(@as(usize, 1), received.len);
    const wrapped = steam.NetMessage.wrap(received[0].?);
    try std.testing.expectEqualStrings("hello-p2p", wrapped.payload());
    try std.testing.expectEqual(@as(i32, 2), wrapped.channel());
    wrapped.release(&base);
    try std.testing.expectEqual(@as(usize, 1), State.released_via_fn_ptr);

    // Fallback release via vtable when m_pfnRelease is null.
    State.dummy_msg.m_pfnRelease = null;
    nm.releaseMessage(&State.dummy_msg);
    try std.testing.expectEqual(@as(usize, 1), State.released_via_vtable);

    const session_info = try nm.getSessionConnectionInfo(&id_a);
    try std.testing.expectEqual(raw.ESteamNetworkingConnectionState.k_ESteamNetworkingConnectionState_Connected, session_info.state);
    try std.testing.expectEqualStrings("peer", steam.interfaces.NetworkingSockets.connectionDescription(&session_info.info));
    try std.testing.expectEqualStrings("ok", steam.interfaces.NetworkingSockets.connectionEndDebug(&session_info.info));

    // Packed callback fields (align(1)) pass directly without copying.
    var failed_cb = std.mem.zeroes(raw.SteamNetworkingMessagesSessionFailed_t);
    failed_cb.m_info = session_info.info;
    try std.testing.expectEqualStrings("peer", steam.interfaces.NetworkingSockets.connectionDescription(&failed_cb.m_info));
    try std.testing.expectEqualStrings("ok", steam.interfaces.NetworkingSockets.connectionEndDebug(&failed_cb.m_info));
    try std.testing.expect(try nm.closeChannelWithUser(&id_a, 2));
    try std.testing.expect(try nm.closeSessionWithUser(&id_a));

    // Closing a non-existent session returns false rather than an error.
    const FalseClose = struct {
        fn close(_: *raw.ISteamNetworkingMessages, _: ?*const raw.SteamNetworkingIdentity) callconv(.c) bool {
            return false;
        }
    };
    base.vtable.SteamAPI_ISteamNetworkingMessages_CloseSessionWithUser = &FalseClose.close;
    try std.testing.expect(!(try nm.closeSessionWithUser(&id_a)));

    // RelayNetworkStatus.debugMsg() slices up to NUL.
    var relay_status = steam.RelayNetworkStatus{
        .availability = .k_ESteamNetworkingAvailability_Current,
        .details = std.mem.zeroes(raw.SteamRelayNetworkStatus_t),
    };
    @memcpy(relay_status.details.m_debugMsg[0..2], "ok");
    try std.testing.expectEqualStrings("ok", relay_status.debugMsg());

    // CallbackId new variants.
    try std.testing.expectEqual(raw.LobbyChatMsg_t.callback_id, steam.CallbackId.lobby_chat_msg.toInt());
    try std.testing.expectEqual(raw.SteamNetConnectionStatusChangedCallback_t.callback_id, steam.CallbackId.net_connection_status_changed.toInt());
    try std.testing.expectEqual(raw.SteamNetworkingMessagesSessionRequest_t.callback_id, steam.CallbackId.networking_messages_session_request.toInt());

    // GameServerApi + GameServerStats accessors.
    var gs = try steam.GameServer.init(.{ .backend = &base });
    defer gs.deinit();

    const gs_api = gs.gameServer();
    gs_api.setServerName("My Dedicated Server");
    try std.testing.expectEqualStrings("My Dedicated Server", State.last_server_name.?);
    try std.testing.expect(gs_api.isLoggedOn());
    try std.testing.expectEqual(@as(u64, 76561198000000777), gs_api.getSteamId().toInt());

    const gs_stats = gs.gameServerStats();
    const req_call = try gs_stats.requestUserStats(steam.SteamId.fromInt(76561198000000123));
    try std.testing.expectEqual(@as(u64, 4242), req_call.toInt());
    try std.testing.expectEqual(@as(i32, 99), try gs_stats.getUserStatInt32(steam.SteamId.fromInt(76561198000000123), "kills"));
    const store_call = try gs_stats.storeUserStats(steam.SteamId.fromInt(76561198000000123));
    try std.testing.expectEqual(@as(u64, 4243), store_call.toInt());
}
