pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import "IconGlyphs.js" as IconGlyphs

// A named icon from IconGlyphs. It draws the icon font's glyph when the font
// has one, and a built-in drawing otherwise.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string name: ""
    property string glyph: IconGlyphs.glyph(name)
    property string fontFamily: tokens.iconFontFamily
    property color color: tokens.foreground
    property real iconSize: 18
    readonly property bool fontGlyphAvailable: FontCatalog.supports(fontFamily, glyph)

    implicitWidth: iconSize
    implicitHeight: iconSize
    Accessible.ignored: true

    Component.onCompleted: FontCatalog.ensureCoverage(fontFamily)
    onFontFamilyChanged: FontCatalog.ensureCoverage(fontFamily)

    Text {
        anchors.centerIn: parent
        visible: root.fontGlyphAvailable
        text: root.glyph
        color: root.color
        font.family: root.fontFamily
        font.pixelSize: root.iconSize
        font.weight: Font.DemiBold
    }

    Canvas {
        id: drawing
        anchors.fill: parent
        visible: !root.fontGlyphAvailable
        onPaint: {
            const c = getContext("2d");
            c.clearRect(0, 0, width, height);
            c.save();
            c.scale(width / 24, height / 24);
            c.strokeStyle = String(root.color);
            c.fillStyle = String(root.color);
            c.lineWidth = 2;
            c.lineCap = "round";
            c.lineJoin = "round";
            function lines(points) {
                c.beginPath();
                c.moveTo(points[0], points[1]);
                for (let i = 2; i < points.length; i += 2)
                    c.lineTo(points[i], points[i + 1]);
                c.stroke();
            }
            function circle(x, y, radius) {
                c.beginPath();
                c.arc(x, y, radius, 0, 2 * Math.PI);
                c.stroke();
            }
            // State variants share their family's drawing.
            const battery = /^battery-(charging-)?(\d+)$/.exec(root.name);
            const family = battery ? "battery" : root.name.replace(/^(wifi|bluetooth)-.*/, "$1");
            switch (family) {
            case "wifi":
                {
                    // Arcs beyond the signal level are faint.
                    const levels = {
                        "wifi-weak": 1,
                        "wifi-fair": 2,
                        "wifi-disconnected": 0
                    };
                    const level = levels[root.name] ?? 3;
                    [5, 10, 15].forEach((radius, index) => {
                        c.globalAlpha = index < level ? 1 : 0.3;
                        c.beginPath();
                        c.arc(12, 19, radius, 3.9, 5.53);
                        c.stroke();
                    });
                    c.globalAlpha = 1;
                    circle(12, 19, 1);
                    if (root.name === "wifi-off")
                        lines([4, 4, 20, 20]);
                    break;
                }
            case "bluetooth":
                lines([7, 7, 17, 17, 12, 22, 12, 2, 17, 7, 7, 17]);
                if (root.name === "bluetooth-off")
                    lines([4, 4, 20, 20]);
                break;
            case "volume-low":
            case "volume-medium":
            case "volume":
            case "mute":
                lines([4, 9, 8, 9, 13, 5, 13, 19, 8, 15, 4, 15, 4, 9]);
                if (root.name === "mute") {
                    lines([17, 9, 22, 15]);
                    lines([22, 9, 17, 15]);
                } else {
                    c.beginPath();
                    c.arc(14, 12, root.name === "volume-low" ? 4 : root.name === "volume-medium" ? 6 : 8, -0.9, 0.9);
                    c.stroke();
                }
                break;
            case "brightness":
                circle(12, 12, 4);
                for (let angle = 0; angle < 8; ++angle) {
                    const theta = angle * Math.PI / 4;
                    const dx = Math.cos(theta);
                    const dy = Math.sin(theta);
                    lines([12 + 7 * dx, 12 + 7 * dy, 12 + 10 * dx, 12 + 10 * dy]);
                }
                break;
            case "mic":
            case "mic-mute":
                c.strokeRect(9, 3, 6, 12);
                c.beginPath();
                c.arc(12, 11, 7, 0, Math.PI);
                c.stroke();
                lines([12, 18, 12, 21]);
                lines([8, 21, 16, 21]);
                if (root.name === "mic-mute")
                    lines([4, 20, 20, 4]);
                break;
            case "headphones":
                c.beginPath();
                c.arc(12, 12, 9, Math.PI, 2 * Math.PI);
                c.stroke();
                c.strokeRect(3, 12, 4, 9);
                c.strokeRect(17, 12, 4, 9);
                break;
            case "mouse":
                c.strokeRect(6, 2, 12, 20);
                lines([12, 2, 12, 9, 18, 9]);
                break;
            case "keyboard":
                c.strokeRect(2, 5, 20, 14);
                lines([6, 10, 18, 10]);
                lines([6, 14, 18, 14]);
                break;
            case "speaker":
            case "device":
                c.strokeRect(6, 2, 12, 20);
                circle(12, 15, 3);
                circle(12, 7, 1);
                break;
            case "bell":
                c.beginPath();
                c.arc(12, 9, 6, Math.PI, 2 * Math.PI);
                c.stroke();
                lines([6, 9, 6, 15, 3, 18, 21, 18, 18, 15, 18, 9]);
                lines([10, 21, 14, 21]);
                break;
            case "power":
                lines([12, 2, 12, 11]);
                c.beginPath();
                c.arc(12, 12, 9, -2.3, Math.PI + 2.3);
                c.stroke();
                break;
            case "check":
                lines([4, 12, 9, 17, 20, 6]);
                break;
            case "close":
                lines([5, 5, 19, 19]);
                lines([19, 5, 5, 19]);
                break;
            case "chevron":
                lines([9, 5, 16, 12, 9, 19]);
                break;
            case "lock":
                c.strokeRect(5, 10, 14, 11);
                c.beginPath();
                c.arc(12, 10, 4, Math.PI, 2 * Math.PI);
                c.stroke();
                break;
            case "battery":
                c.strokeRect(2, 5, 18, 14);
                c.fillRect(5, 8, battery ? 12 * Number(battery[2]) / 100 : 11, 8);
                c.fillRect(21, 9, 2, 6);
                if (battery && battery[1])
                    lines([12, 1, 9, 12, 15, 12, 12, 23]);
                break;
            case "wired":
                lines([4, 4, 20, 4, 20, 16, 4, 16, 4, 4]);
                lines([12, 16, 12, 21]);
                break;
            case "more":
                for (let x = 5; x < 22; x += 7)
                    circle(x, 12, 1);
                break;
            case "error":
                lines([12, 3, 22, 21, 2, 21, 12, 3]);
                lines([12, 9, 12, 15]);
                circle(12, 18, 0.5);
                break;
            case "image":
                c.strokeRect(2, 3, 20, 18);
                circle(8, 9, 2);
                lines([2, 18, 8, 13, 12, 16, 16, 11, 22, 17]);
                break;
            case "refresh":
            case "restart":
                c.beginPath();
                c.arc(12, 12, 8, -1, 4.2);
                c.stroke();
                lines([4, 4, 4, 11, 11, 11]);
                break;
            case "logout":
                lines([10, 3, 4, 3, 4, 21, 10, 21]);
                lines([12, 12, 21, 12, 17, 8]);
                lines([21, 12, 17, 16]);
                break;
            case "search":
                circle(10, 10, 6);
                lines([15, 15, 21, 21]);
                break;
            case "undo":
                lines([9, 4, 4, 9, 9, 14]);
                c.beginPath();
                c.moveTo(4, 9);
                c.lineTo(14, 9);
                c.arc(14, 14.5, 5.5, -Math.PI / 2, Math.PI / 2);
                c.lineTo(8, 20);
                c.stroke();
                break;
            case "palette":
                circle(12, 12, 9);
                circle(8, 10, 1);
                circle(12, 7, 1);
                circle(16, 10, 1);
                break;
            case "dock":
                c.strokeRect(3, 4, 18, 16);
                lines([3, 9, 21, 9]);
                break;
            case "workspaces":
                lines([3, 12, 9, 12]);
                circle(14, 12, 1);
                circle(19, 12, 1);
                break;
            case "corner":
                c.beginPath();
                c.moveTo(4, 20);
                c.lineTo(4, 13);
                c.arcTo(4, 4, 13, 4, 9);
                c.lineTo(20, 4);
                c.stroke();
                break;
            case "motion":
                c.beginPath();
                c.moveTo(2, 12);
                c.bezierCurveTo(5, 3, 9, 3, 12, 12);
                c.bezierCurveTo(15, 21, 19, 21, 22, 12);
                c.stroke();
                break;
            case "bug":
                c.beginPath();
                c.ellipse(7, 6, 10, 15);
                c.stroke();
                lines([12, 9, 12, 21]);
                lines([3, 13, 7, 13]);
                lines([17, 13, 21, 13]);
                lines([4, 6, 7, 8]);
                lines([20, 6, 17, 8]);
                lines([4, 20, 7, 18]);
                lines([20, 20, 17, 18]);
                break;
            default:
                c.strokeRect(4, 4, 16, 16);
                lines([8, 8, 16, 16]);
                break;
            }
            c.restore();
        }
        Connections {
            target: root
            function onNameChanged(): void {
                drawing.requestPaint();
            }
            function onColorChanged(): void {
                drawing.requestPaint();
            }
        }
    }
}
