// Replaces the alarms of the clock (timed) with the demo alarms: every day, once, on workdays, and a disabled one.
// "remove" as the last argument deletes only the demo alarms instead.
// Run as the user: QT_QPA_PLATFORM=offscreen qml6 demo-alarms.qml -- add|remove
import QtQuick
import Nemo.Alarms

Instantiator {
    id: root

    // daysOfWeek: the letters of glacier-alarmclock, mtwTfsS; empty = once
    readonly property var demoAlarms: [
        { hour: 6, minute: 30, daysOfWeek: "mtwTf", enabled: true },
        { hour: 7, minute: 45, daysOfWeek: "mtwTfsS", enabled: true },
        { hour: 14, minute: 15, daysOfWeek: "", enabled: true },
        { hour: 9, minute: 30, daysOfWeek: "sS", enabled: false }
    ]
    readonly property bool remove: Qt.application.arguments[Qt.application.arguments.length - 1] === "remove"

    function key(alarm) {
        return alarm.hour + ":" + alarm.minute + ":" + alarm.daysOfWeek
    }

    function update() {
        const demoKeys = demoAlarms.map(key)
        const alarms = []
        for (let i = 0; i < count; i++) {
            alarms.push(objectAt(i).alarm)
        }
        // A deleted alarm leaves the model at once: collect them first
        if (remove) {
            for (const alarm of alarms) {
                if (demoKeys.indexOf(key(alarm)) !== -1) {
                    console.info("Deleting the alarm", key(alarm))
                    alarm.deleteAlarm()
                }
            }
        } else {
            // Earlier alarms would be mixed into the demo list
            for (const alarm of alarms) {
                console.info("Deleting the earlier alarm", key(alarm))
                alarm.deleteAlarm()
            }
            for (const demo of demoAlarms) {
                const alarm = alarmsModel.createAlarm()
                alarm.title = "Alarm"
                alarm.hour = demo.hour
                alarm.minute = demo.minute
                alarm.daysOfWeek = demo.daysOfWeek
                alarm.enabled = demo.enabled
                alarm.maximalTimeoutSnoozeCount = 2
                alarm.save()
                console.info("Added the alarm", key(demo))
            }
        }
        // timed saves in the background
        exitTimer.start()
    }

    model: AlarmsModel {
        id: alarmsModel
        onPopulatedChanged: {
            if (populated) {
                Qt.callLater(root.update)
            }
        }
    }

    delegate: QtObject {
        required property QtObject alarm
    }

    property Timer exitTimer: Timer {
        interval: 2000
        onTriggered: Qt.exit(0)
    }

    property Timer timeout: Timer {
        interval: 10000
        running: true
        onTriggered: {
            console.warn("The alarms did not load")
            Qt.exit(1)
        }
    }
}
