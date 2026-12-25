// Marks some demo contacts as favorites; the contact list of glacier-contacts shows them at the top.
// Run as the user after the contacts step: QT_QPA_PLATFORM=offscreen qml6 demo-favorites.qml
import QtQuick
import org.nemomobile.contacts 1.0

PeopleModel {
    id: people

    readonly property var favorites: ["Aisha Rahman", "Oliver Smith", "Yuki Tanaka", "Mateo González"]

    filterType: PeopleModel.FilterAll
    requiredProperty: PeopleModel.NoPropertyRequired

    property var targets: []

    onPopulatedChanged: {
        if (!populated) {
            return
        }
        for (let i = 0; i < count; i++) {
            const person = personByRow(i)
            if (favorites.indexOf(person.displayLabel) !== -1 && !person.favorite) {
                targets.push(person)
                person.fetchConstituents()
            }
        }
        console.info("new favorites:", targets.length, "of", favorites.length)
        saveTimer.start()
    }

    // The backend saves only the constituents of an aggregate contact; they are fetched in the background
    property Timer saveTimer: Timer {
        interval: 1000
        onTriggered: {
            for (const person of people.targets) {
                for (const id of person.constituents) {
                    const constituent = people.personById(id)
                    constituent.favorite = true
                    if (!people.savePerson(constituent)) {
                        console.warn("Cannot save", person.displayLabel)
                    }
                }
            }
            exitTimer.start()
        }
    }

    // The contacts are saved in the background
    property Timer exitTimer: Timer {
        interval: 2000
        onTriggered: Qt.exit(0)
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
