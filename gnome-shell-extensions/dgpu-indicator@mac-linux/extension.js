// SPDX-License-Identifier: GPL-2.0-or-later
// MacBookPro11,5.
//
// The AMD GPU (amdgpu runtime PM through apple-gmux) powers on when an app renders on it and off about 5 s
// after the last one stops. This extension follows that state without changing it:
//   - top bar: a chip icon, visible only while the dGPU is powered on;
//   - quick settings: a full-width menu toggle, always shown, blue while the dGPU is on and grey while it is off;
//     its menu lists the apps using the dGPU and its temperature, clocks and video memory (read only while on).
// Polling: the power state every 2 s (one small sysfs read). While quick settings are open, apps and video
// memory every second, temperature and clocks every 10 s: amdgpu restarts its 5 s power-off delay on every
// hwmon read (measured), so reading them faster would keep the GPU on just because the menu is open.

import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Shell from 'gi://Shell';
import St from 'gi://St';
import * as Gettext from 'gettext';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';
import {QuickMenuToggle, SystemIndicator} from 'resource:///org/gnome/shell/ui/quickSettings.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

import * as Dgpu from './dgpu.js';

const STATE_INTERVAL_S = 2;
const DETAILS_INTERVAL_MS = 1000;
const SENSORS_EVERY = 10;          // details ticks between hwmon reads (see above)
const GENERIC_APP_ICON = 'application-x-executable-symbolic';

function formatDuration(us) {
    const min = Math.floor(us / 60e6);
    if (min < 1)
        return 'less than a minute';
    if (min < 60)
        return `${min} min`;
    return `${Math.floor(min / 60)} h ${min % 60} min`;
}

function formatMiB(bytes) {
    const mib = bytes / 1048576;
    return mib >= 1024 ? `${(mib / 1024).toFixed(1)} GB` : `${Math.round(mib)} MB`;
}

const AppItem = GObject.registerClass(
class AppItem extends PopupMenu.PopupImageMenuItem {
    _init(name, icon, app) {
        super._init(name, icon);
        this.add_style_class_name('background-app-item');
        this.label.add_style_class_name('title');

        const box = new St.BoxLayout({
            orientation: Clutter.Orientation.VERTICAL,
            x_expand: true,
            y_align: Clutter.ActorAlign.CENTER,
        });
        this.remove_child(this.label);
        box.add_child(this.label);
        this._subtitle = new St.Label({style_class: 'subtitle'});
        box.add_child(this._subtitle);
        this.add_child(box);

        this.connect('activate', () => {
            if (!app)
                return;
            Main.overview.hide();
            Main.panel.closeQuickSettings();
            app.activate();
        });
    }

    setSubtitle(text) {
        this._subtitle.text = text;
    }
});

const StatItem = GObject.registerClass(
class StatItem extends PopupMenu.PopupBaseMenuItem {
    _init(label) {
        super._init({reactive: false, can_focus: false});
        this.add_child(new St.Label({text: label, x_expand: true, y_align: Clutter.ActorAlign.CENTER}));
        this._value = new St.Label({y_align: Clutter.ActorAlign.CENTER});
        this.add_child(this._value);
    }

    setValue(text) {
        this._value.text = text ?? '—';
    }
});

