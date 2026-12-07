import QtQuick
import qs.Commons
import qs.Ui

// The purple bar control; it pulses while Wispr Flow starts or stops.
BarIconButton {
    id: root

    property bool microphone: false
    property bool transitioning: false

    readonly property int pulseMs: Style.duration(700)

    text: microphone ? "󰍬" : "●"
    foreground: "#a77bd8"
    useActiveColor: false
    slotSize: Style.bar.statusSlot
    fontSize: microphone ? Style.font.caption : 15

    // With animations off the pulse would loop at zero duration, so the
    // button just stays solid.
    onTransitioningChanged: {
        if (transitioning && pulseMs > 0) {
            pulse.restart();
        } else {
            pulse.stop();
            opacity = 1;
        }
    }

    SequentialAnimation {
        id: pulse
        loops: Animation.Infinite

        NumberAnimation {
            target: root
            property: "opacity"
            from: 0.4
            to: 1
            duration: root.pulseMs
            easing.type: Easing.InOutQuad
        }

        NumberAnimation {
            target: root
            property: "opacity"
            from: 1
            to: 0.4
            duration: root.pulseMs
            easing.type: Easing.InOutQuad
        }
    }
}
