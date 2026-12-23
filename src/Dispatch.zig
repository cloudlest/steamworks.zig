const std = @import("std");
const raw = @import("raw");
const handles = @import("handles.zig");
const errors = @import("errors.zig");
const backend_mod = @import("backend.zig");

pub const Backend = backend_mod.Backend;

pub const CallbackId = enum(c_int) {
    steam_servers_connected = raw.SteamServersConnected_t.callback_id,
    encrypted_app_ticket_response = raw.EncryptedAppTicketResponse_t.callback_id,
    store_auth_url_response = raw.StoreAuthURLResponse_t.callback_id,
    game_overlay_activated = raw.GameOverlayActivated_t.callback_id,
    lobby_enter = raw.LobbyEnter_t.callback_id,
    lobby_match_list = raw.LobbyMatchList_t.callback_id,
    lobby_created = raw.LobbyCreated_t.callback_id,
    api_call_completed = raw.SteamAPICallCompleted_t.callback_id,
    steam_shutdown = raw.SteamShutdown_t.callback_id,
    user_stats_received = raw.UserStatsReceived_t.callback_id,
    leaderboard_find_result = raw.LeaderboardFindResult_t.callback_id,
    leaderboard_scores_downloaded = raw.LeaderboardScoresDownloaded_t.callback_id,
    leaderboard_score_uploaded = raw.LeaderboardScoreUploaded_t.callback_id,
    number_of_current_players = raw.NumberOfCurrentPlayers_t.callback_id,
    global_achievement_percentages_ready = raw.GlobalAchievementPercentagesReady_t.callback_id,
    leaderboard_ugc_set = raw.LeaderboardUGCSet_t.callback_id,
    global_stats_received = raw.GlobalStatsReceived_t.callback_id,
    remote_storage_file_share_result = raw.RemoteStorageFileShareResult_t.callback_id,
    remote_storage_subscribe_published_file_result = raw.RemoteStorageSubscribePublishedFileResult_t.callback_id,
    remote_storage_unsubscribe_published_file_result = raw.RemoteStorageUnsubscribePublishedFileResult_t.callback_id,
    remote_storage_file_write_async_complete = raw.RemoteStorageFileWriteAsyncComplete_t.callback_id,
    remote_storage_file_read_async_complete = raw.RemoteStorageFileReadAsyncComplete_t.callback_id,
    ugc_query_completed = raw.SteamUGCQueryCompleted_t.callback_id,
    create_item_result = raw.CreateItemResult_t.callback_id,
    submit_item_update_result = raw.SubmitItemUpdateResult_t.callback_id,
    set_user_item_vote_result = raw.SetUserItemVoteResult_t.callback_id,
    get_user_item_vote_result = raw.GetUserItemVoteResult_t.callback_id,
    delete_item_result = raw.DeleteItemResult_t.callback_id,
    inventory_start_purchase_result = raw.SteamInventoryStartPurchaseResult_t.callback_id,
    inventory_request_prices_result = raw.SteamInventoryRequestPricesResult_t.callback_id,
    game_connected_friend_chat_msg = raw.GameConnectedFriendChatMsg_t.callback_id,
    lobby_data_update = raw.LobbyDataUpdate_t.callback_id,
    lobby_chat_update = raw.LobbyChatUpdate_t.callback_id,
    lobby_chat_msg = raw.LobbyChatMsg_t.callback_id,
    net_connection_status_changed = raw.SteamNetConnectionStatusChangedCallback_t.callback_id,
    networking_messages_session_request = raw.SteamNetworkingMessagesSessionRequest_t.callback_id,
    networking_messages_session_failed = raw.SteamNetworkingMessagesSessionFailed_t.callback_id,
    _,

    pub fn fromInt(value: c_int) CallbackId {
        return @fromBackingInt(@intCast(value));
    }

    pub fn toInt(self: CallbackId) c_int {
        return @backingInt(self);
    }
};

pub const Event = struct {
    id: CallbackId,
    raw_id: c_int,
    steam_user: handles.SteamUserHandle,
    payload_ptr: ?[*]const u8,
    payload_len: usize,

    /// Decodes the callback payload into a stack local of type T.
    /// Must be called before advancing or deinitializing the CallbackIterator.
    pub fn decode(self: Event, comptime T: type) errors.SteamError!T {
        return decodeBytes(T, self.payload_ptr, self.payload_len);
    }
};

/// Decodes a potentially unaligned callback payload buffer into an exact-sized value of type T.
pub fn decodeBytes(comptime T: type, ptr: ?[*]const u8, len: usize) errors.SteamError!T {
    const size = @sizeOf(T);
    if (size == 0) {
        return .{};
    }

    const bytes_ptr = ptr orelse return error.TruncatedPayload;
    if (len < size) {
        return error.TruncatedPayload;
    }

    // SteamAPI_ManualDispatch_GetNextCallback returns a pointer whose alignment is not guaranteed across platforms.
    // Copy into a stack local with @memcpy instead of casting directly.
    var out: T = undefined;
    @memcpy(std.mem.asBytes(&out), bytes_ptr[0..size]);
    return out;
}

