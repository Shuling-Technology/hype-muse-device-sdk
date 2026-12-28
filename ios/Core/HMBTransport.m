#import "HMBTransport.h"

#import <UIKit/UIKit.h>
#import <JL_BLEKit/JL_BLEKit.h>
#import <JLDialUnit/JLDialUnit.h>

static NSError *HMBFailure(NSString *code, NSString *message) {
    return [NSError errorWithDomain:@"com.hypemuse.badge" code:1
        userInfo:@{NSLocalizedDescriptionKey:message, @"badgeCode":code}];
}


static const NSTimeInterval AlbumIdleTimeout = 60.0;

// Validate the JPEG frame header before passing an encoded photo to the watch.
typedef struct {
    unsigned sof, bits, components, sampling[3], appBytes, scanOffset;
    unsigned width, height;
    BOOL hasEnd;
} JieliJPEGInfo;

static JieliJPEGInfo JieliReadJPEGInfo(const uint8_t *bytes, NSUInteger length) {
    JieliJPEGInfo info = {0};
    if (length < 4 || bytes[0] != 0xff || bytes[1] != 0xd8) return info;
    info.hasEnd = bytes[length - 2] == 0xff && bytes[length - 1] == 0xd9;
    NSUInteger pos = 2;
    while (pos < length && bytes[pos] == 0xff) {
        while (pos < length && bytes[pos] == 0xff) pos++;
        if (length - pos < 3) break;
        unsigned marker = bytes[pos++];
        unsigned size = (bytes[pos] << 8) | bytes[pos + 1];
        if (size < 2 || size > length - pos) break;
        if (marker == 0xda) { // Start of scan
            info.scanOffset = (unsigned)(pos + size);
            break;
        }
        if (marker >= 0xe0 && marker <= 0xef) info.appBytes += size + 2;
        if (marker >= 0xc0 && marker <= 0xc2 && size >= 8) {
            info.sof = marker;
            info.bits = bytes[pos + 2];
            info.height = (bytes[pos + 3] << 8) | bytes[pos + 4];
            info.width = (bytes[pos + 5] << 8) | bytes[pos + 6];
            info.components = bytes[pos + 7];
            for (unsigned i = 0; i < MIN(info.components, 3u) && 10 + i * 3 < size; i++) {
                info.sampling[i] = bytes[pos + 9 + i * 3];
            }
        }
        pos += size;
    }
    return info;
}

static BOOL JieliIsAlbumJPEG(NSData *data) {
    JieliJPEGInfo info = JieliReadJPEGInfo(data.bytes, data.length);
    return info.hasEnd && info.scanOffset > 0 && info.scanOffset < data.length - 2 &&
           info.sof == 0xc0 && info.bits == 8 && info.width == 360 && info.height == 360 &&
           info.components == 3 && info.sampling[0] == 0x22 &&
           info.sampling[1] == 0x11 && info.sampling[2] == 0x11;
}

@interface HMBadgeWrite : NSObject
@property(nonatomic,copy,nullable) HMBReply reply;
@property(nonatomic,copy) NSString *address;
@property(nonatomic,copy) NSString *albumName;
@property(nonatomic,strong) NSTimer *timeout;
@property(nonatomic,assign) float progress;
@end

@implementation HMBadgeWrite
@end

@interface HMBTransport ()

@property(nonatomic,strong) JL_BLEMultiple *ble;
@property(nonatomic,strong) NSMutableDictionary<NSString *, JL_EntityM *> *devices;
@property(nonatomic,strong,nullable) JL_EntityM *currentEntity;
@property(nonatomic,strong,nullable) NSTimer *scanTimer;
@property(nonatomic,strong,nullable) NSTimer *scanFallbackTimer;
@property(nonatomic,strong,nullable) NSTimer *connectTimeoutTimer;
@property(nonatomic,strong,nullable) NSTimer *prepareTimeoutTimer;
@property(nonatomic,assign) BOOL initialized;
@property(nonatomic,assign) BOOL systemReady;
@property(atomic,strong,nullable) HMBadgeWrite *albumUpload;
@property(nonatomic,strong,nullable) HMBadgeWrite *unconfirmedWrite;
@property(nonatomic,strong,nullable) NSUUID *encoding;
// 待连接目标（归一化的 EDR/MAC/UUID）。官方 iOS 连接流程：扫描 → 按 mEdr 匹配到
// BLE 实体 → connectEntity:（UUID）。仅当扫描无法解析出实体时才回退到 MAC 回连。
@property(nonatomic,copy,nullable) NSString *pendingConnectAddress;
// Keep the scanned identifier through pairing, including the ATT-only path.
@property(nonatomic,copy,nullable) NSString *requestedAddress;
@end

