import Quickshell

Scope {
    id: state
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
    readonly property var focusedClient: clients.snapshot?.find(client => client?.is_focused) ?? null

    function visibleTags(monitor) {
        const available = tagsByOutput[monitor] ?? [];
        const permanent = [1, 2, 3, 4].map(index =>
            available.find(tag => tag?.index === index) ?? { index });
        const extra = available.filter(tag => tag?.index > 4 && (tag.is_active || tag.client_count > 0));
        return permanent.concat(extra.sort((left, right) => left.index - right.index));
    }

    MangoWatch { id: tags; topic: "all-tags"; snapshotKey: "all_tags" }
    MangoWatch { id: clients; topic: "all-clients"; snapshotKey: "clients" }
}
