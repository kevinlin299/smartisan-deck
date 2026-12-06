#import "SettingsViewController.h"
#import <notify.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import "../Shared/DeckDiagnostics.h"

static NSString *const kChanged = @"com.xhtx.smartisandeck.changed";
static CFStringRef const kDomainKey = CFSTR("com.xhtx.smartisandeck");

static id SDReadShared(NSString *key) {
    CFPropertyListRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key, kDomainKey);
    return value ? (__bridge_transfer id)value : nil;
}

static BOOL SDWriteShared(NSString *key, id value) {
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, kDomainKey);
    return CFPreferencesAppSynchronize(kDomainKey);
}

static NSString *SDHookSummary(uint32_t mask) {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    if (mask & SD_HOOK_COLUMNS) [names addObject:@"列数"];
    if (mask & SD_HOOK_ROWS) [names addObject:@"行数"];
    if (mask & SD_HOOK_DOCK) [names addObject:@"Dock"];
    if (mask & SD_HOOK_ICON) [names addObject:@"图标尺寸/圆角"];
    return names.count ? [names componentsJoinedByString:@"、"] : @"无";
}

// 独立的设置 App。
//
// 之前把界面塞进系统设置的 PreferenceBundle 里，那条路要求实现 PSListController
// 的私有接口，猜错一次设置 App 就崩一次（两次崩溃日志分别指向
// controllerForSpecifier: 和 viewDidLoad）。这里不再依赖那套：一个普通应用，
// 装完在桌面有个图标，点开就是设置。
//
// 代价是多一个图标，好处是不碰任何私有框架，也不会有猜接口的问题。

@implementation SDSettingsAppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[SDSettingsViewController new]];
    [self.window makeKeyAndVisible];
    return YES;
}

@end

@interface SDSettingsViewController () <UITableViewDataSource>
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, copy) NSArray<NSArray<NSDictionary *> *> *rows;
@property (nonatomic, copy) NSString *lastSync;
@end

@implementation SDSettingsViewController

- (instancetype)init {
    if ((self = [super init])) {
        self.title = @"锤子桌面";
        [self buildRows];
    }
    return self;
}

- (void)buildRows {
    self.rows = @[
        @[ @{@"t": @"列数", @"k": @"columns", @"min": @3, @"max": @6, @"step": @1},
           @{@"t": @"行数", @"k": @"rows", @"min": @3, @"max": @8, @"step": @1} ],
        @[ @{@"t": @"图标缩放", @"k": @"iconScale", @"min": @0.6, @"max": @1.0, @"step": @0.02},
           @{@"t": @"图标圆角", @"k": @"iconCornerRadius", @"min": @0, @"max": @40, @"step": @1} ],
        @[ @{@"t": @"Dock 高度", @"k": @"dockHeight", @"min": @60, @"max": @140, @"step": @2} ],
    ];
}



- (void)viewDidLoad {
    [super viewDidLoad];
    self.table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.table.dataSource = self;
    [self.table registerClass:[UITableViewCell class] forCellReuseIdentifier:@"c"];
    [self.view addSubview:self.table];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"诊断" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(runDiagnostics)];
}