@implementation HMBTransport

+ (BOOL)validPhoto:(NSData *)data { return JieliIsAlbumJPEG(data); }

- (instancetype)init {
    if ((self = [super init])) _devices = [NSMutableDictionary dictionary];
    return self;
}

- (void)start:(NSString *)address reply:(HMBReply)reply {
    [self initSdk];
    [self connectAddress:address result:reply];
}

- (void)write:(NSData *)data address:(NSString *)address reply:(HMBReply)reply {
    if (![data isKindOfClass:NSData.class] || data.length > 1024 * 1024 || !JieliIsAlbumJPEG(data)) {
        reply(HMBFailure(@"INVALID_PHOTO", @"Expected a 360 x 360 JPEG"));
        return;
    }
    [self sendMedia:data extension:@"jpg" address:address result:reply];
}

- (void)writeMotion:(NSData *)data address:(NSString *)address reply:(HMBReply)reply {
    if (self.encoding || self.unconfirmedWrite || self.albumUpload) {
        reply(HMBFailure(@"BUSY", @"Another write is pending"));
        return;
    }
    if (![HMBMedia isMotion:data] || ![self canUploadTo:address]) {
        reply(HMBFailure(@"INVALID_PHOTO", @"Select local media and connect the badge."));
        return;
    }
    NSUUID *job = NSUUID.UUID;
    self.encoding = job;
    JL_EntityM *owner = self.currentEntity;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSData *clip = [HMBMedia render:data poster:NO];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.encoding != job) {
                reply(HMBFailure(@"DISCONNECTED", @"Session ended."));
                return;
            }
            self.encoding = nil;
            if (!clip) reply(HMBFailure(@"INVALID_PHOTO", @"Unsupported or oversized media."));
            else if (self.currentEntity != owner) reply(HMBFailure(@"DISCONNECTED", @"Session ended."));
            else [self sendMedia:clip extension:@"avi" address:address result:reply];
        });
    });
}

- (void)initSdk {
    if (self.initialized) return;

    self.ble = [[JL_BLEMultiple alloc] init];
    self.ble.BLE_FILTER_ENABLE = YES;

    self.ble.authEnable = YES;
    self.ble.BLE_TIMEOUT = 10;
    self.ble.bleDeviceTypeArr = @[@(5)];

    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(onDeviceFound:) name:kJL_BLE_M_FOUND_SINGLE object:nil];
    [center addObserver:self selector:@selector(onDeviceFound:) name:kJL_BLE_M_FOUND object:nil];
    [center addObserver:self selector:@selector(onEntityConnected:) name:kJL_BLE_M_ENTITY_CONNECTED object:nil];
    [center addObserver:self selector:@selector(onEntityDisconnected:) name:kJL_BLE_M_ENTITY_DISCONNECTED object:nil];
    [center addObserver:self selector:@selector(onBleOff:) name:kJL_BLE_M_OFF object:nil];
    self.initialized = YES;
}

- (void)startScan {
    [self initSdk];
    self.ble.BLE_FILTER_ENABLE = YES;
    self.ble.bleDeviceTypeArr = @[@(5)];
    [self.ble scanStop];
    [self.ble scanStart];
    [self publishKnownDevices:@"before-scan"];
    [self.scanTimer invalidate];
    self.scanTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(continueScan) userInfo:nil repeats:YES];
    [self.scanFallbackTimer invalidate];
    self.scanFallbackTimer = [NSTimer scheduledTimerWithTimeInterval:5.0 target:self selector:@selector(scanFallbackIfNeeded) userInfo:nil repeats:NO];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(stopScan) object:nil];
    [self performSelector:@selector(stopScan) withObject:nil afterDelay:30.0];
}

- (void)continueScan {
    [self.ble scanContinue];
    [self publishKnownDevices:@"scan-tick"];
    // 连接进行中：扫描可能在 scanStart 后才把已连接设备填入 bleAttDevices，逐拍重试 ATT。
    if (self.pendingConnectAddress.length > 0) {
        JL_EntityM *attEntity = [self attEntityForAddress:self.pendingConnectAddress];
        if (attEntity) {
            self.pendingConnectAddress = nil;
            [self stopScan];
            self.systemReady = NO;
            [self emitConnectionForEntity:attEntity status:1];
            [self startConnectTimeoutForEntity:attEntity];
            [self connectEntityWithFallback:attEntity];
        }
    }
}

