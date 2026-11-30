#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>

static id attr(id element, CFStringRef key) {
    CFTypeRef value = NULL;
    if (!element || AXUIElementCopyAttributeValue((__bridge AXUIElementRef)element, key, &value) != kAXErrorSuccess) return nil;
    return CFBridgingRelease(value);
}

static NSArray *children(id element) {
    return attr(element, kAXChildrenAttribute) ?: @[];
}

static id submenu(id item) {
    for (id child in children(item))
        if ([attr(child, kAXRoleAttribute) isEqual:@"AXMenu"]) return child;
    return nil;
}

// SketchyBar reports global Quartz coordinates (y increases downward).
static BOOL anchor(NSDictionary *rects, CGPoint mouse, CGFloat mainTop, NSPoint *point) {
    for (NSDictionary *entry in rects.allValues) {
        NSArray *origin = entry[@"origin"], *size = entry[@"size"];
        if (origin.count != 2 || size.count != 2) continue;
        CGRect r = CGRectMake([origin[0] doubleValue], [origin[1] doubleValue],
                              [size[0] doubleValue], [size[1] doubleValue]);
        if (CGRectContainsPoint(CGRectInset(r, -2, -2), mouse)) {
            *point = NSMakePoint(CGRectGetMinX(r), mainTop - CGRectGetMaxY(r) - 2);
            return YES;
        }
    }
    return NO;
}

static NSDictionary *buttonRects(void) {
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:@"/opt/homebrew/bin/sketchybar"];
    task.arguments = @[@"--query", @"app_menus"];
    NSPipe *pipe = [NSPipe pipe];
    task.standardOutput = pipe;
    if (![task launchAndReturnError:nil]) return nil;
    NSData *data = [pipe.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];
    if (task.terminationStatus || !data.length) return nil;
    NSDictionary *item = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return item[@"bounding_rects"];
}

static void previousMenu(void) {
    NSURL *url = [NSURL URLWithString:@"btt://trigger_action/?json=%7B%22BTTPredefinedActionType%22%3A125%7D"];
    NSWorkspaceOpenConfiguration *config = [NSWorkspaceOpenConfiguration configuration];
    config.activates = NO;
    [NSWorkspace.sharedWorkspace openURL:url configuration:config completionHandler:^(NSRunningApplication *app, NSError *error) {
        (void)app;
        if (error) NSLog(@"BetterTouchTool fallback: %@", error.localizedDescription);
        [NSApp terminate:nil];
    }];
}

@interface MenuController : NSObject <NSApplicationDelegate, NSMenuDelegate>
@property(nonatomic,strong) NSMapTable<NSMenu *,id> *sources;
@property(nonatomic,strong) id chosen;
@end

@implementation MenuController
- (void)choose:(NSMenuItem *)sender { self.chosen = sender.representedObject; }

- (void)menuNeedsUpdate:(NSMenu *)menu {
    id source = [self.sources objectForKey:menu];
    if (!source) return;
    [menu removeAllItems];
    for (id element in children(source)) {
        NSString *title = attr(element, kAXTitleAttribute);
        if (!title.length && [attr(element, kAXRoleAttribute) isEqual:@"AXMenuBarItem"])
            title = attr(element, kAXDescriptionAttribute);
        if (!title.length) {
            [menu addItem:NSMenuItem.separatorItem];
            continue;
        }
        NSMenuItem *entry = [[NSMenuItem alloc] initWithTitle:title action:@selector(choose:) keyEquivalent:@""];
        entry.target = self;
        entry.representedObject = element;
        NSNumber *enabled = attr(element, kAXEnabledAttribute);
        entry.enabled = !enabled || enabled.boolValue;
        if ([attr(element, kAXMenuItemMarkCharAttribute) length]) entry.state = NSControlStateValueOn;
        id nested = submenu(element);
        if (nested) {
            NSMenu *child = [[NSMenu alloc] initWithTitle:title];
            child.autoenablesItems = NO;
            child.delegate = self;
            [self.sources setObject:nested forKey:child];
            entry.submenu = child;
        }
        [menu addItem:entry];
    }
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSRunningApplication *front = NSWorkspace.sharedWorkspace.frontmostApplication;
    CGFloat mainTop = NSMaxY(NSScreen.screens.firstObject.frame);
    NSPoint mouse = NSEvent.mouseLocation, point;
    NSDictionary *rects = buttonRects();
    BOOL located = anchor(rects, CGPointMake(mouse.x, mainTop - mouse.y), mainTop, &point);
    // A fast pointer can leave the button while this helper is launching.
    if (!located) {
        for (NSScreen *screen in NSScreen.screens) {
            if (!NSPointInRect(mouse, screen.frame)) continue;
            for (NSDictionary *entry in rects.allValues) {
                NSArray *origin = entry[@"origin"], *size = entry[@"size"];
                if (origin.count != 2 || size.count != 2) continue;
                CGPoint center = CGPointMake([origin[0] doubleValue] + [size[0] doubleValue] / 2,
                                             [origin[1] doubleValue] + [size[1] doubleValue] / 2);
                if (NSPointInRect(NSMakePoint(center.x, mainTop - center.y), screen.frame))
                    located = anchor(rects, center, mainTop, &point);
                if (located) break;
            }
            break;
        }
    }
    if (!front || !located) {
        previousMenu();
        return;
    }
    NSDictionary *options = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @YES};
    if (!AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options)) {
        previousMenu();
        return;
    }
    id app = CFBridgingRelease(AXUIElementCreateApplication(front.processIdentifier));
    id bar = attr(app, kAXMenuBarAttribute);
    if (children(bar).count == 0) { previousMenu(); return; }
    self.sources = [NSMapTable weakToStrongObjectsMapTable];
    NSMenu *root = [NSMenu new];
    root.autoenablesItems = NO;
    root.delegate = self;
    [self.sources setObject:bar forKey:root];
    [self menuNeedsUpdate:root];
    [root popUpMenuPositioningItem:nil atLocation:point inView:nil];
    if (self.chosen)
        AXUIElementPerformAction((__bridge AXUIElementRef)self.chosen, kAXPressAction);
    [NSApp terminate:nil];
}
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc == 2 && strcmp(argv[1], "--test-anchor") == 0) {
            NSDictionary *rects = @{@"display-1":@{@"origin":@[@120,@0],@"size":@[@67,@38]},
                                    @"display-2":@{@"origin":@[@-520,@-1440],@"size":@[@67,@38]}};
            NSPoint p;
            return !(anchor(rects, CGPointMake(146,15), 1320, &p) && NSEqualPoints(p,NSMakePoint(120,1280))
                  && anchor(rects, CGPointMake(-490,-1422), 1320, &p) && NSEqualPoints(p,NSMakePoint(-520,2720))
                  && !anchor(rects, CGPointMake(80,100), 1320, &p));
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) MenuController *controller = [MenuController new];
        NSApp.delegate = controller;
        [NSApp run];
        (void)controller;
    }
    return 0;
}
