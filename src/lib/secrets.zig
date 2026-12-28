const std = @import("std");
const zstd = @import("zstd");

pub const Secret = struct {
    username: []const u8,
    password: []const u8,

    pub fn deinit(self: *Secret, alloc: std.mem.Allocator) void {
        alloc.free(self.username);
        alloc.free(self.password);
    }
};

pub fn loadSecert(
    alloc: std.mem.Allocator,
    io: std.Io,
) !Secret {
    const contents = try std.Io.Dir.cwd().readFileAllocOptions(io, ".env.zon", alloc, .unlimited, .@"1", 0);
    defer alloc.free(contents);
    var diag: std.zon.parse.Diagnostics = undefined;

    return std.zon.parse.fromSlice(
        Secret,
        .{
            .gpa = alloc,
            .arena = alloc,
            .diagnostics = &diag,
            .source = contents,
            .ignore_unknown_fields = true,
        },
    ) catch |err| {
        std.debug.print("Error parsing env file: {f}\n", .{diag.fmt(".env.zon")});
        return err;
    };
}

test "load secret" {
    var secret = try loadSecert(std.testing.allocator, std.testing.io);
    defer secret.deinit(std.testing.allocator);

    try std.testing.expect(secret.username.len > 0);
    try std.testing.expect(secret.password.len > 0);
}