- (void)scanFallbackIfNeeded {
    self.scanFallbackTimer = nil;
    [self publishKnownDevices:@"fallback-check"];
    if (self.ble.blePeripheralArr.count > 0 || self.ble.bleConnectedArr.count > 0) return;

    self.ble.BLE_FILTER_ENABLE = NO;
    self.ble.bleDeviceTypeArr = nil;
    [self.ble scanStop];
    [self.ble scanStart];
}

- (void)stopScan {
    // 连接进行中（beginScanConnect 启动的扫描）期间，忽略外部 stopScan，避免 UI 关闭扫描
    // 弹窗时把正在解析目标实体的扫描掐断。pending 在匹配成功/超时/失败后清空。
    if (self.pendingConnectAddress.length > 0) {
        return;
    }
    [self.scanTimer invalidate];
    self.scanTimer = nil;
    [self.scanFallbackTimer invalidate];
    self.scanFallbackTimer = nil;
    [self.ble scanStop];
    self.ble.BLE_FILTER_ENABLE = YES;
    self.ble.bleDeviceTypeArr = @[@(5)];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(stopScan) object:nil];
    [self publishKnownDevices:@"stop-scan"];
}

- (void)connectAddress:(NSString *)address result:(HMBReply)result {
    NSString *target = [self normalizedKey:address];
    if (target.length != 12 && target.length != 32) {
        result(HMBFailure(@"INVALID_ADDRESS", @"Device address is invalid"));
        return;
    }

    if (self.connectTimeoutTimer || self.prepareTimeoutTimer || self.albumUpload || self.systemReady) {
        result(@NO);
        return;
    }
    self.requestedAddress = target;
    JL_EntityM *entity = [self entityForAddress:address];

    JL_EntityM *linked = entity ? [self connectedEntityMatching:entity] : nil;
    if (linked && linked.isCMD_PREPARED) {
        self.pendingConnectAddress = nil;
        [self stopScan];
        [self markEntityConnected:linked];
        result(@YES);
        return;
    }

    // 已有可连接的 BLE 实体（含 UUID/peripheral）：走官方 connectEntity: 路径。
    if (entity && (entity.mUUID.length > 0 || entity.mPeripheral)) {
        self.pendingConnectAddress = nil;
        [self stopScan];
        self.systemReady = NO;
        [self emitConnectionForEntity:entity status:1];
        [self startConnectTimeoutForEntity:entity];
        [self connectEntityWithFallback:entity];
        result(@YES);
        return;
    }

    // 设备已被系统连接（经典蓝牙）但不发 BLE 广播 —— 扫描发现不了（found=0）。
    // 这类设备通过 retrieveConnectedPeripherals 暴露在 SDK 的 bleAttDevices 里，
    // 用其 peripheral UUID 经 makeEntityWithUUID 生成实体即可走官方 connectEntity:。
    JL_EntityM *attEntity = [self attEntityForAddress:address];
    if (attEntity) {
        self.pendingConnectAddress = nil;
        [self stopScan];
        self.systemReady = NO;
        [self emitConnectionForEntity:attEntity status:1];
        [self startConnectTimeoutForEntity:attEntity];
        [self connectEntityWithFallback:attEntity];
        result(@YES);
        return;
    }

    // 仅有 EDR/MAC（如 outputEdrInfo 返回的经典蓝牙地址），尚无 BLE/ATT 实体。
    // 官方 iOS（ScanConnectDeviceVC）从不直接用裸 MAC 连接 —— 先扫描，按 mEdr 匹配出
    // BLE 实体后再 connectEntity:。这里启动扫描并登记待连接目标。
    [self beginScanConnectForAddress:address result:result];
}

// A peripheral UUID and a QR MAC are different identifiers. An unadvertised
// watch may be probed alone, but must report the QR address before any write.
- (JL_EntityM *)attEntityForAddress:(NSString *)address {
    NSArray<CBPeripheral *> *attDevices = self.ble.bleAttDevices;
    if (attDevices.count == 0) return nil;

    NSString *normalized = [self normalizedKey:address ?: @""];
    JL_EntityM *candidate = nil;
    for (CBPeripheral *pl in attDevices) {
        if (![pl isKindOfClass:CBPeripheral.class]) continue;
        NSString *uuid = pl.identifier.UUIDString;
        if (!uuid.length) continue;
        JL_EntityM *entity = self.devices[uuid] ?: [self.ble makeEntityWithUUID:uuid];
        if (!entity) continue;
        if ([self entity:entity matchesTarget:normalized]) {
            [self cacheEntity:entity];
            return entity;
        }
        if (normalized.length == 12 && attDevices.count == 1 &&
            !entity.mEdr.length && !entity.mBleAddr.length) {
            candidate = entity;
        }
    }
    return candidate;
}

