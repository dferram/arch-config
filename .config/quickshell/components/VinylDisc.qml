import QtQuick
import Qt5Compat.GraphicalEffects

// Skeuomorphic vinyl disc inside a rounded housing.
// Shows the track artwork as the record's center label when artUrl is set,
// and spins the label while `spinning` is true.
Item {
    id: root

    property bool isRetro: false
    property bool isLight: false
    property string artUrl: ""
    property string fallbackArtUrl: ""
    property bool spinning: false
    property real labelRatio: 0.48
    readonly property bool hasArt: (artSpin.aOnTop && imgA.status === Image.Ready) ||
                                   (!artSpin.aOnTop && imgB.status === Image.Ready)

    Rectangle {
        id: vinylHousing
        anchors.fill: parent
        radius: root.isRetro ? 11 : 14
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.isRetro ? (root.isLight ? "#cbd5e1" : "#161e2b") : Qt.rgba(1, 1, 1, 0.06) }
            GradientStop { position: 1.0; color: root.isRetro ? (root.isLight ? "#94a3b8" : "#080b10") : Qt.rgba(0, 0, 0, 0.25) }
        }
        border.color: root.isRetro ? (root.isLight ? "#64748b" : "#334155") : Qt.rgba(255, 255, 255, 0.12)
        border.width: root.isRetro ? 1.2 : 1
        clip: true

        Canvas {
            id: vinylCanvas
            anchors.fill: parent
            antialiasing: true
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                let w = width;
                let h = height;
                ctx.clearRect(0, 0, w, h);
                let cx = w / 2;
                let cy = h / 2;
                let r = Math.min(w, h) / 2 - 9;
                if (r <= 10) return;

                // 1. Soft 3D drop shadow under the disc
                let sh = ctx.createRadialGradient(cx, cy + 3, r * 0.72, cx, cy + 3, r + 5);
                sh.addColorStop(0.0, "rgba(0, 0, 0, 0.65)");
                sh.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
                ctx.fillStyle = sh;
                ctx.beginPath();
                ctx.arc(cx, cy + 3, r + 5, 0, Math.PI * 2);
                ctx.fill();

                // 2. Main vinyl body
                let bg = ctx.createRadialGradient(cx - r * 0.25, cy - r * 0.25, r * 0.1, cx, cy, r);
                bg.addColorStop(0.0, "#242933");
                bg.addColorStop(0.55, "#11141a");
                bg.addColorStop(0.96, "#080a0e");
                bg.addColorStop(1.0, "#2b323f");
                ctx.fillStyle = bg;
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.fill();

                // 3. Anisotropic diagonal light sheen (real vinyl reflection)
                ctx.save();
                ctx.beginPath();
                ctx.arc(cx, cy, r - 1, 0, Math.PI * 2);
                ctx.clip();

                for (let k = 0; k < 2; k++) {
                    let baseAngle = k === 0 ? -Math.PI * 0.72 : Math.PI * 0.28;
                    let sheen = ctx.createLinearGradient(
                        cx + Math.cos(baseAngle) * r,
                        cy + Math.sin(baseAngle) * r,
                        cx, cy
                    );
                    sheen.addColorStop(0.0, "rgba(255, 255, 255, 0.16)");
                    sheen.addColorStop(0.6, "rgba(190, 220, 255, 0.05)");
                    sheen.addColorStop(1.0, "rgba(255, 255, 255, 0.0)");
                    ctx.fillStyle = sheen;
                    ctx.beginPath();
                    ctx.moveTo(cx, cy);
                    ctx.arc(cx, cy, r, baseAngle - 0.34, baseAngle + 0.34);
                    ctx.closePath();
                    ctx.fill();
                }
                ctx.restore();

                // 4. Fine concentric vinyl grooves
                let innerR = r * 0.40;
                for (let gr = innerR + 3; gr < r - 2; gr += 2.6) {
                    ctx.beginPath();
                    ctx.arc(cx, cy, gr, 0, Math.PI * 2);
                    ctx.strokeStyle = ((Math.round(gr) % 2) === 0)
                        ? "rgba(255, 255, 255, 0.055)"
                        : "rgba(0, 0, 0, 0.38)";
                    ctx.lineWidth = 0.8;
                    ctx.stroke();
                }

                // 5. Outer specular rim highlight
                ctx.beginPath();
                ctx.arc(cx, cy, r - 0.5, 0, Math.PI * 2);
                ctx.strokeStyle = "rgba(255, 255, 255, 0.18)";
                ctx.lineWidth = 1;
                ctx.stroke();
            }
        }

        // Rotating artwork label — two Images masked to a circle crossfade on
        // track change; the disc/housing never move.
        Item {
            id: artSpin
            anchors.fill: parent

            readonly property real labelD: Math.max(0, (Math.min(width, height) / 2 - 9) * root.labelRatio * 2)
            property bool aOnTop: true   // which image is currently displayed

            function pushArt() {
                let nxt = aOnTop ? imgB : imgA;
                nxt.useFallbackArt = false;
                nxt.source = root.artUrl;
                if (root.artUrl === "") aOnTop = !aOnTop;
            }

            Connections {
                target: root
                function onArtUrlChanged() { artSpin.pushArt(); }
            }
            Component.onCompleted: { imgA.source = root.artUrl; }

            Image {
                id: imgA
                anchors.centerIn: parent
                width: artSpin.labelD
                height: artSpin.labelD
                property bool useFallbackArt: false
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                mipmap: true
                smooth: true
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: imgA.width
                        height: imgA.height
                        radius: imgA.width / 2
                    }
                }
                opacity: (artSpin.aOnTop && status === Image.Ready) ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.InOutQuad } }
                onStatusChanged: {
                    if (status === Image.Error && !useFallbackArt && root.fallbackArtUrl !== "") {
                        useFallbackArt = true;
                        source = root.fallbackArtUrl;
                    } else if (status === Image.Ready && !artSpin.aOnTop) {
                        artSpin.aOnTop = true;
                    }
                }
            }

            Image {
                id: imgB
                anchors.centerIn: parent
                width: artSpin.labelD
                height: artSpin.labelD
                property bool useFallbackArt: false
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                mipmap: true
                smooth: true
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: imgB.width
                        height: imgB.height
                        radius: imgB.width / 2
                    }
                }
                opacity: (!artSpin.aOnTop && status === Image.Ready) ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.InOutQuad } }
                onStatusChanged: {
                    if (status === Image.Error && !useFallbackArt && root.fallbackArtUrl !== "") {
                        useFallbackArt = true;
                        source = root.fallbackArtUrl;
                    } else if (status === Image.Ready && artSpin.aOnTop) {
                        artSpin.aOnTop = false;
                    }
                }
            }

            NumberAnimation on rotation {
                running: root.spinning && root.hasArt
                loops: Animation.Infinite
                from: 0
                to: 360
                duration: 2200
            }
        }

        // Static center label: obsidian fallback, ring, gloss, spindle hole
        Canvas {
            id: labelCanvas
            anchors.fill: parent
            antialiasing: true
            property bool artShown: root.hasArt
            onArtShownChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                let w = width;
                let h = height;
                ctx.clearRect(0, 0, w, h);
                let cx = w / 2;
                let cy = h / 2;
                let r = Math.min(w, h) / 2 - 9;
                if (r <= 10) return;
                let lr = r * root.labelRatio;

                // Skeuomorphic glossy dark obsidian center label (idle / no art)
                if (!root.hasArt) {
                    let lbl = ctx.createLinearGradient(cx, cy - lr, cx, cy + lr);
                    lbl.addColorStop(0.0, "#334155");
                    lbl.addColorStop(0.48, "#111827");
                    lbl.addColorStop(1.0, "#05070a");
                    ctx.fillStyle = lbl;
                    ctx.beginPath();
                    ctx.arc(cx, cy, lr, 0, Math.PI * 2);
                    ctx.fill();
                }

                // Label inner ring & border
                ctx.beginPath();
                ctx.arc(cx, cy, lr, 0, Math.PI * 2);
                ctx.strokeStyle = "rgba(255, 255, 255, 0.35)";
                ctx.lineWidth = 1;
                ctx.stroke();

                // Metallic spindle hole
                ctx.fillStyle = "#cbd5e1";
                ctx.beginPath();
                ctx.arc(cx, cy, 4.5, 0, Math.PI * 2);
                ctx.fill();
                ctx.fillStyle = "#090d14";
                ctx.beginPath();
                ctx.arc(cx, cy, 3.0, 0, Math.PI * 2);
                ctx.fill();
            }
        }

        // Subtle glossy iOS 6 / Aqua top sheen over the housing
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: parent.height * 0.42
            radius: parent.radius
            visible: root.isRetro
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(255, 255, 255, 0.14) }
                GradientStop { position: 1.0; color: Qt.rgba(255, 255, 255, 0.0) }
            }
        }
    }
}
