package org.realgamers.unreal;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.util.Log;
import android.view.View;
import android.widget.*;
import java.io.File;

/**
 * The launcher. Normally it starts the game at once. The setup screen (the folder holding the player's Unreal Gold, "All files
 * access", the data check, the download of OldUnreal's 227k patch, Play) comes up instead, like the stock games' first-run and
 * post-crash screens, when:
 *   - this is the first start (setup never completed with Play),
 *   - the engine is not set up: the app carries none of OldUnreal's files and downloads the patch once (EngineSetup), also after an
 *     update from a version that carried the engine,
 *   - the last session crashed, or the app recorded a device problem (LaunchState),
 *   - the app cannot read the data folder (missing folder, "All files access" not granted),
 *   - files are missing from the data folder and the player has not started the game with this data state before,
 *   - or it was asked for: the "Setup" shortcut (long-press on the icon), or adb extras: --ez setup true, --es data <path>, --ez check true, --ez start true,
 *     --ez download true (downloads the patch without the question: the extra is the yes).
 * Play starts the renderer saved last (GPU at first); the setup screen also offers the software renderer (SoftDrv) and the GPU renderer
 * explicitly (adb: --es renderer soft|gpu), and the dedicated server's console ("Dedicated server...": ServerSettingsActivity, profiles;
 * it starts EngineActivity in server mode. adb: am start -n org.realgamers.unreal/.EngineActivity --es mode server [--es profile <name>]).
 */