- (BOOL)entity:(JL_EntityM *)entity matchesTarget:(NSString *)target {
    if (!entity || !target.length) return NO;
    if (target.length == 32) {
        return [[self normalizedKey:entity.mUUID] isEqualToString:target] ||
               [[self normalizedKey:entity.mPeripheral.identifier.UUIDString] isEqualToString:target];
    }
    if ([[self normalizedKey:entity.mEdr] isEqualToString:target] ||
        [[self normalizedKey:entity.mBleAddr] isEqualToString:target]) return YES;
    JLModel_Device *model = [entity.mCmdManager outputDeviceModel];
    return [[self normalizedKey:model.btAddr] isEqualToString:target] ||
           [[self normalizedKey:model.bleAddr] isEqualToString:target];
}

- (void)beginScanConnectForAddress:(NSString *)address result:(HMBReply)result {
    self.pendingConnectAddress = [self normalizedKey:address];
    self.systemReady = NO;
    [self emit:@"onConnectionStateChanged" arguments:@{
        @"isConnected": @NO,
        @"status": @1,
        @"name": @"",
        @"address": address ?: @""
    }];
    // 扫描超时未解析到匹配实体时，回退到 MAC 回连作为兜底。
    [self.connectTimeoutTimer invalidate];
    __weak typeof(self) weakSelf = self;
    self.connectTimeoutTimer = [NSTimer scheduledTimerWithTimeInterval:15.0 repeats:NO block:^(NSTimer *timer) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (weakSelf.connectTimeoutTimer != timer) return;
            weakSelf.connectTimeoutTimer = nil;
            NSString *mac = weakSelf.pendingConnectAddress;
            if (mac.length == 0) return;
            weakSelf.pendingConnectAddress = nil;
            [weakSelf stopScan];
            if (mac.length == 12) {
                [weakSelf connectMacAddress:mac];
            } else {
                [weakSelf endConnection:NO];
            }
        });
    }];
    [self startScan];
    result(@YES);
}

// 扫描过程中每发现/刷新一个实体都调用：若匹配待连接目标，则按官方路径 connectEntity:。
- (void)tryFulfillPendingConnectWithEntity:(JL_EntityM *)entity {
    NSString *target = self.pendingConnectAddress;
    if (target.length == 0 || !entity) return;
    if (![self entity:entity matchesTarget:target]) return;

    self.pendingConnectAddress = nil;
    [self.connectTimeoutTimer invalidate];
    self.connectTimeoutTimer = nil;
    [self stopScan];

    JL_EntityM *linked = [self connectedEntityMatching:entity];
    if (linked && linked.isCMD_PREPARED) {
        [self markEntityConnected:linked];
        return;
    }
    self.systemReady = NO;
    [self emitConnectionForEntity:entity status:1];
    [self startConnectTimeoutForEntity:entity];
    [self connectEntityWithFallback:entity];
}

- (void)connectEntityWithFallback:(JL_EntityM *)entity {
    __weak typeof(self) weakSelf = self;
    NSTimer *attempt = self.connectTimeoutTimer;
    [self.ble connectEntity:entity Result:^(JL_EntityM_Status status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (weakSelf.connectTimeoutTimer != attempt) return;
            // 中间态：JL_EntityM_StatusConnecting(2 正在连接) / MasterChanging(9 主从切换)。
            // connectEntity: 在真正配对成功(Paired)前会先回调这些中间态 —— 必须忽略并
            // 继续等待最终结果，否则会把"正在连接"误判为失败、打断连接流程导致一直卡住。
            if (status == JL_EntityM_StatusConnecting ||
                status == JL_EntityM_StatusMasterChanging) {
                return;
            }
            [weakSelf.connectTimeoutTimer invalidate];
            weakSelf.connectTimeoutTimer = nil;
            if (status == JL_EntityM_StatusPaired || status == JL_EntityM_StatusConnectRepeat) {
                [weakSelf markEntityConnected:entity];
            } else {
                // 官方 iOS：connectEntity 失败即失败，不再用裸 MAC 回连（裸 MAC connectEntityForMac
                // 在 iOS 上无法解析 peripheral，正是之前 4007 超时的根源）。直接上报断开让用户重试。
                [weakSelf endConnection:NO];
            }
        });
    }];
}

- (void)disconnectCurrent:(HMBReply)result {
    BOOL active = self.currentEntity || self.connectTimeoutTimer || self.prepareTimeoutTimer;
    [self endConnection:YES];
    result(@(active));
}

