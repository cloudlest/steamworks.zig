const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const Timeline = struct {
    raw: *raw.ISteamTimeline,
    backend: *const Backend,

    pub fn setTimelineTooltip(self: Timeline, description: [:0]const u8, time_delta: f32) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_SetTimelineTooltip orelse return;
        func(self.raw, description.ptr, time_delta);
    }

    pub fn clearTimelineTooltip(self: Timeline, time_delta: f32) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_ClearTimelineTooltip orelse return;
        func(self.raw, time_delta);
    }

    pub fn setTimelineGameMode(self: Timeline, mode: raw.ETimelineGameMode) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_SetTimelineGameMode orelse return;
        func(self.raw, mode);
    }

    pub fn addInstantaneousTimelineEvent(
        self: Timeline,
        title: [:0]const u8,
        description: [:0]const u8,
        icon: [:0]const u8,
        icon_priority: u32,
        start_offset_seconds: f32,
        clip_priority: raw.ETimelineEventClipPriority,
    ) errors.SteamError!handles.TimelineEventHandle {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_AddInstantaneousTimelineEvent orelse return error.NotAvailable;
        const handle = handles.TimelineEventHandle.fromInt(func(
            self.raw,
            title.ptr,
            description.ptr,
            icon.ptr,
            icon_priority,
            start_offset_seconds,
            clip_priority,
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn addRangeTimelineEvent(
        self: Timeline,
        title: [:0]const u8,
        description: [:0]const u8,
        icon: [:0]const u8,
        icon_priority: u32,
        start_offset_seconds: f32,
        duration_seconds: f32,
        clip_priority: raw.ETimelineEventClipPriority,
    ) errors.SteamError!handles.TimelineEventHandle {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_AddRangeTimelineEvent orelse return error.NotAvailable;
        const handle = handles.TimelineEventHandle.fromInt(func(
            self.raw,
            title.ptr,
            description.ptr,
            icon.ptr,
            icon_priority,
            start_offset_seconds,
            duration_seconds,
            clip_priority,
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn startRangeTimelineEvent(
        self: Timeline,
        title: [:0]const u8,
        description: [:0]const u8,
        icon: [:0]const u8,
        icon_priority: u32,
        start_offset_seconds: f32,
        clip_priority: raw.ETimelineEventClipPriority,
    ) errors.SteamError!handles.TimelineEventHandle {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_StartRangeTimelineEvent orelse return error.NotAvailable;
        const handle = handles.TimelineEventHandle.fromInt(func(
            self.raw,
            title.ptr,
            description.ptr,
            icon.ptr,
            icon_priority,
            start_offset_seconds,
            clip_priority,
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn updateRangeTimelineEvent(
        self: Timeline,
        event_handle: handles.TimelineEventHandle,
        title: [:0]const u8,
        description: [:0]const u8,
        icon: [:0]const u8,
        icon_priority: u32,
        clip_priority: raw.ETimelineEventClipPriority,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_UpdateRangeTimelineEvent orelse return;
        func(
            self.raw,
            event_handle.toInt(),
            title.ptr,
            description.ptr,
            icon.ptr,
            icon_priority,
            clip_priority,
        );
    }

    pub fn endRangeTimelineEvent(
        self: Timeline,
        event_handle: handles.TimelineEventHandle,
        end_offset_seconds: f32,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_EndRangeTimelineEvent orelse return;
        func(self.raw, event_handle.toInt(), end_offset_seconds);
    }

    pub fn removeTimelineEvent(self: Timeline, event_handle: handles.TimelineEventHandle) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_RemoveTimelineEvent orelse return;
        func(self.raw, event_handle.toInt());
    }

    pub fn startGamePhase(self: Timeline) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_StartGamePhase orelse return;
        func(self.raw);
    }

    pub fn endGamePhase(self: Timeline) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_EndGamePhase orelse return;
        func(self.raw);
    }

    pub fn setGamePhaseId(self: Timeline, phase_id: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_SetGamePhaseID orelse return;
        func(self.raw, phase_id.ptr);
    }

    pub fn addGamePhaseTag(
        self: Timeline,
        tag_name: [:0]const u8,
        tag_icon: [:0]const u8,
        tag_group: [:0]const u8,
        priority: u32,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_AddGamePhaseTag orelse return;
        func(self.raw, tag_name.ptr, tag_icon.ptr, tag_group.ptr, priority);
    }

    pub fn setGamePhaseAttribute(
        self: Timeline,
        attribute_group: [:0]const u8,
        attribute_value: [:0]const u8,
        priority: u32,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_SetGamePhaseAttribute orelse return;
        func(self.raw, attribute_group.ptr, attribute_value.ptr, priority);
    }

    pub fn openOverlayToGamePhase(self: Timeline, phase_id: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_OpenOverlayToGamePhase orelse return;
        func(self.raw, phase_id.ptr);
    }

    pub fn openOverlayToTimelineEvent(self: Timeline, event_handle: handles.TimelineEventHandle) void {
        const func = self.backend.vtable.SteamAPI_ISteamTimeline_OpenOverlayToTimelineEvent orelse return;
        func(self.raw, event_handle.toInt());
    }
};
