const std = @import("std");
const anki = @import("lib/anki.zig");

pub fn add(a: i32, b: i32) i32 {
    return anki.add(a, b);
}

test "basic add" {
    try std.testing.expectEqual(@as(i32, 5), add(2, 3));
}