- (void)endConnection:(BOOL)disconnect {
    JL_EntityM *entity = self.currentEntity;
    if (disconnect && !entity && self.connectTimeoutTimer && !self.pendingConnectAddress) {
        entity = self.ble.connectingEntity;
    }
    self.requestedAddress = nil;
    // 先清 pending 再 stopScan，否则会被 stopScan 的「连接进行中」守卫拦截。
    self.pendingConnectAddress = nil;
    [self.connectTimeoutTimer invalidate];
    self.connectTimeoutTimer = nil;
    [self.prepareTimeoutTimer invalidate];
    self.prepareTimeoutTimer = nil;
    self.encoding = nil;
    self.currentEntity = nil;
    self.systemReady = NO;
    [self finishUpload:self.albumUpload error:@"Badge disconnected"];
    self.unconfirmedWrite = nil;

    if (self.scanTimer) [self stopScan];
    if (disconnect && entity) {
        [self.ble disconnectEntity:entity Result:^(JL_EntityM_Status status) {}];
    }
    [self emit:@"onConnectionStateChanged" arguments:[self disconnectedPayload]];
}

- (void)prepareEntity:(JL_EntityM *)entity {
    [self.prepareTimeoutTimer invalidate];
    self.systemReady = NO;
    [self emitConnectionForEntity:entity status:1];

    // Use the timer as the identity of this connection attempt. A callback
    // from before a reconnect must not open the disk on a different watch.
    __weak typeof(self) weakSelf = self;
    NSTimer *attempt = [NSTimer scheduledTimerWithTimeInterval:12.0 repeats:NO block:^(NSTimer *timer) {
        [weakSelf finishPreparation:timer entity:entity ready:NO];
    }];
    self.prepareTimeoutTimer = attempt;
    JL_ManagerM *manager = entity.mCmdManager;
    if (!manager) {
        [self finishPreparation:attempt entity:entity ready:NO];
        return;
    }
    // Command readiness does not mean the shared FAT volume is mounted.
    if (entity.isCMD_PREPARED && [self entity:entity matchesTarget:self.requestedAddress]) {
        [self openAlbumForEntity:entity attempt:attempt];
        return;
    }
    [manager cmdTargetFeatureResult:^(JL_CMDStatus status, uint8_t sn, NSData * _Nullable data) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (weakSelf.prepareTimeoutTimer != attempt) return;
            if (status != JL_CMDStatusSuccess) {
                [weakSelf finishPreparation:attempt entity:entity ready:NO];
                return;
            }
            [manager cmdGetSystemInfo:JL_FunctionCodeCOMMON Result:^(JL_CMDStatus status, uint8_t sn, NSData * _Nullable data) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (weakSelf.prepareTimeoutTimer != attempt) return;
                    [manager cmdGetSystemInfo:JL_FunctionCodeBT Result:^(JL_CMDStatus status, uint8_t sn, NSData * _Nullable data) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            [weakSelf openAlbumForEntity:entity attempt:attempt];
                        });
                    }];
                });
            }];
        });
    }];
}

- (void)openAlbumForEntity:(JL_EntityM *)entity attempt:(NSTimer *)attempt {
    if (self.prepareTimeoutTimer != attempt || self.currentEntity != entity) return;
    if (![self entity:entity matchesTarget:self.requestedAddress]) {
        [self finishPreparation:attempt entity:entity ready:NO];
        return;
    }
    [DialManager openDialFileSystemWithCmdManager:entity.mCmdManager withResult:^(DialOperateType type, float progress) {
        if (type == DialOperateTypeDoing) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            BOOL ready = type == DialOperateTypeSuccess || type == DialOperateTypeUnnecessary || type == DialOperateTypeNormal;
            [self finishPreparation:attempt entity:entity ready:ready];
        });
    }];
}

- (void)finishPreparation:(NSTimer *)attempt entity:(JL_EntityM *)entity ready:(BOOL)ready {
    if (self.prepareTimeoutTimer != attempt || self.currentEntity != entity) return;
    [attempt invalidate];
    self.prepareTimeoutTimer = nil;
    self.systemReady = ready && entity.mUUID.length && entity.mCmdManager &&
                       [FatfsObject outputCmdManager] == entity.mCmdManager;
    if (!self.systemReady) {
        [self endConnection:YES];
        return;
    }
    entity.isCMD_PREPARED = YES;
    [self emitConnectionForEntity:entity status:2];
}

- (BOOL)canUploadTo:(NSString *)address {
    JL_EntityM *entity = self.currentEntity;
    return self.systemReady && address.length && entity.mUUID.length &&
           [entity.mUUID caseInsensitiveCompare:address] == NSOrderedSame &&
           entity.mCmdManager && [FatfsObject outputCmdManager] == entity.mCmdManager;
}

