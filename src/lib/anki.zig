const std = @import("std");

pub const Session = struct {
    key: [32]u8,

    fn init(io: std.Io) !Session {
        // This should probably be a UUID, but this is fine for now. I didn't see anything in the official anki client
        // specifying what this should be, so...
        var raw: [16]u8 = undefined;
        io.random(&raw);

        return .{
            .key = std.fmt.bytesToHex(raw, .lower),
        };
    }
};

test "session init" {
    const session = try Session.init(std.testing.io);
    std.debug.print("\nSession key is: {s}\n", .{session.key});
    try std.testing.expectEqual(session.key.len, 32);
}
