#import "HypeMuseDevicePlugin.h"
#import "HMBTransport.h"

@implementation HypeMuseDevicePlugin {
    HMBTransport *_transport;
}
+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
    HypeMuseDevicePlugin *plugin = [self new];
    FlutterMethodChannel *channel = [FlutterMethodChannel methodChannelWithName:@"com.hypemuse.device/v1"
        binaryMessenger:registrar.messenger];
    plugin->_transport = [HMBTransport new];
    plugin->_transport.event = ^(NSString *name, id value) {
        [channel invokeMethod:name arguments:value];
    };
    [registrar addMethodCallDelegate:plugin channel:channel];
}

- (void)detachFromEngineForRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
    _transport.event = nil;
    [_transport disconnectCurrent:^(id value){}];
}

- (void)handleMethodCall:(FlutterMethodCall *)call result:(FlutterResult)result {
    NSString *address = [call.arguments isKindOfClass:NSDictionary.class] ? call.arguments[@"address"] : nil;
    if (![address isKindOfClass:NSString.class]) address = @"";
    HMBReply reply = ^(id value) {
        if ([value isKindOfClass:NSError.class]) {
            NSError *error = value;
            result([FlutterError errorWithCode:error.userInfo[@"badgeCode"] message:error.localizedDescription details:nil]);
        } else result(value);
    };
    if ([call.method isEqualToString:@"connect"]) {
        [_transport start:address reply:reply];
    } else if ([call.method isEqualToString:@"disconnect"]) {
        [_transport disconnectCurrent:reply];
    } else if ([call.method isEqualToString:@"motionPoster"] || [call.method isEqualToString:@"sendMotion"]) {
        id arg = [call.arguments isKindOfClass:NSDictionary.class] ? call.arguments[@"mediaBytes"] : nil;
        NSData *source = [arg isKindOfClass:FlutterStandardTypedData.class] ? [arg data] : NSData.data;
        if ([call.method isEqualToString:@"sendMotion"]) {
            [_transport writeMotion:source address:address reply:reply];
        } else {
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                NSData *jpg = [HMBMedia render:source poster:YES];
                dispatch_async(dispatch_get_main_queue(), ^{
                    result(jpg ? [FlutterStandardTypedData typedDataWithBytes:jpg] : nil);
                });
            });
        }
    } else if ([call.method isEqualToString:@"sendPhoto"]) {
        id photo = [call.arguments isKindOfClass:NSDictionary.class] ? call.arguments[@"jpegBytes"] : nil;
        [_transport write:[photo isKindOfClass:FlutterStandardTypedData.class] ? [photo data] : NSData.data
                   address:address reply:reply];
    } else result(FlutterMethodNotImplemented);
}
@end
