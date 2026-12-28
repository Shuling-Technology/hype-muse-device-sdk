package com.hypemuse.device;

import com.antonkarpenko.ffmpegkit.FFmpegKit;
import com.antonkarpenko.ffmpegkit.ReturnCode;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.DataInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;

/** Shared by native, RN and Flutter. All blocking calls belong on a worker. */
public final class BadgeMedia {
    private BadgeMedia() {}
    public static final int MAX_BYTES = 32 * 1024 * 1024;
    // Exclude playlists, arbitrary URL inputs and image sequences.
    private static final String FORMATS = "gif,mov,mp4,m4a,3gp,3g2,mj2,matroska,webm,avi,asf,flv,live_flv,mpeg,mpegts,mpegvideo,m4v,ogg,ivf,hevc,h264,av1,vp9,vc1,h263,rm,dv,mxf,amv,flic,apng,webp_pipe,obu,nut,yuv4mpegpipe,mjpeg,smk,bink,roq,film_cpk,dhav,wtv,gxf,tscc,4xm,swf,anm,iff,mtv,ogv,flc,mjpeg_2000,avs2,avs3,dirac";

    public static boolean isMotion(byte[] b) {
        return b != null && b.length >= 6 && b.length <= MAX_BYTES &&
            !(b[0] == (byte)0xff && b[1] == (byte)0xd8) &&
            !(b[0] == (byte)0x89 && b[1]=='P' && b[2]=='N' && b[3]=='G');
    }

    // Check the specific single-stream AVI layout produced by the bundled muxer.
    static boolean validClip(byte[] header, long size) {
        if (size <= 144 || size > MAX_BYTES || header.length < 144) return false;
        ByteBuffer b = ByteBuffer.wrap(header).order(ByteOrder.LITTLE_ENDIAN);
        return b.getInt(0)==0x46464952 && b.getInt(4)==size-8 && b.getInt(8)==0x20495641 &&
            b.getInt(24)==0x68697661 && b.getInt(48)>0 && b.getInt(56)==1 &&
            b.getInt(64)==360 && b.getInt(68)==360 && b.getInt(108)==0x73646976 &&
            b.getInt(112)==0x47504a4d && b.getInt(128)==1 && b.getInt(132)==15 &&
            b.getInt(140)==b.getInt(48);
    }

    private static void render(File cache, byte[] media, File output, boolean poster) throws IOException {
        if (!isMotion(media)) throw new IOException("Invalid local media");
        File input = File.createTempFile("hm-source-", ".bin", cache);
        try {
            try (FileOutputStream stream = new FileOutputStream(input)) { stream.write(media); }
            ArrayList<String> args = new ArrayList<>(Arrays.asList(
                "-nostdin", "-v", "error", "-xerror", "-protocol_whitelist", "file",
                "-format_whitelist", FORMATS, "-threads", "2", "-i", input.getAbsolutePath(),
                "-map", "0:V:0", "-map_metadata", "-1", "-an", "-vf",
                poster ? "scale=360:360" : "scale=360:360,fps=15",
                "-c:v", "mjpeg", "-threads", "2", "-pix_fmt", "yuvj420p", "-q:v", "5"));
            if (poster) Collections.addAll(args, "-frames:v","1","-f","image2","-update","1");
            else Collections.addAll(args, "-fs","33554433","-f","avi");
            Collections.addAll(args, "-y", output.getAbsolutePath());
            if (!ReturnCode.isSuccess(FFmpegKit.executeWithArguments(args.toArray(new String[0])).getReturnCode()))
                throw new IOException("Unsupported media");
        } finally { input.delete(); }
    }

    public static byte[] poster(File cache, byte[] media) throws IOException {
        File jpeg = File.createTempFile("hm-frame-", ".jpg", cache);
        try {
            render(cache, media, jpeg, true);
            if (jpeg.length() < 4 || jpeg.length() > 1024 * 1024) throw new IOException("Empty preview");
            byte[] data = new byte[(int)jpeg.length()];
            try (DataInputStream stream = new DataInputStream(new FileInputStream(jpeg))) {
                stream.readFully(data);
            }
            return data;
        } finally { jpeg.delete(); }
    }

    static void encodeClip(File cache, byte[] media, File output) throws IOException {
        render(cache, media, output, false);
        byte[] header = new byte[144];
        try (DataInputStream stream = new DataInputStream(new FileInputStream(output))) {
            stream.readFully(header);
        }
        if (!validClip(header, output.length())) throw new IOException("Invalid or oversized AVI");
    }
}
