import QtQuick
import Quickshell
import Quickshell.Services.UPower

Scope {
    readonly property var battery:Array.from(UPower.devices.values).find(device=>device.isLaptopBattery&&device.ready&&device.isPresent)??null
    readonly property bool available:!!battery
    readonly property int percent:available?Math.round(battery.percentage*100):0
    readonly property bool discharging:UPower.onBattery
}
