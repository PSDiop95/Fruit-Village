package com.fruitvillage.share;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.media.Image;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaFormat;
import android.media.MediaMuxer;

import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.EOFException;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;

/**
 * Suite d'images JPEG -> MP4 (H.264, sans son).
 * Fichier d'entrée (ClipCore.pack), pour chaque image : son instant en ms et sa
 * taille (entiers 32 bits gros-boutistes), puis ses octets. Les images sont données au codec en YUV avec leur date
 * exacte : aucune image perdue, quel que soit le rythme de l'encodeur.
 */
final class ClipEncoder {
    private static final String MIME = MediaFormat.MIMETYPE_VIDEO_AVC;
    private static final long WAIT_US = 10_000;
    /** Sans progrès pendant ce temps, l'encodage est abandonné. */
    private static final long STALL_NS = 8_000_000_000L;
    private static final int MAX_JPEG = 4 * 1024 * 1024;

    private ClipEncoder() {
    }

    static void encode(File frames, File out, int w, int h, int fps, int bitrate) throws IOException {
        MediaFormat format = MediaFormat.createVideoFormat(MIME, w, h);
        format.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible);
        format.setInteger(MediaFormat.KEY_BIT_RATE, bitrate);
        format.setInteger(MediaFormat.KEY_FRAME_RATE, fps);
        format.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1);
        format.setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT601_NTSC);
        format.setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED);
        format.setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO);

        MediaCodec codec = MediaCodec.createEncoderByType(MIME);
        MediaMuxer muxer = null;
        boolean codecStarted = false;
        boolean muxing = false;
        try (DataInputStream in = new DataInputStream(new BufferedInputStream(new FileInputStream(frames)))) {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE);
            codec.start();
            codecStarted = true;
            muxer = new MediaMuxer(out.getPath(), MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);
            MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
            int[] pixels = new int[w * h];
            int track = -1;
            int index = 0;
            boolean inputDone = false;
            long pts = -1;
            long lastProgress = System.nanoTime();
            while (true) {
                if (!inputDone) {
                    int slot = codec.dequeueInputBuffer(WAIT_US);
                    if (slot >= 0) {
                        long ms = readFrame(in, pixels, w, h);
                        if (ms >= 0) {
                            // Toujours croissant : exigé par le format MP4.
                            pts = Math.max(ms * 1000L, pts + 1000L);
                            Image image = codec.getInputImage(slot);
                            if (image == null) {
                                throw new IOException("codec sans image d'entrée");
                            }
                            fill(image, pixels, w, h);
                            codec.queueInputBuffer(slot, 0, w * h * 3 / 2, pts, 0);
                            index++;
                        } else {
                            codec.queueInputBuffer(slot, 0, 0, pts + 1000L, MediaCodec.BUFFER_FLAG_END_OF_STREAM);
                            inputDone = true;
                        }
                        lastProgress = System.nanoTime();
                    }
                }
                int got = codec.dequeueOutputBuffer(info, WAIT_US);
                if (got == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    track = muxer.addTrack(codec.getOutputFormat());
                    muxer.start();
                    muxing = true;
                } else if (got >= 0) {
                    ByteBuffer data = codec.getOutputBuffer(got);
                    boolean header = (info.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0;
                    if (data != null && info.size > 0 && !header && muxing) {
                        data.position(info.offset);
                        data.limit(info.offset + info.size);
                        muxer.writeSampleData(track, data, info);
                    }
                    codec.releaseOutputBuffer(got, false);
                    lastProgress = System.nanoTime();
                    if ((info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        break;
                    }
                }
                if (System.nanoTime() - lastProgress > STALL_NS) {
                    throw new IOException("encodeur bloqué");
                }
            }
            if (index == 0) {
                throw new IOException("aucune image");
            }
            if (muxing) {
                muxing = false;
                muxer.stop();  // écrit l'index : une erreur ici rend le fichier illisible
            }
        } finally {
            if (codecStarted) {
                try {
                    codec.stop();
                } catch (IllegalStateException ignored) {
                    // déjà arrêté par une erreur
                }
            }
            codec.release();
            if (muxer != null) {
                muxer.release();
            }
        }
    }

    /** Instant de l'image en ms, -1 à la fin du fichier. */
    private static long readFrame(DataInputStream in, int[] pixels, int w, int h) throws IOException {
        int ms;
        try {
            ms = in.readInt();
        } catch (EOFException end) {
            return -1;
        }
        int n = in.readInt();
        if (ms < 0 || n <= 0 || n > MAX_JPEG) {
            throw new IOException("en-tête d'image invalide");
        }
        byte[] jpeg = new byte[n];
        in.readFully(jpeg);
        Bitmap bmp = BitmapFactory.decodeByteArray(jpeg, 0, n);
        if (bmp == null || bmp.getWidth() != w || bmp.getHeight() != h) {
            throw new IOException("image illisible");
        }
        bmp.getPixels(pixels, 0, w, 0, 0, w, h);
        bmp.recycle();
        return ms;
    }

    /** ARGB -> YUV 4:2:0 (BT.601, plage limitée), selon les pas de chaque plan. */
    private static void fill(Image image, int[] px, int w, int h) {
        Image.Plane[] p = image.getPlanes();
        ByteBuffer yb = p[0].getBuffer();
        ByteBuffer ub = p[1].getBuffer();
        ByteBuffer vb = p[2].getBuffer();
        int yr = p[0].getRowStride();
        int ys = p[0].getPixelStride();
        int ur = p[1].getRowStride();
        int us = p[1].getPixelStride();
        int vr = p[2].getRowStride();
        int vs = p[2].getPixelStride();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int c = px[y * w + x];
                int r = (c >> 16) & 255;
                int g = (c >> 8) & 255;
                int b = c & 255;
                yb.put(y * yr + x * ys, (byte) (((66 * r + 129 * g + 25 * b + 128) >> 8) + 16));
            }
        }
        for (int y = 0; y + 1 < h; y += 2) {
            for (int x = 0; x + 1 < w; x += 2) {
                int a = px[y * w + x];
                int d = px[y * w + x + 1];
                int e = px[(y + 1) * w + x];
                int f = px[(y + 1) * w + x + 1];
                int r = (((a >> 16) & 255) + ((d >> 16) & 255) + ((e >> 16) & 255) + ((f >> 16) & 255)) >> 2;
                int g = (((a >> 8) & 255) + ((d >> 8) & 255) + ((e >> 8) & 255) + ((f >> 8) & 255)) >> 2;
                int b = ((a & 255) + (d & 255) + (e & 255) + (f & 255)) >> 2;
                ub.put(y / 2 * ur + x / 2 * us, (byte) (((-38 * r - 74 * g + 112 * b + 128) >> 8) + 128));
                vb.put(y / 2 * vr + x / 2 * vs, (byte) (((112 * r - 94 * g - 18 * b + 128) >> 8) + 128));
            }
        }
    }
}
