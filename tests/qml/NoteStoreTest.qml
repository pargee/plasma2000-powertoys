import QtQuick
import "../../widgets/notes/contents/ui" as Notes

// Only the Plasma process launcher is replaced. Drive the production store
// synchronously to cover races without waiting for the debounce timer.
QtObject {
    id: test
    property var connectedSources: []
    property var commands: []
    property Notes.NoteStore notes: Notes.NoteStore {
        instanceId: 27
        directory: "/tmp/notes test"
        source: test
    }

    function connectSource(cmd) {
        check(!connectedSources.length, "simultaneous requests");
        commands.push(cmd);
        connectedSources = [cmd];
    }

    function check(condition, message) {
        if (!condition) throw new Error(message);
    }

    function finish(code, stdout) {
        check(connectedSources.length === 1, "no request in flight");
        connectedSources = [];
        notes.finish({ "exit code": code, stdout });
    }

    function success(sheet, text) {
        finish(0, JSON.stringify({ ok: true, sheet, text, path: sheet + ".md", stamp: notes.request.stamp }));
    }

    function run() {
        notes.open("scratch");
        notes.startRequest();
        success("scratch", "from disk");
        notes.edit("first draft");
        notes.startRequest();
        const write = commands[1];
        check(!write.includes("draft"), "note entered command");
        notes.open("todo");
        finish(124, "");
        check(notes.status === "Save error" && notes.saveFailed, "timeout reported saved");
        check(notes.activeSheet === "scratch" && notes.editable && notes.text === "first draft",
              "lost draft or switched tabs after timeout");
        for (const bad of ["", "invalid", '{"ok":false}', '{"ok":true,"sheet":"scratch","path":"scratch.md","stamp":-1}']) {
            notes.startRequest();
            finish(0, bad);
            check(notes.saveFailed && notes.dirty, "accepted missing or stale acknowledgement");
        }
        notes.startRequest();
        notes.edit("latest edit");
        notes.open("todo");
        success("scratch");
        check(notes.dirty && notes.status !== "Saved", "earlier save acknowledged a later edit");
        notes.startRequest();
        check(connectedSources[0] === write, "source name changed with the note");
        success("scratch");
        check(!notes.dirty && !notes.staging.value("payload"), "draft was not cleared");
        notes.startRequest();
        success("todo", "second sheet");
        check(notes.activeSheet === "todo" && notes.text === "second sheet", "queued switch lost");
        notes.open("snippets");
        notes.startRequest();
        finish(1, "");
        check(notes.status === "Load error" && notes.text === "second sheet", "failed read lost text");
    }

    Component.onCompleted: Qt.callLater(function() {
        try {
            run();
            Qt.quit();
        } catch (error) {
            console.error(error);
            Qt.exit(1);
        }
    })
}
