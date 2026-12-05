#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>

// Swift 不支持 __attribute__((constructor))，所以构造入口放在这里，
// 转发给 Swift 那边的静态方法。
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

    // 设置面板跑在 Preferences.app 里，改完发这个跨进程通知；这里监听并
    // 让布局重算。名字必须和 SmartisanPreferences.changedNotification 一致。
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
