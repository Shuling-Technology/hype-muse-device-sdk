#import "HMBTransport.h"
#import <ffmpegkit/FFmpegKit.h>

// Only self-contained local media. Reject playlists, image sequences and URL inputs.
static NSString *const demuxers = @"gif,mov,mp4,m4a,3gp,3g2,mj2,matroska,webm,avi,asf,flv,live_flv,mpeg,mpegts,mpegvideo,m4v,ogg,ivf,hevc,h264,av1,vp9,vc1,h263,rm,dv,mxf,amv,flic,apng,webp_pipe,obu,nut,yuv4mpegpipe,mjpeg,smk,bink,roq,film_cpk,dhav,wtv,gxf,tscc,4xm,swf,anm,iff,mtv,ogv,flc,mjpeg_2000,avs2,avs3,dirac";
static const NSUInteger maxBytes = 32 * 1024 * 1024;

static uint32_t word(const uint8_t *p) {
    uint32_t value;
    memcpy(&value, p, 4);
    return CFSwapInt32LittleToHost(value);
}

@implementation HMBMedia
+ (BOOL)isMotion:(NSData *)source {
    const uint8_t *p = source.bytes;
    return source.length >= 6 && source.length <= maxBytes &&
        !(p[0] == 0xff && p[1] == 0xd8) && memcmp(p, "\x89PNG", 4);
}

// Validate the fixed layout produced by our single-stream FFmpeg AVI muxer.
// Never accept a user-supplied AVI directly, even if its header looks valid.
+ (BOOL)validClip:(NSData *)clip {
    const uint8_t *p = clip.bytes;
    return clip.length > 144 && clip.length <= maxBytes &&
        !memcmp(p, "RIFF", 4) && word(p+4) == clip.length-8 && !memcmp(p+8, "AVI ", 4) &&
        !memcmp(p+24, "avih", 4) && word(p+48) > 0 && word(p+56) == 1 &&
        word(p+64) == 360 && word(p+68) == 360 && !memcmp(p+108, "vidsMJPG", 8) &&
        word(p+128) == 1 && word(p+132) == 15 && word(p+140) == word(p+48);
}

+ (NSData *)render:(NSData *)source poster:(BOOL)poster {
    if (![self isMotion:source]) return nil;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    if (![fm createDirectoryAtPath:dir withIntermediateDirectories:NO attributes:nil error:NULL]) return nil;
    @try {
        NSString *input = [dir stringByAppendingPathComponent:@"source"];
        NSString *output = [dir stringByAppendingPathComponent:poster ? @"poster.jpg" : @"clip.avi"];
        if (![source writeToFile:input options:NSDataWritingWithoutOverwriting error:NULL]) return nil;
        NSMutableArray *args = [@[@"-nostdin", @"-v", @"error", @"-xerror", @"-protocol_whitelist", @"file",
            @"-format_whitelist", demuxers, @"-threads", @"2", @"-i", input, @"-map", @"0:V:0",
            @"-map_metadata", @"-1", @"-an", @"-vf", poster ? @"scale=360:360" : @"scale=360:360,fps=15",
            @"-c:v", @"mjpeg", @"-threads", @"2", @"-pix_fmt", @"yuvj420p", @"-q:v", @"5"] mutableCopy];
        if (poster) [args addObjectsFromArray:@[@"-frames:v", @"1", @"-f", @"image2", @"-update", @"1"]];
        else [args addObjectsFromArray:@[@"-fs", @"33554433", @"-f", @"avi"]];
        [args addObject:output];
        FFmpegSession *session = [FFmpegKit executeWithArguments:args];
        if (![ReturnCode isSuccess:session.getReturnCode]) return nil;
        NSData *result = [NSData dataWithContentsOfFile:output options:NSDataReadingMappedIfSafe error:NULL];
        if (poster) return result.length && result.length <= 1024 * 1024 ? result : nil;
        return [self validClip:result] ? result : nil;
    } @finally {
        [fm removeItemAtPath:dir error:NULL];
    }
}
@end
