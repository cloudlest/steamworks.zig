const std = @import("std");
const steam = @import("steamworks");
const raw = @import("raw");

test "all current numeric EResult values have explicit mappings" {
    var value: usize = 1;
    while (value <= 131) : (value += 1) {
        const result: raw.EResult = @fromBackingInt(@intCast(value));
        if (value == 1) {
            try steam.errors.resultToError(result);
        } else if (value == 4) {
            try std.testing.expectError(error.UnexpectedResult, steam.errors.resultToError(result));
        } else {
            steam.errors.resultToError(result) catch |err| {
                try std.testing.expect(err != error.UnexpectedResult);
                continue;
            };
            return error.TestExpectedError;
        }
    }

    try std.testing.expectError(
        error.UnexpectedResult,
        steam.errors.resultToError(@fromBackingInt(@intCast(4))),
    );
}