const DgpuToggle = GObject.registerClass(
class DgpuToggle extends QuickMenuToggle {
    _init(gpu, gicon) {
        // a menu toggle like Wi-Fi or Bluetooth, always shown: chip icon, name, state, menu arrow; highlighted (blue)
        // while the GPU is on, grey while it is off. Read-only: pressing it does nothing, the arrow opens the menu; it never switches the GPU.
        super._init({
            title: gpu.name,
            gicon,
            toggleMode: false,
            // for screen readers, as on the Shell's own toggles (its string and translation)
            menuButtonAccessibleName: Gettext.dgettext('gnome-shell', 'Open menu'),
        });

        this._gpu = gpu;
        this._gicon = gicon;
        this.menu.setHeader(gicon, gpu.name);

        this._appsTitle = new PopupMenu.PopupMenuItem('Apps using it', {reactive: false});
        this.menu.addMenuItem(this._appsTitle);
        this._appsSection = new PopupMenu.PopupMenuSection();
        this.menu.addMenuItem(this._appsSection);
        this._appItems = new Map();

        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        this._temp = new StatItem('Temperature');
        this._core = new StatItem('Graphics clock');
        this._mem = new StatItem('Memory clock');
        this._vram = new StatItem('Video memory');
        for (const item of [this._temp, this._core, this._mem, this._vram])
            this.menu.addMenuItem(item);

        // the main part is an indicator (blue = on, grey = off): it reacts to the pointer like the other toggles,
        // but pressing it does nothing (toggleMode false, no 'clicked' handler); the arrow opens the menu.
        this._active = false;
    }

    setState(active, sinceUs) {
        this._active = active;
        this.checked = active;
        const text = active
            ? `Active for ${formatDuration(GLib.get_monotonic_time() - sinceUs)}`
            : 'Powered off';
        this.subtitle = text;
        this.menu.setHeader(this._gicon, this._gpu.name, text);
    }

    setApps(apps) {
        const keep = new Set();
        for (const a of apps) {
            keep.add(a.key);
            let item = this._appItems.get(a.key);
            if (!item) {
                item = new AppItem(a.name, a.icon, a.app);
                this._appItems.set(a.key, item);
                this._appsSection.addMenuItem(item);
            }
            const busy = a.busy === null ? '' : ` · ${Math.round(a.busy * 100)}% busy`;
            item.setSubtitle(`${formatMiB(a.vramKiB * 1024)} video memory${busy}`);
        }
        for (const [key, item] of this._appItems) {
            if (!keep.has(key)) {
                item.destroy();
                this._appItems.delete(key);
            }
        }
        this._appsTitle.label.text = apps.length
            ? 'Apps using it'
            : this._active ? 'No apps: it will power off in a few seconds' : 'No apps';
    }

    setSensors(s) {
        if (s.tempC !== undefined) {
            this._temp.setValue(s.tempC === null ? null : `${Math.round(s.tempC)} °C`);
            this._core.setValue(s.coreMHz === null ? null : `${Math.round(s.coreMHz)} MHz`);
            this._mem.setValue(s.memMHz === null ? null : `${Math.round(s.memMHz)} MHz`);
        }
        if (s.vramUsed !== undefined) {
            this._vram.setValue(s.vramUsed === null || !s.vramTotal ? null
                : `${formatMiB(s.vramUsed)} of ${formatMiB(s.vramTotal)}`);
        }
    }

    clearDetails() {
        this.setApps([]);
        this.setSensors({tempC: null, coreMHz: null, memMHz: null, vramUsed: null, vramTotal: null});
    }
});