- (void)sendMedia:(NSData *)data extension:(NSString *)suffix address:(NSString *)address result:(HMBReply)result {
    if (self.encoding || self.unconfirmedWrite || self.albumUpload) {
        result(HMBFailure(@"BUSY", @"Another write is pending"));
        return;
    }
    if (![self canUploadTo:address]) {
        result(HMBFailure(@"NOT_CONNECTED", @"Device is not ready"));
        return;
    }
    HMBadgeWrite *upload = [HMBadgeWrite new];
    upload.address = address;
    upload.albumName = [NSString stringWithFormat:@"/p%07x.%@", arc4random_uniform(0x10000000), suffix];
    upload.reply = result;
    self.albumUpload = upload;
    __weak typeof(self) weakSelf = self;
    upload.timeout = [NSTimer scheduledTimerWithTimeInterval:AlbumIdleTimeout repeats:NO block:^(NSTimer *timer) {
        HMBadgeWrite *pending = weakSelf.albumUpload;
        if (pending.timeout != timer) return;
        weakSelf.unconfirmedWrite = pending;
        [weakSelf finishUpload:pending error:@"Transfer timed out. Reconnect the badge."];
    }];
    [self writeAlbumFile:upload data:data];
}

- (void)writeAlbumFile:(HMBadgeWrite *)upload data:(NSData *)data {
    if (![self canUploadTo:upload.address]) {
        [self finishUpload:upload error:@"The selected device is no longer connected"];
        return;
    }
    NSString *name = upload.albumName;
    upload.timeout.fireDate = [NSDate dateWithTimeIntervalSinceNow:AlbumIdleTimeout];
    // For RCSP watches addFile handles the large-file transfer and refreshes
    // the Flash directory before reporting success.
    [DialManager addFile:name Content:data Result:^(DialOperateType type, float progress) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.unconfirmedWrite == upload && type != DialOperateTypeDoing) {
                self.unconfirmedWrite = nil;
            }
            if (self.albumUpload != upload) return;
            if (![self canUploadTo:upload.address]) {
                [self finishUpload:upload error:@"The selected device is no longer connected"];
            } else if (type == DialOperateTypeDoing) {
                if (progress > upload.progress) {
                    upload.progress = progress;
                    upload.timeout.fireDate = [NSDate dateWithTimeIntervalSinceNow:AlbumIdleTimeout];
                }
                NSNumber *fraction = @(MAX(0.0, MIN(0.99, progress)));

                if (self.event) self.event(@"onUploadProgress",fraction);
            } else if (type == DialOperateTypeSuccess) {
                [self finishUpload:upload error:nil];
            } else if (type == DialOperateTypeNoSpace) {
                [self finishUpload:upload error:@"Device storage is full"];
            } else {
                [self finishUpload:upload error:@"The device could not save the file"];
            }
        });
    }];
}

- (void)finishUpload:(HMBadgeWrite *)upload error:(NSString *)message {
    if (!upload || self.albumUpload != upload) return;
    [upload.timeout invalidate];
    self.albumUpload = nil;

    HMBReply reply = upload.reply;
    upload.reply = nil;
    if (!reply) return;
    if (message) {
        reply(HMBFailure(@"WRITE_FAILED", message));
    } else {
        reply(@YES);
    }
}

- (void)onDeviceFound:(NSNotification *)note {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self onDeviceFound:note]; });
        return;
    }
    id object = note.object;
    if ([object isKindOfClass:JL_EntityM.class]) {
        [self publishDevice:(JL_EntityM *)object];
    } else if ([object isKindOfClass:NSArray.class]) {
        for (id item in (NSArray *)object) {
            if ([item isKindOfClass:JL_EntityM.class]) [self publishDevice:(JL_EntityM *)item];
        }
    }
    [self publishKnownDevices:@"notification"];
}

- (void)publishDevice:(JL_EntityM *)entity {
    NSString *address = [self primaryAddressForEntity:entity];
    if (address.length == 0) return;
    [self cacheEntity:entity];
    // 官方 iOS 连接路径：扫描发现实体后按 mEdr/UUID 匹配待连接目标并 connectEntity:。
    [self tryFulfillPendingConnectWithEntity:entity];
}

