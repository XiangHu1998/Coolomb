#import "PowerUIBridge.h"
#import <dlfcn.h>

static const NSInteger PUBNoLimit = 100;

/// The part of PowerUISmartChargeClient used here. "MCL" is Apple's name for the manual charge limit.
@protocol PUBSmartChargeClient <NSObject>
- (instancetype)initWithClientName:(NSString *)name;
- (BOOL)isMCLSupported;
- (NSArray<NSNumber *> *)availableChargeLimitsWithError:(NSError **)error;
- (unsigned char)getMCLLimitWithError:(NSError **)error;
- (unsigned long long)isMCLCurrentlyEnabled:(NSError **)error;
- (BOOL)setMCLLimit:(unsigned char)limit error:(NSError **)error;
- (BOOL)disableMCL:(NSError **)error;
@end

@implementation PUBChargeLimitClient {
    id<PUBSmartChargeClient> _client;
}

+ (nullable instancetype)clientWithName:(NSString *)name {
    if (dlopen("/System/Library/PrivateFrameworks/PowerUI.framework/PowerUI", RTLD_NOW) == NULL) {
        return nil;
    }
    Class clientClass = NSClassFromString(@"PowerUISmartChargeClient");
    SEL needed[] = {
        @selector(initWithClientName:), @selector(isMCLSupported), @selector(availableChargeLimitsWithError:),
        @selector(getMCLLimitWithError:), @selector(isMCLCurrentlyEnabled:), @selector(setMCLLimit:error:),
        @selector(disableMCL:)
    };
    for (size_t index = 0; index < sizeof(needed) / sizeof(needed[0]); index++) {
        if (![clientClass instancesRespondToSelector:needed[index]]) {
            return nil;
        }
    }
    id<PUBSmartChargeClient> client = [(id<PUBSmartChargeClient>)[clientClass alloc] initWithClientName:name];
    if (client == nil || ![client isMCLSupported]) {
        return nil;
    }
    return [[self alloc] initWithClient:client];
}

- (instancetype)initWithClient:(id<PUBSmartChargeClient>)client {
    self = [super init];
    if (self) {
        _client = client;
    }
    return self;
}

- (nullable NSArray<NSNumber *> *)availableLimitsWithError:(NSError **)error {
    return [_client availableChargeLimitsWithError:error];
}

- (nullable NSNumber *)currentLimitWithError:(NSError **)error {
    NSError *failure = nil;
    BOOL isOn = [_client isMCLCurrentlyEnabled:&failure] != 0;
    NSInteger limit = PUBNoLimit;
    if (failure == nil && isOn) {
        limit = [_client getMCLLimitWithError:&failure];
    }
    if (failure != nil) {
        if (error != NULL) {
            *error = failure;
        }
        return nil;
    }
    return @(limit);
}

- (BOOL)setLimit:(NSInteger)limit error:(NSError **)error {
    if (limit >= PUBNoLimit) {
        return [_client disableMCL:error];
    }
    return [_client setMCLLimit:(unsigned char)limit error:error];
}

@end
