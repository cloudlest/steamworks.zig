const raw = @import("raw");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const InstantEventOptions = struct {
    title: [:0]const u8,
    description: [:0]const u8,
    icon: [:0]const u8,
    icon_priority: u32 = 0,
    start_offset_seconds: f32 = 0.0,
    clip_priority: raw.ETimelineEventClipPriority = .k_ETimelineEventClipPriority_Standard,
};

pub const Timeline = struct {
    raw: *raw.ISteamTimeline,
    backend: *const Backend,

    pub fn setTooltip(self: Timeline, description: [:0]const u8, time_delta: f32) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_SetTimelineTooltip orelse return;
        func(self.raw, description.ptr, time_delta);
    }

    pub fn clearTooltip(self: Timeline, time_delta: f32) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_ClearTimelineTooltip orelse return;
        func(self.raw, time_delta);
    }

    pub fn setGameMode(self: Timeline, mode: raw.ETimelineGameMode) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_SetTimelineGameMode orelse return;
        func(self.raw, mode);
    }

    pub fn addInstantaneousEvent(self: Timeline, options: InstantEventOptions) u64 {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_AddInstantaneousTimelineEvent orelse return 0;
        return func(
            self.raw,
            options.title.ptr,
            options.description.ptr,
            options.icon.ptr,
            options.icon_priority,
            options.start_offset_seconds,
            options.clip_priority,
        );
    }
};
