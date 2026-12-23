const std = @import("std");
const raw = @import("raw");

pub const SteamError = error{
    Fail,
    NoConnection,
    InvalidPassword,
    LoggedInElsewhere,
    InvalidProtocolVersion,
    InvalidParam,
    FileNotFound,
    Busy,
    InvalidState,
    InvalidName,
    AccessDenied,
    Timeout,
    Banned,
    AccountNotFound,
    ServiceUnavailable,
    NotLoggedOn,
    Pending,
    LimitExceeded,
    Revoked,
    Expired,
    DuplicateRequest,
    RateLimitExceeded,
    UnexpectedResult,
    BufferTooSmall,
    NotAvailable,
    CallFailed,
    CallbackMismatch,
    TruncatedPayload,
};

pub const InitError = error{
    RestartRequired,
    NoSteamClient,
    VersionMismatch,
    SteamNotFound,
    MissingSymbol,
    FailedGeneric,
};

pub fn resultToError(result: raw.EResult) SteamError!void {
    return switch (result) {
        .k_EResultOK => {},
        .k_EResultFail => error.Fail,
        .k_EResultNoConnection => error.NoConnection,
        .k_EResultInvalidPassword => error.InvalidPassword,
        .k_EResultLoggedInElsewhere => error.LoggedInElsewhere,
        .k_EResultInvalidProtocolVer => error.InvalidProtocolVersion,
        .k_EResultInvalidParam => error.InvalidParam,
        .k_EResultFileNotFound => error.FileNotFound,
        .k_EResultBusy => error.Busy,
        .k_EResultInvalidState => error.InvalidState,
        .k_EResultInvalidName => error.InvalidName,
        .k_EResultAccessDenied => error.AccessDenied,
        .k_EResultTimeout => error.Timeout,
        .k_EResultBanned => error.Banned,
        .k_EResultAccountNotFound => error.AccountNotFound,
        .k_EResultServiceUnavailable => error.ServiceUnavailable,
        .k_EResultNotLoggedOn => error.NotLoggedOn,
        .k_EResultPending => error.Pending,
        .k_EResultLimitExceeded => error.LimitExceeded,
        .k_EResultRevoked => error.Revoked,
        .k_EResultExpired => error.Expired,
        .k_EResultDuplicateRequest => error.DuplicateRequest,
        .k_EResultRateLimitExceeded => error.RateLimitExceeded,
        else => error.UnexpectedResult,
    };
}

pub fn initResultToError(result: raw.ESteamAPIInitResult) InitError!void {
    return switch (result) {
        .k_ESteamAPIInitResult_OK => {},
        .k_ESteamAPIInitResult_NoSteamClient => error.NoSteamClient,
        .k_ESteamAPIInitResult_VersionMismatch => error.VersionMismatch,
        .k_ESteamAPIInitResult_FailedGeneric => error.FailedGeneric,
        else => error.FailedGeneric,
    };
}

pub fn copyErrMsg(src: *const raw.SteamErrMsg, dst: []u8) []const u8 {
    if (dst.len == 0) return dst[0..0];

    const src_slice = std.mem.sliceTo(src, 0);
    const copy_len = @min(src_slice.len, dst.len - 1);
    @memcpy(dst[0..copy_len], src_slice[0..copy_len]);
    dst[copy_len] = 0;

    return dst[0..copy_len];
}
