import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "pastilhas.blood-release"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // How often to look at the feed. The script reads one small slice of it.
  readonly property int checkIntervalMs: 30 * 60 * 1000

  readonly property color bloodRed: "#DC1F3B"

  // Latest reading; empty until the first check succeeds.
  property string tag: ""
  property string link: ""
  property string updated: ""

  // The Blood installed on this machine; empty when it is missing or silent.
  property string localVersion: ""

  // The installed version differs from the latest release. Needs both readings,
  // so a failed check or a missing install never blinks.
  readonly property bool misaligned: tag !== "" && localVersion !== "" && tag.replace(/^v/, "") !== localVersion

  // Flipped by the blink timer below while misaligned; the button fades out with it.
  property bool blinkDim: false

  readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("check-release.sh").toString().replace(/^file:\/\//, ""))

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Single-quote a value for the shell. The script already restricts the tag and
  // link to safe characters; this keeps the notification text safe regardless.
  function shellQuote(value) {
    return "'" + String(value).replace(/'/g, "'\\''") + "'"
  }

  function check() {
    if (!proc.running) proc.running = true
  }

  function openRelease() {
    if (root.bar && root.link !== "") root.bar.run("xdg-open " + shellQuote(root.link))
  }

  // Left click while the installed Blood is behind: run `blood update` in a
  // floating terminal, so its progress and any upgrade notes stay visible.
  // (`blood rewrite --to` is not this: it migrates a project's source code and
  // needs a project folder.) Does nothing when the versions already match.
  // The shell's PATH lacks ~/.blood/bin, so the command adds it.
  function startUpdate() {
    if (!root.bar || !root.misaligned) return
    root.bar.run("omarchy-launch-floating-terminal-with-presentation "
      + shellQuote('PATH="$HOME/.blood/bin:$PATH" blood update'))
  }

  function releasedOn() {
    if (updated === "") return ""
    var date = new Date(updated)
    if (isNaN(date.getTime())) return ""
    return date.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), Locale.ShortFormat)
  }

  readonly property string tooltip: {
    if (tag === "") return strings.t("tooltip.unavailable")
    var lines = [strings.t("tooltip.title").arg(tag)]
    var when = releasedOn()
    if (when !== "") lines.push(strings.t("tooltip.released").arg(when))
    if (misaligned) lines.push(strings.t("tooltip.mismatch").arg(localVersion))
    else if (localVersion !== "") lines.push(strings.t("tooltip.installed").arg(localVersion))
    lines.push(strings.t(misaligned ? "tooltip.hintUpdate" : "tooltip.hint"))
    return lines.join("\n")
  }

  Process {
    id: proc
    command: ["bash", root.scriptPath]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var lines = text.split("\n")
        // A failed check prints nothing; keep showing the last good reading.
        if (lines.length < 4 || lines[0] === "") return
        root.tag = lines[0]
        root.link = lines[1]
        root.updated = lines[2]
        root.localVersion = lines[5] || ""
        if (lines[3] === "1" && root.bar) {
          root.bar.run("omarchy-notification-send "
            + root.shellQuote(strings.t("notify.title").arg(lines[0])) + " "
            + root.shellQuote(strings.t("notify.body").arg(lines[4] || "")))
        }
      }
    }
  }

  Timer {
    interval: root.checkIntervalMs
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.check()
  }

  // Blink while the installed Blood is not the latest release. WidgetButton
  // owns its opacity and fades it (140 ms) between full and invisible, so this
  // only flips `concealed`. The timer exists only while misaligned; an aligned
  // widget is idle. The slot keeps its width while hidden, so nothing shifts.
  Timer {
    interval: 800
    repeat: true
    running: root.misaligned
    onTriggered: root.blinkDim = !root.blinkDim
    onRunningChanged: if (!running) root.blinkDim = false
  }

  // While misaligned, re-read only the installed version every 30 seconds, so
  // the blink stops soon after an update finishes. A local command, no network.
  Process {
    id: localProc
    command: ["bash", root.scriptPath, "--local"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.localVersion = text.trim()
    }
  }

  Timer {
    interval: 30000
    repeat: true
    running: root.misaligned
    onTriggered: if (!localProc.running) localProc.running = true
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    concealed: root.misaligned && root.blinkDim
    // nf-md-water (U+F058C), then the release tag once it is known.
    text: "\u{F058C}" + (root.tag !== "" ? " " + root.tag : "")
    tooltipText: root.tooltip
    // Blood red, lifted a little from the classic #8a0303 so it reads on a dark bar.
    foreground: root.bloodRed
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.check()
      else if (mouseButton === Qt.MiddleButton) root.openRelease()
      else root.startUpdate()
    }
  }
}