- (void)runDiagnostics {
    self.navigationItem.rightBarButtonItem.enabled = NO;
    const uint32_t request = arc4random_uniform(UINT32_MAX) + 1;
    int requestToken = -1;
    int replyToken = -1;
    if (notify_register_check(SD_DIAGNOSTIC_REQUEST, &requestToken) != NOTIFY_STATUS_OK ||
        notify_register_check(SD_DIAGNOSTIC_REPLY, &replyToken) != NOTIFY_STATUS_OK ||
        notify_set_state(requestToken, request) != NOTIFY_STATUS_OK ||
        notify_post(SD_DIAGNOSTIC_REQUEST) != NOTIFY_STATUS_OK) {
        if (requestToken != -1) notify_cancel(requestToken);
        if (replyToken != -1) notify_cancel(replyToken);
        [self showDiagnosticReport:@"诊断请求未能发送。"];
        return;
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        uint64_t reply = 0;
        uint32_t status = 0;
        BOOL received = notify_get_state(replyToken, &reply) == NOTIFY_STATUS_OK &&
            SDReadDiagnosticReply(reply, request, &status);
        notify_cancel(requestToken);
        notify_cancel(replyToken);
        if (!received) {
            [self showDiagnosticReport:@"未收到 SpringBoard 应答。可能是插件未加载，或诊断通知没有送达。"];
            return;
        }

        NSString *refresh = @"未收到设置变更通知";
        if (SDDiagnosticRefresh(status) == 1) refresh = @"收到变更，但未捕获桌面视图";
        if (SDDiagnosticRefresh(status) == 2) refresh = @"已请求图标列表重排";
        if (SDDiagnosticRefresh(status) == 3) refresh = @"已请求 UIKit 布局刷新";
        NSString *report = [NSString stringWithFormat:
            @"SpringBoard 已应答\n读取：%u 列 × %u 行，图标 %u%%，圆角 %u pt\n读取到行数设置：%@\n钩子已安装：%@\n自加载后被调用：%@\n重排：%@",
            SDDiagnosticColumns(status), SDDiagnosticRows(status), SDDiagnosticScale(status),
            SDDiagnosticRadius(status), SDDiagnosticHasRows(status) ? @"是" : @"否",
            SDHookSummary(SDDiagnosticInstalled(status)), SDHookSummary(SDDiagnosticInvoked(status)), refresh];
        [self showDiagnosticReport:report];
    });
}

- (void)showDiagnosticReport:(NSString *)status {
    self.navigationItem.rightBarButtonItem.enabled = YES;
    NSString *report = [NSString stringWithFormat:
        @"SmartisanDeck %@\n设置 App：列 %@，行 %@，缩放 %@\n上次写入同步：%@\n\n%@",
        [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"],
        SDReadShared(@"columns") ?: @"未保存", SDReadShared(@"rows") ?: @"未保存",
        SDReadShared(@"iconScale") ?: @"未保存", self.lastSync ?: @"本次未修改", status];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"布局诊断" message:report
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"复制" style:UIAlertActionStyleDefault
                                           handler:^(__unused UIAlertAction *action) {
        UIPasteboard.generalPasteboard.string = report;
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return self.rows.count; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.rows[s].count; }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return @[@"主屏网格", @"图标", @"Dock"][s];
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"c" forIndexPath:ip];
    NSDictionary *row = self.rows[ip.section][ip.row];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = row[@"t"];

    id stored = SDReadShared(row[@"k"]);
    UISlider *slider = [UISlider new];
    // Commit on release; invoking a home-screen relayout at every drag step is expensive.
    slider.continuous = NO;
    slider.minimumValue = [row[@"min"] floatValue];
    slider.maximumValue = [row[@"max"] floatValue];
    slider.value = stored ? [stored floatValue] : slider.minimumValue;
    slider.frame = CGRectMake(0, 0, 170, 30);
    objc_setAssociatedObject(slider, "row", row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [slider addTarget:self action:@selector(sliderMoved:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = slider;

    UILabel *value = [self valueLabelForRow:row];
    cell.detailTextLabel.text = value.text;
    return cell;
}

- (UILabel *)valueLabelForRow:(NSDictionary *)row {
    id stored = SDReadShared(row[@"k"]);
    double v = stored ? [stored doubleValue] : [row[@"min"] doubleValue];
    UILabel *l = [UILabel new];
    l.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightRegular];
    l.textColor = [UIColor secondaryLabelColor];
    l.text = [NSString stringWithFormat:@"%.2f", v];
    return l;
}

- (void)sliderMoved:(UISlider *)slider {
    NSDictionary *row = objc_getAssociatedObject(slider, "row");
    if (!row) return;
    double step = [row[@"step"] doubleValue];
    double snapped = round(slider.value / step) * step;
    slider.value = snapped;

    self.lastSync = SDWriteShared(row[@"k"], @(snapped)) ? @"成功" : @"失败";

    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kChanged, NULL, NULL, true);
}

@end
