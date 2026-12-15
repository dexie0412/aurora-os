// Aurora OS login splash (KSplash). Original work, GPL-3.0-or-later.
import QtQuick 2.15

Rectangle {
    id: root
    color: "#0a0f2c"

    // set by ksplashqml: 1 (start) .. 6 (desktop ready)
    property int stage

    onStageChanged: {
        if (stage == 2) {
            fadeIn.running = true;
        }
    }

    Image {
        anchors.fill: parent
        source: "file:///usr/share/wallpapers/Aurora/contents/images_dark/1920x1080.png"
        fillMode: Image.PreserveAspectCrop
        opacity: 0.55
        asynchronous: false
    }

    Column {
        id: content
        anchors.centerIn: parent
        spacing: 28
        opacity: 0

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: "file:///usr/share/pixmaps/aurora-logo.png"
            width: 128
            height: 128
            sourceSize.width: 256
            sourceSize.height: 256
            smooth: true
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Repeater {
                model: 5
                Rectangle {
                    width: 10; height: 10; radius: 5
                    color: "#e8f0ff"
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        PauseAnimation { duration: index * 140 }
                        NumberAnimation { from: 0.3; to: 1.0; duration: 420; easing.type: Easing.InOutQuad }
                        NumberAnimation { from: 1.0; to: 0.3; duration: 420; easing.type: Easing.InOutQuad }
                        PauseAnimation { duration: (4 - index) * 140 }
                    }
                }
            }
        }
    }

    OpacityAnimator {
        id: fadeIn
        target: content
        from: 0
        to: 1
        duration: 600
        easing.type: Easing.InOutQuad
        running: false
    }
}
