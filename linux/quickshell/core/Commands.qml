pragma Singleton
import QtQuick

QtObject {
    function keys(action: string): var {
        const map = Settings.shortcuts
        if (map.native[action]) return [map.native[action].key].filter(Boolean)
        return map.shortcuts.filter(entry => entry.action === action).map(entry => entry.key)
    }

    function argv(role: string): var {
        return Settings.launchArgv[role] || []
    }
}
