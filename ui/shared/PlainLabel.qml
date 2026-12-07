import QtQuick
import qs.Commons
import qs.Commons as Commons

// Text that never interprets markup; tray menu entries and errors come from
// Wispr Flow and its scripts.
Text {
    textFormat: Text.PlainText
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
}
