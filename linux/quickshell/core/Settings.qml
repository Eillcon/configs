pragma Singleton
import QtQuick

QtObject {
    readonly property var appearance: ({{ .appearance | toJson }})
    readonly property var shortcuts: ({{ .shortcutRegistry | toJson }})
    readonly property var applications: ({{ .plan.applications | toJson }})
    readonly property var roles: ({{ .plan.roles | toJson }})
    readonly property string profile: {{ .profile | quote }}
}
