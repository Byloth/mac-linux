// SPDX-License-Identifier: GPL-2.0-or-later
// Read-only access to the AMD GPU (dGPU) state for the dgpu-indicator extension. No Shell imports, so it
// can be tested on its own: gjs -m test-dgpu.js.
//
// Nothing here wakes the GPU: the power state comes from the PCI device's runtime PM status, and the sensors
// are meant to be read only while that status is "active" (the caller checks it). The apps come from the
// DRM fdinfo of the processes the user can see (/proc/PID/fdinfo of their own processes).

import GLib from 'gi://GLib';

const GPU_NAMES = {'0x6821': 'AMD Radeon R9 M370X'};

const decoder = new TextDecoder();

export function readText(path) {
    try {
        const [, bytes] = GLib.file_get_contents(path);
        return decoder.decode(bytes).trim();
    } catch {
        return null;
    }
}

function readInt(path) {
    const t = readText(path);
    const n = t === null ? NaN : Number.parseInt(t, 10);
    return Number.isFinite(n) ? n : null;
}

function listDir(path) {
    const names = [];
    let dir;
    try {
        dir = GLib.Dir.open(path, 0);
    } catch {
        return names;     // missing, or another user's process
    }
    let name;
    while ((name = dir.read_name()) !== null)
        names.push(name);
    dir.close();
    return names;
}

function readLink(path) {
    try {
        return GLib.file_read_link(path);
    } catch {
        return null;
    }
}

// The discrete GPU: an amdgpu card, preferably not the boot VGA device (the firmware boots on the discrete
// GPU when gpu-power-prefs is missing, so being the boot device does not rule it out). Null if there is none.
export function findDgpu() {
    const found = [];
    for (const card of listDir('/sys/class/drm')) {
        if (!/^card\d+$/.test(card))
            continue;
        const link = readLink(`/sys/class/drm/${card}/device`);
        const driver = readLink(`/sys/class/drm/${card}/device/driver`);
        if (!link || !driver || GLib.path_get_basename(driver) !== 'amdgpu')
            continue;
        const pciAddr = GLib.path_get_basename(link);
        const path = `/sys/bus/pci/devices/${pciAddr}`;
        const hwmon = listDir(`${path}/hwmon`).find(n => n.startsWith('hwmon'));
        found.push({
            pciAddr,
            path,
            hwmon: hwmon ? `${path}/hwmon/${hwmon}` : null,
            name: GPU_NAMES[readText(`${path}/device`)] ?? 'Discrete GPU',
            bootVga: readText(`${path}/boot_vga`) === '1',
        });
    }
    return found.find(g => !g.bootVga) ?? found[0] ?? null;
}

// true while the GPU is powered on (runtime PM "active"); false when suspended (D3cold, no power)
export function isActive(gpu) {
    return readText(`${gpu.path}/power/runtime_status`) === 'active';
}

// Sensors; call only while isActive(gpu). Missing values are null. Video memory is always read; temperature
// and clocks only with withHwmon (otherwise undefined): every hwmon read restarts amdgpu's 5 s power-off
// delay (measured), while the video memory counters do not touch the device.
export function readSensors(gpu, withHwmon) {
    const s = {
        vramUsed: readInt(`${gpu.path}/mem_info_vram_used`),
        vramTotal: readInt(`${gpu.path}/mem_info_vram_total`),
    };
    if (withHwmon) {
        const h = gpu.hwmon;
        const scaled = (file, div) => {
            const v = h ? readInt(`${h}/${file}`) : null;
            return v === null ? null : v / div;
        };
        s.tempC = scaled('temp1_input', 1000);
        s.coreMHz = scaled('freq1_input', 1e6);
        s.memMHz = scaled('freq2_input', 1e6);
    }
    return s;
}

function parseFdinfo(text) {
    const info = {};
    for (const line of (text ?? '').split('\n')) {
        const i = line.indexOf(':');
        if (i > 0)
            info[line.slice(0, i)] = line.slice(i + 1).trim();
    }
    return info;
}

// DRM clients of the GPU among the user's processes: [{pid, clientId, engines: {gfx: ns, ...}, vramKiB}].
// A client opened through several file descriptors (dup, fork) is counted once.
export function scanClients(gpu) {
    const clients = [];
    for (const pid of listDir('/proc')) {
        if (!/^\d+$/.test(pid))
            continue;
        const seen = new Set();
        for (const fd of listDir(`/proc/${pid}/fd`)) {
            if (!readLink(`/proc/${pid}/fd/${fd}`)?.startsWith('/dev/dri/'))
                continue;
            const info = parseFdinfo(readText(`/proc/${pid}/fdinfo/${fd}`));
            const clientId = info['drm-client-id'];
            if (info['drm-pdev'] !== gpu.pciAddr || clientId === undefined || seen.has(clientId))
                continue;
            seen.add(clientId);
            const engines = {};
            for (const [key, value] of Object.entries(info)) {
                if (key.startsWith('drm-engine-') && !key.startsWith('drm-engine-capacity-'))
                    engines[key.slice(11)] = Number.parseInt(value, 10) || 0;
            }
            const vram = info['drm-resident-vram'] ?? info['drm-memory-vram'] ?? '0';
            clients.push({pid: Number(pid), clientId, engines, vramKiB: Number.parseInt(vram, 10) || 0});
        }
    }
    return clients;
}

export function parentPid(pid) {
    const stat = readText(`/proc/${pid}/stat`);
    if (!stat)
        return 0;
    // "PID (comm) STATE PPID ...": comm may contain spaces and parentheses
    const fields = stat.slice(stat.lastIndexOf(')') + 2).split(' ');
    return Number.parseInt(fields[1], 10) || 0;
}

export function processName(pid) {
    return readText(`/proc/${pid}/comm`) ?? `PID ${pid}`;
}
