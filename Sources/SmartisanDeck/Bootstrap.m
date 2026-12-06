#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <notify.h>
#import "../Shared/DeckDiagnostics.h"

@interface SmartisanBootstrap : NSObject
+ (void)start;
+ (void)reload;
+ (uint32_t)diagnosticStatus;
@end

static void SmartisanDeckSettingsChanged(CFNotificationCenterRef center, void *observer,
                                         CFStringRef name, const void *object,
                                         CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{ [SmartisanBootstrap reload]; });
}

static void SmartisanDeckListenForDiagnostics(void) {
    int replyToken;
    if (notify_register_check(SD_DIAGNOSTIC_REPLY, &replyToken) != NOTIFY_STATUS_OK) return;

    int requestToken;
    // The request only reads state; the payload cannot alter preferences or layout.
    if (notify_register_dispatch(SD_DIAGNOSTIC_REQUEST, &requestToken, dispatch_get_main_queue(), ^(int token) {
        uint64_t request = 0;
        if (notify_get_state(token, &request) != NOTIFY_STATUS_OK || request == 0 || request > UINT32_MAX) return;
        uint64_t reply = SDPackDiagnosticReply((uint32_t)request, [SmartisanBootstrap diagnosticStatus]);
        if (notify_set_state(replyToken, reply) != NOTIFY_STATUS_OK) {
            NSLog(@"[SmartisanDeck] Could not write diagnostic reply");
        }
    }) != NOTIFY_STATUS_OK) {
        notify_cancel(replyToken);
    }
}

__attribute__((constructor))
static void SmartisanDeckInit(void) {
    @autoreleasepool {
        [SmartisanBootstrap start];
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            NULL,
            SmartisanDeckSettingsChanged,
            CFSTR("com.xhtx.smartisandeck.changed"),
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
        SmartisanDeckListenForDiagnostics();
    }
}
