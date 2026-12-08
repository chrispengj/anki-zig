const std = @import("std");
const anki = @import("lib/anki.zig");

pub const Anki = anki.Session;

test {
    std.testing.refAllDecls(@This());
}