- (void)onEntityConnected:(NSNotification *)note {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self onEntityConnected:note]; });
        return;
    }
    [self publishKnownDevices:@"connected-notification"];
    if (!self.connectTimeoutTimer || self.pendingConnectAddress ||
        ![note.object isKindOfClass:CBPeripheral.class]) return;
    NSString *uuid = ((CBPeripheral *)note.object).identifier.UUIDString;
    JL_EntityM *entity = [self entityForAddress:uuid];
    if (self.currentEntity) {
        if (![self entity:self.currentEntity matchesTarget:[self normalizedKey:uuid]]) return;
    } else if (![self entity:entity matchesTarget:self.requestedAddress]) {
        return;
    }
    [self markEntityConnected:[self connectedEntityMatching:entity] ?: entity];
}

- (void)onEntityDisconnected:(NSNotification *)note {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self onEntityDisconnected:note]; });
        return;
    }
    if (!self.currentEntity) return;
    if ([note.object isKindOfClass:CBPeripheral.class]) {
        CBPeripheral *peripheral = note.object;
        NSString *uuid = [self normalizedKey:peripheral.identifier.UUIDString];
        if (![self entity:self.currentEntity matchesTarget:uuid]) return;
    }
    [self endConnection:NO];
}

- (void)onBleOff:(NSNotification *)note {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self onBleOff:note]; });
        return;
    }
    [self endConnection:NO];
    [self.devices removeAllObjects];
}

- (void)publishKnownDevices:(NSString *)reason {
    NSArray *linked = [self.ble.bleConnectedArr copy] ?: @[];
    NSArray *found = [self.ble.blePeripheralArr copy] ?: @[];
    for (id item in linked) {
        if ([item isKindOfClass:JL_EntityM.class]) [self publishDevice:(JL_EntityM *)item];
    }
    for (id item in found) {
        if ([item isKindOfClass:JL_EntityM.class]) [self publishDevice:(JL_EntityM *)item];
    }
}

- (void)markEntityConnected:(JL_EntityM *)entity {
    if (!entity || !self.requestedAddress.length) return;
    [self.connectTimeoutTimer invalidate];
    self.connectTimeoutTimer = nil;
    [self cacheEntity:entity];
    if (self.currentEntity == entity) {
        if (self.prepareTimeoutTimer) return;
        if ([self canUploadTo:entity.mUUID]) {
            [self emitConnectionForEntity:entity status:2];
            return;
        }
    } else {
        self.unconfirmedWrite = nil;
    }
    self.currentEntity = entity;
    [self prepareEntity:entity];
}

- (void)startConnectTimeoutForEntity:(JL_EntityM *)entity {
    self.currentEntity = entity;
    [self.connectTimeoutTimer invalidate];
    __weak typeof(self) weakSelf = self;
    self.connectTimeoutTimer = [NSTimer scheduledTimerWithTimeInterval:20.0 repeats:NO block:^(NSTimer *timer) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (weakSelf.connectTimeoutTimer != timer) return;
            weakSelf.connectTimeoutTimer = nil;
            JL_EntityM *linked = [weakSelf connectedEntityMatching:entity];
            if (linked) {
                [weakSelf markEntityConnected:linked];
            } else {
                [weakSelf endConnection:YES];
            }
        });
    }];
}

- (JL_EntityM *)connectedEntityMatching:(JL_EntityM *)target {
    NSString *targetUUID = target.mUUID ?: target.mPeripheral.identifier.UUIDString;
    NSString *targetBle = [self normalizedKey:target.mBleAddr ?: @""];
    NSString *targetEdr = [self normalizedKey:target.mEdr ?: @""];
    for (id item in self.ble.bleConnectedArr) {
        if (![item isKindOfClass:JL_EntityM.class]) continue;
        JL_EntityM *entity = (JL_EntityM *)item;
        NSString *uuid = entity.mUUID ?: entity.mPeripheral.identifier.UUIDString;
        if (targetUUID.length > 0 && [uuid isEqualToString:targetUUID]) return entity;
        if (targetBle.length > 0 && [[self normalizedKey:entity.mBleAddr ?: @""] isEqualToString:targetBle]) return entity;
        if (targetEdr.length > 0 && [[self normalizedKey:entity.mEdr ?: @""] isEqualToString:targetEdr]) return entity;
    }
    return nil;
}

- (JL_EntityM *)entityForAddress:(NSString *)address {
    if (address.length == 0) return nil;
    NSString *normalized = [self normalizedKey:address];
    NSMutableArray *all = [NSMutableArray array];
    if (self.ble.bleConnectedArr) [all addObjectsFromArray:self.ble.bleConnectedArr];
    if (self.ble.blePeripheralArr) [all addObjectsFromArray:self.ble.blePeripheralArr];
    for (id item in all) {
        if (![item isKindOfClass:JL_EntityM.class]) continue;
        JL_EntityM *entity = (JL_EntityM *)item;
        if (![self entity:entity matchesTarget:normalized]) continue;
        [self cacheEntity:entity];
        return entity;
    }
    JL_EntityM *cached = self.devices[normalized];
    if ([self entity:cached matchesTarget:normalized]) return cached;
    if (normalized.length != 32) return nil;
    JL_EntityM *entity = [self.ble makeEntityWithUUID:address];
    return [self entity:entity matchesTarget:normalized] ? entity : nil;
}

