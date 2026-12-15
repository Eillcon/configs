import Quickshell

Scope {
    id: state
    property bool available: true
    property int permanentCount: 4
    readonly property bool clientsReady: clients.snapshot !== null
    readonly property var tagsByOutput: {
        const outputs = Object.create(null);
        for (const entry of tags.snapshot ?? []) {
            if (typeof entry?.monitor === "string" && Array.isArray(entry.tags))
                outputs[entry.monitor] = entry.tags;
        }
        return outputs;
    }
    readonly property var fullscreenOutputs: {
        const outputs = new Set();
        for (const client of clients.snapshot ?? []) {
            if (client?.is_visible && client.is_fullscreen && !client.is_fakefullscreen)
                outputs.add(client.monitor);
        }
        return outputs;
    }
    readonly property var allClients: clients.snapshot ?? []
    readonly property var focusedClient: clients.snapshot?.find(client => client?.is_focused) ?? null

    function visibleTags(monitor) {
        if (!available) return [];
        const outputTags = tagsByOutput[monitor] ?? [];
        const permanent = Array.from({length: permanentCount}, (_, i) => i + 1).map(index =>
            outputTags.find(tag => tag?.index === index) ?? { index });
        const extra = outputTags.filter(tag => tag?.index > permanentCount && (tag.is_active || tag.client_count > 0));
        return permanent.concat(extra.sort((left, right) => left.index - right.index));
    }

    MangoWatch { id: tags; available: state.available; topic: "all-tags"; snapshotKey: "all_tags" }
    MangoWatch { id: clients; available: state.available; topic: "all-clients"; snapshotKey: "clients" }
}
