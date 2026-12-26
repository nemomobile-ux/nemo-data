// Prints the phone number and the photo of the demo contacts named as arguments, one line each: NAME|NUMBER|PHOTO.
// Run as the user: QT_QPA_PLATFORM=offscreen qml6 demo-contacts.qml -- NAME...
import QtQuick
import org.nemomobile.contacts 1.0

PeopleModel {
    id: people

    readonly property var names: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    property var targets: []

    filterType: PeopleModel.FilterAll
    requiredProperty: PeopleModel.NoPropertyRequired

    onPopulatedChanged: {
        if (!populated) {
            return
        }
        for (let i = 0; i < count; i++) {
            const person = personByRow(i)
            if (names.indexOf(person.displayLabel) !== -1) {
                targets.push(person)
                person.ensureComplete()
            }
        }
        printTimer.start()
    }

    // The list has only the names: the other details load in the background
    property Timer printTimer: Timer {
        interval: 200
        repeat: true
        onTriggered: {
            if (people.targets.some(person => !person.complete)) {
                return
            }
            for (const person of people.targets) {
                const number = person.phoneDetails.length > 0 ? person.phoneDetails[0].number.replace(/ /g, "") : ""
                console.info(person.displayLabel + "|" + number + "|"
                             + person.avatarUrl.toString().replace(/^file:\/\//, ""))
            }
            Qt.exit(0)
        }
    }

    property Timer timeout: Timer {
        interval: 15000
        running: true
        onTriggered: {
            console.warn("The contacts did not load")
            Qt.exit(1)
        }
    }
}
