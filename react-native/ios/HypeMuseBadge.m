#import <React/RCTBridgeModule.h>
#import <React/RCTInvalidating.h>

@interface RCT_EXTERN_MODULE(HypeMuseBadge, NSObject <RCTInvalidating>)
RCT_EXTERN_METHOD(open:(NSString * _Nullable)image
                  partner:(NSString * _Nullable)partner
                  resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(connect:(NSString *)address
                  resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(send:(NSString *)image
                  resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(disconnect:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(getState:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
@end
