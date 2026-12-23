// Imports the iCalendar file given as the last argument into the default notebook of mkcal, the calendar of Glacier.
// An event with the UID of an event that is there already replaces it, so a second import adds nothing.
// Run as the user: QT_QPA_PLATFORM=offscreen qml6 import-ics.qml -- FILE.ics
import QtQuick
import org.nemomobile.calendar 1.0

QtObject {
    id: root

    property bool saved: false
    // The notebooks load in a thread: empty at the start
    property string notebook: Calendar.defaultNotebook

    property ImportModel importModel: ImportModel {
        fileName: Qt.application.arguments[Qt.application.arguments.length - 1]
    }

    property Timer timeout: Timer {
        interval: 10000
        running: true
        onTriggered: {
            console.warn("No default notebook")
            Qt.exit(1)
        }
    }

    function save() {
        if (saved || notebook === "") {
            return
        }
        saved = true
        if (importModel.error || importModel.count === 0) {
            console.warn("Cannot read", importModel.fileName)
            Qt.exit(1)
            return
        }
        // Set after the file: then the model loads the events with the same UIDs, and save() replaces them
        importModel.targetNotebook = notebook
        if (!importModel.save()) {
            console.warn("Cannot save the events")
            Qt.exit(1)
            return
        }
        console.info("Imported", importModel.count, "events into the notebook", notebook)
        Qt.exit(0)
    }

    onNotebookChanged: save()
    Component.onCompleted: save()
}
