import QtQuick
import Quickshell.Io

// Follows Wispr Flow's log to report idle, recording or transcribing.
QtObject {
    id: root

    required property string statusScript

    property string dictationState: "idle"

    function accept(value) {
        const next = String(value || "").trim();
        if (["idle", "recording", "transcribing"].includes(next))
            dictationState = next;
    }

    property Process statusProcess: Process {
        command: ["bash", root.statusScript]
        running: true
        stdout: SplitParser {
            onRead: function (line) {
                root.accept(line);
            }
        }
        onExited: root.dictationState = "idle"
    }
}
