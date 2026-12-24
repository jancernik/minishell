pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// Text in one of the shared styles, set by `variant`: heading, title, body,
// detail, section or value. Only detail text wraps. Text is plain by default,
// because names of networks, devices and apps may contain markup.
Text {
    id: root

    property UiTokens tokens: UiPalette
    property string variant: "body"

    readonly property bool strong: variant === "heading" || variant === "title" || variant === "section" || variant === "value"

    color: variant === "detail" || variant === "section" ? tokens.muted : tokens.foreground
    font.family: Theme.fontFamily
    font.pixelSize: variant === "heading" ? 16 : variant === "title" ? 14 : variant === "body" || variant === "section" ? 13 : 12
    font.weight: strong ? Font.DemiBold : Font.Normal
    font.features: variant === "value" ? ({
            "tnum": 1
        }) : ({})
    textFormat: Text.PlainText
    wrapMode: variant === "detail" ? Text.Wrap : Text.NoWrap
    elide: variant === "detail" ? Text.ElideNone : Text.ElideRight
}