- (void)connectMacAddress:(NSString *)mac {
    __weak typeof(self) weakSelf = self;
    NSTimer *attempt = [NSTimer scheduledTimerWithTimeInterval:24.0 repeats:NO block:^(NSTimer *timer) {
        if (weakSelf.connectTimeoutTimer != timer) return;
        JL_EntityM *linked = [weakSelf connectedEntityForMac:mac];
        if (linked) {
            [weakSelf markEntityConnected:linked];
        } else {
            [weakSelf endConnection:YES];
        }
    }];
    self.connectTimeoutTimer = attempt;
    [self connectMac:mac usingAdvertisement:NO attempt:attempt];
}

- (void)connectMac:(NSString *)mac usingAdvertisement:(BOOL)advertisement attempt:(NSTimer *)attempt {
    __weak typeof(self) weakSelf = self;
    JL_EntityM_STATUS_BK callback = ^(JL_EntityM_Status status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (weakSelf.connectTimeoutTimer != attempt ||
                status == JL_EntityM_StatusConnecting || status == JL_EntityM_StatusMasterChanging) return;
            if (status == JL_EntityM_StatusPaired || status == JL_EntityM_StatusConnectRepeat) {
                JL_EntityM *entity = [weakSelf connectedEntityForMac:mac] ?: weakSelf.ble.connectingEntity;
                if (entity) [weakSelf markEntityConnected:entity];
                // Some SDK versions publish the peripheral after this callback.
                return;
            }
            if (!advertisement) {
                [weakSelf connectMac:mac usingAdvertisement:YES attempt:attempt];
            } else {
                [weakSelf endConnection:NO];
            }
        });
    };
    if (advertisement) {
        [self.ble connectEntityWithAdvMac:mac Result:callback];
    } else {
        [self.ble connectEntityForMac:mac Result:callback];
    }
}

- (JL_EntityM *)connectedEntityForMac:(NSString *)mac {
    for (JL_EntityM *entity in self.ble.bleConnectedArr) {
        if ([entity isKindOfClass:JL_EntityM.class] && [self entity:entity matchesTarget:mac]) return entity;
    }
    return nil;
}

- (NSString *)primaryAddressForEntity:(JL_EntityM *)entity {
    NSString *uuid = entity.mUUID ?: entity.mPeripheral.identifier.UUIDString;
    return uuid ?: entity.mBleAddr ?: entity.mEdr;
}

- (void)cacheEntity:(JL_EntityM *)entity {
    NSArray<NSString *> *keys = @[
        entity.mUUID ?: @"",
        entity.mPeripheral.identifier.UUIDString ?: @"",
        entity.mBleAddr ?: @"",
        entity.mEdr ?: @""
    ];
    for (NSString *key in keys) {
        if (key.length == 0) continue;
        self.devices[key] = entity;
        self.devices[[self normalizedKey:key]] = entity;
    }
}

- (NSString *)normalizedKey:(NSString *)key {
    return [[[key lowercaseString] stringByReplacingOccurrencesOfString:@":" withString:@""]
            stringByReplacingOccurrencesOfString:@"-" withString:@""];
}

- (void)emitConnectionForEntity:(JL_EntityM *)entity status:(NSInteger)status {
    NSDictionary *payload = @{
        @"isConnected": @(status == 2),
        @"status": @(status),
        @"name": entity.mItem ?: @"Unknown",
        @"requested": self.requestedAddress ?: @"",
        @"address": entity.mUUID ?: @""
    };
    [self emit:@"onConnectionStateChanged" arguments:payload];
}

- (NSDictionary *)disconnectedPayload {
    return @{@"isConnected": @NO, @"status": @0, @"name": @"", @"address": @""};
}

- (void)emit:(NSString *)method arguments:(id)arguments {
    HMBadgeWrite *upload = [method isEqualToString:@"onConnectionStateChanged"] ? self.albumUpload : nil;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.event) self.event(method,arguments);
        if (upload && self.albumUpload == upload &&
            ([arguments[@"status"] integerValue] != 2 ||
             [upload.address caseInsensitiveCompare:arguments[@"address"] ?: @""] != NSOrderedSame)) {
            [self finishUpload:upload error:@"The selected device is no longer connected"];
        }
    });
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

@end
