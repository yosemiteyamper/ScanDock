#import <unistd.h>
#import "SDHistory.h"
#import <sqlite3.h>

static NSString *column(sqlite3_stmt *stmt, int index) {
    return [[NSString alloc] initWithBytes:sqlite3_column_text(stmt, index)
        length:sqlite3_column_bytes(stmt, index) encoding:NSUTF8StringEncoding];
}

static NSString *quoted(NSString *text) {
    return [NSString stringWithFormat:@"\"%@\"", [text stringByReplacingOccurrencesOfString:@"\"" withString:@"\"\""]];
}

@implementation SDHistory {
    sqlite3 *_db;
    NSString *_session;
    NSMutableDictionary *_seen;
    double _last;
}

- (id)initWithPath:(NSString *)path {
    if ((self = [super init])) {
        if (sqlite3_open(path.fileSystemRepresentation, &_db) != SQLITE_OK ||
            sqlite3_exec(_db, "CREATE TABLE IF NOT EXISTS scans (id TEXT UNIQUE, session TEXT, stamp REAL, format TEXT, value TEXT)",
                         NULL, NULL, NULL) != SQLITE_OK) return nil;
        [self newSession];
    }
    return self;
}
- (void)dealloc { if (_db) sqlite3_close(_db); }
- (void)newSession {
    _session = [[NSUUID UUID] UUIDString];
    _seen = [NSMutableDictionary dictionary];
    _count = 0;
    _last = -1000;
}
- (NSDictionary *)accept:(NSDictionary *)scan at:(double)now cooldown:(double)cooldown duplicate:(double)window {
    NSString *value = scan[@"value"];
    if (!value.length || now - _last < cooldown) return nil;
    for (NSString *key in [_seen allKeys]) {
        if (now - [_seen[key] doubleValue] >= window) [_seen removeObjectForKey:key];
    }
    if (_seen[value]) return nil;
    NSString *identifier = [[NSUUID UUID] UUIDString];
    sqlite3_stmt *s = NULL;
    _failed = YES;
    if (sqlite3_prepare_v2(_db, "INSERT INTO scans VALUES(?,?,?,?,?)", -1, &s, NULL) == SQLITE_OK) {
        sqlite3_bind_text(s, 1, identifier.UTF8String, -1, SQLITE_TRANSIENT);
        sqlite3_bind_text(s, 2, _session.UTF8String, -1, SQLITE_TRANSIENT);
        sqlite3_bind_double(s, 3, [[NSDate date] timeIntervalSince1970]);
        sqlite3_bind_text(s, 4, [scan[@"format"] UTF8String], -1, SQLITE_TRANSIENT);
        sqlite3_bind_text(s, 5, value.UTF8String, (int)[value lengthOfBytesUsingEncoding:NSUTF8StringEncoding], SQLITE_TRANSIENT);
        _failed = sqlite3_step(s) != SQLITE_DONE;
    }
    sqlite3_finalize(s);
    if (_failed) return nil;
    _last = now;
    _seen[value] = @(now);
    _count++;
    return @{@"id":identifier, @"format":scan[@"format"], @"value":value};
}
- (BOOL)read:(int)limit block:(BOOL (^)(NSDictionary *row))block {
    sqlite3_stmt *s = NULL;
    if (sqlite3_prepare_v2(_db, "SELECT id,session,stamp,format,value FROM scans ORDER BY rowid DESC LIMIT ?",
                           -1, &s, NULL) != SQLITE_OK) return NO;
    sqlite3_bind_int(s, 1, limit);
    int status;
    while ((status = sqlite3_step(s)) == SQLITE_ROW) {
        @autoreleasepool {
            if (!block(@{@"id":column(s,0), @"session":column(s,1),
                         @"date":[NSDate dateWithTimeIntervalSince1970:sqlite3_column_double(s,2)],
                         @"format":column(s,3), @"value":column(s,4)})) break;
        }
    }
    sqlite3_finalize(s);
    return status == SQLITE_DONE;
}
- (NSArray *)recent:(int)limit {
    NSMutableArray *rows = [NSMutableArray array];
    [self read:limit block:^BOOL(NSDictionary *row) { [rows addObject:row]; return YES; }];
    return rows;
}
- (BOOL)exportCSV:(NSString *)path {
    NSString *temp = [path stringByAppendingString:@".tmp"];
    FILE *f = fopen(temp.fileSystemRepresentation, "wb");
    if (!f) return NO;
    NSDateFormatter *utc = [NSDateFormatter new];
    utc.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
    utc.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    utc.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSS'Z'";
    BOOL ok = fputs("utc,session,format,value,id\r\n", f) >= 0 &&
        [self read:-1 block:^BOOL(NSDictionary *row) {
            NSString *line = [NSString stringWithFormat:@"%@,%@,%@,%@,%@\r\n",
                [utc stringFromDate:row[@"date"]], row[@"session"], quoted(row[@"format"]),
                quoted(row[@"value"]), row[@"id"]];
            NSData *d = [line dataUsingEncoding:NSUTF8StringEncoding];
            return fwrite(d.bytes, 1, d.length, f) == d.length;
        }];
    if (fclose(f) == 0 && ok && rename(temp.fileSystemRepresentation, path.fileSystemRepresentation) == 0) return YES;
    unlink(temp.fileSystemRepresentation);
    return NO;
}
@end
