const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("handles.zig");
const errors = @import("errors.zig");
const backend_mod = @import("backend.zig");

pub const Backend = backend_mod.Backend;

pub const TrackerError = error{
    InvalidHandle,
    DuplicateHandle,
    TrackerFull,
    OutOfMemory,
};

const ResolveFn = *const fn (
    backend: *const Backend,
    pipe: handles.SteamPipe,
    call_handle: raw.SteamAPICall_t,
    completed: raw.SteamAPICallCompleted_t,
    user_ctx: ?*anyopaque,
    user_cb: *const anyopaque,
) void;

const PendingEntry = struct {
    call_handle: raw.SteamAPICall_t,
    expected_callback_id: c_int,
    resolve_fn: ResolveFn,
    user_ctx: ?*anyopaque,
    user_cb: *const anyopaque,
};

fn contextPointer(comptime CtxT: type, ctx: CtxT) ?*anyopaque {
    if (CtxT == void) return null;

    return switch (@typeInfo(CtxT)) {
        .pointer => @ptrCast(@constCast(ctx)),
        else => @compileError("CallTracker context must be a pointer or void"),
    };
}

fn makeResolver(comptime ResultT: type, comptime CtxT: type) ResolveFn {
    const CallbackFn = *const fn (ctx: CtxT, result: errors.SteamError!ResultT) void;

    const Helper = struct {
        fn resolve(
            backend: *const Backend,
            pipe: handles.SteamPipe,
            call_handle: raw.SteamAPICall_t,
            completed: raw.SteamAPICallCompleted_t,
            user_ctx: ?*anyopaque,
            user_cb: *const anyopaque,
        ) void {
            const cb: CallbackFn = @ptrCast(@alignCast(user_cb));
            const ctx: CtxT = if (CtxT == void) {} else @ptrCast(@alignCast(user_ctx.?));

            if (completed.m_iCallback != ResultT.callback_id) {
                cb(ctx, error.CallbackMismatch);
                return;
            }

            const get_result = backend.vtable.SteamAPI_ManualDispatch_GetAPICallResult orelse {
                cb(ctx, error.NotAvailable);
                return;
            };

            if (@sizeOf(ResultT) == 0) {
                var dummy: u8 = 0;
                var failed: bool = false;
                const ok = get_result(
                    pipe.toInt(),
                    call_handle,
                    @ptrCast(&dummy),
                    0,
                    ResultT.callback_id,
                    &failed,
                );
                if (!ok or failed) {
                    cb(ctx, error.CallFailed);
                    return;
                }
                cb(ctx, .{});
                return;
            }

            var out: ResultT = undefined;
            var failed: bool = false;
            const ok = get_result(
                pipe.toInt(),
                call_handle,
                @ptrCast(&out),
                @intCast(@sizeOf(ResultT)),
                ResultT.callback_id,
                &failed,
            );

            if (!ok or failed) {
                cb(ctx, error.CallFailed);
                return;
            }

            cb(ctx, out);
        }
    };

    return &Helper.resolve;
}

