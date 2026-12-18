pragma Singleton
import QtQuick

QtObject {
    function keys(action: string): var {
        const map = Settings.shortcuts
        if (map.native[action]) return [map.native[action].key].filter(Boolean)
        return map.shortcuts.filter(entry => entry.action === action).map(entry => entry.key)
    }

    function argv(role: string): var {
        const apps = Settings.applications
        const roles = Settings.roles
        const app = apps[roles[role]]
        if (!app) return []
        return app.terminal ? [apps[roles.terminal].command, app.command] : [app.command]
    }
}