/// Pull iterator over Steamworks ManualDispatch callbacks for a single frame.
/// Caller must call deinit() when finished, including on early loop breaks, so FreeLastCallback runs.
pub const CallbackIterator = struct {
    backend: *const Backend,
    pipe: handles.SteamPipe,
    has_active_callback: bool = false,

    pub fn init(backend: *const Backend, pipe: handles.SteamPipe) CallbackIterator {
        if (backend.vtable.SteamAPI_ManualDispatch_RunFrame) |run_frame| {
            run_frame(pipe.toInt());
        }
        return .{
            .backend = backend,
            .pipe = pipe,
            .has_active_callback = false,
        };
    }

    /// Advances to the next queued callback, freeing the previous callback before fetching the next.
    pub fn next(self: *CallbackIterator) ?Event {
        self.freeActiveCallback();

        const get_next = self.backend.vtable.SteamAPI_ManualDispatch_GetNextCallback orelse return null;

        var msg: raw.CallbackMsg_t = std.mem.zeroes(raw.CallbackMsg_t);
        if (!get_next(self.pipe.toInt(), &msg)) {
            return null;
        }

        self.has_active_callback = true;

        const payload_len: usize = if (msg.m_cubParam > 0) @intCast(msg.m_cubParam) else 0;
        return .{
            .id = CallbackId.fromInt(msg.m_iCallback),
            .raw_id = msg.m_iCallback,
            .steam_user = handles.SteamUserHandle.fromInt(msg.m_hSteamUser),
            .payload_ptr = msg.m_pubParam,
            .payload_len = payload_len,
        };
    }

    /// Releases the currently active callback if iteration stopped before exhaustion.
    pub fn deinit(self: *CallbackIterator) void {
        self.freeActiveCallback();
    }

    fn freeActiveCallback(self: *CallbackIterator) void {
        if (!self.has_active_callback) return;

        self.has_active_callback = false;
        if (self.backend.vtable.SteamAPI_ManualDispatch_FreeLastCallback) |free_cb| {
            free_cb(self.pipe.toInt());
        }
    }
};

/// Pumps all pending callbacks for the current frame into matching handler methods.
/// Handler methods must be public functions taking (*Handler, CallbackStruct) where CallbackStruct declares callback_id.
pub fn pump(
    backend: *const Backend,
    pipe: handles.SteamPipe,
    handler: anytype,
) errors.SteamError!usize {
    const HandlerPtr = @TypeOf(handler);
    const ptr_info = @typeInfo(HandlerPtr);
    if (ptr_info != .pointer or ptr_info.pointer.size != .one) {
        @compileError("pump expects a single-item pointer to a handler struct");
    }

    const HandlerT = ptr_info.pointer.child;
    const decl_names = @typeInfo(HandlerT).@"struct".decl_names;

    var events = CallbackIterator.init(backend, pipe);
    defer events.deinit();

    var dispatched: usize = 0;

    while (events.next()) |event| {
        inline for (decl_names) |decl_name| {
            const decl = @field(HandlerT, decl_name);
            const DeclT = @TypeOf(decl);
            if (comptime isCallbackHandlerFn(DeclT, HandlerPtr)) {
                const PayloadT = @typeInfo(DeclT).@"fn".param_types[1].?;
                if (event.raw_id == PayloadT.callback_id) {
                    const payload = try event.decode(PayloadT);
                    const RetT = @typeInfo(DeclT).@"fn".return_type.?;
                    if (@typeInfo(RetT) == .error_union) {
                        try @call(.auto, decl, .{ handler, payload });
                    } else {
                        @call(.auto, decl, .{ handler, payload });
                    }
                    dispatched += 1;
                }
            }
        }
    }

    return dispatched;
}

fn isCallbackHandlerFn(comptime DeclT: type, comptime HandlerPtr: type) bool {
    const info = @typeInfo(DeclT);
    if (info != .@"fn") return false;
    const fn_info = info.@"fn";
    if (fn_info.is_generic) return false;
    if (fn_info.param_types.len != 2) return false;

    const first = fn_info.param_types[0] orelse return false;
    const second = fn_info.param_types[1] orelse return false;

    const valid_self = first == HandlerPtr or
        first == *const @typeInfo(HandlerPtr).pointer.child;
    if (!valid_self) return false;

    if (@typeInfo(second) != .@"struct") return false;
    return @hasDecl(second, "callback_id");
}