/// Fixed-capacity CallResult tracker requiring zero heap allocations.
pub fn FixedCallTracker(comptime capacity: usize) type {
    return struct {
        const Self = @This();

        entries: [capacity]?PendingEntry = @splat(null),
        count: usize = 0,

        pub fn init() Self {
            return .{};
        }

        pub fn register(
            self: *Self,
            comptime ResultT: type,
            call: handles.ApiCall(ResultT),
            ctx: anytype,
            comptime callback: fn (@TypeOf(ctx), errors.SteamError!ResultT) void,
        ) TrackerError!void {
            if (!call.isValid()) return error.InvalidHandle;
            for (self.entries) |entry| {
                if (entry) |pending| {
                    if (pending.call_handle == call.toInt()) return error.DuplicateHandle;
                }
            }

            const CtxT = @TypeOf(ctx);
            const raw_ctx = contextPointer(CtxT, ctx);

            for (&self.entries) |*slot| {
                if (slot.* == null) {
                    slot.* = .{
                        .call_handle = call.toInt(),
                        .expected_callback_id = ResultT.callback_id,
                        .resolve_fn = makeResolver(ResultT, CtxT),
                        .user_ctx = raw_ctx,
                        .user_cb = @ptrCast(&callback),
                    };
                    self.count += 1;
                    return;
                }
            }

            return error.TrackerFull;
        }

        pub fn cancel(self: *Self, call_handle: raw.SteamAPICall_t) bool {
            for (&self.entries) |*slot| {
                if (slot.*) |entry| {
                    if (entry.call_handle == call_handle) {
                        slot.* = null;
                        self.count -= 1;
                        return true;
                    }
                }
            }
            return false;
        }

        /// Drops pending calls without invoking their callbacks.
        pub fn clear(self: *Self) void {
            self.entries = @splat(null);
            self.count = 0;
        }

        pub fn pendingCount(self: *const Self) usize {
            return self.count;
        }

        /// Handles a SteamAPICallCompleted_t callback (callback ID 703) and resolves the matching entry.
        pub fn handleCompleted(
            self: *Self,
            backend: *const Backend,
            pipe: handles.SteamPipe,
            completed: raw.SteamAPICallCompleted_t,
        ) bool {
            for (&self.entries) |*slot| {
                if (slot.*) |entry| {
                    if (entry.call_handle == completed.m_hAsyncCall) {
                        slot.* = null;
                        self.count -= 1;
                        entry.resolve_fn(
                            backend,
                            pipe,
                            entry.call_handle,
                            completed,
                            entry.user_ctx,
                            entry.user_cb,
                        );
                        return true;
                    }
                }
            }
            return false;
        }
    };
}

/// Allocator-backed CallResult tracker for unbounded concurrent async Steam calls.
pub const CallTracker = struct {
    entries: std.ArrayList(PendingEntry) = .empty,

    pub fn init() CallTracker {
        return .{};
    }

    pub fn deinit(self: *CallTracker, allocator: Allocator) void {
        self.entries.deinit(allocator);
    }

    pub fn register(
        self: *CallTracker,
        allocator: Allocator,
        comptime ResultT: type,
        call: handles.ApiCall(ResultT),
        ctx: anytype,
        comptime callback: fn (@TypeOf(ctx), errors.SteamError!ResultT) void,
    ) TrackerError!void {
        if (!call.isValid()) return error.InvalidHandle;
        for (self.entries.items) |entry| {
            if (entry.call_handle == call.toInt()) return error.DuplicateHandle;
        }

        const CtxT = @TypeOf(ctx);
        const raw_ctx = contextPointer(CtxT, ctx);

        try self.entries.append(allocator, .{
            .call_handle = call.toInt(),
            .expected_callback_id = ResultT.callback_id,
            .resolve_fn = makeResolver(ResultT, CtxT),
            .user_ctx = raw_ctx,
            .user_cb = @ptrCast(&callback),
        });
    }

    pub fn cancel(self: *CallTracker, call_handle: raw.SteamAPICall_t) bool {
        for (self.entries.items, 0..) |entry, idx| {
            if (entry.call_handle == call_handle) {
                _ = self.entries.swapRemove(idx);
                return true;
            }
        }
        return false;
    }

    /// Drops pending calls without invoking their callbacks.
    pub fn clear(self: *CallTracker) void {
        self.entries.clearRetainingCapacity();
    }

    pub fn pendingCount(self: *const CallTracker) usize {
        return self.entries.items.len;
    }

    /// Handles a SteamAPICallCompleted_t callback (callback ID 703) and resolves the matching entry.
    pub fn handleCompleted(
        self: *CallTracker,
        backend: *const Backend,
        pipe: handles.SteamPipe,
        completed: raw.SteamAPICallCompleted_t,
    ) bool {
        for (self.entries.items, 0..) |entry, idx| {
            if (entry.call_handle == completed.m_hAsyncCall) {
                _ = self.entries.swapRemove(idx);
                entry.resolve_fn(
                    backend,
                    pipe,
                    entry.call_handle,
                    completed,
                    entry.user_ctx,
                    entry.user_cb,
                );
                return true;
            }
        }
        return false;
    }
};
