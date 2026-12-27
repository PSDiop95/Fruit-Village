package com.fruitvillage.share;

import android.app.Activity;
import android.content.ClipData;
import android.content.Intent;
import android.net.Uri;
import android.util.Log;

import androidx.core.content.FileProvider;

import java.io.File;
import java.util.Collections;
import java.util.Set;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

/**
 * Partage natif de Fruit Village : feuille de partage d'Android (WhatsApp,
 * SMS…) et encodage du clip en MP4. Aucune permission, aucun réseau.
 * Compilation : tools/build_share_plugin.sh.
 */
public class FruitShare extends GodotPlugin {
    private static final String TAG = "FruitShare";
    private static final SignalInfo CLIP_FINISHED =
            new SignalInfo("clip_finished", String.class, Boolean.class);

    public FruitShare(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "FruitShare";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(CLIP_FINISHED);
    }

    /** Ouvre la feuille de partage. Faux si le fichier ne peut pas être prêté. */
    @UsedByGodot
    public boolean share_file(String path, String mime, String text, String title) {
        final Activity activity = getActivity();
        File file = new File(path);
        if (activity == null || !file.isFile()) {
            return false;
        }
        try {
            Uri uri = FileProvider.getUriForFile(activity, activity.getPackageName() + ".fileprovider", file);
            Intent send = new Intent(Intent.ACTION_SEND);
            send.setType(mime);
            send.putExtra(Intent.EXTRA_STREAM, uri);
            send.putExtra(Intent.EXTRA_TEXT, text);
            // ClipData : aperçu dans la feuille et droit de lecture transmis à l'app choisie.
            send.setClipData(ClipData.newRawUri(title, uri));
            send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            final Intent chooser = Intent.createChooser(send, title);
            chooser.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            runOnUiThread(() -> {
                try {
                    activity.startActivity(chooser);
                } catch (RuntimeException e) {
                    Log.w(TAG, "share", e);
                }
            });
            return true;
        } catch (RuntimeException e) {
            Log.w(TAG, "share_file", e);
            return false;
        }
    }

    /**
     * Encode les images JPEG de `framesPath` (voir ClipEncoder) en MP4, dans un
     * fil séparé. Fin annoncée par clip_finished(chemin, réussi).
     */
    @UsedByGodot
    public void encode_clip(String framesPath, String outPath, int width, int height, int fps, int bitrate) {
        Thread t = new Thread(() -> {
            boolean ok = false;
            File out = new File(outPath);
            try {
                ClipEncoder.encode(new File(framesPath), out, width, height, fps, bitrate);
                ok = out.length() > 0;
            } catch (Exception | OutOfMemoryError e) {
                Log.w(TAG, "encode_clip", e);
            }
            if (!ok) {
                out.delete();
            }
            emitSignal(CLIP_FINISHED, outPath, ok);
        }, "FruitClip");
        t.setPriority(Thread.MIN_PRIORITY);
        t.start();
    }
}
