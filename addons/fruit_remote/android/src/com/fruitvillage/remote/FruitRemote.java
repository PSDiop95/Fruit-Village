package com.fruitvillage.remote;

import android.util.Log;

import com.google.firebase.remoteconfig.FirebaseRemoteConfig;
import com.google.firebase.remoteconfig.FirebaseRemoteConfigSettings;
import com.google.firebase.remoteconfig.FirebaseRemoteConfigValue;

import java.util.Collections;
import java.util.Map;
import java.util.Set;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONObject;

/**
 * Réglages à distance de Fruit Village. Ne fait rien de lui-même : le jeu
 * appelle fetch() après le consentement (autoload RemoteConfig).
 * Compilation : tools/build_remote_plugin.sh.
 */
public class FruitRemote extends GodotPlugin {
    private static final String TAG = "FruitRemote";
    private static final long TIMEOUT_SECONDS = 20;
    private static final SignalInfo FETCHED =
            new SignalInfo("remote_fetched", Boolean.class, String.class);

    public FruitRemote(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "FruitRemote";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(FETCHED);
    }

    /** Demande les valeurs de la console ; réponse par le signal remote_fetched. */
    @UsedByGodot
    public void fetch(int minIntervalSeconds) {
        try {
            final FirebaseRemoteConfig remote = FirebaseRemoteConfig.getInstance();
            FirebaseRemoteConfigSettings settings = new FirebaseRemoteConfigSettings.Builder()
                    .setMinimumFetchIntervalInSeconds(Math.max(minIntervalSeconds, 0))
                    .setFetchTimeoutInSeconds(TIMEOUT_SECONDS)
                    .build();
            remote.setConfigSettingsAsync(settings)
                    .continueWithTask(done -> remote.fetchAndActivate())
                    .addOnCompleteListener(task -> {
                        boolean ok = task.isSuccessful();
                        if (!ok) {
                            Log.w(TAG, "Demande sans réponse", task.getException());
                        }
                        emitSignal(FETCHED.getName(), ok, ok ? values(remote) : "{}");
                    });
        } catch (RuntimeException e) {
            // Firebase absent ou mal configuré : le jeu garde ses valeurs.
            Log.w(TAG, "Remote Config indisponible", e);
            emitSignal(FETCHED.getName(), false, "{}");
        }
    }

    /** Efface les valeurs gardées par Firebase sur cet appareil. */
    @UsedByGodot
    public void clear() {
        try {
            FirebaseRemoteConfig.getInstance().reset();
        } catch (RuntimeException e) {
            Log.w(TAG, "Effacement impossible", e);
        }
    }

    /** Valeurs définies par la console, en JSON clé -> texte. */
    private static String values(FirebaseRemoteConfig remote) {
        JSONObject out = new JSONObject();
        for (Map.Entry<String, FirebaseRemoteConfigValue> e : remote.getAll().entrySet()) {
            if (e.getValue().getSource() == FirebaseRemoteConfig.VALUE_SOURCE_REMOTE) {
                try {
                    out.put(e.getKey(), e.getValue().asString());
                } catch (org.json.JSONException ignored) {
                    // Une clé illisible n'empêche pas les autres.
                }
            }
        }
        return out.toString();
    }
}
