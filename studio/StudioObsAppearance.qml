import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../design" as Design
import "StudioPalette.js" as StudioPalette

ColumnLayout {
    id: appearance
    readonly property var editorColors: StudioPalette.forItem(appearance)
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property bool editable: false
    property string imagePath: ""
    property string feedback: ""
    signal imagePathCommitted(string path)
    Layout.fillWidth: true
    spacing: 6

    function normalizeImage(raw) {
        if (typeof raw !== "string") return undefined
        let p = raw.trim()
        if (p.length === 0) return ""
        if (p.startsWith("file://")) p = p.slice(7)
        if (!p.startsWith("/") || p.length > 1024 || /[\x00-\x1f\x7f]/.test(p)) return undefined
        if (!/\.(?:jpe?g|png)$/i.test(p)) return undefined
        return p
    }

    function commitPath(raw) {
        const norm = normalizeImage(raw)
        if (norm === undefined) {
            feedback = tr("studio.obs.invalidImage", null, "Format invalide : indique un chemin absolu vers un fichier .jpg, .jpeg ou .png.")
            return false
        }
        feedback = ""
        imagePathCommitted(norm)
        return true
    }

    Process {
        id: pickerProc
        property string targetWid: ""
        command: ["python3", Quickshell.shellDir + "/backend/pick_image.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text)
                    if (!appearance.editable || !appearance.win || !appearance.win.selected ||
                            appearance.win.selected.wid !== pickerProc.targetWid) return
                    if (res.ok && typeof res.path === "string") {
                        appearance.commitPath(res.path)
                    } else if (typeof res.message === "string" && res.message.length > 0) {
                        appearance.feedback = res.message
                    }
                } catch (e) {
                    appearance.feedback = appearance.tr("studio.obs.pickerReadError", null, "Impossible de lire le résultat du sélecteur de fichiers.")
                }
            }
        }
    }

    StudioFieldLabel { theme: appearance.editorColors; text: appearance.tr("studio.obs.customImageLabel", null, "Image personnalisée (.jpg / .png)") }
    TextField {
        id: jpgInput
        objectName: "obsImagePathInput"
        Layout.fillWidth: true
        enabled: appearance.editable
        placeholderText: appearance.tr("studio.obs.customImagePlaceholder", null, "/chemin/vers/image.png")
        maximumLength: 1024
        font.pixelSize: 13
        property string editingWid: ""
        property bool dirty: false
        function restore() { text = appearance.imagePath; dirty = false; appearance.feedback = "" }
        Component.onCompleted: restore()
        Connections { target: appearance; function onImagePathChanged() { if (!jpgInput.dirty) jpgInput.restore() } }
        Connections { target: appearance.win.store; function onSelectedWidgetChanged() { jpgInput.restore() } }
        onTextEdited: { editingWid = appearance.win.selected ? appearance.win.selected.wid : ""; dirty = true }
        onEditingFinished: {
            if (dirty && appearance.editable && appearance.win.selected && appearance.win.selected.wid === editingWid) {
                if (!appearance.commitPath(text)) return
            }
            dirty = false
        }
        Keys.onEscapePressed: restore()
        background: StudioControlBackground { owner: jpgInput; ink: appearance.editorColors; down: false; focused: jpgInput.activeFocus; radius: 4 }
        color: appearance.editorColors.text
        placeholderTextColor: appearance.editorColors.muted
        selectionColor: appearance.editorColors.accent
        selectedTextColor: appearance.editorColors.onAccent
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        StudioButton {
            objectName: "obsImageBrowseButton"
            Layout.fillWidth: true
            text: pickerProc.running ? appearance.tr("studio.obs.picking", null, "Sélection…") : appearance.tr("studio.obs.browseImage", null, "Parcourir (.jpg / .png)…")
            enabled: appearance.editable && !pickerProc.running
            onClicked: {
                if (!appearance.editable || !appearance.win.selected) return
                appearance.feedback = ""
                const targetWid = appearance.win.selected.wid
                const cur = appearance.imagePath
                const slash = cur.lastIndexOf("/")
                const startDir = slash > 0 ? cur.slice(0, slash) : ""
                const fb = (appearance.win && appearance.win.service && appearance.win.service.fileBrowser) ? appearance.win.service.fileBrowser : null
                if (fb && typeof fb.open === "function") {
                    fb.open({
                        target: "studio",
                        mode: "file",
                        title: appearance.tr("studio.obs.browseImageTitle", null, "Choisir une image (.jpg / .png)"),
                        startDir: startDir,
                        extensions: [".jpg", ".jpeg", ".png"],
                        thumbnails: true,
                        contextKey: "obs_appearance"
                    }, function(paths) {
                        if (!appearance.editable || !appearance.win || !appearance.win.selected || appearance.win.selected.wid !== targetWid) return
                        if (Array.isArray(paths) && paths.length > 0 && paths[0])
                            appearance.commitPath(paths[0])
                    })
                    return
                }
                pickerProc.targetWid = targetWid
                pickerProc.command = startDir
                    ? ["python3", Quickshell.shellDir + "/backend/pick_image.py", startDir]
                    : ["python3", Quickshell.shellDir + "/backend/pick_image.py"]
                pickerProc.running = true
            }
        }
        StudioButton {
            objectName: "obsImageClearButton"
            text: appearance.tr("studio.obs.clear", null, "Effacer")
            enabled: appearance.editable && appearance.imagePath.length > 0
            onClicked: {
                appearance.feedback = ""
                jpgInput.dirty = false
                appearance.imagePathCommitted("")
            }
        }
    }

    RowLayout {
        visible: appearance.imagePath.length > 0
        Layout.fillWidth: true
        spacing: 8
        Rectangle {
            Layout.preferredWidth: 56
            Layout.preferredHeight: 42
            radius: 5
            clip: true
            color: appearance.editorColors.bg
            border.color: appearance.editorColors.border
            Design.EdgeRoundedClip {
                anchors.fill: parent
                anchors.margins: 1
                radius: 4
                Image {
                    anchors.fill: parent
                    source: appearance.imagePath ? "file://" + appearance.imagePath : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }
            }
        }
        Text {
            Layout.fillWidth: true
            text: appearance.imagePath.slice(appearance.imagePath.lastIndexOf("/") + 1)
            color: appearance.editorColors.muted
            font.pixelSize: 12
            elide: Text.ElideMiddle
            textFormat: Text.PlainText
        }
    }

    StudioSmallText {
        visible: appearance.feedback.length > 0
        theme: appearance.editorColors
        text: appearance.feedback
    }

    StudioSmallText {
        theme: appearance.editorColors
        text: appearance.tr("studio.obs.imageFormatsNote", null, "Formats acceptés : JPG (.jpg / .jpeg) et PNG (.png). L’image remplit la tuile à la place de l’icône.")
    }
}
