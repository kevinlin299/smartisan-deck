#import "SettingsViewController.h"
#import <objc/runtime.h>

static NSString *const kDomain = @"com.xhtx.smartisandeck";
static NSString *const kChanged = @"com.xhtx.smartisandeck.changed";

// 走 CFPreferences，让 cfprefsd 代为读写。
//
// 直接读写 /var/mobile/Library/Preferences 下的文件不行：SpringBoard 有自己
// 的沙盒，读那个目录会被拒绝，tweak 侧永远读到默认值。CFPreferences 是系统
// 提供的跨进程偏好通道，由守护进程完成文件 I/O，双方都无沙盒障碍。
static CFStringRef const kDomainKey = CFSTR("com.xhtx.smartisandeck");

static id SDReadShared(NSString *key) {
    CFPropertyListRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key, kDomainKey);
    return value ? (__bridge_transfer id)value : nil;
}

static void SDWriteShared(NSString *key, id value) {
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, kDomainKey);
    CFPreferencesAppSynchronize(kDomainKey);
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

    SDWriteShared(row[@"k"], @(snapped));
    NSLog(@"[SmartisanDeckSettings] %@ = %.2f", row[@"k"], snapped);

    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kChanged, NULL, NULL, true);
}

@end
