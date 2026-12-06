#import "SettingsViewController.h"
#import <objc/runtime.h>

static NSString *const kDomain = @"com.xhtx.smartisandeck";
static NSString *const kChanged = @"com.xhtx.smartisandeck.changed";

// 和 tweak 共用同一个文件。
//
// 不能用 NSUserDefaults(suiteName:)：非 App Group 的 suite 会落到「本进程
// 沙盒」里的 Library/Preferences/<domain>.plist，设置 App 和 SpringBoard
// 各有各的副本，改了也读不到。这也是之前面板保存成功但主屏没反应的根因。
static NSString *const kSharedPath = @"/var/mobile/Library/Preferences/com.xhtx.smartisandeck.plist";

static NSMutableDictionary *SDReadShared(void) {
    return [NSMutableDictionary dictionaryWithContentsOfFile:kSharedPath] ?: [NSMutableDictionary dictionary];
}

static void SDWriteShared(NSString *key, id value) {
    NSMutableDictionary *dict = SDReadShared();
    dict[key] = value;
    [[NSFileManager defaultManager] createDirectoryAtPath:[kSharedPath stringByDeletingLastPathComponent]
                              withIntermediateDirectories:YES attributes:nil error:NULL];
    [dict writeToFile:kSharedPath atomically:YES];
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

- (NSDictionary *)shared { return SDReadShared(); }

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

    id stored = [self shared][row[@"k"]];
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
    id stored = [self shared][row[@"k"]];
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

    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kChanged, NULL, NULL, true);
}

@end
