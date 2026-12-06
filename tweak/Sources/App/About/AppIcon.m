#import "Core/SGCore.h"
#import "Settings/SGPageStyle.h"
#import "About.h"

static NSArray<NSString *> *iconFiles(void) {
    return @[@"Spotify", @"Glass", @"Green", @"White", @"Pink", @"Blue", @"Purple", @"Orange", @"Lime"];
}

static NSArray<NSString *> *iconTitles(void) {
    return @[@"Spotify", @"Liquid Glass", @"Green", @"White", @"Pink", @"Blue", @"Purple", @"Orange", @"Lime"];
}

static NSString *alternateName(NSString *file) {
    return [file isEqualToString:@"Spotify"] ? nil : [@"SGAppIcon" stringByAppendingString:file];
}

// The icons this build has: one built without Xcode 26 has none but Spotify's.
static NSArray<NSString *> *availableFiles(void) {
    NSDictionary *alternates = NSBundle.mainBundle.infoDictionary[@"CFBundleIcons"][@"CFBundleAlternateIcons"];
    NSMutableArray<NSString *> *files = [NSMutableArray array];
    for (NSString *file in iconFiles())
        if (!alternateName(file) || alternates[alternateName(file)]) [files addObject:file];
    return files;
}

static NSString *currentFile(void) {
    NSString *name = UIApplication.sharedApplication.alternateIconName;
    for (NSString *file in iconFiles())
        if ((!name && !alternateName(file)) || [alternateName(file) isEqualToString:name]) return file;
    return iconFiles().firstObject;
}

// The icon chosen, kept with the settings (About/Vault.x): iOS forgets an alternate icon when the app is
// deleted, so after "Keep my configuration" on a new install the stored one is asked for again.
static NSString *const kChosenKey = @"spotifyglass.appIcon";

static void remember(NSString *file) {
    if (file.length) [NSUserDefaults.standardUserDefaults setObject:file forKey:kChosenKey];
}

static void putBackChosen(void) {
    NSString *chosen = [NSUserDefaults.standardUserDefaults stringForKey:kChosenKey];
    NSString *current = currentFile();
    if (!chosen.length) {
        // A build before the key: what is on the home screen now is what was chosen.
        if (alternateName(current)) remember(current);
        return;
    }
    if ([chosen isEqualToString:current] || ![availableFiles() containsObject:chosen]) return;
    if (!UIApplication.sharedApplication.supportsAlternateIcons) return;
    // The icons are Liquid Glass stacks with nothing flat to fall back on (scripts/app-icons.sh).
    if (@available(iOS 26.0, *)) {
        [UIApplication.sharedApplication setAlternateIconName:alternateName(chosen) completionHandler:^(NSError *error) {
            SGLog(@"app icon: %@ put back from the kept settings: %@", chosen, error ?: @"set");
        }];
    }
}

// Once a launch, with the app in front and its first screens settled: iOS confirms the change in an alert.
__attribute__((constructor)) static void putBackChosenAtLaunch(void) {
    __block id token = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil
                                                                   usingBlock:^(NSNotification *note) {
        if (!token) return;
        [NSNotificationCenter.defaultCenter removeObserver:token];
        token = nil;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) putBackChosen();
        });
    }];
}

static NSString *titleOf(NSString *file) {
    NSUInteger index = [iconFiles() indexOfObject:file];
    return index == NSNotFound ? file : iconTitles()[index];
}

// app-icons.sh draws each at 60 pt @3x with ictool.
static UIImage *preview(NSString *file) {
    NSString *path = [NSBundle.mainBundle pathForResource:file ofType:@"png" inDirectory:@"SGAppIconPreviews"];
    UIImage *image = path ? [UIImage imageWithContentsOfFile:path] : nil;
    return image ? [UIImage imageWithCGImage:image.CGImage scale:3 orientation:UIImageOrientationUp] : nil;
}

@interface SGAppIconPage : SGPage
@end

@implementation SGAppIconPage {
    NSArray<NSString *> *_files;
    UIView *_footer;
}

- (instancetype)init {
    if (!(self = [super initWithStyle:UITableViewStyleInsetGrouped])) return nil;
    self.title = @"App icon";
    _files = availableFiles();
    _footer = SGNote(@"iOS confirms each change in an alert of its own. The icon is kept with your settings and put back after a reinstall. A photo of your own can only be set when the IPA is built (the icon_url box of Build SPMod IPA): iOS takes icons from inside the app. The name under the icon is set when the app is signed: rename it in Feather, Sideloadly or whatever signs it.");
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.tableFooterView = _footer;
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    SGFitNote(self.tableView, _footer, 16, 24);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    SGInsetForBars(self.tableView);
}

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)_files.count;
}

- (CGFloat)tableView:(UITableView *)table heightForHeaderInSection:(NSInteger)section {
    return CGFLOAT_MIN;
}

- (CGFloat)tableView:(UITableView *)table heightForFooterInSection:(NSInteger)section {
    return CGFLOAT_MIN;
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = SGDequeueCell(table, @"appicon");
    NSString *file = _files[(NSUInteger)path.row];
    SGFillCell(cell, titleOf(file), nil, nil, nil);
    UIListContentConfiguration *content = [(UIListContentConfiguration *)cell.contentConfiguration copy];
    content.image = preview(file);
    content.imageProperties.maximumSize = CGSizeMake(44, 44);
    content.imageProperties.reservedLayoutSize = CGSizeMake(44, 44);
    content.imageToTextPadding = 14;
    cell.contentConfiguration = content;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    if ([file isEqualToString:currentFile()]) {
        UIImageView *tick = SGSymbolView(@"checkmark", 13, UIImageSymbolWeightSemibold, 16);
        tick.tintColor = SGGreen();
        cell.accessoryView = tick;
    }
    return cell;
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    NSString *file = _files[(NSUInteger)path.row];
    if ([file isEqualToString:currentFile()]) return;
    __weak UITableView *weakTable = table;
    [UIApplication.sharedApplication setAlternateIconName:alternateName(file) completionHandler:^(NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            SGLog(@"app icon: %@ -> %@", file, error ?: @"set");
            if (!error) remember(file);
            [weakTable reloadData];
            if (!error) return;
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"The icon did not change"
                                                                          message:error.localizedDescription
                                                                   preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
            [SGTopController() presentViewController:alert animated:YES completion:nil];
        });
    }];
}

@end

SGModRow *SGAppIconRow(void) {
    if (availableFiles().count < 2) return nil;
    if (@available(iOS 26.0, *)) {
        SGModRow *row = SGPageRow(@"App icon", ^UIViewController *{ return [SGAppIconPage new]; });
        row.value = ^NSString *{ return titleOf(currentFile()); };
        return row;
    }
    return SGStatRow(@"App icon", ^NSString *{ return @"Needs iOS 26"; });
}
