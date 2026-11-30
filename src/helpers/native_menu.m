#import <AppKit/AppKit.h>
#include <dlfcn.h>
#include <sys/file.h>
#include <signal.h>
#include <unistd.h>

static volatile sig_atomic_t stopped;
static void stop(int number) { stopped = number; }
static BOOL barCommand(NSArray<NSString *> *arguments) {
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:@"/opt/homebrew/bin/sketchybar"];
    task.arguments = arguments;
    task.standardOutput = NSFileHandle.fileHandleWithNullDevice;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    NSError *error = nil;
    if (![task launchAndReturnError:&error]) return NO;
    [task waitUntilExit];
    return task.terminationStatus == 0;
}
static pid_t barPID(void) {
    NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(
        kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID));
    for (NSDictionary *window in windows) {
        if ([window[(id)kCGWindowOwnerName] isEqualToString:@"sketchybar"])
            return [window[(id)kCGWindowOwnerPID] intValue];
    }
    return 0;
}
int main(int argc, const char **argv) {
    @autoreleasepool {
        alarm(0); // SketchyBar scripts inherit a 60-second alarm.
        NSString *executable = [[NSProcessInfo processInfo] arguments][0];
        NSString *directory = [NSURL fileURLWithPath:executable].URLByStandardizingPath.URLByDeletingLastPathComponent.path;
        NSString *statePath = [directory stringByAppendingPathComponent:@"native_menu.state"];
        NSString *lockPath = [directory stringByAppendingPathComponent:@"native_menu.lock"];
        NSString *action = argc == 2 ? @(argv[1]) : @"run";
        if (![@[@"run", @"toggle", @"hide", @"show", @"status"] containsObject:action]) return 2;
        int lock = open(lockPath.fileSystemRepresentation, O_CREAT | O_RDWR, 0600);
        if (lock < 0) { perror("menu lock"); return 1; }
        BOOL acquired = flock(lock, LOCK_EX | LOCK_NB) == 0;
        NSDistributedNotificationCenter *center = NSDistributedNotificationCenter.defaultCenter;
        NSString *name = @"local.mac-setup.native-menu";
        if (![action isEqualToString:@"run"]) {
            if (acquired) { fprintf(stderr, "Native-menu helper is not running\n"); return 1; }
            if ([action isEqualToString:@"status"]) {
                NSString *state = [NSString stringWithContentsOfFile:statePath encoding:NSUTF8StringEncoding error:nil];
                if (!state) return 1;
                printf("%s", state.UTF8String);
            } else {
                [center postNotificationName:name object:directory userInfo:@{@"action":action} deliverImmediately:YES];
            }
            return 0;
        }
        // A restarted bar gives its previous helper time to release the lock.
        for (int attempt = 0; !acquired && attempt < 30; ++attempt) {
            usleep(100000);
            acquired = flock(lock, LOCK_EX | LOCK_NB) == 0;
        }
        if (!acquired) {
            [center postNotificationName:name object:directory userInfo:@{@"action":@"hide"} deliverImmediately:YES];
            return 0;
        }
        NSApplicationLoad();
        void *library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW);
        int (*connection)(void) = library ? dlsym(library, "SLSMainConnectionID") : NULL;
        CGError (*setAlpha)(int, double, double, float) = library ? dlsym(library, "SLSSetMenuBarInsetAndAlpha") : NULL;
        int (*setOverride)(int, uint32_t, uint8_t) = library ? dlsym(library, "SLSSetMenuBarVisibilityOverrideOnDisplay") : NULL;
        if (!connection || !setAlpha || !setOverride) { fprintf(stderr, "Native-menu API unavailable\n"); return 1; }
        int cid = connection();
        pid_t bar = barPID();
        if (bar <= 1) { fprintf(stderr, "SketchyBar not found\n"); return 1; }
        __block BOOL available = NO;
        __block NSArray<NSNumber *> *revealedDisplays = @[];
        BOOL (^apply)(BOOL) = ^BOOL(BOOL next) {
            for (NSNumber *display in revealedDisplays) setOverride(cid, display.unsignedIntValue, 0);
            revealedDisplays = @[];
            CGError result = setAlpha(cid, 0, 1, next ? 1.0f : 0.0f);
            BOOL updated = result == kCGErrorSuccess && barCommand(@[
                @"--set", @"battery", @"popup.drawing=off",
                @"--set", @"volume", @"popup.drawing=off",
                @"--set", @"shortcuts", @"popup.drawing=off",
                @"--bar", @"topmost=window", next ? @"hidden=on" : @"hidden=off"]);
            if (!updated) { fprintf(stderr, "Menu update failed (API=%d)\n", result); return NO; }
            if (next) {
                CGDirectDisplayID displays[32]; uint32_t count = 0;
                CGError enumerated = CGGetActiveDisplayList(32, displays, &count);
                NSMutableArray<NSNumber *> *revealed = [NSMutableArray array];
                BOOL shown = enumerated == kCGErrorSuccess && count > 0;
                for (uint32_t i = 0; enumerated == kCGErrorSuccess && i < count; ++i) {
                    [revealed addObject:@(displays[i])];
                    int result = setOverride(cid, displays[i], 1);
                    if (result != 0) { fprintf(stderr, "Menu reveal failed on display %u: %d\n", displays[i], result); shown = NO; }
                }
                revealedDisplays = revealed;
                if (!shown) {
                    for (NSNumber *display in revealedDisplays) setOverride(cid, display.unsignedIntValue, 0);
                    revealedDisplays = @[];
                    setAlpha(cid, 0, 1, 0.0f);
                    barCommand(@[@"--bar", @"hidden=off"]);
                    available = NO;
                    [@"hidden\n" writeToFile:statePath atomically:YES encoding:NSUTF8StringEncoding error:nil];
                    return NO;
                }
            }
            available = next;
            NSString *state = next ? @"available\n" : @"hidden\n";
            if (![state writeToFile:statePath atomically:YES encoding:NSUTF8StringEncoding error:nil])
                fprintf(stderr, "Could not write menu status\n");
            printf("Native menu %s", state.UTF8String); fflush(stdout);
            return YES;
        };
        signal(SIGTERM, stop); signal(SIGINT, stop); signal(SIGHUP, stop);
        id observer = [center addObserverForName:name object:directory queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *notification) {
            NSString *command = notification.userInfo[@"action"];
            if ([command isEqualToString:@"toggle"]) apply(!available);
            else if ([command isEqualToString:@"show"]) apply(YES);
            else if ([command isEqualToString:@"hide"]) apply(NO);
        }];
        BOOL started = apply(NO);
        if (started) {
            while (!stopped && kill(bar, 0) == 0) {
                @autoreleasepool {
                    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1]];
                }
            }
        }
        [center removeObserver:observer];
        for (NSNumber *display in revealedDisplays) setOverride(cid, display.unsignedIntValue, 0);
        setAlpha(cid, 0, 1, 1.0f);
        if (kill(bar, 0) == 0) barCommand(@[@"--bar", @"hidden=off", @"topmost=window"]);
        [NSFileManager.defaultManager removeItemAtPath:statePath error:nil];
        close(lock);
        return started ? 0 : 1;
    }
}
