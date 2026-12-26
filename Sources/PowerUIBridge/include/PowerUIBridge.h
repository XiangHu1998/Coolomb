#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Reads and sets the charge limit built into macOS 26.4 and later, the one in
/// System Settings > Battery. Apple has no public interface for it, so this talks to
/// the private PowerUI framework and is nil wherever that does not look as expected.
@interface PUBChargeLimitClient : NSObject

+ (nullable instancetype)clientWithName:(NSString *)name;
- (instancetype)init NS_UNAVAILABLE;

/// The limits macOS offers, in percent.
- (nullable NSArray<NSNumber *> *)availableLimitsWithError:(NSError **)error;
/// 100 when no limit is set.
- (nullable NSNumber *)currentLimitWithError:(NSError **)error;
/// 100 removes the limit.
- (BOOL)setLimit:(NSInteger)limit error:(NSError **)error;

@end

NS_ASSUME_NONNULL_END