const DgpuIndicator = GObject.registerClass(
class DgpuIndicator extends SystemIndicator {
    _init(gpu, gicon) {
        super._init();
        this._gpu = gpu;
        this._icon = this._addIndicator();
        this._icon.gicon = gicon;
        this._icon.visible = false;

        this._toggle = new DgpuToggle(gpu, gicon);
        this.quickSettingsItems.push(this._toggle);

        this._tracker = Shell.WindowTracker.get_default();
        this._active = false;
        this._sinceUs = 0;
        this._samples = new Map();
        this._ticks = 0;

        this._syncState();
        this._stateId = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, STATE_INTERVAL_S, () => {
            this._syncState();
            return GLib.SOURCE_CONTINUE;
        });

        Main.panel.statusArea.quickSettings.menu.connectObject('open-state-changed',
            (menu, open) => this._setDetailsRunning(open), this);
        this.connect('destroy', () => {
            GLib.source_remove(this._stateId);
            this._setDetailsRunning(false);
        });
    }

    _syncState() {
        const active = Dgpu.isActive(this._gpu);
        if (active && !this._active)
            this._sinceUs = GLib.get_monotonic_time();
        if (!active && this._active) {
            this._samples.clear();
            this._toggle.clearDetails();
        }
        this._active = active;
        this._icon.visible = active;
        this._toggle.setState(active, this._sinceUs);
    }

    _setDetailsRunning(run) {
        if (run && !this._detailsId) {
            this._ticks = 0;
            this._updateDetails();
            this._detailsId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, DETAILS_INTERVAL_MS, () => {
                this._updateDetails();
                return GLib.SOURCE_CONTINUE;
            });
        } else if (!run && this._detailsId) {
            GLib.source_remove(this._detailsId);
            this._detailsId = 0;
            this._samples.clear();
        }
    }

    _updateDetails() {
        this._syncState();
        if (!this._active)
            return;
        this._toggle.setApps(this._collectApps());
        const s = Dgpu.readSensors(this._gpu, this._ticks++ % SENSORS_EVERY === 0);
        this._toggle.setSensors(s);
    }

    // the app a process belongs to: its own windows, or those of an ancestor (e.g. a browser's GPU process)
    _appFor(pid) {
        for (let p = pid, i = 0; p > 1 && i < 16; p = Dgpu.parentPid(p), i++) {
            const app = this._tracker.get_app_from_pid(p);
            if (app)
                return app;
        }
        return null;
    }

    _collectApps() {
        const now = GLib.get_monotonic_time() * 1000;    // ns, like the fdinfo engine times
        const samples = new Map();
        const groups = new Map();
        for (const c of Dgpu.scanClients(this._gpu)) {
            const sampleKey = `${c.pid}:${c.clientId}`;
            samples.set(sampleKey, {engines: c.engines, t: now});
            // busy share: the busiest engine's time since the previous sample
            let busy = null;
            const prev = this._samples.get(sampleKey);
            if (prev && now > prev.t) {
                busy = 0;
                for (const [engine, ns] of Object.entries(c.engines))
                    busy = Math.max(busy, (ns - (prev.engines[engine] ?? ns)) / (now - prev.t));
            }
            const app = this._appFor(c.pid);
            const key = app ? app.get_id() ?? app.get_name() : `comm:${Dgpu.processName(c.pid)}`;
            let g = groups.get(key);
            if (!g) {
                g = {
                    key,
                    app,
                    name: app ? app.get_name() : Dgpu.processName(c.pid),
                    icon: app?.get_icon() ?? Gio.ThemedIcon.new(GENERIC_APP_ICON),
                    vramKiB: 0,
                    busy: null,
                };
                groups.set(key, g);
            }
            g.vramKiB += c.vramKiB;
            if (busy !== null)
                g.busy = Math.min(1, (g.busy ?? 0) + busy);
        }
        this._samples = samples;
        return [...groups.values()].sort((a, b) => b.vramKiB - a.vramKiB);
    }
});

export default class MbpDgpuIndicator extends Extension {
    enable() {
        const gpu = Dgpu.findDgpu();
        if (!gpu) {
            console.warn(`${this.uuid}: no discrete amdgpu GPU found`);
            return;
        }
        const gicon = Gio.icon_new_for_string(`${this.path}/icons/mac-dgpu-active-symbolic.svg`);
        this._indicator = new DgpuIndicator(gpu, gicon);
        // full width (two columns), so the GPU's name is not cut
        Main.panel.statusArea.quickSettings.addExternalIndicator(this._indicator, 2);
    }

    disable() {
        // the Shell does not destroy a toggle's menu together with the toggle: without this, a menu with its signal
        // handlers would stay behind in quick settings at every lock and unlock
        this._indicator?.quickSettingsItems.forEach(item => {
            item.menu?.destroy();
            item.destroy();
        });
        this._indicator?.destroy();
        this._indicator = null;
    }
}
