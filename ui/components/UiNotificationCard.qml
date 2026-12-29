pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.theme

// One notification. A click on the card emits `activated`, and links in the
// body open in the browser. `body` is Qt StyledText the caller has sanitized.
// Critical notifications take the danger fill and the error icon. The body
// is clamped to two lines until expanded.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string appName: ""
    property bool showAppName: true
    // The sending site, for browser notifications.
    property string origin: ""
    property string age: ""
    property string summary: ""
    property string body: ""
    // The notification's own image, such as an avatar or album art.
    property string image: ""
    // The app's icon as a URL.
    property string appIcon: ""
    property bool critical: false
    // Actions as [{ identifier, text, iconSource }]. An icon source replaces the text.
    property var actions: []
    // 0..100, or -1 for none.
    property int progress: -1
    property bool hasReply: false
    property string replyPlaceholder: ""
    property alias replyText: replyField.text
    readonly property bool replying: replyField.activeFocus
    property bool expanded: false
    // Cards wait behind this one.
    property bool stacked: false

    signal activated
    signal dismissed
    signal actionInvoked(string identifier)
    signal replied(string text)

    readonly property real textInset: UiMetrics.iconTileSize + 10
    readonly property bool expandable: summaryProbe.truncated || bodyProbe.truncated || root.expanded
    readonly property real buttonsWidth: closeButton.implicitWidth + (root.expandable ? chevronButton.implicitWidth : 0)
    readonly property string metaText: {
        const parts = [root.critical ? "Critical" : "", root.showAppName ? root.appName : "", root.origin, root.age];
        return parts.filter(part => part !== "").join(" · ");
    }

    // Positioners settle a frame later, and a hidden drawer measures cards
    // before that, so the card adds up its parts itself.
    readonly property real textHeight: {
        const summary = root.summary !== "" ? 2 + summaryText.implicitHeight : 0;
        const body = root.body !== "" ? 2 + bodyText.implicitHeight : 0;
        return metaLine.implicitHeight + summary + body;
    }
    readonly property real partsHeight: {
        const part = (shown, height) => shown ? UiMetrics.gap + height : 0;
        const progressHeight = Math.max(progressBar.implicitHeight, percent.implicitHeight);
        const actionsHeight = Math.max(UiMetrics.buttonVisualHeight, actionFlow.implicitHeight);
        const header = Math.max(UiMetrics.iconTileSize, root.textHeight);
        const progress = part(root.progress >= 0, progressHeight);
        const actions = part(root.actions.length > 0, actionsHeight);
        return header + progress + actions + part(root.hasReply, UiMetrics.buttonVisualHeight);
    }

    implicitWidth: 380
    implicitHeight: root.partsHeight + 20 + (root.stacked ? 10 : 0)

    function sendReply(): void {
        const text = replyField.text.trim();
        if (text === "")
            return;
        root.replied(text);
        replyField.text = "";
    }

    // Edges of the cards waiting behind.
    Repeater {
        model: root.stacked ? 2 : 0

        delegate: Rectangle {
            required property int index

            x: 8 + index * 10
            y: card.height - 6 + index * 5
            width: card.width - 2 * x
            height: 11
            radius: UiMetrics.radius
            color: index === 0 ? root.tokens.hover : root.tokens.raised
            z: -1 - index
        }
    }

    Item {
        id: card

        width: parent.width
        height: root.partsHeight + 20

        UiTonalFill {
            anchors.fill: parent
            tokens: root.tokens
            danger: root.critical
            hovered: cardArea.containsMouse
            radius: UiMetrics.radius
        }

        MouseArea {
            id: cardArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            // A drag is not a click, wherever it ends.
            property point pressedAt
            onPressed: mouse => pressedAt = Qt.point(mouse.x, mouse.y)
            onClicked: mouse => {
                const moved = Math.max(Math.abs(mouse.x - pressedAt.x), Math.abs(mouse.y - pressedAt.y));
                if (moved < Application.styleHints.startDragDistance)
                    root.activated();
            }
        }

        // Level with the first line, so the title and the text below keep the
        // card's full width.
        Row {
            id: buttons

            x: parent.width - width - 6
            y: content.y + (metaLine.implicitHeight - height) / 2
            z: 1

            UiIconButton {
                id: chevronButton
                compact: true
                variant: "quiet"
                visible: root.expandable
                iconName: "chevron"
                rotation: root.expanded ? -90 : 90
                accessibleLabel: root.expanded ? "Collapse notification" : "Expand notification"
                onClicked: root.expanded = !root.expanded

                Behavior on rotation {
                    enabled: UiMetrics.animate

                    UiNumberMotion {}
                }
            }
            UiIconButton {
                id: closeButton
                compact: true
                variant: "quiet"
                iconName: "close"
                accessibleLabel: "Dismiss notification"
                onClicked: root.dismissed()
            }
        }

        Column {
            id: content

            x: 10
            y: 10
            width: parent.width - 20
            spacing: UiMetrics.gap

            Row {
                id: header

                width: parent.width
                spacing: 10

                Item {
                    id: icon

                    width: UiMetrics.iconTileSize
                    height: UiMetrics.iconTileSize

                    UiIconTile {
                        anchors.fill: parent
                        tokens: root.tokens
                        visible: !picture.shown && !appIconImage.shown
                        iconName: root.critical ? "error" : "bell"
                        iconColor: root.critical ? root.tokens.danger : root.tokens.foreground
                        color: root.critical ? root.tokens.dangerHover : root.tokens.raised
                    }

                    Rectangle {
                        anchors.fill: parent
                        visible: appIconImage.shown
                        radius: UiMetrics.iconRadius
                        color: root.tokens.raised

                        Image {
                            id: appIconImage

                            readonly property bool loaded: root.appIcon !== "" && status === Image.Ready
                            readonly property bool shown: loaded && !picture.shown

                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            sourceSize.width: 44
                            sourceSize.height: 44
                            source: root.appIcon
                            asynchronous: true
                        }
                    }

                    Image {
                        id: picture

                        readonly property bool shown: root.image !== "" && status === Image.Ready

                        anchors.fill: parent
                        visible: shown
                        source: root.image
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 2 * UiMetrics.iconTileSize
                        sourceSize.height: 2 * UiMetrics.iconTileSize
                        asynchronous: true
                        layer.enabled: shown
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: pictureMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1
                        }
                    }

                    Item {
                        id: pictureMask

                        anchors.fill: parent
                        visible: false
                        layer.enabled: true

                        Rectangle {
                            anchors.fill: parent
                            radius: UiMetrics.iconRadius
                        }
                    }
                }

                Column {
                    id: texts

                    width: parent.width - icon.width - parent.spacing
                    spacing: 2

                    UiText {
                        id: metaLine

                        // Sized without the button row's layout, which waits
                        // until the card shows.
                        width: parent.width - root.buttonsWidth
                        tokens: root.tokens
                        variant: "detail"
                        color: root.tokens.quiet
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                        text: root.metaText
                    }
                    UiText {
                        id: summaryText

                        width: parent.width
                        tokens: root.tokens
                        variant: "title"
                        wrapMode: Text.Wrap
                        maximumLineCount: root.expanded ? 6 : 2
                        elide: Text.ElideRight
                        text: root.summary
                        visible: text !== ""
                    }
                    UiText {
                        id: bodyText

                        width: parent.width
                        tokens: root.tokens
                        variant: "body"
                        color: root.tokens.muted
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: root.expanded ? 1000 : 2
                        elide: Text.ElideRight
                        lineHeight: 1.15
                        linkColor: root.tokens.foreground
                        text: root.body
                        visible: text !== ""
                        onLinkActivated: link => Qt.openUrlExternally(link)

                        HoverHandler {
                            cursorShape: bodyText.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                            enabled: bodyText.hoveredLink !== ""
                        }
                    }

                    // The collapsed text, measured while the card is expanded.
                    UiText {
                        id: summaryProbe

                        width: parent.width
                        visible: false
                        tokens: root.tokens
                        variant: "title"
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: root.summary
                    }
                    UiText {
                        id: bodyProbe

                        width: parent.width
                        visible: false
                        tokens: root.tokens
                        variant: "body"
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        lineHeight: 1.15
                        text: root.body
                    }
                }
            }

            Row {
                x: root.textInset
                width: parent.width - x
                spacing: 10
                visible: root.progress >= 0

                UiProgress {
                    id: progressBar

                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - percent.width - parent.spacing
                    tokens: root.tokens
                    slim: true
                    value: Math.max(0, root.progress)
                    label: root.summary
                }
                UiText {
                    id: percent

                    tokens: root.tokens
                    variant: "value"
                    text: root.progress + "%"
                }
            }

            Flow {
                id: actionFlow

                x: root.textInset
                width: parent.width - x
                spacing: 6
                visible: root.actions.length > 0

                Repeater {
                    model: root.actions

                    delegate: UiButton {
                        id: action

                        required property var modelData
                        readonly property string iconSource: modelData.iconSource ?? ""
                        readonly property real textWidth: labelMetrics.advanceWidth + 24

                        implicitHeight: UiMetrics.buttonVisualHeight
                        implicitWidth: iconSource !== "" ? 40 : Math.max(UiMetrics.minimumTarget, textWidth)
                        tokens: root.tokens
                        text: modelData.text
                        onClicked: root.actionInvoked(modelData.identifier)

                        TextMetrics {
                            id: labelMetrics
                            font: action.font
                            text: action.text
                        }

                        contentItem: Item {
                            Image {
                                anchors.centerIn: parent
                                visible: action.iconSource !== ""
                                width: 16
                                height: 16
                                sourceSize.width: 32
                                sourceSize.height: 32
                                source: action.iconSource
                            }
                            UiText {
                                anchors.fill: parent
                                visible: action.iconSource === ""
                                tokens: root.tokens
                                text: action.text
                                font: action.font
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }
            }

            Row {
                x: root.textInset
                width: parent.width - x
                spacing: 6
                visible: root.hasReply

                UiField {
                    id: replyField

                    width: parent.width - send.width - parent.spacing
                    height: UiMetrics.buttonVisualHeight
                    tokens: root.tokens
                    compact: true
                    placeholderText: root.replyPlaceholder || "Reply"
                    onAccepted: root.sendReply()
                }
                UiButton {
                    id: send

                    implicitHeight: UiMetrics.buttonVisualHeight
                    tokens: root.tokens
                    variant: "primary"
                    text: "Send"
                    available: replyField.text.trim() !== ""
                    onClicked: root.sendReply()
                }
            }
        }
    }
}
