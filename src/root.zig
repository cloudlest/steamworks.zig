pub const raw = @import("raw");
pub const handles = @import("handles.zig");
pub const errors = @import("errors.zig");
pub const backend = @import("backend.zig");
pub const dispatch = @import("Dispatch.zig");
pub const call_tracker = @import("CallTracker.zig");

pub const Client = @import("Client.zig").Client;
pub const ClientInitOptions = @import("Client.zig").InitOptions;
pub const GameServer = @import("GameServer.zig").GameServer;
pub const GameServerInitOptions = @import("GameServer.zig").InitOptions;

pub const Backend = backend.Backend;
pub const SteamError = errors.SteamError;
pub const InitError = errors.InitError;
pub const CallbackId = dispatch.CallbackId;
pub const CallbackIterator = dispatch.CallbackIterator;
pub const Event = dispatch.Event;
pub const CallTracker = call_tracker.CallTracker;
pub const FixedCallTracker = call_tracker.FixedCallTracker;

pub const SteamId = handles.SteamId;
pub const GameId = handles.GameId;
pub const AppId = handles.AppId;
pub const DepotId = handles.DepotId;
pub const LobbyId = handles.LobbyId;
pub const PublishedFileId = handles.PublishedFileId;
pub const AuthTicket = handles.AuthTicket;
pub const NetConnection = handles.NetConnection;
pub const ListenSocket = handles.ListenSocket;
pub const InputHandle = handles.InputHandle;
pub const SteamPipe = handles.SteamPipe;
pub const SteamUserHandle = handles.SteamUserHandle;
pub const ApiCall = handles.ApiCall;

pub const interfaces = struct {
    pub const User = @import("interfaces/User.zig").User;
    pub const Friends = @import("interfaces/Friends.zig").Friends;
    pub const UserStats = @import("interfaces/UserStats.zig").UserStats;
    pub const Apps = @import("interfaces/Apps.zig").Apps;
    pub const RemoteStorage = @import("interfaces/RemoteStorage.zig").RemoteStorage;
    pub const Utils = @import("interfaces/Utils.zig").Utils;
    pub const Matchmaking = @import("interfaces/Matchmaking.zig").Matchmaking;
    pub const NetworkingSockets = @import("interfaces/NetworkingSockets.zig").NetworkingSockets;
    pub const NetworkingUtils = @import("interfaces/NetworkingUtils.zig").NetworkingUtils;
    pub const Input = @import("interfaces/Input.zig").Input;
    pub const UGC = @import("interfaces/UGC.zig").UGC;
    pub const Screenshots = @import("interfaces/Screenshots.zig").Screenshots;
    pub const Timeline = @import("interfaces/Timeline.zig").Timeline;
    pub const RemotePlay = @import("interfaces/RemotePlay.zig").RemotePlay;
    pub const Inventory = @import("interfaces/Inventory.zig").Inventory;
};
