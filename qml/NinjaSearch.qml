import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import dev.lootingglass

// poe.ninja price search: type an item name, see currency + price; pin items to keep them
// listed with a refresh button. Re-fetches live against the active game and league.
ApplicationWindow {
    id: win
    title: "Looting Glass - Price search"
    width: 640
    height: 620
    minimumWidth: 480
    minimumHeight: 400
    visible: false
    objectName: "ninjaSearch"
    // Same anchoring/margins as the price-check overlay, so the Wayland surface lands in
    // the same position next to the game window.
    property int marginTop: Backend.marginTop
    property int marginSide: Backend.marginSide
    property int side: Backend.side
    AppTheme { target: win.palette }

    property var searchData: ({ query: "", results: [], error: "" })
    property var pinnedData: []

    function loadSearch() {
        try {
            const d = JSON.parse(Backend.ninjaSearch || "{}")
            searchData = { query: d.query || "", results: d.results || [], error: d.error || "" }
        } catch (e) { searchData = { query: "", results: [], error: "" } }
    }
    function loadPinned() {
        try {
            const d = JSON.parse(Backend.ninjaPinned || "[]")
            pinnedData = Array.isArray(d) ? d : []
        } catch (e) { pinnedData = [] }
    }

    Timer {
        id: searchTimer
        interval: 350
        onTriggered: Backend.searchNinja(input.text)
    }
    function doSearch() {
        searchTimer.stop()
        Backend.searchNinja(input.text)
    }

    function togglePin(name, pinned) {
        if (pinned) Backend.unpinItem(name)
        else Backend.pinItem(name)
        // Reflect immediately in the results list; the backend pushes a fresh
        // pinned list on its own, so don't wait for it here.
        const results = searchData.results.map(row =>
            row.name === name ? Object.assign({}, row, { pinned: !pinned }) : row)
        searchData = { query: searchData.query, results: results, error: searchData.error }
    }

    // Close on click-back-into-the-game, same as the price-check overlay. KWin may briefly take
    // focus away right after showing (e.g. on the first resize); treat an early focus loss as noise.
    property bool wasActive: false
    property double activeSince: 0
    onActiveChanged: {
        if (active) {
            wasActive = true
            activeSince = Date.now()
        } else if (wasActive && visible) {
            if (Date.now() - activeSince < 600) requestActivate()
            else hide()
        }
    }

    onVisibleChanged: {
        if (visible) {
            loadSearch()
            loadPinned()
            input.forceActiveFocus()
        } else {
            wasActive = false
        }
    }

    Shortcut { sequences: ["Escape"]; onActivated: win.hide() }

    Connections {
        target: Backend
        function onNinjaSearchChanged() { win.loadSearch() }
        function onNinjaPinnedChanged() { win.loadPinned() }
    }

    Rectangle {
        id: page
        anchors.fill: parent
        color: win.palette.window

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            RowLayout {
                spacing: 8
                Image {
                    source: "qrc:/lootingglass/icons/lootingglass.svg"
                    sourceSize: Qt.size(40, 40)
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                }
                ColumnLayout {
                    spacing: 0
                    Label { text: "Price search"; font.pointSize: Qt.application.font.pointSize * 1.35 }
                    Label {
                        text: "Checking against " + Backend.gameLabel
                        opacity: 0.7
                    }
                }
                Item { Layout.fillWidth: true }
                ToolButton {
                    icon.name: Qt.platform.os === "linux" ? "configure" : ""
                    icon.color: Qt.platform.os === "linux" ? undefined : win.palette.windowText
                    icon.source: "qrc:/lootingglass/icons/settings.svg"
                    text: "Settings"
                    display: AbstractButton.IconOnly
                    ToolTip.visible: hovered
                    ToolTip.text: "Settings"
                    onClicked: Backend.openSettingsWindow()
                }
                ToolButton {
                    icon.name: Qt.platform.os === "linux" ? "window-close" : ""
                    icon.color: Qt.platform.os === "linux" ? undefined : win.palette.windowText
                    icon.source: "qrc:/lootingglass/icons/close.svg"
                    focusPolicy: Qt.NoFocus
                    ToolTip.visible: hovered
                    ToolTip.text: "Close"
                    onClicked: win.hide()
                }
            }

            TextField {
                id: input
                placeholderText: "Search poe.ninja, e.g. divine orb"
                font.pointSize: Qt.application.font.pointSize * 1.15
                onTextChanged: searchTimer.restart()
                onAccepted: doSearch()
            }

            Label {
                id: errorLabel
                visible: searchData.error !== ""
                text: searchData.error
                color: "#da4453"
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            Label {
                text: "Results (" + searchData.results.length + ")"
                font.bold: true
                opacity: 0.75
                visible: searchData.results.length > 0 || errorLabel.visible
            }
            ListView {
                id: results
                visible: model.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 220
                clip: true
                spacing: 4
                model: searchData.results
                delegate: Item {
                    id: resultItem
                    required property var modelData
                    width: results.width
                    implicitHeight: rowLayout.implicitHeight + 12
                    height: implicitHeight
                    Rectangle {
                        anchors.fill: parent
                        color: win.palette.base
                        radius: 4
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: win.palette.highlight
                        opacity: resultItem.modelData.pinned ? 0.12 : 0
                        radius: 4
                    }
                    RowLayout {
                        id: rowLayout
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 8
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            Label {
                                text: resultItem.modelData.name
                                font.bold: true
                                color: win.palette.windowText
                                elide: Text.ElideRight
                            }
                            Label {
                                text: resultItem.modelData.display || "-"
                                opacity: 0.85
                                color: win.palette.windowText
                                elide: Text.ElideRight
                            }
                            Label {
                                text: resultItem.modelData.detail
                                font.pointSize: Qt.application.font.pointSize * 0.85
                                opacity: 0.65
                                wrapMode: Text.Wrap
                            }
                        }
                        Item { Layout.fillWidth: true }
                        ToolButton {
                            icon.source: "qrc:/lootingglass/icons/pin.svg"
                            icon.name: ""
                            icon.color: resultItem.modelData.pinned ? win.palette.highlight : (Qt.platform.os === "linux" ? undefined : win.palette.windowText)
                            highlighted: resultItem.modelData.pinned
                            ToolTip.visible: hovered
                            ToolTip.text: resultItem.modelData.pinned ? "Unpin: " + resultItem.modelData.name : "Pin"
                            onClicked: win.togglePin(resultItem.modelData.name, resultItem.modelData.pinned)
                        }
                    }
                }
            }

            Label {
                text: "Pinned (" + pinnedData.length + ")"
                font.bold: true
                opacity: 0.75
                visible: pinnedData.length > 0
            }
            RowLayout {
                visible: pinnedData.length > 0
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ToolButton {
                    icon.source: "qrc:/lootingglass/icons/refresh.svg"
                    icon.name: Qt.platform.os === "linux" ? "view-refresh" : ""
                    icon.color: Qt.platform.os === "linux" ? undefined : win.palette.windowText
                    text: "Refresh all prices"
                    display: AbstractButton.TextBesideIcon
                    ToolTip.visible: hovered
                    ToolTip.text: "Refresh prices of every pinned item"
                    onClicked: Backend.refreshPinned()
                }
            }
            ListView {
                id: pinned
                visible: model.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: pinnedData
                delegate: Item {
                    id: pinnedItem
                    required property var modelData
                    width: pinned.width
                    implicitHeight: pinRow.implicitHeight + 12
                    height: implicitHeight
                    Rectangle {
                        anchors.fill: parent
                        color: win.palette.base
                        radius: 4
                    }
                    RowLayout {
                        id: pinRow
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 8
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            Label {
                                text: pinnedItem.modelData.name
                                font.bold: true
                                color: win.palette.windowText
                                elide: Text.ElideRight
                            }
                            Label {
                                text: pinnedItem.modelData.display || pinnedItem.modelData.error || "-"
                                opacity: 0.85
                                wrapMode: Text.Wrap
                                color: pinnedItem.modelData.display === "" ? "#da4453" : win.palette.windowText
                            }
                            Label {
                                text: pinnedItem.modelData.detail
                                font.pointSize: Qt.application.font.pointSize * 0.85
                                opacity: 0.65
                                wrapMode: Text.Wrap
                            }
                        }
                        Item { Layout.fillWidth: true }
                        ToolButton {
                            icon.source: "qrc:/lootingglass/icons/refresh.svg"
                            icon.name: Qt.platform.os === "linux" ? "view-refresh" : ""
                            icon.color: Qt.platform.os === "linux" ? undefined : win.palette.windowText
                            ToolTip.visible: hovered
                            ToolTip.text: "Refresh this item"
                            onClicked: Backend.refreshPin(pinnedItem.modelData.name)
                        }
                        ToolButton {
                            icon.source: "qrc:/lootingglass/icons/close.svg"
                            icon.name: Qt.platform.os === "linux" ? "window-close" : ""
                            icon.color: Qt.platform.os === "linux" ? undefined : win.palette.windowText
                            ToolTip.visible: hovered
                            ToolTip.text: "Unpin"
                            onClicked: win.togglePin(pinnedItem.modelData.name, true)
                        }
                    }
                }
            }

            Label {
                visible: searchData.results.length === 0 && pinnedData.length === 0
                text: "Type a name to search poe.ninja. Pin an item to keep it listed with a refresh button."
                opacity: 0.6
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
    }
}
