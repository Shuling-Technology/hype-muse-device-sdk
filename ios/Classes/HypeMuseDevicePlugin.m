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
    } else if ([call.method isEqualToString:@"sendPhoto"]) {
        id photo = [call.arguments isKindOfClass:NSDictionary.class] ? call.arguments[@"jpegBytes"] : nil;
        [_transport write:[photo isKindOfClass:FlutterStandardTypedData.class] ? [photo data] : NSData.data
                   address:address reply:reply];
    } else result(FlutterMethodNotImplemented);
}
@end
