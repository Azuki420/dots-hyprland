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
            id: snowWindow
            required property var modelData
            screen: modelData

            readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)
            readonly property var workspacesForMonitor: Hyprland.workspaces.values.filter(workspace => workspace.monitor && workspace.monitor.name == monitor?.name)
            readonly property bool isFullscreen: workspacesForMonitor.some(workspace => workspace.active && workspace.toplevels.values.some(w => w.wayland?.fullscreen))

            readonly property bool hideForScreenshot: (Config.options?.winterMode.hideOnScreenshot ?? true) && (GlobalStates.screenshotInProgress || GlobalStates.regionSelectorOpen)

            visible: (Config.options?.winterMode.enable ?? false)
                && !((Config.options?.winterMode.hideOnFullscreen ?? true) && isFullscreen)
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusiveZone: -1
            WlrLayershell.layer: (Config.options?.winterMode.aboveWindows ?? true) ? WlrLayer.Overlay : WlrLayer.Bottom
            WlrLayershell.namespace: "quickshell:winterMode"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "transparent"
            mask: Region {}

            Canvas {
                id: snowCanvas
                anchors.fill: parent
                visible: !snowWindow.hideForScreenshot

                readonly property int targetCount: Config.options?.winterMode.count ?? 120
                readonly property real fallSpeed: Config.options?.winterMode.speed ?? 1.0
                readonly property real windStrength: Config.options?.winterMode.wind ?? 0.3
                readonly property real sizeScale: Config.options?.winterMode.size ?? 1.0
                readonly property real baseOpacity: Config.options?.winterMode.opacity ?? 0.85

                property var flakes: []

                function makeFlake(randomY) {
                    const depth = 0.35 + Math.random() * 0.65; // 0.35..1.0
                    return {
                        x: Math.random() * Math.max(1, snowCanvas.width),
                        y: randomY ? Math.random() * Math.max(1, snowCanvas.height) : -10,
                        depth: depth,
                        radius: (1.2 + depth * 2.6),
                        speed: (28 + depth * 68),
                        phase: Math.random() * Math.PI * 2,
                        swayFreq: 0.6 + Math.random() * 1.1,
                        swayAmp: 8 + (1 - depth) * 18,
                        alpha: 0.35 + depth * 0.65
                    };
                }

                function syncFlakeCount() {
                    if (width <= 0 || height <= 0) return;
                    const list = flakes.slice();
                    while (list.length < targetCount) {
                        list.push(makeFlake(true));
                    }
                    if (list.length > targetCount) {
                        list.length = targetCount;
                    }
                    flakes = list;
                }

                onWidthChanged: syncFlakeCount()
                onHeightChanged: syncFlakeCount()
                onTargetCountChanged: syncFlakeCount()
                Component.onCompleted: syncFlakeCount()

                FrameAnimation {
                    running: snowWindow.visible && snowCanvas.width > 0 && snowCanvas.height > 0
                    onTriggered: {
                        const dt = Math.min(frameTime, 0.05);
                        const w = snowCanvas.width;
                        const h = snowCanvas.height;
                        const speedMul = snowCanvas.fallSpeed;
                        const wind = snowCanvas.windStrength;
                        const list = snowCanvas.flakes;

                        for (let i = 0; i < list.length; i++) {
                            const f = list[i];
                            f.phase += f.swayFreq * dt;
                            f.y += f.speed * speedMul * dt;
                            f.x += (Math.sin(f.phase) * f.swayAmp + wind * 45 * f.depth) * dt;

                            if (f.y > h + 10) {
                                f.y = -10;
                                f.x = Math.random() * w;
                            }
                            if (f.x > w + 10) {
                                f.x = -10;
                            } else if (f.x < -10) {
                                f.x = w + 10;
                            }
                        }
                        snowCanvas.requestPaint();
                    }
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const list = flakes;
                    const sScale = sizeScale;
                    const op = baseOpacity;

                    for (let i = 0; i < list.length; i++) {
                        const f = list[i];
                        const r = f.radius * sScale;
                        const a = Math.max(0, Math.min(1, f.alpha * op));

                        ctx.fillStyle = `rgba(255, 255, 255, ${a.toFixed(3)})`;
                        ctx.beginPath();
                        ctx.arc(f.x, f.y, r, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }
        }
    }
}
