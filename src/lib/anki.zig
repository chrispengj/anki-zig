const std = @import("std");
const zstd = @import("zstd");
const secrets = @import("secrets.zig");

pub const Session = struct {
    alloc: std.mem.Allocator,
    io: std.Io,
    client: std.http.Client,
    session_key: [32]u8,
    token: []u8 = &.{},
    url: []const u8 = &.{},

    fn init(alloc: std.mem.Allocator, io: std.Io) !Session {
        // This should probably be a UUID, but this is fine for now. I didn't see anything in the official anki client
        // specifying what this should be, so...
        var raw: [16]u8 = undefined;
        io.random(&raw);

        return .{
            .alloc = alloc,
            .io = io,
            .client = .{ .allocator = alloc, .io = io },
            .session_key = std.fmt.bytesToHex(raw, .lower),
        };
    }

    fn deinit(self: *Session) void {
        self.client.deinit();

        self.alloc.free(self.token);
        self.alloc.free(self.url);
    }

    fn login(self: *Session) !void {
        var secret = try secrets.loadSecert(self.alloc, self.io);
        defer secret.deinit(self.alloc);

        var response_writer = std.Io.Writer.Allocating.init(self.alloc);
        defer response_writer.deinit();

        const body = try std.fmt.allocPrint(self.alloc, "{{\"u\": \"{s}\", \"p\": \"{s}\"}}", .{ secret.username, secret.password });
        defer self.alloc.free(body);
        const compressed_body = try zstd.compress(self.alloc, body);
        defer self.alloc.free(compressed_body);

        const sync_header = try self.buildSyncHeader();
        defer self.alloc.free(sync_header);

        const result = try self.client.fetch(.{
            .location = .{ .url = "https://sync.ankiweb.net/sync/hostKey" },
            .method = .POST,
            .payload = compressed_body,
            .extra_headers = &.{
                .{ .name = "anki-sync", .value = sync_header },
            },
            .response_writer = &response_writer.writer,
        });
        std.debug.print("Called login, received status {}\n", .{result.status});

        const decompressed = try zstd.decompress(self.alloc, response_writer.written());
        defer self.alloc.free(decompressed);

        self.alloc.free(self.token);
        self.token = try self.parseLoginBody(decompressed);
    }

    fn updateMetadata(self: *Session) !void {
        var response_writer = std.Io.Writer.Allocating.init(self.alloc);

        defer response_writer.deinit();

        const body = try std.fmt.allocPrint(self.alloc, "{{}}", .{});
        defer self.alloc.free(body);
        const compressed_body = try zstd.compress(self.alloc, body);
        defer self.alloc.free(compressed_body);

        const sync_header = try self.buildSyncHeader();
        defer self.alloc.free(sync_header);

        var request = try self.client.request(.POST, try std.Uri.parse("https://sync.ankiweb.net/sync/meta"), .{
            .extra_headers = &.{
                .{ .name = "anki-sync", .value = sync_header },
            },
            .redirect_behavior = .unhandled,
        });
        defer request.deinit();

        try request.sendBodyComplete(compressed_body);
        const response = try request.receiveHead(&.{});

        const location = response.head.location orelse return;
        std.debug.print("Received uri {s}, using this location for all future requests\n", .{location});
        self.alloc.free(self.url);
        self.url = try self.alloc.dupe(u8, location);
    }

    const LoginResponse = struct {
        key: []const u8,
    };

    fn parseLoginBody(self: *Session, data: []const u8) ![]u8 {
        const parsed = try std.json.parseFromSlice(LoginResponse, self.alloc, data, .{});
        defer parsed.deinit();
        return try self.alloc.dupe(u8, parsed.value.key);
    }

    fn download(self: Session) ![]u8 {
        return self.alloc.alloc(u8, 16);
    }

    fn upload(self: Session) ![]u8 {
        return self.alloc.alloc(u8, 16);
    }

    fn buildSyncHeader(self: Session) ![]u8 {
        return std.fmt.allocPrint(
            self.alloc,
            "{{\"v\": 11, \"k\": \"{s}\", \"c\": \"25.09\", \"s\": \"{s}\"}}",
            .{ self.token, self.session_key },
        );
    }

    fn compress(str: []const u8, alloc: std.mem.Allocator) ![]const u8 {
        return try zstd.compress(alloc, str);
    }

    fn decompress(data: []const u8, alloc: std.mem.Allocator) ![]const u8 {
        return try zstd.decompress(alloc, data);
    }
};

test "session init" {
    var session = try Session.init(std.testing.allocator, std.testing.io);
    try std.testing.expectEqual(session.session_key.len, 32);

    try session.login();
    try session.updateMetadata();
    session.deinit();
}

test "sync header" {
    var session: Session = .{
        .io = std.testing.io,
        .alloc = std.testing.allocator,
        .client = .{ .allocator = std.testing.allocator, .io = std.testing.io },
        .session_key = "11111111111111111111111111111111".*,
    };
    const alloc = std.testing.allocator;

    const sync_header = try session.buildSyncHeader();
    defer alloc.free(sync_header);
    try std.testing.expectEqualStrings(
        "{\"v\": 11, \"k\": \"\", \"c\": \"25.09\", \"s\": \"11111111111111111111111111111111\"}",
        sync_header,
    );

    session.deinit();
}

test "compress" {
    const allocator = std.testing.allocator;

    const compressed = try Session.compress("test123", allocator);
    defer allocator.free(compressed);

    const decompressed = try Session.decompress(compressed, allocator);
    defer allocator.free(decompressed);

    try std.testing.expectEqualStrings("test123", decompressed);
}
