pragma Singleton
import qs.modules.osd
import qs.components
import QtQuick
import Quickshell
Singleton {
    readonly property var defaults: ({
        x: 0, y: 0,
        iconX: 0, iconY: 0, ringIconY: null,
        textX: 0, textY: 0,
        glyphSize: 0, textSize: 0, ringSize: 0,
        scaleX: 1, scaleY: 1, rotation: 0,
        spacing: 0, pad: 0,
        trayScale: 0.9,
        taskScale: 0.9,
        brightness: 0
    })
    readonly property var table: ({
        // Applied to every module first. Example: "*": { all: { y: 0 } }
        "*": { all: { brightness: 0 } },
        // ---- On ----
        clock:         { h: { y: 2, textY: -2, pad: 8 }, v: { pad: 8 } },
        weather:       { h: { x: -1, y: 2, iconY: -1, textY: -1, spacing: -3, pad: 4 }, v: { iconX: -1 } },
        cpu:           { h: { iconY: 0, textY: 1 } },
        gpu:           { h: { iconY: 0, textY: 1 } },
        ram:           { h: { iconY: 0, textY: 1 } },
        cputemp:       { h: { iconY: 0, textY: 1 } },
        tray:          { all: { glyphSize: -1 }, h: { x: -1, pad: 4 }, v: { x: 1 }, r: { x: -1 } },
        ws:            { h: { iconY: 0, textY: 0 }, v: { x: 0 } },
        volume:        { all: { brightness: -0.1 }, h: { y: 1.25, iconY: -1, textY: -1, pad: 6 }, v: { x: 0, iconY: 0, textY: -1, pad: 20 } },
        battery:       { all: { brightness: -0.1 }, h: { y: 1.25, iconY: -1.25, ringIconY: -1, textY: -1, pad: 6 }, v: { x: 0, iconY: 0, textY: -1, pad: 20 } },
        media:         { h: { textY: -1, iconY: -1 }, v: { x: 1, textX: -1, iconX: -1 }, r: { x: -1, textX: 1 } },
        net:           { all: { brightness: -0.1 }, h: { x: -1, y: 1, iconY: -0.5, scaleY: 1.09, pad: 4 }, v: { x: -2, iconY: 0 } },
        bt:            { all: { glyphSize: 1, brightness: -0.1 }, h: { x: 0, y: 2, iconY: -2.5, pad: 4 }, v: { x: -1, iconY: -0.5 } },
        notif:         { h: { x: -2, y: 0.5, textSize: -1, textY: -0.5, pad: 4 }, v: { x: -1, textSize: -1, textY: 0.5, pad: 8 } },
        launcher:      { all: { textSize: 1 }, h: { y: 1, textY: -1, pad: 4 }, v: { x: -1 } },
        power:         { all: { textSize: 1 }, h: { x: 0, y: 1, textY: -1, pad: 4 }, v: { x: -1, textY: 0 } },
        // ---- Off ----
        bright:        { h: { y: 0, pad: 6 }, v: { x: 0, pad: 20 } },
        "bright.star": { all: { glyphSize: -2 } },
        night:         { h: { y: 0, pad: 6 }, v: { x: 0, pad: 20 } },
        "night.star":  { all: { glyphSize: -2 } },
        settings:      { all: { brightness: 0 }, h: { x: -1, y: 1 }, v: { x: -2 } },
        netspeed:      { h: { y: 1, textY: 0 }, v: { x: 0, pad: 4 } },
        gputemp:       { h: { iconY: 0, textY: 1 } },
        tasks:         { h: {}, v: { x: 1 } },
    })
    readonly property var colorDefaults: ({
        normal: "text", active: "accent", warning: "danger",
        ringTrack: ["accent2", 0.2], ringArc: "accent2", ringWarn: "danger",
        pressed: ["accent", 0.35], activeBg: ["accent", 0], warnBg: ["danger", 0.16],
        taskActive: "accent2"
    })
    readonly property var colors: ({
        // Applied to every module first. Example: "*": { normal: "text" }
        "*": {},
        net: { ok: "text", off: "textDim" },
        bt:  { off: "text", connected: "accent2", idle: "accent2" },
        night: { active: "text" }
    })
    // Theme colour by name. Add a case here to expose another Theme colour.
    function theme(name) {
        switch (name) {
        case "bg":      return Theme.bg;
        case "text":    return Theme.text;
        case "textDim": return Theme.textDim;
        case "accent":  return Theme.accent;
        case "accent2": return Theme.accent2;
        case "danger":  return Theme.danger;
        case "border":  return Theme.border;
        default:        return name;     // literal colour such as "#ff5555"
        }
    }
    function color(id, role) {
        const spec = (colors[id] ?? {})[role] ?? colors["*"][role]
                  ?? colorDefaults[role] ?? colorDefaults.normal;
        return Array.isArray(spec) ? Qt.alpha(theme(spec[0]), spec[1]) : theme(spec);
    }
    // Returns one flat object with every field for this module + orientation.
    function resolve(id, vertical, variant, right) {
        const side = vertical ? "v" : "h";
        const out = Object.assign({}, defaults);
        const layers = [table["*"], table[id], variant ? table[id + "." + variant] : undefined];
        for (const e of layers) {
            if (!e) continue;
            Object.assign(out, e.all ?? {}, e[side] ?? {}, right === true ? (e.r ?? {}) : {});
        }
        return out;
    }
}