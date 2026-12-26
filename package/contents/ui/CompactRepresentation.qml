import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../code/mawaqit.js" as Mawaqit

MouseArea {
    id: compact

    // Arabic prayer names read right-to-left: Hijri date rightmost, then
    // Fajr through Isha flowing leftward
    LayoutMirroring.enabled: root.rtl
    LayoutMirroring.childrenInherit: true

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool fullMode: root.displayMode === "full"
    readonly property bool ready: root.configured && root.calendar !== null
                                  && root.todayTimes !== null
    readonly property bool showCountdown: Plasmoid.configuration.showCountdownInPanel
    readonly property bool showHijri: Plasmoid.configuration.showHijriInPanel
    // Vertical panel: stack every prayer instead of the next prayer's glyph
    readonly property bool verticalAll: Plasmoid.configuration.verticalShowAllPrayers
    // Vertical panel: the Hijri date as digits on top, day over month over year
    readonly property bool verticalHijri: Plasmoid.configuration.verticalShowHijri
    readonly property var hijriParts: String(root.hijriDateNumeric).split("/")

    // Vertical panel: the next prayer's own glyph, sized to leave room for
    // the countdown line underneath
    // The next prayer is the only one shown here, so there is nothing for
    // bold to set it apart from: always the regular glyph
    readonly property string nextIcon: root.next !== null
        ? prayerIcon(root.next.index, root.next.first, false)
        : Qt.resolvedUrl("../icons/mosque.svg")
    // A glyph has no font weight, so "bold" is a second copy of each SVG with
    // thicker strokes. The geometry is identical, so the icon does not shift
    // when it becomes the next prayer.
    // first: whether that day's first prayer is Fajr or Imsak
    function prayerIcon(index, first, bold) {
        var name = Mawaqit.iconName(index, first,
                                    root.dayExtra !== null ? root.dayExtra.kind : "");
        return Qt.resolvedUrl("../icons/" + name
                              + (bold ? "-bold" : "") + ".svg");
    }

    // Horizontal strip: glyphs in place of prayer names, and the Hijri date
    // as digits. Both are panel-only; the popup is never affected.
    readonly property bool useIcons: Plasmoid.configuration.usePrayerIconsInPanel
    readonly property string hijriText: Plasmoid.configuration.numericHijriInPanel
                                        ? root.hijriDateNumeric : root.hijriDateText
    // Fill the panel thickness, leaving just enough clearance that the glyph
    // never touches the panel edge
    readonly property real iconSide: Math.max(Kirigami.Units.iconSizes.small,
                                              compact.width - Kirigami.Units.smallSpacing * 2)
                                     * compact.panelScale

    // Sunrise, and Subh or Imsak next to the first prayer, are dimmed
    function isMinor(index) {
        return index === 1 || index === 6;
    }

    // Appearance shortcuts (resolved in main.qml). Panel text has to fit
    // the panel's thickness, so its size is cut from the thickness and the
    // panel size setting (50-100%) only shrinks it from there. The loader
    // below is centred, so a smaller strip stays in the middle of the panel.
    readonly property string appFont: root.panelFontFamily
    readonly property real panelScale: Math.max(0.5, Math.min(1, root.panelScale))

    /* ------------------ panel-driven text sizing -----------------------
     * Same recipe as Plasma's digital clock (DigitalClock.qml, state
     * "horizontalPanel"): a label's font.pixelSize is set equal to the box
     * height it is given, the boxes are cut from the panel thickness -
     * 0.71 of it for a single line, 0.56 for the upper of two lines and
     * 0.8 of that for the lower one, so 0.56 + 0.45 fills the thickness -
     * and everything is capped at three times the default font size. The
     * numbers come with the clock's own testing behind them; a family with
     * generous line spacing simply overhangs its box a little instead of
     * hanging out of the panel. */
    readonly property real panelThickness: vertical ? compact.width : compact.height
    readonly property real maxPanelPx: 3 * Kirigami.Theme.defaultFont.pixelSize
    readonly property real oneLinePx: Math.min(panelThickness * 0.71, maxPanelPx) * panelScale
    readonly property real upperLinePx: Math.min(panelThickness * 0.56, maxPanelPx) * panelScale
    readonly property real lowerLinePx: 0.8 * upperLinePx
    // Vertical panel: minutes line under the icon, between the tiny
    // fitted label and a full single line
    readonly property real verticalLinePx: Math.round(Math.min(panelThickness * 0.42,
                                                               maxPanelPx) * panelScale)
    // Smallest size HorizontalFit may shrink either line to
    readonly property int minMinutesPx: 7
    // Vertical "all prayers" stack: the hour and minutes take the minutes
    // line's size, the AM/PM marker a step smaller, and the two dots
    // between them grow with it
    readonly property real periodPx: Math.round(verticalLinePx * 0.75)
    readonly property real dotSide: Math.max(2, Math.round(verticalLinePx * 0.16))
    // One big dot: between the Hijri day, month and year, and between the
    // next prayer's time and the minutes left
    readonly property real bigDotSide: Math.max(3, Math.round(verticalLinePx * 0.26))

    // In "all prayers" mode the next prayer carries its countdown underneath,
    // so it is the two-line case; the other prayers use a slightly smaller
    // single line so the next one stays the largest.
    readonly property bool twoLines: fullMode && showCountdown
    readonly property real nextPx: twoLines ? upperLinePx : oneLinePx
    readonly property real basePx: nextPx / 1.15

    // Icons have one size, cut from the panel thickness alone, so neither
    // the font family nor the display mode changes them
    readonly property int panelIconSide: Math.round(Math.min(panelThickness * 0.6,
                                                             maxPanelPx * 1.3) * panelScale)

    /* ---------------------- optical centring ---------------------------
     * Centring a label centres its line box, and where the digits' ink sits
     * inside that box depends on the family: fonts with a tall ascender or
     * big descender area put the digits visibly below the middle. Measure
     * it once for the chosen family - baseline position from a hidden Text,
     * ink bounds from TextMetrics - and pad every label so the ink, not the
     * box, lands on the centre line. */
    Text {
        id: inkProbe
        visible: false
        text: "0123456789"
        font.family: compact.appFont
        font.pixelSize: 100
    }
    TextMetrics {
        id: inkBounds
        font: inkProbe.font
        text: inkProbe.text
    }
    // Pixels the ink sits below the centre of its line box, per pixel of
    // font size (negative: above)
    readonly property real inkShift: (inkProbe.baselineOffset
                                      + inkBounds.tightBoundingRect.y
                                      + inkBounds.tightBoundingRect.height / 2
                                      - inkProbe.implicitHeight / 2) / 100
    function inkTopPad(px) { return Math.max(0, Math.round(-2 * inkShift * px)); }
    function inkBottomPad(px) { return Math.max(0, Math.round(2 * inkShift * px)); }

    Layout.minimumWidth: vertical ? 0 : mainLoader.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.minimumHeight: vertical ? mainLoader.implicitHeight + Kirigami.Units.smallSpacing * 2 : 0

    // The popup opens on a click only when enabled on the Panel tab
    onClicked: {
        if (root.panelPopupEnabled) {
            root.expanded = !root.expanded;
        }
    }

    Loader {
        id: mainLoader
        anchors.centerIn: parent
        sourceComponent: {
            if (compact.vertical) {
                return compact.verticalAll && compact.ready ? verticalFullComp : verticalComp;
            }
            if (!compact.ready) {
                return placeholderComp;
            }
            return compact.fullMode ? fullHorizontalComp : nextHorizontalComp;
        }
    }

    /* ---------------- vertical panel: glyph + minutes ------------------
     * A vertical panel is only as wide as it is thick, nowhere near enough
     * for a prayer name and a time side by side, so the strip is replaced
     * by the next prayer's glyph with the minutes left underneath. The
     * tooltip still carries the Hijri date and the full countdown, and a
     * click opens the same table the horizontal panel shows. The panel
     * settings can stack every prayer instead (verticalFullComp below). */
    Component {
        id: verticalComp
        ColumnLayout {
            spacing: 0

            Loader {
                Layout.alignment: Qt.AlignHCenter
                active: compact.ready && compact.verticalHijri
                visible: active
                sourceComponent: verticalHijriComp
            }

            Kirigami.Icon {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: compact.iconSide
                Layout.preferredHeight: compact.iconSide
                source: compact.nextIcon
                isMask: true
                color: root.panelTextColor
            }

            PlasmaComponents3.Label {
                id: minutesLabel
                Layout.alignment: Qt.AlignHCenter
                // Minutes line under the icon, cut from the panel thickness
                // like the horizontal sizes; HorizontalFit only steps in if
                // the number is wider than the panel (3 digits after Isha)
                Layout.preferredWidth: compact.panelThickness
                Layout.maximumWidth: compact.panelThickness
                Layout.preferredHeight: compact.verticalLinePx
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: compact.minMinutesPx
                visible: compact.ready && root.countdownMin !== ""
                text: root.countdownMin
                font.family: compact.appFont
                font.pixelSize: compact.verticalLinePx
                color: root.panelTextColor
            }

            // The unit on its own line (m / د / min), at the same size as the
            // minutes, so its length in any language never shrinks them;
            // only this line shrinks if the unit is wider than the panel
            PlasmaComponents3.Label {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: compact.panelThickness
                Layout.maximumWidth: compact.panelThickness
                Layout.preferredHeight: compact.verticalLinePx
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: compact.minMinutesPx
                visible: minutesLabel.visible
                text: Mawaqit.uiString("m", Plasmoid.configuration.labelLanguage)
                font.family: compact.appFont
                font.pixelSize: compact.verticalLinePx
                color: root.panelTextColor
            }
        }
    }

    /* -------------- vertical panel: every prayer, stacked --------------
     * Each prayer stands as a column the panel's width: its glyph, the
     * hour, two dots side by side for the colon, the minutes and, in
     * 12-hour format, the AM/PM marker. Two digits per line fit any panel
     * thickness. The next prayer takes the panel's bold and accent
     * settings, like the horizontal strip, and carries the minutes left
     * under a big dot, as the next-prayer view shows them. After Isha
     * the next prayer is tomorrow's Fajr, which is not in today's stack,
     * so nothing is marked, as on the horizontal strip. */
    Component {
        id: verticalFullComp
        ColumnLayout {
            spacing: Kirigami.Units.smallSpacing * 2

            Loader {
                Layout.alignment: Qt.AlignHCenter
                active: compact.verticalHijri
                visible: active
                sourceComponent: verticalHijriComp
            }

            Repeater {
                model: root.dayOrder
                delegate: ColumnLayout {
                    id: stackCell
                    required property var modelData
                    readonly property bool isNext: root.next !== null
                                                   && root.next.index === modelData
                                                   && !root.next.tomorrow
                    readonly property bool bold: isNext && root.panelBoldNext
                    readonly property color ink: isNext ? root.panelAccentColor
                                                        : root.panelTextColor
                    // dayOrder can grow a moment before dayTimes does
                    readonly property var time: Mawaqit.timeParts(root.dayTimes[modelData] || "00:00",
                                                                  root.use24h,
                                                                  Plasmoid.configuration.labelLanguage)
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 0
                    opacity: compact.isMinor(modelData) ? 0.7 : 1

                    Kirigami.Icon {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: compact.panelIconSide
                        Layout.preferredHeight: compact.panelIconSide
                        source: compact.prayerIcon(stackCell.modelData, root.todayFirst,
                                                   stackCell.bold)
                        isMask: true
                        color: stackCell.ink
                    }

                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: compact.panelThickness
                        Layout.maximumWidth: compact.panelThickness
                        Layout.preferredHeight: font.pixelSize
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: compact.minMinutesPx
                        font.family: compact.appFont
                        font.pixelSize: compact.verticalLinePx
                        text: stackCell.time.hour
                        font.weight: stackCell.bold ? Font.Bold : Font.Normal
                        color: stackCell.ink
                    }

                    // The colon turned on its side. Drawn rather than typed:
                    // a rotated ":" or a two-dot leader sits differently in
                    // every font; two dots stay centred in any of them.
                    // Bold makes them a little larger, as it thickens the digits.
                    Row {
                        id: colonDots
                        readonly property real side: stackCell.bold
                                                     ? Math.round(compact.dotSide * 1.25)
                                                     : compact.dotSide
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: Math.round(compact.dotSide / 2)
                        Layout.bottomMargin: Math.round(compact.dotSide / 2)
                        spacing: side
                        Repeater {
                            model: 2
                            delegate: Rectangle {
                                width: colonDots.side
                                height: colonDots.side
                                radius: width / 2
                                color: stackCell.ink
                            }
                        }
                    }

                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: compact.panelThickness
                        Layout.maximumWidth: compact.panelThickness
                        Layout.preferredHeight: font.pixelSize
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: compact.minMinutesPx
                        font.family: compact.appFont
                        font.pixelSize: compact.verticalLinePx
                        text: stackCell.time.minute
                        font.weight: stackCell.bold ? Font.Bold : Font.Normal
                        color: stackCell.ink
                    }

                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: compact.panelThickness
                        Layout.maximumWidth: compact.panelThickness
                        Layout.preferredHeight: font.pixelSize
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: compact.minMinutesPx
                        font.family: compact.appFont
                        font.pixelSize: compact.periodPx
                        visible: stackCell.time.period !== ""
                        text: stackCell.time.period
                        font.weight: stackCell.bold ? Font.Bold : Font.Normal
                        color: stackCell.ink
                    }

                    // Minutes left: one big dot, the same as between the
                    // Hijri day, month and year, then the number and its unit
                    // on lines of their own. They belong to the next prayer,
                    // so they take its accent and bold too; bold enlarges the
                    // dot as it does the colon's.
                    Rectangle {
                        readonly property real side: stackCell.bold
                                                     ? Math.round(compact.bigDotSide * 1.25)
                                                     : compact.bigDotSide
                        visible: stackCell.isNext && root.countdownMin !== ""
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: side
                        Layout.preferredHeight: side
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        Layout.bottomMargin: Kirigami.Units.smallSpacing
                        radius: side / 2
                        color: stackCell.ink
                    }

                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: compact.panelThickness
                        Layout.maximumWidth: compact.panelThickness
                        Layout.preferredHeight: font.pixelSize
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: compact.minMinutesPx
                        font.family: compact.appFont
                        font.pixelSize: compact.verticalLinePx
                        visible: stackCell.isNext && root.countdownMin !== ""
                        text: root.countdownMin
                        font.weight: stackCell.bold ? Font.Bold : Font.Normal
                        color: stackCell.ink
                    }

                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: compact.panelThickness
                        Layout.maximumWidth: compact.panelThickness
                        Layout.preferredHeight: font.pixelSize
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: compact.minMinutesPx
                        font.family: compact.appFont
                        font.pixelSize: compact.verticalLinePx
                        visible: stackCell.isNext && root.countdownMin !== ""
                        text: Mawaqit.uiString("m", Plasmoid.configuration.labelLanguage)
                        font.weight: stackCell.bold ? Font.Bold : Font.Normal
                        color: stackCell.ink
                    }
                }
            }
        }
    }

    /* --------------- vertical panel: Hijri date on top -----------------
     * The horizontal strip's Hijri date as digits, turned on its end:
     * day, a big dot, month, a big dot, the year, then the same thin
     * separator the horizontal strip draws between the date and the
     * prayers. DemiBold, like the horizontal date. Four digits fit the
     * width of any panel at this size; HorizontalFit only steps in for a
     * wide custom font. Shown above both vertical views. */
    Component {
        id: verticalHijriComp
        ColumnLayout {
            spacing: 0

            Repeater {
                model: compact.hijriParts
                delegate: ColumnLayout {
                    id: hijriPart
                    required property string modelData
                    required property int index
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 0

                    Rectangle {
                        visible: hijriPart.index > 0
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: compact.bigDotSide
                        Layout.preferredHeight: compact.bigDotSide
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        Layout.bottomMargin: Kirigami.Units.smallSpacing
                        radius: width / 2
                        color: root.panelTextColor
                    }

                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: compact.panelThickness
                        Layout.maximumWidth: compact.panelThickness
                        Layout.preferredHeight: compact.verticalLinePx
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: compact.minMinutesPx
                        text: hijriPart.modelData
                        font.family: compact.appFont
                        font.pixelSize: compact.verticalLinePx
                        font.weight: Font.DemiBold
                        color: root.panelTextColor
                    }
                }
            }

            // The horizontal strip's separator, turned to lie across the panel
            Kirigami.Separator {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: compact.panelThickness - Kirigami.Units.smallSpacing * 2
                Layout.topMargin: Kirigami.Units.smallSpacing * 2
                Layout.bottomMargin: Kirigami.Units.smallSpacing * 2
            }
        }
    }

    /* ------------- not configured / loading placeholder -------------- */
    Component {
        id: placeholderComp
        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: Qt.resolvedUrl("../icons/mosque.svg")
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            PlasmaComponents3.Label {
                visible: !root.configured && !compact.vertical
                text: i18n("Set mosque")
                opacity: 0.7
            }
        }
    }

    /* ---------------- next-prayer mode, horizontal panel --------------
     * Same Hijri date + separator as the full-mode strip, so the date is
     * presented identically in both display modes, followed by the next
     * prayer and its optional countdown. */
    Component {
        id: nextHorizontalComp
        RowLayout {
            spacing: Kirigami.Units.smallSpacing * 1.5

            PlasmaComponents3.Label {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: compact.oneLinePx
                verticalAlignment: Text.AlignVCenter
                topPadding: compact.inkTopPad(font.pixelSize)
                bottomPadding: compact.inkBottomPad(font.pixelSize)
                visible: compact.showHijri
                text: compact.hijriText
                font.family: compact.appFont
                font.pixelSize: compact.oneLinePx
                font.weight: Font.DemiBold
                color: root.panelTextColor
            }

            Kirigami.Separator {
                visible: compact.showHijri
                Layout.fillHeight: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing
            }

            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    visible: compact.useIcons && root.next !== null
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: compact.panelIconSide
                    Layout.preferredHeight: compact.panelIconSide
                    // Only the next prayer is shown, so bold has nothing to
                    // set it apart from
                    source: root.next !== null
                            ? compact.prayerIcon(root.next.index, root.next.first, false)
                            : ""
                    isMask: true
                    color: root.panelTextColor
                }
                PlasmaComponents3.Label {
                    id: nextLabel
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: compact.oneLinePx
                    verticalAlignment: Text.AlignVCenter
                    topPadding: compact.inkTopPad(font.pixelSize)
                    bottomPadding: compact.inkBottomPad(font.pixelSize)
                    text: compact.useIcons
                          ? root.nextTimeFormatted
                          : root.nextName + " " + root.nextTimeFormatted
                    font.family: compact.appFont
                    font.pixelSize: compact.oneLinePx
                    font.weight: Font.DemiBold
                    color: root.panelTextColor
                }
                PlasmaComponents3.Label {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: compact.oneLinePx
                    verticalAlignment: Text.AlignVCenter
                    topPadding: compact.inkTopPad(font.pixelSize)
                    bottomPadding: compact.inkBottomPad(font.pixelSize)
                    visible: compact.showCountdown
                    text: "· " + root.countdown
                    font.family: compact.appFont
                    font.pixelSize: compact.oneLinePx
                    color: root.panelTextColor
                    opacity: 0.7
                }
            }
        }
    }

    /* --------------- all-prayers mode, horizontal panel ----------------
     * One line: Hijri date first, then every prayer. The next prayer gets
     * its remaining time (h:mm) right beneath it. */
    Component {
        id: fullHorizontalComp
        RowLayout {
            spacing: Kirigami.Units.smallSpacing * 1.5

            PlasmaComponents3.Label {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: compact.basePx
                verticalAlignment: Text.AlignVCenter
                topPadding: compact.inkTopPad(font.pixelSize)
                bottomPadding: compact.inkBottomPad(font.pixelSize)
                visible: compact.showHijri
                text: compact.hijriText
                font.family: compact.appFont
                font.pixelSize: compact.basePx
                font.weight: Font.DemiBold
                color: root.panelTextColor
            }

            Kirigami.Separator {
                visible: compact.showHijri
                Layout.fillHeight: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing
            }

            Repeater {
                model: root.dayOrder
                delegate: RowLayout {
                    id: prayerCell
                    required property var modelData
                    readonly property bool isNext: root.next !== null
                                                   && root.next.index === modelData
                                                   && !root.next.tomorrow
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Kirigami.Units.smallSpacing
                    opacity: compact.isMinor(modelData) ? 0.7 : 1

                    // Sibling of the text column, not part of it: the next
                    // prayer's cell grows downwards by a countdown line, and
                    // an icon inside the column would ride up half a line and
                    // break alignment with the other prayers' icons
                    readonly property real linePx: isNext ? compact.nextPx : compact.basePx

                    Kirigami.Icon {
                        visible: compact.useIcons
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: compact.panelIconSide
                        Layout.preferredHeight: compact.panelIconSide
                        source: compact.prayerIcon(prayerCell.modelData, root.todayFirst,
                                                   prayerCell.isNext && root.panelBoldNext)
                        isMask: true
                        color: prayerCell.isNext ? root.panelAccentColor
                                                 : root.panelTextColor
                    }

                    // Each label is given exactly the box its font.pixelSize
                    // is cut from, so the two stacked lines of the next
                    // prayer add up to the panel thickness whatever the font
                    Column {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0

                        PlasmaComponents3.Label {
                            id: cellLabel
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: prayerCell.linePx
                            verticalAlignment: Text.AlignVCenter
                            topPadding: compact.inkTopPad(font.pixelSize)
                            bottomPadding: compact.inkBottomPad(font.pixelSize)
                            text: (compact.useIcons
                                   ? "" : root.dayNames[prayerCell.modelData] + " ")
                                  + root.dayLabels[prayerCell.modelData]
                            font.family: compact.appFont
                            font.weight: (prayerCell.isNext && root.panelBoldNext)
                                         ? Font.Bold : Font.Normal
                            font.pixelSize: prayerCell.linePx
                            color: prayerCell.isNext ? root.panelAccentColor
                                                     : root.panelTextColor
                        }

                        PlasmaComponents3.Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: compact.lowerLinePx
                            verticalAlignment: Text.AlignVCenter
                            topPadding: compact.inkTopPad(font.pixelSize)
                            bottomPadding: compact.inkBottomPad(font.pixelSize)
                            visible: prayerCell.isNext && compact.showCountdown
                                     && root.countdownHM !== ""
                            text: Mawaqit.inCountdown(root.countdownHM,
                                                      Plasmoid.configuration.labelLanguage)
                            font.family: compact.appFont
                            font.pixelSize: compact.lowerLinePx
                            color: root.panelAccentColor
                            opacity: 0.85
                        }
                    }
                }
            }
        }
    }
}
