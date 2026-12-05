#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>

@interface SmartisanBootstrap : NSObject
+ (void)start;
+ (void)reload;
@end

static void SmartisanDeckSettingsChanged(CFNotificationCenterRef center, void *observer,
                                         CFStringRef name, const void *object,
                                         CFDictionaryRef userInfo);

__attribute__((constructor))
static void SmartisanDeckInit(void) {
    [SmartisanBootstrap start];

    // The settings pane runs in Preferences.app, so a cross-process
    // notification is the only way to tell SpringBoard about a change.
    // Must match SmartisanPreferences.changedNotification.
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        NULL,
        SmartisanDeckSettingsChanged,
        CFSTR("com.xhtx.smartisandeck.changed"),
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately
    );
}

static void SmartisanDeckSettingsChanged(CFNotificationCenterRef center, void *observer,
                                         CFStringRef name, const void *object,
                                         CFDictionaryRef userInfo) {
    [SmartisanBootstrap reload];
}
