import qs
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

Scope {
    id: root

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: rainWindow
            required property var modelData
            screen: modelData

            readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)
            readonly property var workspacesForMonitor: Hyprland.workspaces.values.filter(workspace => workspace.monitor && workspace.monitor.name == monitor?.name)
            readonly property bool isFullscreen: workspacesForMonitor.some(workspace => workspace.active && workspace.toplevels.values.some(w => w.wayland?.fullscreen))

            readonly property bool hideForScreenshot: (Config.options?.rainMode.hideOnScreenshot ?? true) && (GlobalStates.screenshotInProgress || GlobalStates.regionSelectorOpen)

            visible: (Config.options?.rainMode.enable ?? false)
                && !((Config.options?.rainMode.hideOnFullscreen ?? true) && isFullscreen)
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusiveZone: -1
            WlrLayershell.layer: (Config.options?.rainMode.aboveWindows ?? true) ? WlrLayer.Overlay : WlrLayer.Bottom
            WlrLayershell.namespace: "quickshell:rainMode"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "transparent"
            mask: Region {}

            Canvas {
                id: rainCanvas
                anchors.fill: parent
                visible: !rainWindow.hideForScreenshot

                readonly property int targetCount: Config.options?.rainMode.count ?? 160
                readonly property real fallSpeed: Config.options?.rainMode.speed ?? 1.0
                readonly property real windStrength: Config.options?.rainMode.wind ?? 0.25
                readonly property real sizeScale: Config.options?.rainMode.size ?? 1.0
                readonly property real baseOpacity: Config.options?.rainMode.opacity ?? 0.65
                readonly property bool thunderstorm: Config.options?.rainMode.thunderstorm ?? false
                readonly property int lightningInterval: Config.options?.rainMode.lightningFrequency ?? 8

                property var drops: []
                property real flashAlpha: 0
                property real flashDecay: 1.4
                property real nextLightningIn: 2.0 + Math.random() * 4.0
                property real pendingRestrikeIn: -1
                property var boltSegments: []

                function makeDrop(randomY) {
                    const depth = 0.35 + Math.random() * 0.65;
                    return {
                        x: Math.random() * Math.max(1, rainCanvas.width),
                        y: randomY ? Math.random() * Math.max(1, rainCanvas.height) : -30,
                        depth: depth,
                        length: 12 + depth * 20,
                        width: 0.8 + depth * 0.9,
                        speed: 520 + depth * 560,
                        alpha: 0.3 + depth * 0.7
                    };
                }

                function syncDropCount() {
                    if (width <= 0 || height <= 0) return;
                    const list = drops.slice();
                    while (list.length < targetCount) {
                        list.push(makeDrop(true));
                    }
                    if (list.length > targetCount) {
                        list.length = targetCount;
                    }
                    drops = list;
                }

                function triggerLightning(isRestrike) {
                    flashAlpha = (isRestrike ? 0.22 : 0.28) + Math.random() * 0.24;
                    flashDecay = 1.1 + Math.random() * 1.1;
                    if (!isRestrike || Math.random() < 0.6) {
                        const startX = width * (0.15 + Math.random() * 0.7);
                        const segs = [];
                        let cx = startX;
                        let cy = 0;
                        const targetH = height * (0.45 + Math.random() * 0.35);
                        while (cy < targetH) {
                            const nx = cx + (Math.random() - 0.5) * 44;
                            const ny = cy + 18 + Math.random() * 28;
                            segs.push({ x1: cx, y1: cy, x2: nx, y2: ny, w: 2.2 });
                            if (Math.random() < 0.25) {
                                const bx = nx + (Math.random() - 0.5) * 70;
                                const by = ny + 25 + Math.random() * 45;
                                segs.push({ x1: nx, y1: ny, x2: bx, y2: by, w: 1.1 });
                            }
                            cx = nx;
                            cy = ny;
                        }
                        boltSegments = segs;
                    }
                    if (!isRestrike && Math.random() < 0.4) {
                        pendingRestrikeIn = 0.08 + Math.random() * 0.16;
                    }
                }

                onWidthChanged: syncDropCount()
                onHeightChanged: syncDropCount()
                onTargetCountChanged: syncDropCount()
                Component.onCompleted: syncDropCount()

                FrameAnimation {
                    running: rainWindow.visible && rainCanvas.width > 0 && rainCanvas.height > 0
                    onTriggered: {
                        const dt = Math.min(frameTime, 0.05);
                        const w = rainCanvas.width;
                        const h = rainCanvas.height;
                        const speedMul = rainCanvas.fallSpeed;
                        const wind = rainCanvas.windStrength;
                        const list = rainCanvas.drops;

                        for (let i = 0; i < list.length; i++) {
                            const d = list[i];
                            const vy = d.speed * speedMul;
                            const vx = wind * 240 * d.depth;
                            d.y += vy * dt;
                            d.x += vx * dt;

                            if (d.y > h + 40) {
                                d.y = -40;
                                d.x = Math.random() * w;
                            }
                            if (d.x > w + 40) {
                                d.x = -40;
                            } else if (d.x < -40) {
                                d.x = w + 40;
                            }
                        }

                        if (rainCanvas.thunderstorm) {
                            if (rainCanvas.pendingRestrikeIn > 0) {
                                rainCanvas.pendingRestrikeIn -= dt;
                                if (rainCanvas.pendingRestrikeIn <= 0) {
                                    rainCanvas.pendingRestrikeIn = -1;
                                    rainCanvas.triggerLightning(true);
                                }
                            }
                            rainCanvas.nextLightningIn -= dt;
                            if (rainCanvas.nextLightningIn <= 0) {
                                rainCanvas.triggerLightning(false);
                                const avg = Math.max(2, rainCanvas.lightningInterval);
                                rainCanvas.nextLightningIn = avg * (0.35 + Math.random() * 1.45);
                            }
                        } else {
                            rainCanvas.flashAlpha = 0;
                            rainCanvas.pendingRestrikeIn = -1;
                        }

                        if (rainCanvas.flashAlpha > 0) {
                            rainCanvas.flashAlpha = Math.max(0, rainCanvas.flashAlpha - dt * rainCanvas.flashDecay);
                        }

                        rainCanvas.requestPaint();
                    }
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    if (flashAlpha > 0.01) {
                        ctx.fillStyle = `rgba(210, 228, 255, ${(flashAlpha * 0.45).toFixed(3)})`;
                        ctx.fillRect(0, 0, width, height);

                        if (flashAlpha > 0.12 && boltSegments.length > 0) {
                            const boltAlpha = Math.min(1, flashAlpha * 2.2);
                            ctx.strokeStyle = `rgba(235, 245, 255, ${boltAlpha.toFixed(3)})`;
                            ctx.lineCap = "round";
                            for (let i = 0; i < boltSegments.length; i++) {
                                const s = boltSegments[i];
                                ctx.lineWidth = s.w;
                                ctx.beginPath();
                                ctx.moveTo(s.x1, s.y1);
                                ctx.lineTo(s.x2, s.y2);
                                ctx.stroke();
                            }
                        }
                    }

                    const list = drops;
                    const sScale = sizeScale;
                    const op = baseOpacity;
                    const wind = windStrength;
                    ctx.lineCap = "round";

                    for (let i = 0; i < list.length; i++) {
                        const d = list[i];
                        const len = d.length * sScale;
                        const dx = (wind * 240 * d.depth / Math.max(1, d.speed * fallSpeed)) * len;
                        const a = Math.max(0, Math.min(1, d.alpha * op));

                        ctx.strokeStyle = `rgba(195, 220, 255, ${a.toFixed(3)})`;
                        ctx.lineWidth = d.width * Math.min(1.6, sScale);
                        ctx.beginPath();
                        ctx.moveTo(d.x, d.y);
                        ctx.lineTo(d.x - dx, d.y - len);
                        ctx.stroke();
                    }
                }
            }
        }
    }
}
