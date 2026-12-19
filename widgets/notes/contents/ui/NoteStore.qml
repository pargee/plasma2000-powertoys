import QtQml
import QtCore

// Serialize reads and writes. A tab change waits for the current draft to
// reach disk, including edits made while an earlier save was in progress.
QtObject {
    id: store

    required property var source
    required property int instanceId
    required property string directory
    property string scriptPath: decodeURIComponent(Qt.resolvedUrl("../scripts/notes_io.py").toString().slice(7))

    property string activeSheet: "scratch"
    property string activeDirectory: ""
    property string text: ""
    property string filePath: ""
    property string status: "Loading..."
    property bool dirty: false
    property bool saveFailed: false
    property string nextSheet: ""
    property var request: null
    readonly property bool editable: filePath !== "" && !nextSheet && !request?.reading

    // Only the fixed path enters the executable source name. The runtime
    // directory is private to the logged-in user, even with multiple widgets.
    readonly property Settings staging: Settings {
        location: StandardPaths.writableLocation(StandardPaths.RuntimeLocation)
                  + "/plasma2000-notes-" + store.instanceId + ".ini"
    }

    readonly property Timer debounce: Timer {
        interval: 850
        onTriggered: store.flush()
    }

    // Allow Plasma to retire the disconnected source before reusing it.
    readonly property Timer dispatch: Timer {
        interval: 50
        onTriggered: store.startRequest()
    }

    function quote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'";
    }

    function edit(value) {
        if (!editable || value === text) return;
        text = value;
        dirty = true;
        saveFailed = false;
        status = "Modified";
        debounce.restart();
    }

    function open(sheet) {
        nextSheet = sheet;
        flush();
    }

    function flush() {
        debounce.stop();
        if (!request && (dirty || nextSheet)) dispatch.restart();
    }

    function startRequest() {
        if (request || (!dirty && !nextSheet)) return;
        if (source.connectedSources.length > 0) return;
        const reading = !dirty;
        const sheet = reading ? nextSheet : activeSheet;
        const dir = reading ? directory : activeDirectory;
        const cmd = "timeout -k 2 10 python3 " + quote(scriptPath)
            + (reading ? " read " : " write ") + quote(sheet) + " " + quote(dir)
            + (reading ? "" : " " + quote(staging.location));
        request = { reading, sheet, dir, text, stamp: Date.now() };
        status = reading ? "Loading..." : "Saving...";
        if (reading) {
            nextSheet = "";
        } else {
            // Percent encoding keeps the UTF-8 JSON independent of INI quoting.
            staging.setValue("payload", encodeURIComponent(JSON.stringify({
                sheet, text, stamp: request.stamp
            })));
            staging.sync();
        }
        source.connectSource(cmd);
    }

    function finish(data) {
        const sent = request;
        if (!sent) return;
        request = null;
        if (!sent.reading) {
            staging.setValue("payload", "");
            staging.sync();
        }
        let result = null;
        try {
            result = JSON.parse(data.stdout);
        } catch (error) {
            // Killed and timed-out helpers normally have no JSON output.
        }
        if (data["exit code"] !== 0 || result?.ok !== true || result.sheet !== sent.sheet
                || !result.path || (sent.reading ? typeof result.text !== "string" : result.stamp !== sent.stamp)) {
            status = sent.reading ? "Load error" : "Save error";
            saveFailed = !sent.reading;
            if (saveFailed) nextSheet = "";
            else if (nextSheet) flush();
            return;
        }
        if (sent.reading) {
            activeDirectory = sent.dir;
            activeSheet = sent.sheet;
            text = result.text;
        }
        filePath = result.path;
        saveFailed = false;
        dirty = !sent.reading && sent.text !== text;
        status = dirty ? "Modified" : "Saved";
        if (dirty || nextSheet) flush();
    }
}
