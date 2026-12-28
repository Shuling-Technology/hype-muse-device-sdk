#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
typedef void (^HMBReply)(id value);
/// Blocking media helpers. Run on a worker queue.
@interface HMBMedia : NSObject
+ (BOOL)isMotion:(NSData *)data NS_SWIFT_NAME(isMotion(_:));
+ (nullable NSData *)render:(NSData *)source poster:(BOOL)poster NS_SWIFT_NAME(render(_:poster:));
+ (BOOL)validClip:(NSData *)data NS_SWIFT_NAME(validClip(_:));
@end
@interface HMBTransport : NSObject
@property(nonatomic,copy,nullable) void (^event)(NSString *name, id value);
+ (BOOL)validPhoto:(NSData *)data NS_SWIFT_NAME(validPhoto(_:));
- (void)start:(NSString *)address reply:(HMBReply)reply NS_SWIFT_NAME(start(_:reply:));
- (void)writeMotion:(NSData *)data address:(NSString *)address reply:(HMBReply)reply NS_SWIFT_NAME(writeMotion(_:address:reply:));
- (void)write:(NSData *)data address:(NSString *)address reply:(HMBReply)reply NS_SWIFT_NAME(write(_:address:reply:));
- (void)disconnectCurrent:(HMBReply)reply NS_SWIFT_NAME(disconnect(_:));
@end
NS_ASSUME_NONNULL_END
