package com.put.tile;

import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;
import java.io.File;

public class PutTileService extends TileService {
    private boolean isRunning() {
        return new File("/dev/put_singbox.pid").exists();
    }

    private void syncTile() {
        Tile t = getQsTile();
        if (t == null) return;
        boolean on = isRunning();
        t.setState(on ? Tile.STATE_ACTIVE : Tile.STATE_INACTIVE);
        t.setLabel("П.У.Т.Ь.");
        t.setSubtitle(on ? "Вкл" : "Выкл");
        t.updateTile();
    }

    @Override
    public void onStartListening() {
        syncTile();
    }

    @Override
    public void onClick() {
        try {
            Process p = Runtime.getRuntime().exec(new String[]{
                "su", "-c", "/data/adb/modules/put_router/scripts/put_ctl.sh toggle"
            });
            p.waitFor();
        } catch (Exception ignored) {}
        syncTile();
    }
}
