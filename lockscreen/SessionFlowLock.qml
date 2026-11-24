// SPDX-License-Identifier: MIT
// Copyright (c) 2026 COCONAT10MEN (https://github.com/COCONAT10MEN)
//
// Caelestia Session Flow lock screen. Runs inside KDE's screen locker in place of
// Caelestia's LockScreenUi. Authentication is Caelestia's own AuthHandler talking to
// kscreenlocker's authenticator; this file only draws the screen around it.
//
// Phases: "boot" (Caelestia's logo intro after a black boot splash), "idle" (big stacked clock
// over the wallpaper) and "card" (password card with the compact clock).
import QtQuick
import QtQuick.Effects
import QtMultimedia
import org.kde.plasma.plasma5support as P5
import org.kde.plasma.private.sessions
import M3Shapes
import "../components"

Item {
    id: ui

    // ---- What Caelestia's LockScreen.qml expects from its UI ----
    // The locker focuses this when the screen shows: our key catcher until the card is
    // open, then the password field.
    readonly property Item activePasswordPill: phase === "card" ? passwordInput : ui
    function ensureAuthenticating() { auth.ensureAuthenticating(); }
    function handleMessage(msg) { auth.handleMessage(msg); }

    // ---- Look (filled from Caelestia's own files below) ----
    property color cPrimary: "#ffb4a9"
    property color cOnPrimary: "#561e17"
    property color cSecondary: "#e7bdb6"
    property color cTertiary: "#dec38c"
    property color cSurface: "#1a1110"
    property color cOnSurface: "#f1dedc"
    property color cOnSurfaceVariant: "#d8c2be"
    property color cSurfaceContainer: "#271d1c"
    property color cSurfaceVariant: "#534341"
    property color cSecondaryContainer: "#5d3f3b"
    readonly property color ghostGrey: "#e6e4e4"   // same as boot/BootFrame.qml
    property string clockFont: "Rubik"
    property string caeSans: ""
    readonly property string cardSans: "Noto Sans"
    // Caelestia ships Google Sans Flex in its shell package (contents/fonts).
    FontLoader { id: sansFlex; source: Qt.resolvedUrl("../../fonts/GoogleSansFlex.ttf") }
    readonly property string icons: "Material Symbols Rounded"
    property bool use12h: Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().indexOf("a") !== -1

    property string userName: typeof kscreenlocker_userName !== "undefined" ? kscreenlocker_userName : ""
    property string avatar: (typeof kscreenlocker_userImage !== "undefined" && kscreenlocker_userImage && kscreenlocker_userImage.toString().length > 0)
        ? kscreenlocker_userImage.toString()
        : (userName ? "file:///home/" + userName + "/.face.icon" : "")
    property string loginName: ""
    property string sessionName: "Plasma (Wayland)"
    property string wallpaperPath: ""
    readonly property bool wallpaperIsVideo: /\.(mp4|m4v|webm|mkv|mov|avi)$/i.test(wallpaperPath)

    // Set by a test host; never set on the real lock screen.
    property bool testMode: false
    signal testUnlocked()

    // ---- State ----
    property string phase: "starting"       // starting -> boot|idle -> card
    property bool bootMode: false
    property bool dataReady: false
    readonly property bool wallReady: wallpaperIsVideo ? video.playbackState === MediaPlayer.PlayingState && video.position > 0
                                                       : (wallImage.status === Image.Ready || wallpaperPath === "")
    // At boot the screen is only the logo on black, so we can take over from the boot
    // splash before the wallpaper video has loaded; the reveal waits for it instead.
    readonly property bool ready: dataReady && fontsReady && (bootMode || wallReady)
    property bool bootGateOpen: false
    onWallReadyChanged: { maybeStartIntro(); maybeOpenBoot(); ui.maybeFinishLap(); }
    onBootGateOpenChanged: maybeOpenBoot()
    property bool desktopReady: false
    onDesktopReadyChanged: { maybeOpenBoot(); ui.maybeFinishLap(); }
    function maybeOpenBoot(): void {
        if (ui.phase === "boot" && ui.bootGateOpen && ui.wallReady && ui.desktopReady && !bootIn.running && ui.logoGone === 0)
            bootIn.start();
    }
    // Waits until one of the plugin's marker files exists, at most `max` seconds. Each
    // inotifywait lasts at most 1 s and the file is checked again in between, so a file
    // made just before the watch started is still seen right away (no busy polling).
    function waitFor(name: string, max: int): string {
        return "sh -c 'd=\"${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow\"; mkdir -p \"$d\"; f=\"$d/" + name
            + "\"; t=0; while [ ! -e \"$f\" ] && [ $t -lt " + max + " ]; do inotifywait -qq -t 1 -e create,attrib,moved_to --include \"/" + name
            + "\\$\" \"$d\"; t=$((t + 1)); done; echo ok' # wait " + name;
    }
    // The Caelestia plugin touches desktop-ready once the shell has loaded; at most 25 s.
    P5.DataSource {
        id: desktopWatch
        engine: "executable"
        connectedSources: ui.bootMode && !ui.testMode ? [ui.waitFor("desktop-ready", 25)] : []
        onNewData: source => { disconnectSource(source); ui.desktopReady = true; }
    }
    // At boot the faint ghost of the logo stands still while things load (a still image
    // cannot stutter). The logo animation that fills it in waits until Caelestia's shell
    // is up and our own wallpaper video plays: opening those videos briefly stalls the
    // screen, so it happens before anything moves. The plugin touches shell-up when it
    // loads; at most 10 s.
    property bool shellUp: false
    onShellUpChanged: maybeStartIntro()
    property bool introStarted: false
    function maybeStartIntro(): void {
        if (ui.phase === "boot" && ui.shellUp && ui.wallReady && !ui.introStarted) {
            ui.introStarted = true;
            bootIntro.start();
        }
    }
    P5.DataSource {
        id: shellWatch
        engine: "executable"
        connectedSources: ui.bootMode && !ui.testMode ? [ui.waitFor("shell-up", 10)] : []
        onNewData: source => { disconnectSource(source); ui.shellUp = true; }
    }
    onTestModeChanged: if (testMode) { desktopReady = true; shellUp = true; }
    Component.onCompleted: if (testMode) { desktopReady = true; shellUp = true; }
    // Boot: Caelestia's logo animation (its own timing) fills the ghost in. After a beat
    // with the finished logo, it glides up and Material 3 Expressive's wavy progress ring
    // eases in under it for one lap; the lap can only close once the desktop is ready.
    property real ghostO: 1
    property real rise: 0
    property real ringP: 0
    property real ringPop: 0
    property real lap: 0
    property bool lapWaiting: false
    readonly property bool lapCanClose: ui.desktopReady && ui.wallReady
    function maybeFinishLap(): void {
        if (ui.lapWaiting && ui.lapCanClose && !lapEnd.running && ui.lap < 1)
            lapEnd.start();
    }
    SequentialAnimation {
        id: bootIntro
        // A moment for the shell's last start-up work to pass before anything moves.
        PauseAnimation { duration: 250 }
        ScriptAction { script: logo.play = true }
        ParallelAnimation {
            // The grey outline fades while the logo grows in over it, and is gone before the
            // logo lands (a slightly oversized, still turning logo over a visible outline
            // would show the logo twice).
            SequentialAnimation {
                PauseAnimation { duration: 250 }
                NumberAnimation { target: ui; property: "ghostO"; to: 0; duration: 550; easing.type: Easing.InOutQuad }
            }
            // The logo, its stars and the badge settle.
            PauseAnimation { duration: 1850 }
        }
        PauseAnimation { duration: 350 }   // a beat with the finished logo
        ParallelAnimation {
            NumberAnimation { target: ui; property: "rise"; from: 0; to: 70; duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
            SequentialAnimation {
                PauseAnimation { duration: 300 }
                NumberAnimation { target: ui; property: "ringP"; from: 0; to: 1; duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
            }
            SequentialAnimation {
                PauseAnimation { duration: 650 }
                // The lap, in two steps; the last bit waits for the desktop (lapEnd).
                NumberAnimation { target: ui; property: "lap"; from: 0; to: 0.55; duration: 650; easing.type: Easing.InOutCubic }
                NumberAnimation { target: ui; property: "lap"; to: 0.85; duration: 500; easing.type: Easing.InOutCubic }
                ScriptAction { script: { ui.lapWaiting = true; ui.maybeFinishLap(); } }
            }
        }
    }
    // Safety net: the lap never waits more than 8 s for the desktop.
    Timer {
        interval: 8000
        running: ui.lapWaiting && ui.lap < 1 && !lapEnd.running
        onTriggered: lapEnd.start()
    }
    SequentialAnimation {
        id: lapEnd
        NumberAnimation { target: ui; property: "lap"; to: 1; duration: 450; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 200 }   // a clean full circle for a moment
        ScriptAction { script: ui.bootGateOpen = true }
    }
    readonly property bool fontsReady: sansFlex.status !== FontLoader.Loading

    property real revealR: 0
    property real wallZoom: 1.0
    property real bgBlur: 0
    property real logoGone: 0
    property real logoSpin: 0
    property real pillP: 0
    property real morph: 0
    property real cardP: 0
    property real exitP: 0
    property string message: ""

    property date now: new Date()
    readonly property string hourStr: {
        let h = now.getHours();
        if (use12h) { h = h % 12; if (h === 0) h = 12; }
        return (h < 10 ? "0" : "") + h;
    }
    readonly property string minuteStr: (now.getMinutes() < 10 ? "0" : "") + now.getMinutes()
    readonly property string amPmStr: use12h ? (now.getHours() >= 12 ? "PM" : "AM") : ""
    readonly property string dateStr: Qt.formatDate(now, "ddd, MMM d").toUpperCase()

    function lerp(a, b, t) { return a + (b - a) * t; }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: ui.now = new Date()
    }

    // ---- Read Caelestia's colours, fonts, clock format and wallpaper ----
    P5.DataSource {
        id: loader
        engine: "executable"
        property int pending: 5
        function done() { if (--pending <= 0) ui.dataReady = true; }
        connectedSources: [
            "cat ~/.local/state/caelestia/scheme.json 2>/dev/null",
            "cat ~/.config/caelestia/shell.json 2>/dev/null",
            "readlink -f ~/.local/state/caelestia/wallpaper/current 2>/dev/null",
            "id -un",
            // Boot or a normal lock? The first lock of a session (within a few seconds of
            // its runtime dir appearing) picks up the boot splash.
            "sh -c 'd=\"${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow\"; m=\"$d/booted\"; if [ -e \"$m\" ] && [ $(( $(date +%s) - $(stat -c %Y \"$m\") )) -gt 20 ]; then echo lock; else mkdir -p \"$d\"; [ -e \"$m\" ] || touch \"$m\"; echo boot; fi'"
        ]
        onNewData: (source, data) => {
            const out = (data["stdout"] || "").trim();
            disconnectSource(source);
            try {
                if (source.indexOf("scheme.json") >= 0 && out) {
                    const d = JSON.parse(out);
                    const c = d.colours || d;
                    const col = k => c[k] ? "#" + c[k] : undefined;
                    if (col("primary")) ui.cPrimary = col("primary");
                    if (col("onPrimary")) ui.cOnPrimary = col("onPrimary");
                    if (col("secondary")) ui.cSecondary = col("secondary");
                    if (col("tertiary")) ui.cTertiary = col("tertiary");
                    if (col("surface")) ui.cSurface = col("surface");
                    if (col("onSurface")) ui.cOnSurface = col("onSurface");
                    if (col("onSurfaceVariant")) ui.cOnSurfaceVariant = col("onSurfaceVariant");
                    if (col("surfaceContainer")) ui.cSurfaceContainer = col("surfaceContainer");
                    if (col("surfaceVariant")) ui.cSurfaceVariant = col("surfaceVariant");
                    if (col("secondaryContainer")) ui.cSecondaryContainer = col("secondaryContainer");
                } else if (source.indexOf("shell.json") >= 0 && out) {
                    const cfg = JSON.parse(out);
                    const f = (cfg.appearance || {}).font || {};
                    if (f.clock) ui.clockFont = f.clock;
                    if (f.body && typeof f.body.family === "string") ui.caeSans = f.body.family;
                    const svc = cfg.services || {};
                    // Same rule as Caelestia's ServiceConfig::twelveHourClock().
                    if (svc.clockFormat === "TwelveHour") ui.use12h = true;
                    else if (svc.clockFormat === "TwentyFourHour") ui.use12h = false;
                    else if (typeof svc.useTwelveHourClock === "boolean") ui.use12h = svc.useTwelveHourClock;
                } else if (source === "id -un" && out) {
                    // Login name, as the SDDM theme shows it (the locker gives the display name).
                    ui.loginName = out;
                } else if (source.indexOf("readlink") >= 0) {
                    ui.wallpaperPath = out;
                } else if (source.indexOf("booted") >= 0) {
                    ui.bootMode = out === "boot";
                }
            } catch (e) {}
            done();
        }
    }

    // ---- Wallpaper (the user's own, video or image) ----
    // Kept "visible" (a video only draws into a layer while visible); the black
    // backdrop below covers it and the effects draw the result on top.
    Item {
        id: wallLayer
        anchors.fill: parent
        layer.enabled: true

        Image {
            id: wallImage
            anchors.fill: parent
            visible: !ui.wallpaperIsVideo
            source: !ui.wallpaperIsVideo && ui.wallpaperPath ? "file://" + ui.wallpaperPath : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            scale: ui.wallZoom
        }

        Video {
            id: video
            anchors.fill: parent
            visible: ui.wallpaperIsVideo
            source: ui.wallpaperIsVideo ? "file://" + ui.wallpaperPath : ""
            fillMode: VideoOutput.PreserveAspectCrop
            loops: MediaPlayer.Infinite
            muted: true
            autoPlay: true
            scale: ui.wallZoom
        }

        // The 30% dim lifts as you unlock, so the last frame is your plain wallpaper.
        Rectangle { anchors.fill: parent; color: "black"; opacity: 0.30 * (1 - ui.exitP) }
    }

    Rectangle { anchors.fill: parent; color: "black" }

    Item {
        id: revealMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            x: stage.mapToItem(ui, 960, 515 - ui.rise).x - ui.revealR * stage.k
            y: stage.mapToItem(ui, 960, 515 - ui.rise).y - ui.revealR * stage.k
            width: ui.revealR * 2 * stage.k
            height: width
            radius: width / 2
            color: "white"
        }
    }

    MultiEffect {
        id: softWall
        anchors.fill: parent
        source: wallLayer
        blurEnabled: true
        blur: ui.bgBlur
        blurMax: 64
        blurMultiplier: 1
        autoPaddingEnabled: false
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        source: softWall
        // Never toggled: switching it rebuilds the shader (a hitch). Past the screen edge
        // the circle simply covers everything.
        maskEnabled: true
        maskSource: revealMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
        autoPaddingEnabled: false
        // Always drawn (an empty mask draws nothing): its shaders and buffers get built
        // while the boot logo is still up, not in the first frame of the reveal.
        visible: true
    }

    // ---- Everything else lives in a 1920x1080 design space, scaled to the screen ----
    Item {
        id: stage

        readonly property real k: Math.min(ui.width / 1920, ui.height / 1080)
        width: 1920
        height: 1080
        x: (ui.width - 1920 * k) / 2
        y: (ui.height - 1080 * k) / 2
        scale: k
        transformOrigin: Item.TopLeft

        // Boot: the ghost of the logo (the boot splash and KWin show the very same one
        // before us), then Caelestia's logo animation plays on top and fills it in.
        CaelestiaLogo {
            id: ghost
            visible: ui.bootMode && ui.ghostO > 0
            ghost: true
            x: 960 - width / 2
            y: 540 - height / 2 - 25 - ui.rise
            scale: 2.3
            opacity: ui.ghostO
            // Plain grey: it reads as "not there yet"; the logo animation then fills it in
            // with your Material You colours. The boot splash and KWin show the same picture.
            topColour: ui.ghostGrey
            bottomColour: ui.ghostGrey
            badgeColour: ui.ghostGrey
        }
        CaelestiaLogo {
            id: logo
            visible: ui.bootMode && ui.logoGone < 1
            prewarm: true
            // Centred on what you see (the badge hangs off the box's bottom right):
            // measured from a render, the drawn logo is centred 25 px above the box centre.
            x: 960 - width / 2
            y: 540 - height / 2 - 25 - ui.rise
            scale: 2.3 * (1 - ui.logoGone)
            rotation: ui.logoSpin
            opacity: 1 - ui.logoGone * ui.logoGone
            topColour: ui.cPrimary
            bottomColour: ui.cOnSurface
            badgeIconColour: ui.cOnPrimary
            badgeStrokeColour: ui.cSurface
        }
        // Typing prewarm: while the ghost stands still at boot, draw what the first typed
        // password character brings (a dot morphing from the Material shapes into a circle,
        // the send button morphing into an arrow) once, invisibly, so that work is done
        // before you type (it cost one ~70 ms frame on the first character after boot).
        Item {
            id: typePrewarm
            visible: ui.bootMode && ui.phase === "boot" && !ui.introStarted
            opacity: 0.004
            x: 940; y: 980; width: 80; height: 60
            property int step: 0
            readonly property var pool: [MaterialShape.Gem, MaterialShape.Sunny, MaterialShape.Cookie4Sided, MaterialShape.Cookie6Sided, MaterialShape.VerySunny, MaterialShape.Circle]
            Row {
                spacing: 8
                MaterialShape {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 15
                    color: ui.cOnSurface
                    animationDuration: 350
                    shape: typePrewarm.pool[Math.min(typePrewarm.step, typePrewarm.pool.length - 1)]
                }
                MaterialShape {
                    rotation: 90
                    implicitSize: 42
                    animationDuration: 350
                    shape: typePrewarm.step > 2 ? MaterialShape.Arrow : MaterialShape.Circle
                    color: typePrewarm.step > 2 ? ui.cPrimary : ui.cSurfaceVariant
                }
            }
            // Done in under 2 s, and never while the logo animation runs.
            Timer {
                interval: 280
                repeat: true
                running: typePrewarm.visible && typePrewarm.step < typePrewarm.pool.length && !ui.introStarted
                onTriggered: typePrewarm.step++
            }
        }

        WavyProgressRing {
            id: ring
            // Drawn (invisibly, at 0.4% opacity) from the start, like the logo, so its first
            // visible frame isn't also its first-ever frame.
            visible: ui.bootMode && ui.ringPop < 1
            width: 80; height: 80
            stroke: 6
            amplitude: 2.6
            wavelength: 24
            x: 960 - width / 2
            y: 760 - height / 2
            progress: ui.ringP > 0 ? ui.lap : 0.05
            colour: ui.cPrimary
            trackColour: ui.cSecondaryContainer
            opacity: Math.max(0.004, ui.ringP * (1 - ui.ringPop))
            scale: (0.6 + 0.4 * ui.ringP) * (1 + 0.25 * ui.ringPop)
        }

        // Layout references (never drawn).
        ClockStacked {
            id: idleRef
            anchors.centerIn: parent
            s: 2.0
            // Drawn at near-zero opacity so the big clock's glyphs are uploaded before the
            // clock first writes itself in (no hitch on its first frame).
            opacity: 0.004
            clockFont: ui.clockFont
            sansFont: ui.caeSans
            hourText: ui.hourStr
            minuteText: ui.minuteStr
            amPmText: ui.amPmStr
            dateText: ui.dateStr
        }

        Text {
            id: prompt
            property real p: 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1080 - 30 - height + (1 - p) * 16
            opacity: p * (1 - ui.exitP)
            text: "Press any key to login"
            font.family: ui.cardSans
            font.pixelSize: 20
            font.italic: true
            color: ui.cOnSurfaceVariant
        }

        // ---- Password card ----
        Item {
            id: card
            x: 685; y: 140; width: 550; height: 800
            opacity: Math.min(1, ui.cardP * 2) * (1 - ui.exitP)
            scale: (0.86 + 0.14 * ui.cardP) * (1 - 0.1 * ui.exitP)
            visible: ui.cardP > 0
            transform: Translate { id: shake; x: 0 }

            MouseArea { anchors.fill: parent; onPressed: passwordInput.forceActiveFocus() }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -2
                radius: 77
                color: "black"
                opacity: 0.25
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 32 }
            }
            Rectangle {
                anchors.fill: parent
                radius: 75
                color: Qt.rgba(ui.cSurface.r, ui.cSurface.g, ui.cSurface.b, 0.80)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 16
                    radius: 59
                    color: Qt.rgba(ui.cSurfaceContainer.r, ui.cSurfaceContainer.g, ui.cSurfaceContainer.b, 0.50)
                }
            }

            ClockCompact {
                id: cardRef
                anchors.horizontalCenter: parent.horizontalCenter
                y: 78
                s: 1.4
                stackedPill: true
                opacity: 0
                clockFont: ui.clockFont
                sansFont: ui.caeSans
                hourText: ui.hourStr
                minuteText: ui.minuteStr
                amPmText: ui.amPmStr
            }

            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 316
                go: ui.morph > 0.55
                order: 1
                popScale: 0.4
                Item {
                    width: 208; height: 208
                    Rectangle { anchors.fill: parent; radius: width / 2; color: ui.cPrimary; visible: face.status !== Image.Ready
                        Text { anchors.centerIn: parent; text: ui.userName.charAt(0).toUpperCase(); font.family: ui.cardSans; font.pixelSize: 90; font.weight: Font.Bold; color: ui.cOnPrimary }
                    }
                    Image { id: face; anchors.fill: parent; source: ui.avatar; sourceSize: Qt.size(416, 416); fillMode: Image.PreserveAspectCrop; visible: false; layer.enabled: true; asynchronous: true }
                    Rectangle { id: faceMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: parent; source: face; maskEnabled: true; maskSource: faceMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0; visible: face.status === Image.Ready }
                }
            }

            CardBit {
                id: passwordBit
                anchors.horizontalCenter: parent.horizontalCenter
                y: 572
                go: ui.morph > 0.55
                order: 2

                // Same behaviour as the Minimalist V2 theme's password field: it widens
                // while you type, each character pops in as a random Material shape and
                // settles into a dot, the send button turns from a circle into an arrow.
                Item {
                    width: 365; height: 48

                    Rectangle {
                        id: field
                        anchors.centerIn: parent
                        width: auth.isAuthenticating || passwordInput.length === 0 ? 300 : 365
                        height: 48
                        radius: 24
                        color: Qt.rgba(ui.cSurface.r, ui.cSurface.g, ui.cSurface.b, 0.5)
                        Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] } }

                        // Lock icon; a spinning, shape-shifting blob while the password is checked.
                        Text {
                            x: 16; anchors.verticalCenter: parent.verticalCenter
                            text: "lock"; font.family: ui.icons; font.pixelSize: 20; color: ui.cOnSurfaceVariant
                            opacity: auth.isAuthenticating ? 0 : 1
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                        }
                        MaterialShape {
                            id: checking
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 26
                            color: ui.cPrimary
                            animationDuration: 350
                            property int i: 0
                            readonly property var pool: [MaterialShape.Gem, MaterialShape.Sunny, MaterialShape.Cookie4Sided, MaterialShape.Cookie6Sided, MaterialShape.VerySunny]
                            shape: pool[i]
                            opacity: auth.isAuthenticating ? 1 : 0
                            scale: auth.isAuthenticating ? 1 : 0.4
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                            Behavior on scale { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] } }
                            Timer { interval: 420; repeat: true; running: auth.isAuthenticating; onTriggered: checking.i = (checking.i + 1) % checking.pool.length }
                            RotationAnimation on rotation { running: auth.isAuthenticating; from: 0; to: 360; duration: 1600; loops: Animation.Infinite }
                        }

                        TextInput {
                            id: passwordInput
                            anchors.fill: parent
                            anchors.leftMargin: 44
                            anchors.rightMargin: 48
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            color: "transparent"
                            selectionColor: "transparent"
                            cursorVisible: false
                            cursorDelegate: Item {}
                            enabled: !auth.isAuthenticating && !auth.graceLocked && ui.phase === "card"
                            Keys.onReturnPressed: ui.submit()
                            Keys.onEnterPressed: ui.submit()
                            Keys.onEscapePressed: ui.toIdle()
                            property int lastLength: 0
                            onTextChanged: {
                                if (length > lastLength) dots.newest = length - 1;
                                lastLength = length;
                                if (length > 0) ui.message = "";
                                idleTimer.restart();
                            }
                            function clearPassword() { text = ""; }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: passwordInput.length === 0
                            text: ui.message !== "" ? ui.message : (auth.lockoutActive ? auth.lockoutText : "Enter your password")
                            font.family: ui.cardSans; font.pixelSize: 18
                            color: ui.message !== "" ? "#ffb4ab" : ui.cOnSurfaceVariant
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, 210)
                        }

                        Row {
                            id: dots
                            property int newest: -1
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: -6
                            spacing: 8

                            Repeater {
                                model: Math.min(passwordInput.length, 16)
                                MaterialShape {
                                    id: dot
                                    required property int index
                                    readonly property bool isNew: index === dots.newest
                                    readonly property var pool: [MaterialShape.Gem, MaterialShape.Sunny, MaterialShape.Cookie4Sided, MaterialShape.Cookie6Sided, MaterialShape.VerySunny]
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitSize: 15
                                    color: ui.cOnSurface
                                    animationDuration: 350
                                    shape: isNew ? pool[Math.floor(Math.random() * pool.length)] : MaterialShape.Circle
                                    Component.onCompleted: if (isNew) settle.start()
                                    Timer { id: settle; interval: 300; onTriggered: dot.shape = MaterialShape.Circle }
                                    SequentialAnimation on scale {
                                        running: dot.isNew
                                        NumberAnimation { from: 0; to: 1.4; duration: 180; easing.type: Easing.OutCubic }
                                        NumberAnimation { to: 1.0; duration: 150 }
                                    }
                                    NumberAnimation on opacity { running: dot.isNew; from: 0; to: 1; duration: 200 }
                                }
                            }

                            Rectangle {
                                id: caret
                                property bool blink: true
                                visible: passwordInput.length > 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: 2; height: 25
                                color: ui.cOnSurface
                                opacity: blink ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 200 } }
                                Timer { running: caret.visible; repeat: true; interval: 530; onTriggered: caret.blink = !caret.blink }
                            }
                        }

                        // Send: a circle that becomes an arrow once there is something to send.
                        Item {
                            width: parent.height - 8; height: width
                            anchors.right: parent.right; anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            MaterialShape {
                                anchors.centerIn: parent
                                rotation: 90
                                implicitSize: parent.width * 1.05
                                animationDuration: 350
                                shape: passwordInput.length === 0 ? MaterialShape.Circle : MaterialShape.Arrow
                                color: passwordInput.length === 0 ? ui.cSurfaceVariant : ui.cPrimary
                                scale: passwordInput.length === 0 ? 0.9 : (sendMouse.containsMouse ? 0.8 : 0.7)
                                Behavior on color { ColorAnimation { duration: 200 } }
                                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "arrow_forward"; font.family: ui.icons; font.pixelSize: 18
                                color: ui.cOnSurface
                                opacity: passwordInput.length === 0 ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 200 } }
                            }
                            MouseArea { id: sendMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ui.submit() }
                        }
                    }
                }
            }

            // Power: sleep, restart, shut down in one rounded Material pill (one group, not
            // three loose circles); each button lights up as a circle on hover.
            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 660
                go: ui.morph > 0.55
                order: 3
                Rectangle {
                    width: powerRow.width + 12; height: 64; radius: 32
                    color: Qt.rgba(ui.cSurface.r, ui.cSurface.g, ui.cSurface.b, 0.85)
                    Row {
                        id: powerRow
                        anchors.centerIn: parent
                        spacing: 4
                        Repeater {
                            model: [["bedtime", "sleep"], ["restart_alt", "reboot"], ["power_settings_new", "shutdown"]]
                            Item {
                                id: pwr
                                required property var modelData
                                width: 56; height: 56
                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: Qt.alpha(ui.cPrimary, pwrMouse.pressed ? 0.32 : 0.22)
                                    opacity: pwrMouse.containsMouse ? 1 : 0
                                    scale: pwrMouse.containsMouse ? 1 : 0.7
                                    Behavior on opacity { NumberAnimation { duration: 150 } }
                                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] } }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: pwr.modelData[0]
                                    font.family: ui.icons; font.pixelSize: 26
                                    color: pwrMouse.containsMouse ? ui.cPrimary : ui.cOnSurface
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                                MouseArea {
                                    id: pwrMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ui.power(pwr.modelData[1])
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---- The one clock: stacked on the lock screen, compact in the card ----
        Item {
            id: clock
            anchors.fill: parent
            opacity: 1 - ui.exitP

            property rect aH; property rect aM; property rect aAm; property rect aPill
            property rect bH; property rect bM; property rect bAm; property rect bColon; property rect bPill

            function rectIn(it) { const q = it.mapToItem(stage, 0, 0); return Qt.rect(q.x, q.y, it.width, it.height); }
            function rectInCard(it) { const q = it.mapToItem(card, 0, 0); return Qt.rect(card.x + q.x, card.y + q.y, it.width, it.height); }
            function cx(r) { return r.x + r.width / 2; }
            function cy(r) { return r.y + r.height / 2; }
            function measure(): void {
                aH = rectIn(idleRef.hoursItem); aM = rectIn(idleRef.minutesItem);
                aAm = rectIn(idleRef.ampmItem); aPill = rectIn(idleRef.pillItem);
                bH = rectInCard(cardRef.hoursItem); bM = rectInCard(cardRef.minutesItem);
                bAm = rectInCard(cardRef.ampmItem); bColon = rectInCard(cardRef.colonItem);
                bPill = rectInCard(cardRef.pillItem);
            }

            readonly property real bigPx: idleRef.hoursItem.font.pixelSize
            readonly property real cardDigitPx: cardRef.hoursItem.font.pixelSize
            readonly property real bigAmPx: idleRef.ampmItem.font.pixelSize
            readonly property real cardAmPx: cardRef.ampmItem.font.pixelSize

            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true; shadowColor: "black"; shadowOpacity: 0.7; shadowBlur: 0.4
                autoPaddingEnabled: true
            }

            ClockPart {
                id: hours
                text: ui.hourStr
                colour: ui.cPrimary
                fontFamily: ui.clockFont
                size: clock.bigPx
                weight: Math.round(ui.lerp(Font.Black, Font.Bold, ui.morph))
                cx: ui.lerp(clock.cx(clock.aH), clock.cx(clock.bH), ui.morph)
                cy: ui.lerp(clock.cy(clock.aH), clock.cy(clock.bH), ui.morph)
                s: ui.lerp(1, clock.cardDigitPx / clock.bigPx, ui.morph)
            }
            ClockPart {
                id: minutes
                text: ui.minuteStr
                colour: ui.cSecondary
                fontFamily: ui.clockFont
                size: clock.bigPx
                weight: Math.round(ui.lerp(Font.Black, Font.Bold, ui.morph))
                cx: ui.lerp(clock.cx(clock.aM), clock.cx(clock.bM), ui.morph)
                cy: ui.lerp(clock.cy(clock.aM), clock.cy(clock.bM), ui.morph)
                s: ui.lerp(1, clock.cardDigitPx / clock.bigPx, ui.morph)
            }
            ClockPart {
                id: ampm
                visible: ui.use12h
                text: ui.amPmStr
                colour: ui.cSecondary
                fontFamily: ui.caeSans
                size: clock.bigAmPx
                stagger: 30
                opacity: 0.8 * (1 - ui.morph)
                weight: Font.Bold
                cx: ui.lerp(clock.cx(clock.aAm), clock.cx(clock.bAm), ui.morph)
                cy: ui.lerp(clock.cy(clock.aAm), clock.cy(clock.bAm), ui.morph)
                s: ui.lerp(1, clock.cardAmPx / clock.bigAmPx, ui.morph)
            }
            ClockPart {
                id: ampmCard
                visible: ui.use12h
                text: ui.amPmStr
                colour: ui.cSecondary
                fontFamily: ui.caeSans
                size: clock.cardAmPx
                opacity: 0.85 * ui.morph
                weight: Font.Medium
                cx: ui.lerp(clock.cx(clock.aAm), clock.cx(clock.bAm), ui.morph)
                cy: ui.lerp(clock.cy(clock.aAm), clock.cy(clock.bAm), ui.morph)
                s: ui.lerp(clock.bigAmPx / clock.cardAmPx, 1, ui.morph)
            }
            Text {
                x: clock.bColon.x; y: clock.bColon.y
                width: clock.bColon.width; height: clock.bColon.height
                text: ":"
                font.family: ui.clockFont
                font.pixelSize: clock.cardDigitPx
                color: ui.cTertiary
                opacity: 0.8 * Math.max(0, Math.min(1, (ui.morph - 0.5) * 3))
                scale: 0.3 + 0.7 * Math.max(0, Math.min(1, (ui.morph - 0.5) * 2))
            }
            Rectangle {
                id: pill
                readonly property real t: ui.morph
                x: ui.lerp(clock.aPill.x, clock.bPill.x, t)
                y: ui.lerp(clock.aPill.y, clock.bPill.y, t)
                width: ui.lerp(clock.aPill.width, clock.bPill.width, t)
                height: ui.lerp(clock.aPill.height, clock.bPill.height, t)
                radius: height / 2
                color: Qt.alpha(ui.cPrimary, 0.14)
                border.width: 1
                border.color: Qt.alpha(ui.cPrimary, 0.25)
                opacity: ui.pillP
                scale: 0.7 + 0.3 * ui.pillP

                FlowText {
                    id: pillText
                    anchors.centerIn: parent
                    text: ui.dateStr
                    colour: ui.cPrimary
                    stagger: 18
                    rise: 12
                    font.family: ui.caeSans
                    font.pixelSize: ui.lerp(idleRef.pillTextPx, cardRef.pillTextItem.font.pixelSize, pill.t)
                    font.letterSpacing: 2
                    font.weight: Font.Bold
                }
            }
        }
    }

    // ---- Input ----
    focus: true
    // Any key opens the card (and is not typed into the password). Meta alone is left
    // out: it is what locked the screen a moment ago (Meta+L).
    Keys.onPressed: event => ui.handleKey(event)
    // Also called by LockScreen.qml: the locker sometimes leaves keyboard focus on the
    // Loader around us, so keys arrive there instead of here.
    function handleKey(event): void {
        if (ui.phase === "card") {
            if (!passwordInput.activeFocus) {
                passwordInput.forceActiveFocus();
                if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && passwordInput.enabled) {
                    passwordInput.insert(passwordInput.length, event.text);
                    event.accepted = true;
                }
            }
            return;
        }
        if (ui.phase !== "idle" || event.isAutoRepeat || event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Escape)
            return;
        ui.toCard();
        event.accepted = true;
    }
    MouseArea {
        anchors.fill: parent
        enabled: ui.phase === "idle"
        onClicked: ui.toCard()
    }

    function toCard(): void {
        if (ui.phase !== "idle") return;
        ui.phase = "card";
        clock.measure();
        toCardAnim.restart();
        passwordInput.forceActiveFocus();
        auth.ensureAuthenticating();
        idleTimer.restart();
    }
    function toIdle(): void {
        if (ui.phase !== "card" || auth.isAuthenticating) return;
        passwordInput.text = "";
        ui.message = "";
        ui.phase = "idle";
        toIdleAnim.restart();
        ui.forceActiveFocus();
    }
    function submit(): void {
        if (passwordInput.length === 0 || auth.isAuthenticating) return;
        const pass = passwordInput.text;
        passwordInput.text = "";
        if (ui.testMode) {
            if (pass === "test") auth.succeeded(); else { ui.message = "Incorrect password"; shakeAnim.restart(); }
            return;
        }
        auth.startLogin(pass);
    }
    function power(what: string): void {
        if (ui.testMode) { console.warn("power:", what); return; }
        // Same calls Caelestia's lock screen makes (ConfirmationMode.Skip = 0).
        if (what === "sleep") sessionManagement.suspend();
        else if (what === "shutdown") sessionManagement.requestShutdown(0);
        else if (what === "reboot") sessionManagement.requestReboot(0);
    }

    // Back to the big clock after a while without typing.
    Timer {
        id: idleTimer
        interval: 30000
        onTriggered: if (passwordInput.length === 0) ui.toIdle()
    }

    AuthHandler {
        id: auth
        authenticatorTarget: (typeof authenticator !== "undefined") ? authenticator : null
        onShakeRequested: shakeAnim.restart()
        onFocusSecretRequested: passwordInput.forceActiveFocus()
        onMessageChanged: msg => ui.message = msg ? msg.split("\n")[0] : ""
        onClearPasswordRequested: passwordInput.text = ""
        onSucceeded: exitAnim.restart()
    }

    // Esc never reaches us while the session-flow KWin effect is loaded (it keeps Esc
    // away from KDE's locker, which would turn the monitor off). It writes this file
    // instead; we wait on it with inotifywait (no polling) and go back to the clock.
    P5.DataSource {
        id: escWatch
        engine: "executable"
        // Each wait gets a new source name: the engine answers a repeated name from its cache.
        property int round: 0
        function cmd(n) { return "sh -c 'd=\"${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow\"; mkdir -p \"$d\"; touch \"$d/escape\"; command -v inotifywait >/dev/null || exec sleep infinity; exec inotifywait -qq -e close_write \"$d/escape\"' # " + n; }
        connectedSources: ui.testMode ? [] : [cmd(0)]
        onNewData: source => {
            disconnectSource(source);
            if (ui.phase === "card") ui.toIdle();
            const next = cmd(++round);
            Qt.callLater(() => escWatch.connectSource(next));
        }
    }

    // Keyboard compose files into memory at start, so the first typed password character
    // doesn't wait on the disk right after boot (see prewarm-input.sh).
    P5.DataSource {
        id: inputPrewarm
        engine: "executable"
        connectedSources: ui.testMode ? [] : ["sh '" + decodeURIComponent(Qt.resolvedUrl("prewarm-input.sh").toString().replace(/^file:\/\//, "")) + "'"]
        onNewData: source => disconnectSource(source)
    }

    // Boot pre-load: once per boot, 10 s after we are up (nothing moves then), note the
    // files this lock screen has loaded, so the next boot can read them in early.
    Timer {
        interval: 10000
        running: ui.bootMode && !ui.testMode && ui.phase !== "starting"
        onTriggered: readySignal.connectSource("sh -c 'o=\"${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-session-flow\"; mkdir -p \"$o\"; for p in $(pgrep -u $(id -u) -f ^/usr/lib/kscreenlocker_greet); do awk \"\\$6 ~ /^\\// { print \\$6 }\" /proc/$p/maps; done | sort -u > \"$o/preload-greeter.list\"' # note greeter files")
    }

    P5.DataSource {
        id: readySignal
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    SessionManagement {
        id: sessionManagement
        onAboutToSuspend: passwordInput.text = ""
    }

    // The locker asks for the password to be dropped when the screen goes away.
    Connections {
        target: (typeof root !== "undefined") ? root : null
        ignoreUnknownSignals: true
        function onClearPassword() { passwordInput.text = ""; }
    }

    // ---- Animations ----
    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: shake; property: "x"; to: -14; duration: 60; easing.type: Easing.OutQuad }
        NumberAnimation { target: shake; property: "x"; to: 12; duration: 80; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shake; property: "x"; to: -8; duration: 70; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shake; property: "x"; to: 4; duration: 60; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shake; property: "x"; to: 0; duration: 60; easing.type: Easing.OutQuad }
    }

    // Unlocked: the card and clock fall away and the wallpaper clears, then the
    // locker exits and the desktop is there.
    SequentialAnimation {
        id: exitAnim
        ParallelAnimation {
            // Starts moving the moment the password is accepted and settles softly, so
            // the card visibly shrinks away instead of vanishing at the end.
            NumberAnimation { target: ui; property: "exitP"; from: 0; to: 1; duration: 400; easing.type: Easing.OutCubic }
            NumberAnimation { target: ui; property: "bgBlur"; to: 0; duration: 400; easing.type: Easing.OutCubic }
        }
        ScriptAction {
            script: {
                if (ui.testMode) ui.testUnlocked();
                else Qt.quit();
            }
        }
    }

    // Frame watch (first minute only): logs any frame slower than 50 ms with what the
    // lock screen was doing, so a hitch on a real boot can be traced instead of guessed.
    property double lastSwap: 0
    property double lastGap: 0
    readonly property bool bootAnimating: bootIntro.running || lapEnd.running || bootIn.running
    property double startedAt: Date.now()
    Connections {
        target: ui.Window.window
        enabled: !ui.testMode && Date.now() - ui.startedAt < 60000
        ignoreUnknownSignals: true
        function onFrameSwapped() {
            const now = Date.now();
            // While the boot animation moves, any frame over 20 ms is a visible stutter
            // (the monitor runs at up to 180 Hz): log it with where the animation was.
            // (Only right after full-speed frames: pauses, where just the 30 fps video draws,
            // are not stutters.)
            if (ui.lastSwap > 0 && now - ui.lastSwap > 20 && now - ui.lastSwap <= 50 && ui.bootAnimating && ui.lastGap < 12)
                console.warn(`[session-flow] boot animation frame ${now - ui.lastSwap} ms at +${((now - ui.startedAt) / 1000).toFixed(2)}s, rise=${ui.rise.toFixed(0)} ring=${ui.ringP.toFixed(2)} lap=${ui.lap.toFixed(2)} gone=${ui.logoGone.toFixed(2)}`);
            if (ui.lastSwap > 0 && now - ui.lastSwap > 50)
                console.warn(`[session-flow] slow frame ${now - ui.lastSwap} ms at +${((now - ui.startedAt) / 1000).toFixed(2)}s, phase=${ui.phase} reveal=${Math.round(ui.revealR)} logo=${ui.logoGone.toFixed(2)} morph=${ui.morph.toFixed(2)}`);
            if (ui.lastSwap > 0) ui.lastGap = now - ui.lastSwap;
            ui.lastSwap = now;
        }
    }

    // Starting up: hold until everything is loaded, then animate in.
    onReadyChanged: if (ready && phase === "starting") start()
    function start(): void {
        ui.forceActiveFocus();
        // Tell the session-flow KWin effect we are fully drawn so it can hand over.
        if (!ui.testMode)
            readySignal.connectSource("sh -c 'd=\"${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow\"; mkdir -p \"$d\" && touch \"$d/greeter-ready\"'");
        clock.measure();
        if (ui.bootMode) {
            ui.phase = "boot";
            maybeStartIntro();
        } else {
            ui.phase = "idle";
            ui.revealR = 1500;
            lockIn.restart();
        }
    }

    SequentialAnimation {
        id: bootIn
        ParallelAnimation {
            NumberAnimation { target: ui; property: "ringPop"; from: 0; to: 1; duration: 300; easing.type: Easing.InCubic }
            NumberAnimation { target: ui; property: "logoSpin"; from: 0; to: -200; duration: 480; easing.type: Easing.InCubic }
            NumberAnimation { target: ui; property: "logoGone"; from: 0; to: 1; duration: 480; easing.type: Easing.InCubic }
            SequentialAnimation {
                PauseAnimation { duration: 260 }
                ParallelAnimation {
                    NumberAnimation { target: ui; property: "revealR"; from: 0; to: 1500; duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    NumberAnimation { target: ui; property: "wallZoom"; from: 1.12; to: 1.0; duration: 1000; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: 400 }
                ScriptAction { script: ui.clockIn() }
            }
        }
        ScriptAction {
            script: {
                if (ui.phase === "boot") ui.phase = "idle";
                // The KWin effect shows the cursor again once this exists and the mouse moves.
                if (!ui.testMode)
                    readySignal.connectSource("sh -c 'd=\"${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow\"; mkdir -p \"$d\" && touch \"$d/revealed\"'");
            }
        }
    }

    SequentialAnimation {
        id: lockIn
        PauseAnimation { duration: 280 }
        ScriptAction { script: ui.clockIn() }
    }

    function clockIn(): void { clockInAnim.restart(); }
    SequentialAnimation {
        id: clockInAnim
        ScriptAction { script: hours.shown = true }
        PauseAnimation { duration: 80 }
        ScriptAction { script: minutes.shown = true }
        PauseAnimation { duration: 100 }
        ScriptAction { script: { ampm.shown = true; ampmCard.shown = true; } }
        PauseAnimation { duration: 60 }
        ParallelAnimation {
            NumberAnimation { target: ui; property: "pillP"; from: 0; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1] }
            ScriptAction { script: pillText.shown = true }
        }
        PauseAnimation { duration: 100 }
        NumberAnimation { target: prompt; property: "p"; from: 0; to: 1; duration: 330; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
        id: toCardAnim
        NumberAnimation { target: prompt; property: "p"; to: 0; duration: 200; easing.type: Easing.InCubic }
        NumberAnimation { target: ui; property: "bgBlur"; to: 0.5; duration: 320; easing.type: Easing.OutCubic }
        NumberAnimation { target: ui; property: "morph"; to: 1; duration: 540; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
        NumberAnimation { target: ui; property: "cardP"; to: 1; duration: 440; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1] }
    }

    ParallelAnimation {
        id: toIdleAnim
        NumberAnimation { target: ui; property: "bgBlur"; to: 0; duration: 320; easing.type: Easing.OutCubic }
        NumberAnimation { target: ui; property: "morph"; to: 0; duration: 480; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
        NumberAnimation { target: ui; property: "cardP"; to: 0; duration: 320; easing.type: Easing.InCubic }
        SequentialAnimation {
            PauseAnimation { duration: 300 }
            NumberAnimation { target: prompt; property: "p"; to: 1; duration: 300; easing.type: Easing.OutCubic }
        }
    }
}
