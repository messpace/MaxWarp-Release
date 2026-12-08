import QtCore
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Round-1 main screen (T9, issue #10): variant A "Synoptic" from the T6 mockup
// (design/round-1/index.html?variant=a). Custom window chrome carries the
// identity; international orange is reserved for corrector actions.
//
// Frontend refresh (design/frontend-refresh): sentence case throughout, a
// drawn logo mark and drawn icons, the rate on the window's centreline. The
// core still speaks in capitals (CORRECTING, ON PLAN, NO FUEL VARS) and this
// file still compares against those words — sc() changes only what is shown.
//
// Even scaling (T9 requirement): one design-unit factor `s` derived from the
// 1100x720 reference. Every size, gap, and type ramp multiplies by it via u();
// the layout itself fills the real window, so off-ratio windows stretch through
// spacers instead of letterboxing.
//
// Compact mode and keep-on-top (design/compact-mode, variant B "Tile"): two
// titlebar buttons. Compact swaps the whole body for a 264x314 tile — the hero,
// two figures and the master switch — scaled by the same `s` about its own
// reference; the pin holds the window above every other, the sim included.
// Both, and where the tile was left, persist beside the theme.
ApplicationWindow {
    id: root
    // A -200 is a -200 exactly while its centre tank has fuel (T14, #15): the
    // slot only resolves on a non-zero read, so capacity is the honest test.
    readonly property bool sixTank: (Sim.tanks[4] && Sim.tanks[4].capacity > 0) === true
    // Settings is a full-window page (T34 variant A, T36 · #55): the body under
    // the titlebar swaps out, the titlebar and the event line stay.
    property bool settingsOpen: false

    // The window is one of two layouts, each with its own reference size.
    property bool compactMode: false
    property bool pinned: false
    readonly property int refW: compactMode ? 264 : 1100
    readonly property int refH: compactMode ? 314 : 810

    width: 1100
    height: 810
    minimumWidth: compactMode ? 198 : 700
    minimumHeight: compactMode ? 236 : 515
    visible: true
    title: qsTr("MaxWarp")
    flags: Qt.Window | Qt.FramelessWindowHint | (pinned ? Qt.WindowStaysOnTopHint : 0)
    color: "transparent"
    background: null

    readonly property bool maximized: root.visibility === Window.Maximized
    readonly property real s: Math.min(width / refW, height / refH)
    function u(x) { return Math.round(x * s) }
    readonly property int hairW: Math.max(1, Math.round(s))

    // ---------- window state: pin, mode, where the tile was left ----------
    // QSettings under `window/`, beside `theme/mode`. A width of 0 means the
    // tile has never been placed.
    Settings {
        id: winStore
        category: "window"
        property bool pinned: false
        property bool compact: false
        property int compactX: 0
        property int compactY: 0
        property int compactW: 0
        property int compactH: 0
    }
    onPinnedChanged: winStore.pinned = pinned

    // The full window's geometry while the tile is up; width 0 = not known
    // (it was maximised, or the app started compact) and it is re-centred.
    property rect fullGeom: Qt.rect(0, 0, 0, 0)
    property bool fullWasMax: false

    // A saved position is only honoured while some screen still holds its
    // centre — a monitor may have gone since.
    function onScreen(gx, gy, gw, gh) {
        var cx = gx + gw / 2, cy = gy + gh / 2, scr = Qt.application.screens;
        for (var i = 0; i < scr.length; ++i)
            if (cx >= scr[i].virtualX && cx < scr[i].virtualX + scr[i].width
                    && cy >= scr[i].virtualY && cy < scr[i].virtualY + scr[i].height)
                return true;
        return false;
    }
    function place(gx, gy, gw, gh) {
        root.width = gw; root.height = gh;
        root.x = gx; root.y = gy;
    }
    // Saved as the tile moves, not on the way out: a tile minimised and then
    // closed from the taskbar has no geometry left to read by then.
    function saveCompact() {
        if (!compactMode || root.visibility !== Window.Windowed)
            return;
        winStore.compactX = root.x; winStore.compactY = root.y;
        winStore.compactW = root.width; winStore.compactH = root.height;
    }
    onXChanged: saveCompact()
    onYChanged: saveCompact()
    onWidthChanged: saveCompact()
    onHeightChanged: saveCompact()
    // `boot`: restoring the saved mode at startup, before the window has a
    // position worth remembering or anchoring to.
    function setCompact(on, boot) {
        if (on === compactMode)
            return;
        if (on) {
            var ax = root.x + root.width, ay = root.y; // the tile takes the top-right corner
            fullWasMax = maximized;
            fullGeom = fullWasMax || boot ? Qt.rect(0, 0, 0, 0)
                                          : Qt.rect(root.x, root.y, root.width, root.height);
            if (fullWasMax || boot) {
                ax = Screen.virtualX + Screen.width - 24;
                ay = Screen.virtualY + 24;
            }
            if (fullWasMax)
                root.showNormal();
            settingsOpen = false;
            compactMode = true;
            var w = winStore.compactW, h = winStore.compactH;
            if (w > 0 && onScreen(winStore.compactX, winStore.compactY, w, h))
                place(winStore.compactX, winStore.compactY, w, h);
            else // kept on this screen: a full window hanging off the edge must not take the tile with it
                place(Math.max(Screen.virtualX,
                               Math.min(ax, Screen.virtualX + Screen.width) - 264),
                      Math.max(Screen.virtualY,
                               Math.min(ay, Screen.virtualY + Screen.height - 314)),
                      264, 314);
        } else {
            compactMode = false;
            if (fullGeom.width > 0) {
                place(fullGeom.x, fullGeom.y, fullGeom.width, fullGeom.height);
            } else {
                var k = Math.min(1, (Screen.width - 40) / 1100, (Screen.height - 80) / 810);
                place(Screen.virtualX + Math.round((Screen.width - 1100 * k) / 2),
                      Screen.virtualY + Math.round((Screen.height - 810 * k) / 2),
                      Math.round(1100 * k), Math.round(810 * k));
            }
            if (fullWasMax)
                root.showMaximized();
        }
        winStore.compact = on;
    }
    Component.onCompleted: {
        pinned = winStore.pinned;
        if (winStore.compact)
            setCompact(true, true);
    }

    // ---------- identity tokens (T6 variant A) ----------
    QtObject {
        id: ui
        readonly property bool dark: Theme.darkActive
        readonly property color bg: dark ? "#14120E" : "#F6F4EE"
        readonly property color surface: dark ? "#1B1914" : "#FDFCF8"
        readonly property color surface2: dark ? "#221F18" : "#EFEDE5"
        readonly property color ink: dark ? "#EFEBE0" : "#1C1A16"
        readonly property color ink2: dark ? "#B5AE9C" : "#55503F"
        readonly property color muted: dark ? "#7C7666" : "#8B8574"
        readonly property color hairline: dark ? "#2B2820" : "#DDD9CC"
        readonly property color hairline2: dark ? "#3A362B" : "#CBC6B6"
        readonly property color accent: dark ? "#FF6B2B" : "#E14E00"
        readonly property color accentInk: dark ? "#FF7E45" : "#B23E00"
        readonly property color ok: dark ? "#4CD98B" : "#177A48"
        readonly property color okSoft: dark ? "#14291C" : "#DCEEE2"
        readonly property color warn: dark ? "#E8B554" : "#9A6B00"
        readonly property color warnSoft: dark ? "#2E2410" : "#F3E8CB"
        readonly property color accentSoft: dark ? "#33200F" : "#F7E3D6"
        readonly property color meterFill: dark ? "#CFC8B4" : "#4C4738"
        readonly property color meterTrack: dark ? "#262319" : "#E7E4D9"
        readonly property string fontUi: "Instrument Sans"
        readonly property string fontNum: "Martian Mono"
    }

    // ---------- derived state ----------
    readonly property string linkWord: Sim.status === "connected" ? "CONNECTED"
                                     : Sim.status === "stalled" ? "STALLED"
                                     : "CONNECTING"
    readonly property bool correcting: Sim.correctorState === "CORRECTING"

    // T41: the ceiling is the governor's turn rate, not the
    // window itself. Below the ceiling a + press is legal —
    // the driver only steps back down while the expectation
    // exceeds the ceiling — so only lock at or above it.
    // Residual: Sim.simRate is a one-tick-late readback (it
    // refreshes on the 1 Hz correctorUpdate), so two fast
    // presses from below can momentarily land above the
    // ceiling. RateDriver::drive() re-lowers on the next tick,
    // so the invariant holds; the cost is a one-tick overshoot
    // in the numeral, not a broken ceiling.
    readonly property bool plusLocked:
        Sim.govWindowOpen && Sim.simRate >= Sim.turnRate - 1e-9

    // The tile has no room for the stage rail, so one dot and one phrase stand
    // in for it: the first stage of the chain that is not up, else the turn
    // hold, else the corrector's word. Tones are the rail's own.
    readonly property var phrase: {
        if (linkWord !== "CONNECTED")
            return { text: "Sim link " + linkWord.toLowerCase(),
                     tone: linkWord === "STALLED" ? "warn" : "" };
        if (!Sim.bridgeUp)
            return { text: "Bridge " + Sim.bridgeWord.toLowerCase(),
                     tone: Sim.bridgeWord === "LINKING" ? "" : "warn" };
        if (!Sim.sessionActive)
            return { text: "Aircraft searching", tone: "" };
        if (Sim.govWindowOpen)
            return { text: Sim.govFix.length > 0 ? "Held for " + Sim.govFix : "Held",
                     tone: "accent" };
        return { text: sc(Sim.correctorState),
                 tone: correcting ? "ok" : Sim.correctorState === "SUSPENDED" ? "warn" : "" };
    }

    // ---------- formatting ----------
    // Display casing for the core's words: "NO FUEL VARS" -> "No fuel vars".
    // Anything carrying a digit is an identifier (A330-300) and is left alone.
    function sc(w) {
        if (!w || /\d/.test(w))
            return w;
        return w.charAt(0) + w.slice(1).toLowerCase();
    }
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }
    function fmtGroup(n) {
        var v = Math.round(Math.abs(n));
        var str = String(v);
        var out = "";
        while (str.length > 3) {
            out = "," + str.slice(-3) + out;
            str = str.slice(0, -3);
        }
        return (n < 0 && v > 0 ? "−" : "") + str + out;
    }
    function fmtRate(r) {
        if (r >= 1)
            return Math.abs(r - Math.round(r)) < 1e-6 ? String(Math.round(r)) : r.toFixed(2);
        return r > 0 ? String(parseFloat(r.toFixed(4))) : "0";
    }
    function fmtDelta(v) {
        var r = Math.abs(v) < 0.005 ? 0 : v;
        return (r < 0 ? "−" : "") + Math.abs(r).toFixed(2);
    }
    function fmtHMS(sec) {
        var t = Math.max(0, Math.floor(sec));
        var h = Math.floor(t / 3600), m = Math.floor((t % 3600) / 60), x = t % 60;
        function p(n) { return (n < 10 ? "0" : "") + n }
        return p(h) + ":" + p(m) + ":" + p(x);
    }
    // Write fidelity (T19): realised over the commanded total for exactly the
    // intervals realised could be measured across. Measuring it against the whole
    // commanded figure instead would read a voided interval — a refuel, a pause,
    // a long frame — as fuel that failed to leave.
    function fmtRealisedPct() {
        if (Sim.removedMeasuredKg < 0.5)
            return "—";
        return Math.round(100 * Sim.removedRealisedKg / Sim.removedMeasuredKg) + "%";
    }
    function fmtTph(kg) {
        if (Sim.elapsedSeconds < 30)
            return "0.0";
        return (kg / 1000 / (Sim.elapsedSeconds / 3600)).toFixed(1);
    }

    // ---------- shared components ----------
    component Micro: Text {
        font.family: ui.fontUi
        font.pixelSize: u(12)
        font.weight: Font.Medium
        color: ui.muted
    }

    // Line icons drawn from rectangles: crisp at every scale, themed by `tint`,
    // and no font or image file to depend on. Coordinates are on a 16-unit box.
    component Glyph: Item {
        id: gl
        property string kind // minus · plus · min · max · close · back · settings · pin · inset
        property bool filled: false // pin only: a solid body while held
        property color tint: ui.ink2
        readonly property real k: width / 16
        readonly property real sw: Math.max(1, Math.round(1.3 * k))
        implicitWidth: u(16)
        implicitHeight: u(16)

        // minus, plus
        Rectangle {
            visible: gl.kind === "minus" || gl.kind === "plus"
            anchors.centerIn: parent
            width: Math.round(9 * gl.k); height: gl.sw; radius: gl.sw / 2; color: gl.tint
        }
        Rectangle {
            visible: gl.kind === "plus"
            anchors.centerIn: parent
            width: gl.sw; height: Math.round(9 * gl.k); radius: gl.sw / 2; color: gl.tint
        }
        // minimise
        Rectangle {
            visible: gl.kind === "min"
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(8.5 * gl.k)
            width: Math.round(9 * gl.k); height: gl.sw; radius: gl.sw / 2; color: gl.tint
        }
        // maximise
        Rectangle {
            visible: gl.kind === "max"
            anchors.centerIn: parent
            width: Math.round(10 * gl.k); height: width
            radius: 2 * gl.k
            color: "transparent"
            border.width: gl.sw; border.color: gl.tint
        }
        // close
        Repeater {
            model: gl.kind === "close" ? [45, -45] : []
            Rectangle {
                required property int modelData
                anchors.centerIn: parent
                width: 11.3 * gl.k + gl.sw; height: gl.sw; radius: gl.sw / 2
                rotation: modelData; color: gl.tint; antialiasing: true
            }
        }
        // back chevron: two arms meeting at (5.4, 8)
        Repeater {
            model: gl.kind === "back" ? [-1, 1] : []
            Rectangle {
                required property int modelData
                width: 6.2 * gl.k + gl.sw; height: gl.sw; radius: gl.sw / 2
                x: 7.6 * gl.k - width / 2
                y: (8 + 2.2 * modelData) * gl.k - height / 2
                rotation: 45 * modelData; color: gl.tint; antialiasing: true
            }
        }
        // pin (keep on top): a tilted pushpin — cap, flange and needle, with
        // the two sides of its body between cap and flange. Held, the body is
        // solid instead of outlined.
        Repeater {
            model: gl.kind !== "pin" ? []
                 : [{ cx: 11.5, cy: 4.5, len: 5.66, rot: 45 },
                    { cx: 8.9, cy: 7.1, len: 6.5, rot: 45 },
                    { cx: 5.95, cy: 10.05, len: 8.34, rot: -45 }]
                   .concat(gl.filled ? [] : [{ cx: 9, cy: 4.6, len: 3.68, rot: -45 },
                                             { cx: 11.4, cy: 7, len: 3.68, rot: -45 }])
            Rectangle {
                required property var modelData
                width: modelData.len * gl.k + gl.sw; height: gl.sw; radius: gl.sw / 2
                x: modelData.cx * gl.k - width / 2
                y: modelData.cy * gl.k - height / 2
                rotation: modelData.rot; color: gl.tint; antialiasing: true
            }
        }
        Rectangle {
            visible: gl.kind === "pin" && gl.filled
            width: 3.4 * gl.k + gl.sw; height: 3.7 * gl.k
            x: 10.2 * gl.k - width / 2
            y: 5.8 * gl.k - height / 2
            rotation: 45; color: gl.tint; antialiasing: true
        }
        // inset (compact): the window with a smaller one set into its corner
        Rectangle {
            visible: gl.kind === "inset"
            x: Math.round(2 * gl.k); y: Math.round(3 * gl.k)
            width: Math.round(12 * gl.k); height: Math.round(10 * gl.k)
            radius: 2 * gl.k
            color: "transparent"
            border.width: gl.sw; border.color: gl.tint
        }
        Rectangle {
            visible: gl.kind === "inset"
            x: Math.round(8 * gl.k); y: Math.round(7.6 * gl.k)
            width: Math.round(3.8 * gl.k); height: Math.round(3 * gl.k)
            radius: 0.7 * gl.k
            color: gl.tint
        }
        // settings: two slider tracks, each broken by its knob
        Repeater {
            model: gl.kind === "settings"
                   ? [{ y: 5, a: 2.5, b: 8 }, { y: 5, a: 11.8, b: 13.5 },
                      { y: 11, a: 2.5, b: 4.2 }, { y: 11, a: 8, b: 13.5 }] : []
            Rectangle {
                required property var modelData
                x: modelData.a * gl.k
                y: Math.round(modelData.y * gl.k - gl.sw / 2)
                width: (modelData.b - modelData.a) * gl.k; height: gl.sw
                radius: gl.sw / 2; color: gl.tint
            }
        }
        Repeater {
            model: gl.kind === "settings" ? [{ x: 9.9, y: 5 }, { x: 6.1, y: 11 }] : []
            Rectangle {
                required property var modelData
                width: 3.8 * gl.k + gl.sw; height: width; radius: width / 2
                x: modelData.x * gl.k - width / 2
                y: Math.round(modelData.y * gl.k - gl.sw / 2) + gl.sw / 2 - height / 2
                color: "transparent"
                border.width: gl.sw; border.color: gl.tint
            }
        }
    }

    // The mark: two chevrons, the lead one larger and heavier than the one
    // behind it — the rate is climbing, not just high. Drawn rather than
    // loaded so the rear chevron follows the theme's ink. 32-unit box, the
    // same geometry as design/frontend-refresh/maxwarp-mark.svg.
    component LogoMark: Item {
        id: lm
        property real size: u(20)
        readonly property real k: size / 32
        width: size; height: size
        Repeater {
            // tip, arm length and stroke of each chevron; one arm up, one down
            model: [{ tx: 13.2, len: 8.2, sw: 3.2, lead: false, dir: -1 },
                    { tx: 13.2, len: 8.2, sw: 3.2, lead: false, dir: 1 },
                    { tx: 25, len: 13.3, sw: 4.6, lead: true, dir: -1 },
                    { tx: 25, len: 13.3, sw: 4.6, lead: true, dir: 1 }]
            Rectangle {
                required property var modelData
                readonly property real half: modelData.len / 2 * Math.SQRT1_2
                width: (modelData.len + modelData.sw) * lm.k
                height: modelData.sw * lm.k
                radius: height / 2
                x: (modelData.tx - half) * lm.k - width / 2
                y: (16 + half * modelData.dir) * lm.k - height / 2
                rotation: -45 * modelData.dir
                color: modelData.lead ? ui.accent : ui.ink
                antialiasing: true
            }
        }
    }

    // Mono numeral + small unit. Martian Mono's line box is ~1.6x the glyph
    // size; the design runs at line-height 1.1, so the layout height is pinned
    // and the glyph centered (it may paint outside its box, which is fine).
    component NumUnit: Item {
        property string value
        property string unit: ""
        property int size: 22
        property int unitSize: 11
        property color valueColor: ui.ink
        implicitWidth: nv.implicitWidth + (nu.visible ? nu.implicitWidth + u(4) : 0)
        implicitHeight: Math.round(u(size) * 1.1)
        Text {
            id: nv
            anchors.verticalCenter: parent.verticalCenter
            text: parent.value
            font.family: ui.fontNum
            font.pixelSize: u(parent.size)
            font.weight: Font.Medium
            font.letterSpacing: -0.02 * u(parent.size)
            color: parent.valueColor
        }
        Text {
            id: nu
            visible: parent.unit.length > 0
            anchors.baseline: nv.baseline
            anchors.left: nv.right
            anchors.leftMargin: u(4)
            text: parent.unit
            font.family: ui.fontNum
            font.pixelSize: u(parent.unitSize)
            color: ui.muted
        }
    }

    component Stage: Column {
        id: stg
        property string label
        property string word // the core's word, capitals and all; shown through sc()
        property string sub: ""
        property string tone: "" // "ok" · "warn" · "accent" · "" (idle)
        readonly property color dotColor: tone === "ok" ? ui.ok : tone === "warn" ? ui.warn
                                        : tone === "accent" ? ui.accent : ui.muted
        readonly property color haloColor: tone === "ok" ? ui.okSoft : tone === "warn" ? ui.warnSoft
                                         : tone === "accent" ? ui.accentSoft : "transparent"
        spacing: u(6)
        Micro { text: stg.label }
        Row {
            spacing: u(9)
            Item {
                width: u(8); height: u(8)
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    anchors.centerIn: parent
                    width: u(14); height: u(14); radius: width / 2
                    color: stg.haloColor
                }
                Rectangle { anchors.fill: parent; radius: width / 2; color: stg.dotColor }
            }
            Text {
                text: sc(stg.word)
                font.family: ui.fontUi
                font.pixelSize: u(15)
                font.weight: Font.DemiBold
                color: ui.ink
            }
            Text {
                visible: stg.sub.length > 0
                text: stg.sub
                font.family: ui.fontNum
                font.pixelSize: u(12)
                font.weight: Font.Medium
                color: ui.muted
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // The link between two stages. The rail is a chain of prerequisites, so a
    // link lights once the stage before it is up and a break in the chain shows.
    component Link: Rectangle {
        property bool lit: false
        Layout.preferredWidth: u(22)
        Layout.preferredHeight: Math.max(1, u(2))
        Layout.alignment: Qt.AlignBottom
        Layout.bottomMargin: u(8) // the dots' centreline
        radius: height / 2
        color: lit ? mix(ui.hairline2, ui.ok, 0.55) : ui.hairline2
    }

    component StepBtn: Rectangle {
        property alias kind: stepGlyph.kind
        property int glyphSize: 18
        signal stepped()
        property bool locked: false // T41: no press above the turn rate while a window is open
        opacity: locked ? 0.35 : 1
        width: u(44); height: u(44); radius: u(10)
        color: stepMa.containsMouse && !locked ? ui.surface2 : ui.surface
        border.color: stepMa.containsMouse && !locked ? ui.ink2 : ui.hairline2
        border.width: hairW
        Glyph {
            id: stepGlyph
            anchors.centerIn: parent
            width: u(parent.glyphSize); height: u(parent.glyphSize)
            tint: ui.ink
        }
        MouseArea {
            id: stepMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: parent.locked ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: if (!parent.locked) parent.stepped()
        }
    }

    component TankCard: Rectangle {
        id: card
        property string label
        property int slot
        property bool showTag: false
        readonly property var t: Sim.tanks[slot] || ({})
        readonly property real pct: Math.max(0, Math.min(1, t.pct || 0))
        readonly property real obsK: t.obsKgS || 0
        readonly property real cmdK: t.cmdKgS || 0
        readonly property bool amplifying: correcting && Math.abs(cmdK - obsK) > 0.02
        // Warm means one thing on this card: MaxWarp is pulling this tank down
        // harder than the aircraft would (T29, #44). Not participation — a
        // transfer's *destination* is amplified just as hard, and painting its
        // gain in the corrector's action colour said "removing" about a tank
        // filling up. Measured on T26's -200: 86 ticks of both outers feeding
        // both inners at 8x, where L INNER read `+2.00 -> +16.00` in orange.
        //
        // Since R_eff > 1 whenever engaged, the write carries the same sign as
        // the natural delta, so observed, commanded and written all agree on
        // what "draining" means and there is no reading to choose between.
        //
        // No hysteresis, deliberately: across 3,775 captured ticks the drain
        // sign crosses zero 15 times and 13 of those are one clean event, a
        // transfer ending. What prevents oscillation is the dead zone formed by
        // T16's deadband and the 0.02 threshold above -- a tank near balance
        // stops being amplified rather than flipping sign. If those constants
        // move, re-check this.
        readonly property bool draining: amplifying && obsK < 0
        // Card height is driven by the gauge, so this is the one knob that
        // makes a box read as a bigger or a smaller tank (T22, #30).
        property int gaugeH: 86
        color: ui.surface
        border.color: ui.hairline
        border.width: hairW
        radius: u(10)
        implicitHeight: cardCol.implicitHeight + u(26)

        ColumnLayout {
            id: cardCol
            anchors.fill: parent
            anchors.topMargin: u(14)
            anchors.bottomMargin: u(12)
            anchors.leftMargin: u(16)
            anchors.rightMargin: u(16)
            spacing: u(10)
            RowLayout {
                Layout.fillWidth: true
                Micro { text: card.label }
                Item { Layout.fillWidth: true }
                // The words are a *name* — trim is the CG-transfer tank, which is
                // the one thing the rate row below cannot say — so they are
                // always rendered and never keyed on anything (T29, #44). It is
                // the colour that reports. Quiescent, the tag sits in the same
                // muted register as the card label beside it and reads as part
                // of the label; amber is earned only by drain.
                Rectangle {
                    visible: card.showTag
                    color: card.draining ? ui.warnSoft : ui.surface2
                    radius: u(6)
                    implicitWidth: tagText.implicitWidth + u(16)
                    implicitHeight: tagText.implicitHeight + u(4)
                    Text {
                        id: tagText
                        anchors.centerIn: parent
                        text: "CG transfer"
                        font.family: ui.fontUi
                        font.pixelSize: u(11)
                        font.weight: Font.Medium
                        color: card.draining ? ui.warn : ui.muted
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: u(14)
                Rectangle {
                    Layout.preferredWidth: u(26)
                    Layout.preferredHeight: u(card.gaugeH)
                    radius: u(6)
                    color: ui.meterTrack
                    Rectangle {
                        id: gaugeFill
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: parent.height * card.pct
                        radius: u(5)
                        color: ui.meterFill
                    }
                    // Drain line: the fuel level of a tank MaxWarp is pulling
                    // down, in the action colour. It keys on `draining`, the
                    // same rule as the rate figure below, so the two never
                    // disagree. The top slice of an orange copy of the fill,
                    // so it follows the fill's rounded corners.
                    Item {
                        visible: card.draining && gaugeFill.height > 0
                        anchors.left: gaugeFill.left
                        anchors.right: gaugeFill.right
                        anchors.top: gaugeFill.top
                        height: Math.min(gaugeFill.height, Math.max(2, u(2.5)))
                        clip: true
                        Rectangle {
                            width: parent.width
                            height: gaugeFill.height
                            radius: gaugeFill.radius
                            color: ui.accent
                        }
                    }
                }
                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: u(7)
                    NumUnit {
                        value: fmtGroup(card.t.kg || 0)
                        unit: "kg"
                        size: 22
                        unitSize: 11
                    }
                    Text {
                        text: fmtGroup(card.t.gallons || 0) + " gal · "
                              + Math.round(card.pct * 100) + "%"
                        font.family: ui.fontNum
                        font.pixelSize: u(10)
                        color: ui.muted
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: u(9)
                Rectangle { Layout.fillWidth: true; height: hairW; color: ui.hairline }
                RowLayout {
                    spacing: u(7)
                    Text {
                        text: fmtDelta(card.obsK)
                        font.family: ui.fontNum
                        font.pixelSize: u(11)
                        font.weight: Font.Medium
                        color: ui.ink2
                    }
                    Text {
                        text: "→"
                        font.family: ui.fontNum
                        font.pixelSize: u(11)
                        color: ui.muted
                    }
                    // Which figure is shown, and its weight, still key on
                    // `amplifying` — that is the honesty cue T9 built the
                    // obs->cmd row for, marking this number as MaxWarp's rather
                    // than the aircraft's, and a destination's commanded gain is
                    // just as much ours. Only the *hue* moved to `draining`
                    // (T29, #44), so the cue survives as weight where it used to
                    // ride on colour and warm is left saying one thing.
                    Text {
                        text: fmtDelta(card.amplifying ? card.cmdK : card.obsK)
                        font.family: ui.fontNum
                        font.pixelSize: u(11)
                        font.weight: card.amplifying ? Font.DemiBold : Font.Medium
                        color: card.draining ? ui.accentInk : ui.ink2
                    }
                    Text {
                        text: "kg/s"
                        font.family: ui.fontNum
                        font.pixelSize: u(11)
                        color: ui.muted
                    }
                }
            }
        }
    }

    component Stat: Item {
        id: stat
        property string label
        property string value
        property string unit: ""
        // Muted second line, in the tank cards' "gal · %" idiom. The rail must
        // never reflow when a figure first appears — T11 fixed the 1 Hz repaint
        // as the tick made visible, and a layout that jumps under it is a
        // different thing entirely. It used to do that by holding the line's
        // row in the stat's own height, which left every stat without a sub —
        // four of the five, and all five before the first write — sitting high
        // in the rail. The sub now hangs below the stat, outside its height:
        // the rail centres label and figure, reserves the margin the sub
        // needs, and nothing moves when it appears (the tile's held line is
        // the same arrangement).
        property string sub: ""
        property color valueColor: ui.ink
        // The sub is outside the width too: it is wider than a small figure
        // ("1,000 commanded · 100%"), and would shove the burn figures along
        // as it appeared. It runs into the gap to the next stat instead.
        implicitWidth: statCol.implicitWidth
        implicitHeight: statCol.implicitHeight
        Column {
            id: statCol
            spacing: u(7)
            Micro { text: stat.label }
            NumUnit {
                value: stat.value
                unit: stat.unit
                size: 26
                unitSize: 13
                valueColor: stat.valueColor
            }
        }
        Text {
            id: statSub
            anchors.top: statCol.bottom
            anchors.topMargin: u(7)
            text: stat.sub
            font.family: ui.fontNum
            font.pixelSize: u(10)
            height: u(14)
            verticalAlignment: Text.AlignVCenter
            color: ui.muted
        }
    }

    // A titlebar button: a drawn icon on a pad the size of a Windows caption
    // button. The pad is inset and rounded so its hover fill never squares off
    // the window's own rounded corner.
    component TitleBtn: Rectangle {
        property alias kind: tbGlyph.kind
        property alias filled: tbGlyph.filled
        property bool danger: false
        // A held toggle (keep on top; compact, while compact): a raised pad
        // and an ink glyph. No accent — orange is for what MaxWarp does to
        // the sim, and pinning a window is not that.
        property bool held: false
        signal activated()
        width: u(44); height: u(32); radius: u(8)
        color: tbMa.containsMouse ? (danger ? "#C42B1C" : ui.surface2)
             : held ? ui.surface2 : "transparent"
        border.width: held && !(danger && tbMa.containsMouse) ? hairW : 0
        border.color: ui.hairline2
        Glyph {
            id: tbGlyph
            anchors.centerIn: parent
            tint: tbMa.containsMouse ? (parent.danger ? "#ffffff" : ui.ink)
                : parent.held ? ui.ink : ui.ink2
        }
        MouseArea {
            id: tbMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked: parent.activated()
        }
    }

    // ---------- the hero's parts, shared by the full window and the compact tile ----------
    // The master switch's button. What it means is told where the stage rail
    // uses it; the tile carries the same one, because the switch must never
    // be a mode change away.
    component KillBtn: Rectangle {
        id: kill
        readonly property color tone: Sim.masterAuto ? ui.accent : ui.ok
        readonly property color toneInk: Sim.masterAuto ? ui.accentInk : ui.ok
        implicitWidth: killText.implicitWidth + u(36)
        implicitHeight: killText.implicitHeight + u(20)
        radius: u(10)
        color: killMa.containsMouse ? tone : "transparent"
        border.color: killMa.containsMouse ? tone : mix(ui.bg, tone, 0.7)
        border.width: hairW
        Text {
            id: killText
            anchors.centerIn: parent
            text: Sim.masterAuto ? "Disengage" : "Engage"
            font.family: ui.fontUi
            font.pixelSize: u(13)
            font.weight: Font.DemiBold
            color: killMa.containsMouse ? "#ffffff" : kill.toneInk
        }
        MouseArea {
            id: killMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Sim.masterAuto ? Sim.disengage() : Sim.arm()
        }
    }

    component RateNumeral: Item {
        property int size: 96
        property int xSize: 40
        width: rateText.implicitWidth + rateX.implicitWidth + u(4)
        height: u(size) // line-height 1: the glyph box, not the font box
        Text {
            id: rateText
            anchors.verticalCenter: parent.verticalCenter
            text: fmtRate(Sim.simRate)
            font.family: ui.fontNum
            font.pixelSize: u(parent.size)
            font.weight: Font.Light
            font.letterSpacing: -0.04 * u(parent.size)
            // Held for a turn (T39): the numeral takes the
            // action colour for exactly the window's life.
            color: Sim.govWindowOpen ? ui.accent : ui.ink
        }
        Text {
            id: rateX
            anchors.baseline: rateText.baseline
            anchors.left: rateText.right
            anchors.leftMargin: u(4)
            text: "×"
            font.family: ui.fontNum
            font.pixelSize: u(parent.xSize)
            font.weight: Font.Light
            color: ui.muted
        }
    }

    // The ladder: eight rungs, 1× to 128×, its ends named.
    component RateLadder: Column {
        spacing: u(5)
        Row {
            id: pipRow
            spacing: u(4)
            Repeater {
                model: 8
                Rectangle {
                    // While a window holds the rate down, the
                    // cruise rate's pip stays as a ghost outline
                    // — the rung the restore returns to (T34).
                    readonly property bool lit:
                        Sim.simRate >= Math.pow(2, index) - 1e-9
                    readonly property bool ghost:
                        Sim.govWindowOpen && !lit
                        && Math.abs(Sim.govCruiseRate
                                    - Math.pow(2, index)) < 1e-6
                    width: u(16); height: u(5); radius: height / 2
                    color: lit ? ui.accent
                         : ghost ? "transparent" : ui.meterTrack
                    border.width: ghost ? hairW : 0
                    border.color: ui.accent
                }
            }
        }
        Item {
            width: pipRow.width
            height: u(10)
            Text {
                text: "1×"
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                font.family: ui.fontNum
                font.pixelSize: u(10)
                color: ui.muted
            }
            Text {
                text: "128×"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                font.family: ui.fontNum
                font.pixelSize: u(10)
                color: ui.muted
            }
        }
    }

    component EffectiveRate: Row {
        property int size: 12
        spacing: u(6)
        Text {
            text: "Effective rate"
            font.family: ui.fontUi
            font.pixelSize: u(parent.size)
            font.weight: Font.Medium
            color: ui.muted
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: Sim.effectiveRate > 0 ? Sim.effectiveRate.toFixed(2) + "×" : "—"
            font.family: ui.fontNum
            font.pixelSize: u(parent.size)
            font.weight: Font.DemiBold
            color: ui.ink
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // The held line (T34/T39): what the rate is held for and
    // what it returns to. Always rendered so the hero never
    // reflows when a window opens (the Stat.sub precedent).
    component HeldLine: Row {
        property int size: 12
        spacing: u(6)
        opacity: Sim.govWindowOpen ? 1 : 0
        Text {
            // The fix keeps its capitals: an identifier, not a label.
            text: Sim.govFix.length > 0
                  ? "Held for " + Sim.govFix : "Held"
            font.family: ui.fontUi
            font.pixelSize: u(parent.size)
            font.weight: Font.DemiBold
            color: ui.accent
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            // Only claim "+ locked" when it actually is.
            text: "returns to " + fmtRate(Sim.govCruiseRate) + "×"
                  + (root.plusLocked ? ", + locked" : "")
            font.family: ui.fontUi
            font.pixelSize: u(parent.size)
            font.weight: Font.Medium
            color: ui.accentInk
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // A stage's dot and halo on their own, for the tile's status phrase.
    component ToneDot: Item {
        id: td
        property string tone: "" // "ok" · "warn" · "accent" · "" (idle)
        width: u(8); height: u(8)
        Rectangle {
            anchors.centerIn: parent
            width: u(14); height: u(14); radius: width / 2
            color: td.tone === "ok" ? ui.okSoft : td.tone === "warn" ? ui.warnSoft
                 : td.tone === "accent" ? ui.accentSoft : "transparent"
        }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: td.tone === "ok" ? ui.ok : td.tone === "warn" ? ui.warn
                 : td.tone === "accent" ? ui.accent : ui.muted
        }
    }

    // One of the tile's two figures.
    component TileStat: Column {
        property string label
        property string value
        property color valueColor: ui.ink
        spacing: u(4)
        Micro { text: parent.label; font.pixelSize: u(11) }
        NumUnit {
            value: parent.value
            unit: "kg"
            size: 15
            unitSize: 10
            valueColor: parent.valueColor
        }
    }

    // ---------- settings controls (T36, #55 — sizes from the T34 mockup) ----------
    // A group: its heading over a hairline2 rule, then its rows.
    component SetGroup: ColumnLayout {
        property string title
        default property alias rows: rowsCol.data
        spacing: 0
        Text {
            text: parent.title
            font.family: ui.fontUi
            font.pixelSize: u(16)
            font.weight: Font.DemiBold
            color: ui.ink
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: u(10)
            height: hairW
            color: ui.hairline2
        }
        ColumnLayout {
            id: rowsCol
            Layout.fillWidth: true
            spacing: 0
        }
    }

    // A row: name + help at the left, the control(s) at the right, hairline
    // between rows (never above the first — the group rule is already there).
    component SetRow: Item {
        id: setRow
        property string name
        property string help
        default property alias controls: ctlRow.data
        readonly property bool first: parent && parent.children[0] === setRow
        Layout.fillWidth: true
        implicitHeight: Math.max(txtCol.implicitHeight, ctlRow.implicitHeight) + u(32)
        Rectangle {
            visible: !setRow.first
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: hairW
            color: ui.hairline
        }
        Column {
            id: txtCol
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.topMargin: u(16)
            width: Math.min(u(340), parent.width - ctlRow.implicitWidth - u(24))
            spacing: u(5)
            Text {
                text: setRow.name
                width: parent.width
                font.family: ui.fontUi
                font.pixelSize: u(13)
                font.weight: Font.DemiBold
                color: ui.ink
            }
            Text {
                text: setRow.help
                width: parent.width
                wrapMode: Text.WordWrap
                font.family: ui.fontUi
                font.pixelSize: u(12)
                lineHeight: 1.1 // ≈ CSS 1.5 on the 12px size: Qt scales the natural line box
                color: ui.muted
            }
        }
        Row {
            id: ctlRow
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: u(17)
            spacing: u(10)
        }
    }

    // Segmented control: UI labels, or mono when numeric; the chosen segment
    // is a raised thumb inset in a surface2 well. No accent here — orange is
    // for what MaxWarp does to the sim, and picking a theme is not that.
    component Seg: Rectangle {
        id: seg
        property var labels: []
        property int current: 0
        property bool numeric: false
        signal picked(int index)
        implicitWidth: segRow.implicitWidth + u(6)
        implicitHeight: segRow.implicitHeight + u(6)
        radius: u(10)
        color: ui.surface2
        Row {
            id: segRow
            anchors.centerIn: parent
            spacing: u(2)
            Repeater {
                model: seg.labels
                delegate: Rectangle {
                    id: segItem
                    required property int index
                    required property string modelData
                    readonly property bool on: index === seg.current
                    implicitWidth: segText.implicitWidth + u(26)
                    implicitHeight: segText.implicitHeight + u(12)
                    radius: u(7)
                    color: on ? ui.surface : "transparent"
                    border.width: on ? hairW : 0
                    border.color: ui.hairline2
                    Text {
                        id: segText
                        anchors.centerIn: parent
                        text: segItem.modelData
                        font.family: seg.numeric ? ui.fontNum : ui.fontUi
                        font.pixelSize: u(12)
                        font.weight: Font.DemiBold
                        color: segItem.on || segMa.containsMouse ? ui.ink : ui.ink2
                    }
                    MouseArea {
                        id: segMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: seg.picked(segItem.index)
                    }
                }
            }
        }
    }

    // On/off switch: accent when on — these are the governor's own switches,
    // and the accent is what the map reserves for its actions. A solid track
    // with a light thumb; an orange thumb on a dim track read as half on.
    component Toggle: Rectangle {
        id: sw
        property bool on: false
        signal toggled()
        implicitWidth: u(44)
        implicitHeight: u(24)
        radius: height / 2
        color: on ? ui.accent : ui.meterTrack
        border.color: on ? ui.accent : ui.hairline2
        border.width: hairW
        Rectangle {
            width: u(18); height: u(18); radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: sw.on ? sw.width - width - u(3) : u(3)
            color: sw.on ? "#FFF8F0" : ui.muted
            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.toggled()
        }
    }

    // Stepper end button: shared by both ends of a Stepper.
    component StpBtn: Rectangle {
        property alias kind: stpGlyph.kind
        signal hit()
        width: u(30); height: u(32)
        color: stpMa.containsMouse ? ui.surface2 : "transparent"
        Glyph {
            id: stpGlyph
            anchors.centerIn: parent
            width: u(14); height: u(14)
            tint: stpMa.containsMouse ? ui.ink : ui.ink2
        }
        MouseArea {
            id: stpMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.hit()
        }
    }

    // − value unit + : the value is the caller's already-formatted string; the
    // clamping lives in the setter behind it.
    component Stepper: Rectangle {
        id: stp
        property string value
        property string unit: ""
        signal minus()
        signal plus()
        implicitWidth: stpRow.implicitWidth
        implicitHeight: u(32)
        radius: u(10)
        color: ui.surface
        border.color: ui.hairline2
        border.width: hairW
        clip: true
        Row {
            id: stpRow
            StpBtn { kind: "minus"; onHit: stp.minus() }
            Item {
                width: Math.max(u(74), stpVal.implicitWidth + u(16)); height: stp.height
                Rectangle { anchors.left: parent.left; width: hairW; height: parent.height; color: ui.hairline2 }
                Rectangle { anchors.right: parent.right; width: hairW; height: parent.height; color: ui.hairline2 }
                Row {
                    id: stpVal
                    anchors.centerIn: parent
                    spacing: u(3)
                    Text {
                        id: stpValText
                        text: stp.value
                        font.family: ui.fontNum
                        font.pixelSize: u(14)
                        font.weight: Font.Medium
                        color: ui.ink
                    }
                    Text {
                        text: stp.unit
                        anchors.baseline: stpValText.baseline
                        font.family: ui.fontNum
                        font.pixelSize: u(10)
                        color: ui.muted
                    }
                }
            }
            StpBtn { kind: "plus"; onHit: stp.plus() }
        }
    }

    // One-line text field in the mono face; commits on Enter or focus-out.
    component Field: Rectangle {
        id: fld
        property alias text: fldInput.text
        property string placeholder: ""
        signal committed(string text)
        implicitWidth: u(200)
        implicitHeight: u(34)
        radius: u(10)
        color: ui.surface
        border.color: fldInput.activeFocus ? ui.ink2 : ui.hairline2
        border.width: hairW
        TextInput {
            id: fldInput
            anchors.fill: parent
            anchors.leftMargin: u(12)
            anchors.rightMargin: u(12)
            verticalAlignment: TextInput.AlignVCenter
            font.family: ui.fontNum
            font.pixelSize: u(13)
            font.weight: Font.Medium
            color: ui.ink
            selectionColor: ui.accentSoft
            selectedTextColor: ui.ink
            clip: true
            onEditingFinished: fld.committed(text)
            Text {
                visible: !fldInput.text.length && !fldInput.activeFocus
                anchors.verticalCenter: parent.verticalCenter
                text: fld.placeholder
                width: parent.width
                elide: Text.ElideRight
                font: fldInput.font
                color: ui.muted
            }
        }
    }

    // Small outline button, at the size of the controls it sits beside.
    component OutlineBtn: Rectangle {
        id: obtn
        property string label
        signal activated()
        implicitWidth: obtnText.implicitWidth + u(28)
        implicitHeight: obtnText.implicitHeight + u(16)
        radius: u(10)
        color: ui.surface
        border.color: obtnMa.containsMouse ? ui.ink2 : ui.hairline2
        border.width: hairW
        Text {
            id: obtnText
            anchors.centerIn: parent
            text: obtn.label
            font.family: ui.fontUi
            font.pixelSize: u(12)
            font.weight: Font.DemiBold
            color: obtnMa.containsMouse ? ui.ink : ui.ink2
        }
        MouseArea {
            id: obtnMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: obtn.activated()
        }
    }

    // The flight-plan status box (T38): route as the headline when a plan is
    // held, otherwise the plan word — NO IDENTITY · NOT FETCHED · FETCHING or
    // one of the failure words (NO SUCH USER · NO PLAN FILED · NO NETWORK ·
    // NO FIXES). The second line is always Sim.planDetail: count-and-time,
    // or what would change the word.
    component PlanBox: Rectangle {
        id: pb
        readonly property bool havePlan: Sim.planRoute.length > 0
        implicitWidth: Math.max(u(260), pbCol.implicitWidth + u(28))
        implicitHeight: pbCol.implicitHeight + u(24)
        radius: u(10)
        color: ui.surface
        border.color: ui.hairline
        border.width: hairW
        Column {
            id: pbCol
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: u(14)
            anchors.topMargin: u(12)
            spacing: u(7)
            Text {
                text: pb.havePlan ? Sim.planRoute : sc(Sim.planWord)
                font.family: ui.fontNum
                font.pixelSize: u(14)
                font.weight: Font.Medium
                color: pb.havePlan ? ui.ink : ui.muted
            }
            Text {
                text: Sim.planDetail
                font.family: ui.fontNum
                font.pixelSize: u(10)
                color: ui.muted
            }
        }
    }

    Shortcut { sequence: "Escape"; enabled: settingsOpen; onActivated: settingsOpen = false }

    // ---------- the window ----------
    Rectangle {
        id: chrome
        anchors.fill: parent
        color: ui.bg
        border.color: ui.hairline2
        border.width: hairW
        radius: maximized ? 0 : u(compactMode ? 12 : 14)
        clip: true

        ColumnLayout {
            visible: !compactMode
            anchors.fill: parent
            anchors.margins: hairW
            spacing: 0

            // ---------- titlebar ----------
            Item {
                id: titlebar
                Layout.fillWidth: true
                Layout.preferredHeight: u(48)

                DragHandler {
                    target: null
                    onActiveChanged: if (active) root.startSystemMove()
                }
                TapHandler {
                    onDoubleTapped: maximized ? root.showNormal() : root.showMaximized()
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: u(16)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: u(9)
                    // The mark carries the orange; the name is plain ink.
                    LogoMark { anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: "MaxWarp"
                        font.family: ui.fontUi
                        font.pixelSize: u(15)
                        font.weight: Font.DemiBold
                        font.letterSpacing: -0.01 * u(15)
                        color: ui.ink
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    // ‹ Settings: the page's name is the way back — the only
                    // way out of the settings page besides Esc.
                    Rectangle {
                        visible: settingsOpen
                        width: hairW; height: u(20)
                        color: ui.hairline2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Item {
                        visible: settingsOpen
                        width: backRow.implicitWidth
                        height: backRow.implicitHeight
                        anchors.verticalCenter: parent.verticalCenter
                        Row {
                            id: backRow
                            spacing: u(5)
                            Glyph {
                                kind: "back"
                                tint: backMa.containsMouse ? ui.ink : ui.ink2
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Settings"
                                font.family: ui.fontUi
                                font.pixelSize: u(13)
                                font.weight: Font.DemiBold
                                color: ui.ink
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            id: backMa
                            anchors.fill: parent
                            anchors.margins: -u(8)
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: settingsOpen = false
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: u(8)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: u(2)
                    // Settings sits where the theme glyph was (T34): theme
                    // moved into the page as a segmented control.
                    TitleBtn { kind: "settings"; visible: !settingsOpen; onActivated: settingsOpen = true }
                    // Keep on top, and compact (design/compact-mode). They act
                    // on the window, not the page, so they stay on the settings
                    // page; the gap after them divides MaxWarp's own controls
                    // from the three caption buttons.
                    TitleBtn { kind: "pin"; filled: pinned; held: pinned; onActivated: pinned = !pinned }
                    TitleBtn { kind: "inset"; onActivated: setCompact(true) }
                    Item { width: u(6); height: 1 }
                    TitleBtn { kind: "min"; onActivated: root.showMinimized() }
                    TitleBtn {
                        kind: "max"
                        onActivated: maximized ? root.showNormal() : root.showMaximized()
                    }
                    TitleBtn { kind: "close"; danger: true; onActivated: Qt.quit() }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: hairW
                    color: ui.hairline
                }
            }

            // ---------- stage rail ----------
            Item {
                visible: !settingsOpen
                Layout.fillWidth: true
                implicitHeight: railRow.implicitHeight + u(32)

                RowLayout {
                    id: railRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: u(28)
                    anchors.rightMargin: u(28)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: u(12)

                    Stage {
                        id: stLink
                        label: "Sim link"
                        word: linkWord
                        tone: linkWord === "CONNECTED" ? "ok"
                            : linkWord === "STALLED" ? "warn" : ""
                    }
                    Link { lit: stLink.tone === "ok" }
                    // The bridge is a prerequisite, not a feature (T18): with no
                    // in-sim module there is no core state to read or write, so it
                    // earns a stage of its own between the link and the aircraft.
                    // NO MODULE and NO FUEL VARS stay distinct — different problems,
                    // different fixes.
                    Stage {
                        id: stBridge
                        label: "Bridge"
                        word: Sim.bridgeWord
                        tone: Sim.bridgeUp ? "ok"
                            : Sim.bridgeWord === "LINKING" ? "" : "warn"
                    }
                    Link { lit: stBridge.tone === "ok" }
                    Stage {
                        id: stAircraft
                        label: "Aircraft"
                        word: Sim.sessionActive ? Sim.aircraftVariant : "SEARCHING"
                        tone: Sim.sessionActive ? "ok" : ""
                    }
                    Link { lit: stAircraft.tone === "ok" }
                    Stage {
                        // The R sub moved to the hero's effective-rate row
                        // (T34): the fifth stage takes the width it freed.
                        id: stCorrector
                        label: "Corrector"
                        word: Sim.correctorState
                        tone: correcting ? "ok"
                            : Sim.correctorState === "SUSPENDED" ? "warn" : ""
                    }
                    Link { lit: stCorrector.tone === "ok" }
                    // The governor's stage (T39, T34 variant A): a readout, not
                    // a control — the switch lives only in settings. Fixed words
                    // from the core; the fix and its angle ride the sub.
                    Stage {
                        label: "Governor"
                        word: Sim.govWord
                        sub: Sim.govSub
                        tone: Sim.govWord === "TURN" ? "accent"
                            : Sim.govWord === "ON PLAN" ? "ok" : ""
                    }

                    Item { Layout.fillWidth: true }

                    // The master switch (T10) is this button and nothing else.
                    // The AUTO chip that used to sit beside it showed one bit
                    // the screen already shows twice: the Corrector stage reads
                    // Off only when the switch is off, and this button offers
                    // the opposite action. It mirrors the switch it acts on —
                    // the action *available*, never the state you are in.
                    // Armed → orange Disengage; off → green Engage (T11).
                    // Re-arming stays a deliberate human click, per T10's
                    // sticky-OFF rule. Edges and text only until hovered.
                    KillBtn {}
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: hairW
                    color: ui.hairline
                }
            }

            // ---------- hero: sim rate ----------
            Item {
                visible: !settingsOpen
                Layout.fillWidth: true
                id: hero
                implicitHeight: heroRow.height + u(36)

                // − rate + sits on the window's centreline, which is also the
                // fuselage axis and the trim tank below it. The readouts hang
                // off its right rather than sharing the centring, so the
                // numeral no longer drifts left as the held line grows.
                Row {
                    id: heroRow
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: u(28)
                    spacing: u(24)

                    StepBtn {
                        kind: "minus"
                        anchors.verticalCenter: parent.verticalCenter
                        onStepped: Sim.rateDown()
                    }

                    RateNumeral {}

                    StepBtn {
                        kind: "plus"
                        locked: root.plusLocked
                        anchors.verticalCenter: parent.verticalCenter
                        onStepped: Sim.rateUp()
                    }
                }

                Column {
                    anchors.left: heroRow.right
                    anchors.leftMargin: u(36)
                    anchors.verticalCenter: heroRow.verticalCenter
                    spacing: u(9)
                    Micro { text: "Sim rate" }
                    RateLadder {}
                    EffectiveRate {}
                    HeldLine {}
                }
            }

            // ---------- planform ----------
            Item {
                visible: !settingsOpen
                id: planform
                Layout.fillWidth: true
                implicitHeight: tankRow.implicitHeight + u(18) + spine.implicitHeight + u(36)

                // T22 (#30): the centre tank is drawn where it physically is —
                // in the wing box, between the inners — so on a -200 the
                // fuselage column widens from a hairline into a real card and
                // the wing cards give up ~12% of their width to it. That
                // collapses the centreline stack back to Trim alone, which is
                // what makes the six-tank screen fit the same window the
                // five-tank one already fits (T14 found it clipped by ~187
                // units when Centre and Trim stacked). The -300 populates no
                // centre slot, so it renders exactly as it did before.
                readonly property bool centreInBox: root.sixTank
                readonly property real midUnits: centreInBox ? 1.35 : 0.6
                // The outer boxes hold the shortest numbers but the same
                // furniture, so at five columns they were the first to crowd —
                // widened until a brim-full "942 gal · 100%" clears the edge.
                readonly property real outerUnits: centreInBox ? 1.2 : 1.0
                readonly property real avail: width - 2 * u(40) - 4 * u(18)
                function cw(w) {
                    return Math.floor(avail * w / (2 * outerUnits + 2.7 + midUnits))
                }
                // Centre stands proud of the wing cards rather than sitting
                // flush, so the wing cards must stop stretching to the row —
                // otherwise they would all grow with it.
                readonly property int wingAlign: Qt.AlignVCenter

                RowLayout {
                    id: tankRow
                    anchors.top: parent.top
                    anchors.topMargin: u(26)
                    anchors.left: parent.left
                    anchors.leftMargin: u(40)
                    anchors.right: parent.right
                    anchors.rightMargin: u(40)
                    spacing: u(18)

                    TankCard {
                        label: "Left outer"; slot: 2
                        Layout.preferredWidth: planform.cw(planform.outerUnits)
                        Layout.fillHeight: !planform.centreInBox
                        Layout.alignment: planform.wingAlign
                    }
                    TankCard {
                        label: "Left inner"; slot: 0
                        Layout.preferredWidth: planform.cw(1.35)
                        Layout.fillHeight: !planform.centreInBox
                        Layout.alignment: planform.wingAlign
                    }
                    ColumnLayout {
                        Layout.preferredWidth: planform.cw(planform.midUnits)
                        Layout.fillHeight: true
                        spacing: u(8)
                        TankCard {
                            visible: planform.centreInBox
                            label: "Center"; slot: 4
                            // The largest tank aboard (10,735 gal), so it stands
                            // proud of the wing cards rather than sitting flush.
                            gaugeH: 106
                            Layout.fillWidth: true
                            Layout.alignment: planform.wingAlign
                        }
                        Rectangle {
                            visible: !planform.centreInBox
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillHeight: true
                            width: hairW
                            color: ui.hairline2
                        }
                        Micro {
                            // With a card in the wing box the card *is* the
                            // fuselage marker, and the stage rail already names
                            // the variant — so the centreline label goes, and
                            // the wing row keeps exactly the -300's height.
                            visible: !planform.centreInBox
                            Layout.alignment: Qt.AlignHCenter
                            Layout.bottomMargin: u(6)
                            font.pixelSize: u(11)
                            text: Sim.aircraftVariant.length > 0 ? Sim.aircraftVariant : "A330"
                        }
                    }
                    TankCard {
                        label: "Right inner"; slot: 1
                        Layout.preferredWidth: planform.cw(1.35)
                        Layout.fillHeight: !planform.centreInBox
                        Layout.alignment: planform.wingAlign
                    }
                    TankCard {
                        label: "Right outer"; slot: 3
                        Layout.preferredWidth: planform.cw(planform.outerUnits)
                        Layout.fillHeight: !planform.centreInBox
                        Layout.alignment: planform.wingAlign
                    }
                }

                // Fuselage axis (T11, refined by T22). Trim fuel sits on the
                // aircraft's centreline, aft in the tail, so it hangs below the
                // wing box on that axis. Centre used to stack here too, forward
                // of Trim — but the centre tank is physically *in* the wing box,
                // so T22 moved it into the row above, where it belongs and where
                // it costs no height. On a -200 this axis is Trim alone; on a
                // -300, which populates no centre slot, it always was.
                ColumnLayout {
                    id: spine
                    anchors.top: tankRow.bottom
                    anchors.topMargin: u(18)
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: u(12)

                    TankCard {
                        label: "Trim"; slot: 5; showTag: true
                        // 1,609 gal against the mains' 10,848 — the smallest
                        // tank aboard, so the shortest box. Only worth saying on
                        // a -200, where there is a bigger box to say it against.
                        gaugeH: planform.centreInBox ? 52 : 86
                        Layout.preferredWidth: u(300)
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }

            Item { Layout.fillHeight: true; visible: !settingsOpen }

            // ---------- bottom rail ----------
            Item {
                visible: !settingsOpen
                Layout.fillWidth: true
                // The height the rail has always had: label and figure, and
                // above and below them room for a sub line (7 + 14) with a
                // little clear of the hairline.
                implicitHeight: statRow.implicitHeight + u(36) + u(7) + u(14)

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: hairW
                    color: ui.hairline
                }

                RowLayout {
                    id: statRow
                    anchors.left: parent.left
                    anchors.leftMargin: u(32)
                    anchors.right: parent.right
                    anchors.rightMargin: u(32)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: u(46)

                    Stat {
                        label: "Fuel on board"
                        value: fmtGroup(Sim.totalKg)
                        unit: "kg"
                    }
                    // T19: the headline is what the tanks actually gave up beyond
                    // their natural drain — measured, never commanded. Commanded
                    // rides underneath rather than being dropped, because a gap
                    // between the two is the single most diagnostic thing on this
                    // screen: for the whole of T13's cruise it was the difference
                    // between "531 gal removed" and none.
                    Stat {
                        label: "Removed this session"
                        value: Sim.removedRealisedKg >= 0.5
                               ? fmtGroup(-Sim.removedRealisedKg) : "0"
                        unit: "kg"
                        valueColor: ui.accentInk
                        sub: Sim.removedCommandedKg >= 0.5
                             ? fmtGroup(Sim.removedCommandedKg) + " commanded"
                               + " · " + fmtRealisedPct()
                             : ""
                    }
                    Stat {
                        label: "Observed burn"
                        value: fmtTph(Sim.burnObservedKg)
                        unit: "t/h"
                    }
                    Stat {
                        label: "Effective burn"
                        value: fmtTph(Sim.burnEffectiveKg)
                        unit: "t/h"
                    }
                    Item { Layout.fillWidth: true }
                    Stat {
                        label: "Elapsed"
                        value: fmtHMS(Sim.elapsedSeconds)
                    }
                }
            }

            // ---------- settings page (T34 variant A · T36, #55) ----------
            // The whole window becomes the page: one 640-unit column, three
            // groups, the event line still visible at its foot. Every control
            // writes straight through to Sim's persisted setting or Theme.mode.
            Flickable {
                id: settingsPage
                visible: settingsOpen
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: setCol.implicitHeight + u(60)
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                ColumnLayout {
                    id: setCol
                    width: Math.min(u(640), parent.width - u(64))
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: u(34)
                    spacing: u(30)

                    SetGroup {
                        title: "Appearance"
                        SetRow {
                            name: "Theme"
                            help: "System follows Windows. The window chrome is MaxWarp’s own either way."
                            Seg {
                                labels: ["System", "Light", "Dark"]
                                current: Theme.mode === "light" ? 1 : Theme.mode === "dark" ? 2 : 0
                                onPicked: (i) => Theme.mode = ["system", "light", "dark"][i]
                            }
                        }
                    }

                    SetGroup {
                        title: "Turn governor"
                        SetRow {
                            name: "Turn governor"
                            help: "Slow the sim to the turn rate ahead of each planned turn, and hand your rate back once the turn is flown. Independent of the corrector’s master switch."
                            Toggle {
                                on: Sim.governorEnabled
                                onToggled: Sim.governorEnabled = !Sim.governorEnabled
                            }
                        }
                        SetRow {
                            name: "Turn rate"
                            help: "The rate held through a turn. The governor only ever lowers to it, and never raises above the rate you chose."
                            Seg {
                                labels: ["1×", "2×", "4×"]
                                numeric: true
                                current: Sim.turnRate >= 4 ? 2 : Sim.turnRate >= 2 ? 1 : 0
                                onPicked: (i) => Sim.turnRate = [1, 2, 4][i]
                            }
                        }
                        SetRow {
                            name: "Angle threshold"
                            help: "A fix whose course change is smaller than this is not a turn: no window is predicted for it and no bank at it opens one. 0–180°."
                            Stepper {
                                value: String(Math.round(Sim.angleThresholdDeg))
                                unit: "°"
                                onMinus: Sim.angleThresholdDeg = Sim.angleThresholdDeg - 1
                                onPlus: Sim.angleThresholdDeg = Sim.angleThresholdDeg + 1
                            }
                        }
                        SetRow {
                            name: "Lead margin"
                            help: "Added ahead of the predicted roll-in point, on top of the allowance for the ticks the sim rate compresses into real time."
                            Stepper {
                                value: Sim.marginNm.toFixed(1)
                                unit: "nm"
                                onMinus: Sim.marginNm = Sim.marginNm - 0.5
                                onPlus: Sim.marginNm = Sim.marginNm + 0.5
                            }
                        }
                        SetRow {
                            name: "Sensed turn without a plan"
                            help: "With no plan loaded, or off plan, open a window when the aircraft banks. There is no lead — by the time the bank is seen the turn has begun."
                            Toggle {
                                on: Sim.sensedTurnSource
                                onToggled: Sim.sensedTurnSource = !Sim.sensedTurnSource
                            }
                        }
                    }

                    SetGroup {
                        title: "SimBrief"
                        SetRow {
                            name: "SimBrief identity"
                            help: "Your SimBrief username, or your numeric pilot ID. All digits is read as an ID; anything else as a username."
                            Field {
                                text: Sim.simbriefIdentity
                                placeholder: "username or ID"
                                onCommitted: (t) => Sim.simbriefIdentity = t
                            }
                        }
                        SetRow {
                            name: "Flight plan"
                            help: "Fetched when a pairing locks and whenever you press refresh. Never polled — MaxWarp does not watch SimBrief in the background."
                            PlanBox {}
                            OutlineBtn { label: "Refresh"; onActivated: Sim.refreshPlan() }
                        }
                    }
                }
            }

            // ---------- last-event line (T10; styled properly in round 2) ----------
            Item {
                Layout.fillWidth: true
                implicitHeight: u(36)

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: hairW
                    color: ui.hairline
                }

                RowLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: u(32)
                    anchors.right: parent.right
                    anchors.rightMargin: u(32)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: u(12)

                    Micro { text: "Last event" }
                    Text {
                        visible: Sim.lastEventTime.length > 0
                        text: Sim.lastEventTime
                        font.family: ui.fontNum
                        font.pixelSize: u(11)
                        color: ui.muted
                    }
                    Text {
                        Layout.fillWidth: true
                        text: Sim.lastEvent.length > 0 ? Sim.lastEvent : "—"
                        font.family: ui.fontUi
                        font.pixelSize: u(12)
                        color: ui.ink2
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // ---------- the compact tile (design/compact-mode, variant B) ----------
        // The hero cut out of the full window, with the status phrase for a
        // rail, two figures and the master switch. No tanks, no settings, no
        // event line: the inset button is the way back to all of them.
        ColumnLayout {
            visible: compactMode
            anchors.fill: parent
            anchors.margins: hairW
            spacing: 0

            // The whole tile is its own drag handle; the buttons take their
            // presses first.
            DragHandler {
                target: null
                onActiveChanged: if (active) root.startSystemMove()
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: u(34)

                Row {
                    id: tileCtl
                    anchors.right: parent.right
                    anchors.rightMargin: u(4)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: u(2)
                    TitleBtn {
                        width: u(28); height: u(26); radius: u(7)
                        kind: "pin"; filled: pinned; held: pinned
                        onActivated: pinned = !pinned
                    }
                    // Held: compact is the state the window is in.
                    TitleBtn {
                        width: u(28); height: u(26); radius: u(7)
                        kind: "inset"; held: true
                        onActivated: setCompact(false)
                    }
                    TitleBtn {
                        width: u(28); height: u(26); radius: u(7)
                        kind: "close"; danger: true
                        onActivated: Qt.quit()
                    }
                }
                RowLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: u(10)
                    anchors.right: tileCtl.left
                    anchors.rightMargin: u(4)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: u(7)
                    LogoMark { size: u(16) }
                    ToneDot { tone: phrase.tone }
                    // 12, not the rail's 15: the longest phrases ("Sim link
                    // connecting", "Bridge no fuel vars") must fit unelided
                    // beside three buttons.
                    Text {
                        Layout.fillWidth: true
                        text: phrase.text
                        font.family: ui.fontUi
                        font.pixelSize: u(12)
                        font.weight: Font.DemiBold
                        color: phrase.tone === "accent" ? ui.accent : ui.ink
                        elide: Text.ElideRight
                    }
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: hairW
                    color: ui.hairline
                }
            }

            // The rate, its ladder and the effective rate sit centred between
            // the titlebar and the figures. The held line still must not
            // reflow anything when a window opens, but reserving its row in
            // the column — as the full window's hero does, where the column
            // hangs beside the numeral and a blank last row costs nothing —
            // left this block visibly high, with a dead band under it for
            // every minute no turn is held. So here it hangs below the
            // column, out of the flow, in the margin the centring leaves.
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitHeight: tileHero.implicitHeight
                                + 2 * (u(9) + tileHeld.implicitHeight + u(4))
                Column {
                    id: tileHero
                    anchors.centerIn: parent
                    // The numeral's box stands taller above its glyph than
                    // the last line does below its text: optically level.
                    anchors.verticalCenterOffset: -u(3)
                    spacing: u(9)
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: u(10)
                        StepBtn {
                            width: u(32); height: u(32); radius: u(8); glyphSize: 14
                            kind: "minus"
                            anchors.verticalCenter: parent.verticalCenter
                            onStepped: Sim.rateDown()
                        }
                        RateNumeral { size: 56; xSize: 24 }
                        StepBtn {
                            width: u(32); height: u(32); radius: u(8); glyphSize: 14
                            kind: "plus"
                            locked: root.plusLocked
                            anchors.verticalCenter: parent.verticalCenter
                            onStepped: Sim.rateUp()
                        }
                    }
                    RateLadder { anchors.horizontalCenter: parent.horizontalCenter }
                    EffectiveRate { size: 11; anchors.horizontalCenter: parent.horizontalCenter }
                }
                HeldLine {
                    id: tileHeld
                    size: 11
                    anchors.top: tileHero.bottom
                    anchors.topMargin: u(9)
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            Rectangle { Layout.fillWidth: true; height: hairW; color: ui.hairline }
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: tileFob.implicitHeight + u(20)
                    TileStat {
                        id: tileFob
                        x: u(12); y: u(10)
                        label: "Fuel on board"
                        value: fmtGroup(Sim.totalKg)
                    }
                }
                Rectangle { Layout.fillHeight: true; width: hairW; color: ui.hairline }
                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: tileRem.implicitHeight + u(20)
                    // Realised, never commanded — the full window's headline (T19).
                    TileStat {
                        id: tileRem
                        x: u(12); y: u(10)
                        label: "Removed"
                        value: Sim.removedRealisedKg >= 0.5
                               ? fmtGroup(-Sim.removedRealisedKg) : "0"
                        valueColor: ui.accentInk
                    }
                }
            }
            KillBtn {
                Layout.fillWidth: true
                Layout.margins: u(12)
            }
        }
    }

    // ---------- frameless-window resize grips ----------
    component Grip: MouseArea {
        property int edges
        visible: !maximized
        z: 100
        acceptedButtons: Qt.LeftButton
        onPressed: root.startSystemResize(edges)
    }
    Grip { edges: Qt.LeftEdge; cursorShape: Qt.SizeHorCursor
           anchors { left: parent.left; top: parent.top; bottom: parent.bottom
                     topMargin: 12; bottomMargin: 12 } width: 6 }
    Grip { edges: Qt.RightEdge; cursorShape: Qt.SizeHorCursor
           anchors { right: parent.right; top: parent.top; bottom: parent.bottom
                     topMargin: 12; bottomMargin: 12 } width: 6 }
    Grip { edges: Qt.TopEdge; cursorShape: Qt.SizeVerCursor
           anchors { top: parent.top; left: parent.left; right: parent.right
                     leftMargin: 12; rightMargin: 12 } height: 6 }
    Grip { edges: Qt.BottomEdge; cursorShape: Qt.SizeVerCursor
           anchors { bottom: parent.bottom; left: parent.left; right: parent.right
                     leftMargin: 12; rightMargin: 12 } height: 6 }
    Grip { edges: Qt.TopEdge | Qt.LeftEdge; cursorShape: Qt.SizeFDiagCursor
           anchors { top: parent.top; left: parent.left } width: 12; height: 12 }
    Grip { edges: Qt.TopEdge | Qt.RightEdge; cursorShape: Qt.SizeBDiagCursor
           anchors { top: parent.top; right: parent.right } width: 12; height: 12 }
    Grip { edges: Qt.BottomEdge | Qt.LeftEdge; cursorShape: Qt.SizeBDiagCursor
           anchors { bottom: parent.bottom; left: parent.left } width: 12; height: 12 }
    Grip { edges: Qt.BottomEdge | Qt.RightEdge; cursorShape: Qt.SizeFDiagCursor
           anchors { bottom: parent.bottom; right: parent.right } width: 12; height: 12 }
}
