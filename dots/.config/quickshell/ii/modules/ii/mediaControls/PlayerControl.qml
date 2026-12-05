pragma ComponentBehavior: Bound
import qs
import qs.modules.common
import qs.modules.common.models
import qs.modules.common.widgets
import qs.services
import qs.modules.common.functions
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland

Item { // Player instance
    id: root
    required property MprisPlayer player
    property var artUrl: player?.trackArtUrl
    property string artDownloadLocation: Directories.coverArt
    property string artFileName: Qt.md5(artUrl)
    property string artFilePath: `${artDownloadLocation}/${artFileName}`
    property color artDominantColor: ColorUtils.mix((colorQuantizer?.colors[0] ?? Appearance.colors.colPrimary), Appearance.colors.colPrimaryContainer, 0.8) || Appearance.m3colors.m3secondaryContainer
    property bool downloaded: false
    property list<real> visualizerPoints: []
    property real maxVisualizerValue: 1000 // Max value in the data points
    property int visualizerSmoothing: 2 // Number of points to average for smoothing
    property real radius

    property string displayedArtFilePath: (root.artUrl ?? "").startsWith("file://") ? root.artUrl : (root.downloaded ? Qt.resolvedUrl(artFilePath) : "")

    function focusPlayer() {
        const player = root.player;
        if (!player) return;

        const candidates = [];
        if (player.desktopEntry) {
            candidates.push(player.desktopEntry.replace(/\.desktop$/i, "").toLowerCase());
        }
        if (player.identity) {
            candidates.push(player.identity.toLowerCase());
        }
        if (player.dbusName) {
            const dbusPart = player.dbusName.replace(/^org\.mpris\.MediaPlayer2\./, "").split(".")[0].toLowerCase();
            if (dbusPart && dbusPart !== "plasma-browser-integration") {
                candidates.push(dbusPart);
            }
        }

        const track = (player.trackTitle ?? "").toLowerCase();
        const toplevels = ToplevelManager.toplevels.values;
        let match = null;

        const matchesCandidate = (appId, title) => {
            return candidates.some(c =>
                (appId && (appId === c || appId.includes(c) || c.includes(appId))) ||
                (title && c.length >= 3 && title.includes(c))
            );
        };

        if (track.length > 0) {
            match = toplevels.find(t => {
                const appId = (t.appId ?? "").toLowerCase();
                const title = (t.title ?? "").toLowerCase();
                return matchesCandidate(appId, title) && title.includes(track);
            });
        }

        if (!match) {
            match = toplevels.find(t => {
                const appId = (t.appId ?? "").toLowerCase();
                const title = (t.title ?? "").toLowerCase();
                return matchesCandidate(appId, title);
            });
        }

        if (!match && track.length > 0) {
            match = toplevels.find(t => (t.title ?? "").toLowerCase().includes(track));
        }

        if (match) {
            match.activate();
            GlobalStates.mediaControlsOpen = false;
        } else if (player.canRaise) {
            player.raise();
            GlobalStates.mediaControlsOpen = false;
        }
    }

    component TrackChangeButton: RippleButton {
        implicitWidth: 24
        implicitHeight: 24

        property var iconName
        colBackground: ColorUtils.transparentize(blendedColors.colSecondaryContainer, 1)
        colBackgroundHover: blendedColors.colSecondaryContainerHover
        colRipple: blendedColors.colSecondaryContainerActive

        contentItem: MaterialSymbol {
            iconSize: Appearance.font.pixelSize.huge
            fill: 1
            horizontalAlignment: Text.AlignHCenter
            color: blendedColors.colOnSecondaryContainer
            text: iconName

            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }
    }

    Timer { // Force update for revision
        running: GlobalStates.mediaControlsOpen && root.player?.playbackState == MprisPlaybackState.Playing
        interval: Config.options.resources.updateInterval
        repeat: true
        onTriggered: {
            root.player.positionChanged()
        }
    }

    onArtFilePathChanged: {
        if (!root.artUrl || root.artUrl.length == 0) {
            root.artDominantColor = Appearance.m3colors.m3secondaryContainer
            root.downloaded = false
            return;
        }
        if (root.artUrl.startsWith("file://")) {
            root.downloaded = true
            return;
        }

        // Binding does not work in Process
        coverArtDownloader.targetFile = root.artUrl 
        coverArtDownloader.artFilePath = root.artFilePath
        // Download
        root.downloaded = false
        coverArtDownloader.running = true
    }

    Process { // Cover art downloader
        id: coverArtDownloader
        property string targetFile: root.artUrl
        property string artFilePath: root.artFilePath
        command: [ "bash", "-c", `[ -f ${artFilePath} ] || curl -4 -sSL '${targetFile}' -o '${artFilePath}'` ]
        onExited: (exitCode, exitStatus) => {
            root.downloaded = true
        }
    }

    ColorQuantizer {
        id: colorQuantizer
        source: root.displayedArtFilePath
        depth: 0 // 2^0 = 1 color
        rescaleSize: 1 // Rescale to 1x1 pixel for faster processing
    }

    property QtObject blendedColors: AdaptedMaterialScheme {
        color: artDominantColor
    }

    StyledRectangularShadow {
        target: background
    }
    Rectangle { // Background
        id: background
        anchors.fill: parent
        anchors.margins: Appearance.sizes.elevationMargin
        color: ColorUtils.applyAlpha(blendedColors.colLayer0, 1)
        radius: root.radius

        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: background.width
                height: background.height
                radius: background.radius
            }
        }

        StyledImage {
            id: blurredArt
            anchors.fill: parent
            source: root.displayedArtFilePath
            fillMode: Image.PreserveAspectCrop
            cache: true
            antialiasing: true
            asynchronous: true

            layer.enabled: true
            layer.effect: StyledBlurEffect {
                source: blurredArt
            }

            Rectangle {
                anchors.fill: parent
                color: ColorUtils.transparentize(blendedColors.colLayer0, 0.3)
                radius: root.radius
            }
        }

        WaveVisualizer {
            id: visualizerCanvas
            anchors.fill: parent
            live: root.player?.isPlaying
            points: root.visualizerPoints
            maxVisualizerValue: root.maxVisualizerValue
            smoothing: root.visualizerSmoothing
            color: blendedColors.colPrimary
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 13
            spacing: 15

            Rectangle { // Art background
                id: artBackground
                Layout.fillHeight: true
                implicitWidth: height
                radius: Appearance.rounding.verysmall
                color: ColorUtils.transparentize(blendedColors.colLayer1, 0.5)

                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: artBackground.width
                        height: artBackground.height
                        radius: artBackground.radius
                    }
                }

                StyledImage { // Art image
                    id: mediaArt
                    property int size: parent.height
                    anchors.fill: parent

                    source: root.displayedArtFilePath
                    fillMode: Image.PreserveAspectCrop
                    cache: true
                    asynchronous: false
                    antialiasing: true

                    width: size
                    height: size
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.focusPlayer()
                }
            }

            ColumnLayout { // Info & controls
                Layout.fillHeight: true
                spacing: 2

                Item {
                    id: trackTitleContainer
                    Layout.fillWidth: true
                    implicitHeight: trackTitle.implicitHeight
                    clip: true

                    readonly property string titleText: StringUtils.cleanMusicTitle(root.player?.trackTitle) || "Untitled"
                    readonly property real scrollGap: 40
                    readonly property bool scrollEnabled: Config.options?.media.scrollOverflowingTitle ?? true
                    readonly property bool overflowing: width > 0 && trackTitle.implicitWidth > width
                    readonly property bool shouldScroll: scrollEnabled && overflowing && GlobalStates.mediaControlsOpen

                    onTitleTextChanged: {
                        titleScrollAnim.stop();
                        trackTitle.x = 0;
                        if (shouldScroll) {
                            titleScrollAnim.restart();
                        }
                    }
                    onShouldScrollChanged: {
                        if (!shouldScroll) {
                            titleScrollAnim.stop();
                            trackTitle.x = 0;
                        } else {
                            titleScrollAnim.restart();
                        }
                    }

                    StyledText {
                        id: trackTitle
                        x: 0
                        width: trackTitleContainer.scrollEnabled ? implicitWidth : trackTitleContainer.width
                        elide: trackTitleContainer.scrollEnabled ? Text.ElideNone : Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.large
                        color: blendedColors.colOnLayer0
                        text: trackTitleContainer.titleText
                        animateChange: !trackTitleContainer.shouldScroll
                        animationDistanceX: 6
                        animationDistanceY: 0
                    }

                    StyledText {
                        visible: trackTitleContainer.shouldScroll
                        x: trackTitle.x + trackTitle.implicitWidth + trackTitleContainer.scrollGap
                        font.pixelSize: Appearance.font.pixelSize.large
                        color: blendedColors.colOnLayer0
                        text: trackTitleContainer.titleText
                    }

                    SequentialAnimation {
                        id: titleScrollAnim
                        running: trackTitleContainer.shouldScroll
                        loops: Animation.Infinite

                        PropertyAction {
                            target: trackTitle
                            property: "x"
                            value: 0
                        }
                        PauseAnimation {
                            duration: 1500
                        }
                        NumberAnimation {
                            target: trackTitle
                            property: "x"
                            from: 0
                            to: -(trackTitle.implicitWidth + trackTitleContainer.scrollGap)
                            duration: Math.max(1000, Math.round((trackTitle.implicitWidth + trackTitleContainer.scrollGap) * 28))
                            easing.type: Easing.Linear
                        }
                    }
                }
                StyledText {
                    id: trackArtist
                    Layout.fillWidth: true
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: blendedColors.colSubtext
                    elide: Text.ElideRight
                    text: root.player?.trackArtist
                    animateChange: true
                    animationDistanceX: 6
                    animationDistanceY: 0
                }
                Item { Layout.fillHeight: true }
                Item {
                    Layout.fillWidth: true
                    implicitHeight: trackTime.implicitHeight + sliderRow.implicitHeight

                    StyledText {
                        id: trackTime
                        anchors.bottom: sliderRow.top
                        anchors.bottomMargin: 5
                        anchors.left: parent.left
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: blendedColors.colSubtext
                        elide: Text.ElideRight
                        text: `${StringUtils.friendlyTimeForSeconds(root.player?.position)} / ${StringUtils.friendlyTimeForSeconds(root.player?.length)}`
                    }
                    RowLayout {
                        id: sliderRow
                        anchors {
                            bottom: parent.bottom
                            left: parent.left
                            right: parent.right
                        }
                        TrackChangeButton {
                            iconName: "skip_previous"
                            downAction: () => root.player?.previous()
                        }
                        Item {
                            id: progressBarContainer
                            Layout.fillWidth: true
                            implicitHeight: Math.max(sliderLoader.implicitHeight, progressBarLoader.implicitHeight)

                            Loader {
                                id: sliderLoader
                                anchors.fill: parent
                                active: root.player?.canSeek ?? false
                                sourceComponent: StyledSlider { 
                                    configuration: StyledSlider.Configuration.Wavy
                                    highlightColor: blendedColors.colPrimary
                                    trackColor: blendedColors.colSecondaryContainer
                                    handleColor: blendedColors.colPrimary
                                    value: root.player?.position / root.player?.length
                                    onMoved: {
                                        root.player.position = value * root.player.length;
                                    }
                                }
                            }

                            Loader {
                                id: progressBarLoader
                                anchors {
                                    verticalCenter: parent.verticalCenter
                                    left: parent.left
                                    right: parent.right
                                }
                                active: !(root.player?.canSeek ?? false)
                                sourceComponent: StyledProgressBar { 
                                    wavy: root.player?.isPlaying
                                    highlightColor: blendedColors.colPrimary
                                    trackColor: blendedColors.colSecondaryContainer
                                    value: root.player?.position / root.player?.length
                                }
                            }

                            
                        }
                        TrackChangeButton {
                            iconName: "skip_next"
                            downAction: () => root.player?.next()
                        }
                    }

                    RippleButton {
                        id: playPauseButton
                        anchors.right: parent.right
                        anchors.bottom: sliderRow.top
                        anchors.bottomMargin: 5
                        property real size: 44
                        implicitWidth: size
                        implicitHeight: size
                        downAction: () => root.player.togglePlaying();

                        buttonRadius: root.player?.isPlaying ? Appearance?.rounding.normal : size / 2
                        colBackground: root.player?.isPlaying ? blendedColors.colPrimary : blendedColors.colSecondaryContainer
                        colBackgroundHover: root.player?.isPlaying ? blendedColors.colPrimaryHover : blendedColors.colSecondaryContainerHover
                        colRipple: root.player?.isPlaying ? blendedColors.colPrimaryActive : blendedColors.colSecondaryContainerActive

                        contentItem: MaterialSymbol {
                            iconSize: Appearance.font.pixelSize.huge
                            fill: 1
                            horizontalAlignment: Text.AlignHCenter
                            color: root.player?.isPlaying ? blendedColors.colOnPrimary : blendedColors.colOnSecondaryContainer
                            text: root.player?.isPlaying ? "pause" : "play_arrow"

                            Behavior on color {
                                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                            }
                        }
                    }
                }
            }
        }
    }
}