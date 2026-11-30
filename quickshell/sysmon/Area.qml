import QtQuick
import "../common"

// The sysmon's graphs: the history as a smooth curve (a 3-point average, then a Catmull-Rom
// spline) filled in the style of Settings > Graphs (Prefs.gstyle, as GraphFill) at its strength:
//   flat  one colour, no line        tone  accent2 at the top into accent      fade  accent into nothing
//   led   4px rows with 2px gaps     cap   40% body with a bright 3px edge
Canvas {
    id: root

    property var values: []
    property real max: 100      // 0 = scale to the largest value
    readonly property string look: Prefs.gstyle
    readonly property real strength: Prefs.gs / 100
    readonly property color accent: Theme.accent
    readonly property color accent2: Theme.accent2

    onValuesChanged: requestPaint()
    onLookChanged: requestPaint()
    onStrengthChanged: requestPaint()
    onAccentChanged: requestPaint()
    onAccent2Changed: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function rgba(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const v = values, n = v.length;
        if (n < 2 || width <= 0 || height <= 0)
            return;
        const top = max > 0 ? max : Math.max(0.001, ...v);
        const s = v.map((x, i) => (v[Math.max(0, i - 1)] + 2 * x + v[Math.min(n - 1, i + 1)]) / 4);
        const p = s.map((x, i) => [i / (n - 1) * width, height - 1 - Math.max(0, Math.min(1, x / top)) * (height - 2)]);
        const curve = () => {
            ctx.moveTo(p[0][0], p[0][1]);
            for (let i = 0; i < n - 1; i++) {
                const a = p[Math.max(0, i - 1)], b = p[i], c = p[i + 1], d = p[Math.min(n - 1, i + 2)];
                ctx.bezierCurveTo(b[0] + (c[0] - a[0]) / 6, b[1] + (c[1] - a[1]) / 6,
                    c[0] - (d[0] - b[0]) / 6, c[1] - (d[1] - b[1]) / 6, c[0], c[1]);
            }
        };
        const k = strength;

        // the area under the curve
        ctx.beginPath();
        curve();
        ctx.lineTo(width, height);
        ctx.lineTo(0, height);
        ctx.closePath();
        if (look === "led") {
            ctx.save();
            ctx.clip();
            ctx.fillStyle = rgba(accent, k);
            for (let y = height - 4; y > -4; y -= 6)
                ctx.fillRect(0, y, width, 4);
            ctx.restore();
        } else {
            if (look === "tone" || look === "fade") {
                const g = ctx.createLinearGradient(0, 0, 0, height);
                g.addColorStop(0, look === "tone" ? rgba(accent2, k) : rgba(accent, k));
                g.addColorStop(1, look === "tone" ? rgba(accent, k) : rgba(accent, 0));
                ctx.fillStyle = g;
            } else {
                ctx.fillStyle = look === "cap" ? rgba(accent, 0.4 * k) : rgba(accent, k);
            }
            ctx.fill();
        }

        // the bright edge on top (flat and led are solid shapes without one)
        if (look === "flat" || look === "led")
            return;
        ctx.beginPath();
        curve();
        ctx.strokeStyle = rgba(accent, Math.min(1, k + 0.1));
        ctx.lineWidth = look === "cap" ? 3 : 1.5;
        ctx.stroke();
    }
}