public class MainActivity extends Activity {
    static final String TAG = "UEDATA";
    EditText path; TextView status;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        LaunchState.installCrashHandler(this);
        Intent in = getIntent();
        final boolean asked = in.getBooleanExtra("setup", false) || "true".equals(in.getStringExtra("setup")) || in.hasExtra("data") || in.hasExtra("check") || in.hasExtra("start") || in.hasExtra("download");
        if (asked) { showSetup(null, null); return; }
        new Thread(() -> {                                                        // the data check reads ~2000 file sizes: off the UI thread
            final String[] why = reasonForSetup();
            runOnUiThread(() -> { if (isFinishing() || isDestroyed()) return; if (why == null) play(false, null); else showSetup(why[0], why[1]); });
        }, "ue-launch-check").start();
    }

    /** Null when the game can start at once, else {reason, details} for the setup screen. */
    String[] reasonForSetup() {
        String problem = LaunchState.pendingProblem(this);
        if (problem != null) { int nl = problem.indexOf("\n\n"); return new String[] { nl < 0 ? problem.trim() : problem.substring(0, nl), nl < 0 ? "" : problem.substring(nl + 2) }; }
        if (!LaunchState.setupDone(this)) return new String[] { "Welcome! Set the folder that holds your copy of Unreal Gold, then press Play. The first Play downloads " + EngineSetup.WHAT + " (about " + EngineSetup.megabytes(this) + " MB, once).", null };
        if (!EngineSetup.installed(this)) return new String[] { "The engine is not set up yet: this version downloads " + EngineSetup.WHAT + " (about " + EngineSetup.megabytes(this) + " MB, once). Press Play.", null };
        File root = GameLayout.dataRoot(this);
        DataCheck r = DataCheck.run(this, root);
        if (!r.dataRootExists) return new String[] { "The game data folder " + root + " was not found.", null };
        if (!r.accessOk) return new String[] { "The app no longer has \"All files access\", which it needs to read " + root + ".", null };
        if (!r.missing.isEmpty() && !dataState(root, r).equals(LaunchState.acceptedData(this))) return new String[] { "Some game files are missing from " + root + ".", null };
        Log.i(TAG, "starting the game: " + r.summary());
        return null;
    }

    /** What the player accepted by pressing Play: the folder and which files were missing then. */
    static String dataState(File root, DataCheck r) { return root.getAbsolutePath() + "|" + r.missing.size() + "|" + r.missing.hashCode(); }

    /** Starts the game (renderer gpu | soft, or null: the one saved last, which the game's menu can change) and leaves the launcher:
     *  quitting the game closes the app. */
    void play(boolean fromSetup, String renderer) {
        if (!EngineSetup.installed(this)) {                                      // the engine first; then this Play again
            if (status == null) { showSetup("The engine is not set up yet.", null); return; }
            final String r = renderer; askEngine(() -> play(true, r)); return;
        }
        if (fromSetup) {
            File root = new File(path.getText().toString().trim()); GameLayout.setDataRoot(this, root.getPath());
            DataCheck r = DataCheck.run(this, root); LaunchState.accepted(this, dataState(root, r));
        }
        Intent i = new Intent(this, GameActivity.class);
        if (resetPending) { i.putExtra("reset_ini", true); resetPending = false; }
        if (getIntent().getStringExtra("map") != null) i.putExtra("map", getIntent().getStringExtra("map"));
        if (renderer == null) renderer = getIntent().getStringExtra("renderer");
        if (renderer != null) i.putExtra("renderer", renderer);
        startActivity(i); overridePendingTransition(0, 0); finish();
    }

    void showSetup(String reason, String details) {
        LinearLayout root = new LinearLayout(this); root.setOrientation(LinearLayout.VERTICAL); root.setPadding(24, 24, 24, 24);
        TextView title = new TextView(this); title.setText(getString(R.string.app_name)); title.setTextSize(22); root.addView(title);
        if (reason != null) {
            TextView r = new TextView(this); r.setText(reason); r.setTextSize(16); r.setTextColor(0xFFFFD83A); r.setPadding(0, 12, 0, 12); root.addView(r);
        }
        TextView help = new TextView(this); help.setText("Copy your own Unreal Gold's Maps, Music, Sounds and Textures folders (CD, GOG or Steam) to the device and set their location. The folder is only read. The engine is " + EngineSetup.WHAT + ": only OldUnreal distributes it, so the app downloads it from OldUnreal's GitHub page once (about " + EngineSetup.megabytes(this) + " MB) and checks it."); root.addView(help);
        path = new EditText(this); path.setSingleLine(true); path.setText(GameLayout.dataRoot(this).getPath()); root.addView(path);
        root.addView(button("Choose folder...", v -> browse())); // the folders of the device's storage
        root.addView(button("Grant \"All files access\"", v -> grantAccess()));
        root.addView(button("Save location and check data", v -> check()));
        engineButton = button("", v -> { if (EngineSetup.running) EngineSetup.cancel = true; else askEngine(null); }); root.addView(engineButton);
        engineBar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal); engineBar.setMax(100); root.addView(engineBar);
        engineText = new TextView(this); root.addView(engineText);
        root.addView(button("Reset settings to defaults", v -> resetDefaults()));
        menuButton = button("", v -> toggleMenuStyle()); updateMenuButton(); root.addView(menuButton);   // Mod > Menu Style, without starting the game
        Button playButton = button("Play", v -> play(true, null)); root.addView(playButton);
        root.addView(button("Play (software renderer)", v -> play(true, "soft")));
        root.addView(button("Play (GPU renderer)", v -> play(true, "gpu")));
        // a dedicated server on this device: its console (profiles, maps, mutators, mods, settings), then its own screen with the log
        root.addView(button("Dedicated server...", v -> startServer()));
        status = new TextView(this); status.setTextSize(12); status.setTypeface(android.graphics.Typeface.MONOSPACE); status.setTextIsSelectable(true); root.addView(status);
        ScrollView sv = new ScrollView(this); sv.addView(root); setContentView(sv);   // one scrolling page: the details stay reachable on small screens
        if (details != null && !details.trim().isEmpty()) status.setText(details.trim() + "\n\n");
        playButton.requestFocus();                                                // a remote or a pad starts on Play (touch: no effect)
        Intent in = getIntent();                                                  // headless driving over adb: --es data <path> --ez check true --ez start true
        if (in.getStringExtra("data") != null) { path.setText(in.getStringExtra("data")); GameLayout.setDataRoot(this, in.getStringExtra("data")); }
        updateEngine();
        if (EngineSetup.running) watchEngine();                                   // (the screen was rebuilt while the download runs)
        if (in.getBooleanExtra("download", false) && !EngineSetup.installed(this)) { afterEngine = in.getBooleanExtra("start", false) ? () -> play(true, null) : null; EngineSetup.start(this); watchEngine(); check(); }
        else if (in.getBooleanExtra("start", false)) play(true, null);
        else check();                                                             // show the data folder's state right away
    }

    // ---- the engine: OldUnreal's patch, downloaded and unpacked on the device (EngineSetup) ----

    Button engineButton; ProgressBar engineBar; TextView engineText;
    Runnable afterEngine;                                                         // what to do once it is set up (the Play that asked)
    final android.os.Handler ui = new android.os.Handler(android.os.Looper.getMainLooper());

    /** Says what is downloaded, from where and under whose terms; Download starts it. then: run when it is set up (or null). */
    void askEngine(Runnable then) {
        if (EngineSetup.running) { afterEngine = then; return; }
        if (EngineSetup.installed(this)) { if (then != null) then.run(); return; }
        TextView t = new TextView(this); t.setPadding(48, 24, 48, 0); t.setAutoLinkMask(android.text.util.Linkify.WEB_URLS);
        t.setText("The game runs on " + EngineSetup.WHAT + ". Only OldUnreal distributes it, so the app has none of it and sets it up now:\n\n"
            + "  - downloads it from github.com/OldUnreal (about " + EngineSetup.megabytes(this) + " MB; checked against its published checksum)\n"
            + "  - unpacks the engine for this device and 227's newer game files into the app's storage (about 250 MB)\n"
            + "  - deletes the download\n\nYour game folder is only read. The patch is OldUnreal's, under OldUnreal's license:\n" + EngineSetup.LICENSE_URL);
        android.app.AlertDialog dlg = new android.app.AlertDialog.Builder(this).setTitle("Download " + EngineSetup.WHAT + "?").setView(t)
            .setPositiveButton("Accept and download", (d, w) -> { afterEngine = then; EngineSetup.start(this); watchEngine(); })
            .setNegativeButton("Cancel", null).show();
        // a remote or a pad (Android TV): the focus would start on the text's links, three presses away from the buttons
        dlg.getButton(android.app.AlertDialog.BUTTON_POSITIVE).requestFocus();
    }

    void updateEngine() {
        if (engineButton == null) return;
        boolean run = EngineSetup.running, have = !run && EngineSetup.installed(this);
        engineButton.setText(run ? "Cancel the download" : have ? "Engine: " + EngineSetup.WHAT + " is set up" : "Download " + EngineSetup.WHAT + " (about " + EngineSetup.megabytes(this) + " MB)");
        engineButton.setEnabled(run || !have);
        engineBar.setVisibility(run ? View.VISIBLE : View.GONE); engineBar.setProgress(EngineSetup.percent);
        String e = EngineSetup.error;
        engineText.setText(run ? EngineSetup.step + (EngineSetup.detail.isEmpty() ? "" : " (" + EngineSetup.detail + ")") : e != null && !have ? e : "");
        engineText.setVisibility(engineText.getText().length() > 0 ? View.VISIBLE : View.GONE);
    }

    /** Follows a running setup on the screen (kept on meanwhile); when it is done, the Play that asked for it goes on. */
    void watchEngine() {
        getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        ui.removeCallbacksAndMessages(null);
        ui.post(new Runnable() { @Override public void run() {
            if (isFinishing() || isDestroyed()) return;
            updateEngine();
            if (EngineSetup.running) { ui.postDelayed(this, 250); return; }
            getWindow().clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            Runnable then = afterEngine; afterEngine = null;
            if (EngineSetup.installed(MainActivity.this)) { say("engine: " + EngineSetup.WHAT + " is set up."); check(); if (then != null) then.run(); }
            else say("engine: " + EngineSetup.error);
        } });
    }

    @Override protected void onDestroy() { ui.removeCallbacksAndMessages(null); super.onDestroy(); }

    /** The next Play starts with the game's settings (video, audio, controls, the gamepad, the menus) as a fresh install has them:
     *  227's DefaultLinux.ini and DefUser.ini again, with the app's own settings on top (EngineActivity, reset_ini). Saved games,
     *  the server profiles and the game data are kept. */
    boolean resetPending;
    void resetDefaults() {
        new android.app.AlertDialog.Builder(this).setTitle("Reset settings to defaults")
            .setMessage("All game settings go back to their defaults at the next Play: video, audio, controls, gamepad and menus. Saved games and the game data are not touched.")
            .setPositiveButton("Reset", (d, w) -> { resetPending = true; say("Settings will be reset to their defaults at the next Play."); })
            .setNegativeButton("Cancel", null).show();
    }

    /** Mod > Menu Style from the setup screen: the button switches between the UT-style menus and Unreal's classic ones (UGoldMenus,
     *  bClassicMenus in the player's ini) and does not start the game: a Play button below does, with the style shown. The choice is also
     *  kept as a pending one that EngineActivity writes into the ini when it starts, so it holds for an ini that does not exist yet
     *  and for one that "Reset settings to defaults" replaces. */
    static final String MENU_SECTION = "UGoldMenus.UGoldMenus", MENU_KEY = "bClassicMenus", MENU_PENDING = "menu_style_pending";
    Button menuButton;

    boolean classicMenus() {
        String pending = LaunchState.prefs(this).getString(MENU_PENDING, null);
        if (pending != null) return pending.equals("classic");
        try { return "True".equalsIgnoreCase(IniFile.load(EngineActivity.userIni(this)).get(MENU_SECTION, MENU_KEY)); } catch (java.io.IOException e) { return false; }
    }

    void updateMenuButton() {
        menuButton.setText(classicMenus() ? "Menus: classic (tap for UT-style)" : "Menus: UT-style (tap for classic)");
    }

    void toggleMenuStyle() {
        boolean classic = !classicMenus();
        LaunchState.prefs(this).edit().putString(MENU_PENDING, classic ? "classic" : "ut").apply();
        File u = EngineActivity.userIni(this);
        if (u.exists()) try { IniFile ini = IniFile.load(u); ini.set(MENU_SECTION, MENU_KEY, classic ? "True" : "False"); ini.save(u); }
        catch (java.io.IOException e) { say("The menu style could not be saved now (" + e.getMessage() + "); it is set at the next Play."); }
        updateMenuButton();
        say("Menu style: " + (classic ? "classic" : "UT-style") + ". Press a Play button to start the game with it.");
    }

    /** Opens the dedicated server's console (ServerSettingsActivity); the launcher stays below it. */
    void startServer() {
        if (!EngineSetup.installed(this)) { askEngine(this::startServer); return; }
        String p = path.getText().toString().trim(); GameLayout.setDataRoot(this, p);
        startActivity(new Intent(this, ServerSettingsActivity.class));
    }

    // ---- the data folder: a folder browser (FolderBrowser) over the device's storage ----

    boolean browseWhenBack;
    boolean hasAccess() {
        return Build.VERSION.SDK_INT >= 30 ? android.os.Environment.isExternalStorageManager()
            : checkSelfPermission(android.Manifest.permission.READ_EXTERNAL_STORAGE) == android.content.pm.PackageManager.PERMISSION_GRANTED;
    }
    static boolean hasDir(File f, String name) { File[] l = f.listFiles(); if (l != null) for (File x : l) if (x.isDirectory() && x.getName().equalsIgnoreCase(name)) return true; return false; }

    void browse() {
        if (!hasAccess()) { browseWhenBack = true; say("Browsing needs \"All files access\": grant it, then the folders come up."); grantAccess(); return; }
        new FolderBrowser(this, "holding Maps, Music, Sounds and Textures (your Unreal Gold).", f -> hasDir(f, "Maps") && hasDir(f, "Sounds"), folder -> {
            File up = folder.getParentFile();                                 // a Maps or System folder chosen: use the folder holding it
            if ((folder.getName().equalsIgnoreCase("System") || folder.getName().equalsIgnoreCase("Maps")) && up != null && !hasDir(folder, "Maps")) folder = up;
            path.setText(folder.getAbsolutePath());
            check();                                                          // saves the location and shows what is in it
        }).show(new File(path.getText().toString().trim()));
    }

    Button button(String t, View.OnClickListener l) { Button b = new Button(this); b.setText(t); b.setOnClickListener(l); showFocus(b); return b; }

    /** Shows where the focus is when the app is used with a remote or a pad: Android TV's theme draws a focused button like the
     *  others. The focused one gets the setup screen's yellow and dark text. Touch leaves no focus on a button, so nothing changes there. */
    static void showFocus(final Button b) {
        final android.content.res.ColorStateList text = b.getTextColors();
        b.setOnFocusChangeListener((v, has) -> {
            android.graphics.drawable.Drawable bg = b.getBackground(); if (bg == null) return;
            bg = bg.mutate();                                                     // (a colour filter: taking a tint away again left the button white)
            if (has) bg.setColorFilter(0xFFFFD83A, android.graphics.PorterDuff.Mode.SRC_ATOP); else bg.clearColorFilter();
            b.setTextColor(has ? android.content.res.ColorStateList.valueOf(0xFF000000) : text);
        });
    }
    void say(String s) { Log.i(TAG, s); runOnUiThread(() -> status.append(s + "\n")); }

    @Override protected void onResume() { super.onResume(); if (status != null && accessAsked) { accessAsked = false; check(); if (browseWhenBack && hasAccess()) { browseWhenBack = false; browse(); } } }   // back from the permission screen
    boolean accessAsked;

    void grantAccess() {
        accessAsked = true;
        if (Build.VERSION.SDK_INT >= 30) {
            Intent i = new Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, Uri.parse("package:" + getPackageName()));
            try { startActivity(i); } catch (Exception e) { startActivity(new Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION)); }
        } else requestPermissions(new String[]{android.Manifest.permission.READ_EXTERNAL_STORAGE, android.Manifest.permission.WRITE_EXTERNAL_STORAGE}, 1);
    }

    void check() {
        String p = path.getText().toString().trim(); GameLayout.setDataRoot(this, p);
        say("data folder: " + p);
        new Thread(() -> {
            File root = new File(p); DataCheck r = DataCheck.run(this, root);
            say(r.summary());
            for (int i = 0; i < Math.min(15, r.missing.size()); i++) say("  missing: " + r.missing.get(i));
            for (int i = 0; i < Math.min(5, r.sizeDiffers.size()); i++) say("  size differs: " + r.sizeDiffers.get(i));
            say(r.required() ? (r.wrongSize > 0 ? "READY, but some files differ from the Unreal Gold this was made with (another edition?)." : "READY: all expected game files are present.") : "NOT READY.");
            say(EngineSetup.installed(this) ? "engine: " + EngineSetup.WHAT + " is set up." : EngineSetup.running ? "engine: being set up." : "engine: not set up yet; Play downloads " + EngineSetup.WHAT + ".");
        }).start();
    }
}
