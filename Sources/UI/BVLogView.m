#import "BVLogView.h"
#import "BVStrings.h"

#define BV_MAX_BATCH_VISIBLE 120

@interface BVLogView () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation BVLogView {
    UITableView *_table;
    BVPreferences *_prefs;
    NSMutableArray<NSAttributedString *> *_lines;
    NSInteger _fadeFrom;
    UIFont *_font;
}

- (instancetype)initWithFrame:(CGRect)frame prefs:(BVPreferences *)prefs {
    if ((self = [super initWithFrame:frame])) {
        _prefs = prefs; _lines = [NSMutableArray array];
        _font = [UIFont monospacedSystemFontOfSize:prefs.logFontSize weight:UIFontWeightRegular];
        _table = [[UITableView alloc] initWithFrame:self.bounds style:UITableViewStylePlain];
        _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _table.backgroundColor = UIColor.clearColor;
        _table.separatorStyle = UITableViewCellSeparatorStyleNone;
        _table.userInteractionEnabled = NO;
        _table.showsVerticalScrollIndicator = NO;
        _table.rowHeight = ceil(_font.lineHeight) + 2;
        _table.dataSource = self; _table.delegate = self;
        [self addSubview:_table];
        _fadeFrom = NSIntegerMax;
        self.userInteractionEnabled = NO;
    }
    return self;
}

- (NSString *)tagFor:(BVLogOrigin)o {
    switch (o) { case BVLogOriginHistorical: return BVL(@"tag.hist"); case BVLogOriginLive: return BVL(@"tag.live");
                 case BVLogOriginUnavailable: return BVL(@"tag.na"); case BVLogOriginUndated: return BVL(@"tag.undated"); default: return BVL(@"tag.bv"); }
}

- (UIColor *)colorFor:(BVLogEvent *)e {
    if (e.level == BVLogLevelError) return _prefs.colorError;
    if (e.origin == BVLogOriginUnavailable) return _prefs.colorUnavailable;
    if (e.level == BVLogLevelWarning) return _prefs.colorWarning;
    if (e.origin == BVLogOriginHistorical || e.origin == BVLogOriginInternal || e.origin == BVLogOriginUndated) return [_prefs.colorText colorWithAlphaComponent:0.62];
    return _prefs.colorText;
}

- (NSAttributedString *)attributed:(NSString *)s color:(UIColor *)c {
    return [[NSAttributedString alloc] initWithString:s attributes:@{ NSFontAttributeName: _font, NSForegroundColorAttributeName: c }];
}

- (void)appendPlainLine:(NSString *)text level:(BVLogLevel)level {
    UIColor *c = level == BVLogLevelError ? _prefs.colorError : _prefs.colorText;
    [self pushLines:@[[self attributed:text color:c]]];
}

- (void)appendEvents:(NSArray<BVLogEvent *> *)events {
    if (!events.count) return;
    NSMutableArray *lines = [NSMutableArray arrayWithCapacity:events.count];
    NSUInteger skip = events.count > BV_MAX_BATCH_VISIBLE ? events.count - BV_MAX_BATCH_VISIBLE : 0;
    if (skip) [lines addObject:[self attributed:BVLF(@"stream.collapsed", (unsigned long)skip) color:[_prefs.colorText colorWithAlphaComponent:0.62]]];
    for (NSUInteger i = skip; i < events.count; i++) {
        BVLogEvent *e = events[i];
        NSString *who = e.process.length ? (e.pid > 0 ? [NSString stringWithFormat:@"%@(%d)", e.process, e.pid] : e.process) : @"";
        NSString *ts = e.sinceBoot < 0 ? @"        ?" : [NSString stringWithFormat:@"%9.3f", e.sinceBoot];
        NSString *line = [NSString stringWithFormat:@"[+%@] %@ %@: %@", ts, [self tagFor:e.origin], who, e.message];
        [lines addObject:[self attributed:line color:[self colorFor:e]]];
    }
    [self pushLines:lines];
}

- (void)pushLines:(NSArray *)lines {
    NSInteger before = _lines.count;
    [_lines addObjectsFromArray:lines];
    NSInteger cap = _prefs.logMaxLines;
    if ((NSInteger)_lines.count > cap) {
        NSInteger drop = _lines.count - cap;
        [_lines removeObjectsInRange:NSMakeRange(0, drop)];
        before = MAX(0, before - drop);
    }
    _fadeFrom = before;
    [_table reloadData];
    [_table layoutIfNeeded];
    CGFloat bottom = _table.contentSize.height - _table.bounds.size.height + _table.contentInset.bottom;
    if (bottom > 0) {
        [UIView animateWithDuration:_prefs.logScrollDuration delay:0 options:UIViewAnimationOptionCurveLinear | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                         animations:^{ self->_table.contentOffset = CGPointMake(0, bottom); } completion:nil];
    }
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return _lines.count; }

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"l"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"l"];
        cell.backgroundColor = UIColor.clearColor;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.numberOfLines = 1;
        cell.textLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        cell.layoutMargins = UIEdgeInsetsZero; cell.separatorInset = UIEdgeInsetsZero;
    }
    cell.textLabel.attributedText = _lines[ip.row];
    if (ip.row >= _fadeFrom) {
        cell.contentView.alpha = 0;
        [UIView animateWithDuration:0.18 animations:^{ cell.contentView.alpha = 1; }];
    } else cell.contentView.alpha = 1;
    return cell;
}
@end
