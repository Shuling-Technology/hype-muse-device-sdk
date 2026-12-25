#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
typedef void (^HMBReply)(id value);
@interface HMBTransport : NSObject
@property(nonatomic,copy,nullable) void (^event)(NSString *name, id value);
+ (BOOL)validPhoto:(NSData *)data NS_SWIFT_NAME(validPhoto(_:));
- (void)start:(NSString *)address reply:(HMBReply)reply NS_SWIFT_NAME(start(_:reply:));
- (void)write:(NSData *)data address:(NSString *)address reply:(HMBReply)reply NS_SWIFT_NAME(write(_:address:reply:));
- (void)disconnectCurrent:(HMBReply)reply NS_SWIFT_NAME(disconnect(_:));
@end
NS_ASSUME_NONNULL_END
