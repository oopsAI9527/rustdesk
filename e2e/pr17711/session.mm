#include "../../src/platform/macos.mm"
int main() {
  @autoreleasepool {
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [NSApp finishLaunching];
    printf("Screens %lu, post %d, listen %d, AX %d, screen capture %d\n",
      (unsigned long)[NSScreen screens].count, CGPreflightPostEventAccess(),
      CGPreflightListenEventAccess(), AXIsProcessTrusted(), CGPreflightScreenCaptureAccess());
    if ([NSScreen screens].count == 0) return 1;
    NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,400,300)
      styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    [win center]; [win makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
    for(int n=0;n<20;n++) CFRunLoopRunInMode(kCFRunLoopDefaultMode,.02,false);
    printf("own window active %d, key %d\n", NSApp.active, win.keyWindow);
    fflush(stdout);
    auto src = CGEventSourceCreate(kCGEventSourceStateCombinedSessionState);
    auto mouse = CGEventCreateMouseEvent(src,kCGEventLeftMouseDown,CGPointZero,kCGMouseButtonLeft);
    auto local = CGEventSourceCreate(kCGEventSourceStateHIDSystemState);
    auto key = CGEventCreateKeyboardEvent(local,0,true);
    bool pass = MyEventTapCallback(NULL, kCGEventLeftMouseDown, mouse, NULL) == mouse;
    bool block = MyEventTapCallback(NULL, kCGEventKeyDown, key, NULL) == NULL;
    printf("Callback allows combined %d, blocks HID-state %d\n", pass, block);
    if (AXIsProcessTrusted() && CGPreflightPostEventAccess()) {
      bool enabled = MacSetPrivacyMode(true);
      bool off = MacSetPrivacyMode(false);
      printf("MacSetPrivacyMode on %d, off %d\n", enabled, off);
    }
    CFRelease(mouse); CFRelease(src); CFRelease(key); CFRelease(local);
    return pass && block ? 0 : 1;
  }
}
