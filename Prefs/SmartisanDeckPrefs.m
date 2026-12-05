#import <Preferences/PSListController.h>

// 面板本身用 Root.plist 描述，这里只负责在改动后通知 SpringBoard。
// PSListController 的 setPreferenceValue:specifier: 是设置写盘的必经点。
@interface SmartisanDeckPrefsListController : PSListController
@end

@implementation SmartisanDeckPrefsListController

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    [super setPreferenceValue:value specifier:specifier];
    // 跨进程通知：SpringBoard 那边监听并重算布局，用户不必 respring。
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        CFSTR("com.xhtx.smartisandeck.changed"),
        NULL, NULL, true
    );
}

@end
