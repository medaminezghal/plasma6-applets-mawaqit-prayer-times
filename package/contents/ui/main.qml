import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "../code/mawaqit.js" as Mawaqit
import "../code/dial.js" as Dial

PlasmoidItem {
    id: root

    /* ------------------------------ state ------------------------------ */

    readonly property string mosqueSlug: Plasmoid.configuration.mosqueSlug
    // Fetched name survives the config dialog writing back a stale empty
    // mosqueName snapshot over the value stored during an in-flight fetch
    property string fetchedName: ""
    readonly property string mosqueName: Mawaqit.cleanMosqueName(
                                             fetchedName !== "" ? fetchedName
                                             : Plasmoid.configuration.mosqueName !== ""
                                             ? Plasmoid.configuration.mosqueName
                                             : Plasmoid.configuration.mosqueSlug)
    readonly property bool configured: mosqueSlug !== ""
    readonly property bool use24h: Plasmoid.configuration.use24h
    readonly property string displayMode: Plasmoid.configuration.displayMode
    // In a panel the popup is off unless enabled on the Panel tab: a click
    // does nothing, and the global shortcut, which expands the widget
    // through PlasmoidItem's activated handler, is turned back here
    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                                    || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool panelPopupEnabled: Plasmoid.configuration.panelPopupEnabled
    // root.expanded, not expanded: the signal has a parameter of that name,
    // and assigning to it would leave the property unchanged
    onExpandedChanged: () => {
        if (root.expanded && root.inPanel && !root.panelPopupEnabled) {
            root.expanded = false;
        }
    }
    // Disabled while open: close it
    onPanelPopupEnabledChanged: {
        if (!panelPopupEnabled && inPanel) {
            expanded = false;
        }
    }

    /* ----------------------- appearance (config) ----------------------- */
    // Resolved once here so the representations stay declarative and don't
    // each re-implement the "custom value or fall back to the theme" logic.
    // The app* values style the expanded view (desktop widget or panel
    // popup); the panel* values style the panel strip.
    readonly property string appFontFamily: Plasmoid.configuration.fontFamily !== ""
                                            ? Plasmoid.configuration.fontFamily
                                            : Kirigami.Theme.defaultFont.family
    readonly property real appFontScale: Plasmoid.configuration.fontScale
    readonly property bool appBoldNext: Plasmoid.configuration.boldNextPrayer

    readonly property color appTextColor: Plasmoid.configuration.customTextColor
                                          ? Plasmoid.configuration.textColor
                                          : Kirigami.Theme.textColor
    readonly property color appAccentColor: Plasmoid.configuration.customAccentColor
                                            ? Plasmoid.configuration.accentColor
                                            : Kirigami.Theme.highlightColor
    readonly property bool appCustomBackground: Plasmoid.configuration.customBackground
    readonly property color appBackgroundColor: Qt.rgba(
                                            Plasmoid.configuration.backgroundColor.r,
                                            Plasmoid.configuration.backgroundColor.g,
                                            Plasmoid.configuration.backgroundColor.b,
                                            Plasmoid.configuration.backgroundOpacity / 100)
    readonly property int appBackgroundRadius: Plasmoid.configuration.backgroundRadius

    // Layout of the expanded view. Anything unknown (a value written by a
    // newer version, say) falls back to the table, which every version has.
    readonly property string appLayout: ["sundial", "cards", "horizon", "kaaba", "qalam"]
                                        .indexOf(Plasmoid.configuration.layout) >= 0
                                        ? Plasmoid.configuration.layout : "classic"
    // The Sundial stands on a Sky drawn from today's times, so until they
    // are loaded the theme frame stays in place behind the busy indicator
    // or the placeholder message.
    readonly property bool appSkyBackground: appLayout === "sundial"
                                             && configured && calendar !== null
    // The Horizon layout is its own background, the sky over a mosque;
    // like the Sky, only once today's times are there to draw it from
    // Its mosque; anything unknown falls back to al-Aqsa
    readonly property string appHorizonMosque: Plasmoid.configuration.horizonMosque === "nabawi"
                                               ? "nabawi" : "aqsa"
    readonly property bool appHorizonScene: appLayout === "horizon"
                                            && configured && calendar !== null
    // The Kaaba layout is its own background too, its black cloth
    readonly property bool appKaabaScene: appLayout === "kaaba"
                                          && configured && calendar !== null
    // And the Qalam layout, its sheet of paper
    readonly property bool appQalamScene: appLayout === "qalam"
                                          && configured && calendar !== null
    // Whether the expanded view paints its own background, in which case
    // the theme frame is turned off underneath it
    readonly property bool appPaintsBackground: appCustomBackground || appSkyBackground
                                                || appHorizonScene || appKaabaScene
                                                || appQalamScene

    readonly property string panelFontFamily: Plasmoid.configuration.panelFontFamily !== ""
                                              ? Plasmoid.configuration.panelFontFamily
                                              : Kirigami.Theme.defaultFont.family
    readonly property real panelScale: Plasmoid.configuration.panelScale
    readonly property bool panelBoldNext: Plasmoid.configuration.panelBoldNextPrayer
    readonly property color panelTextColor: Plasmoid.configuration.panelCustomTextColor
                                            ? Plasmoid.configuration.panelTextColor
                                            : Kirigami.Theme.textColor
    readonly property color panelAccentColor: Plasmoid.configuration.panelCustomAccentColor
                                              ? Plasmoid.configuration.panelAccentColor
                                              : Kirigami.Theme.highlightColor

    // Before the panel had its own appearance keys, the font, bold and
    // color settings styled both the panel and the popup. Copy them into
    // the panel keys once, so an update doesn't reset a customized panel
    // to the theme.
    function separatePanelAppearance() {
        var c = Plasmoid.configuration;
        if (c.panelAppearanceSeparated) {
            return;
        }
        c.panelFontFamily = c.fontFamily;
        c.panelBoldNextPrayer = c.boldNextPrayer;
        c.panelCustomTextColor = c.customTextColor;
        c.panelTextColor = c.textColor;
        c.panelCustomAccentColor = c.customAccentColor;
        c.panelAccentColor = c.accentColor;
        c.panelAppearanceSeparated = true;
    }

    property var calendar: null
    property var todayTimes: null      // [fajr or imsak, shuruq, dhuhr, asr, maghrib, isha]
    property string todayFirst: "fajr" // which of the two the first one is
    property var todayExtra: null      // {kind, time}: Subh after Imsak, or Imsak before Fajr
    property var next: null            // {index, time, date, tomorrow, estimated?, first}
    property string countdown: ""
    property string countdownFull: ""  // with seconds, for the expanded view
    property string countdownHM: ""
    property string countdownMin: ""
    property string countdownClock: "" // "hh:mm:ss", for the Sundial and Cards layouts
    property real nextProgress: 0      // 0..1 of the way from the previous prayer to the next
    property string hijriDateText: ""
    property string hijriDateNumeric: ""
    property bool fetching: false
    property string errorMessage: ""
    property bool calendarFromPreviousYear: false
    // Outstanding request plus a token identifying it. QML's XMLHttpRequest
    // has no timeout (QTBUG-38096), so a connection that is accepted and then
    // stalls - captive portal, half-open socket after a resume - would leave
    // "fetching" true for good, disabling Refresh and short-circuiting every
    // later refetch() at its guard. The watchdog below aborts it; the token
    // makes the late callback a no-op.
    property var pendingRequest: null
    property int fetchToken: 0
    // Whether the outstanding fetch was forced, so a retry repeats it the
    // same way
    property bool fetchForced: false

    // Quick retries after a failed fetch before falling back to the hourly
    // timer. Plasma often starts before the network is up, and on a fresh
    // install (no cache) the widget would otherwise show an error for up to
    // an hour.
    readonly property var retryDelays: [60 * 1000, 5 * 60 * 1000, 15 * 60 * 1000]
    property int retryCount: 0

    // Year/month/day packed into one int. Comparing getDate() alone missed a
    // rollover onto the same day number - suspend on 14 Sept, resume on
    // 14 Oct and the widget kept September's row and Hijri date until the
    // next midnight.
    property int lastComputedDay: -1
    function dayKey(d) {
        return d.getFullYear() * 10000 + d.getMonth() * 100 + d.getDate();
    }

    readonly property var names: Mawaqit.prayerNames(Plasmoid.configuration.labelLanguage,
                                                         todayFirst)
    readonly property bool rtl: Mawaqit.isArabic(Plasmoid.configuration.labelLanguage)
    // Named after its own day: after Isha it is tomorrow's first prayer,
    // which can be Imsak when today's is Fajr
    readonly property string nextName: next
        ? Mawaqit.prayerNames(Plasmoid.configuration.labelLanguage, next.first)[next.index]
        : ""
    readonly property string nextTimeFormatted: next
        ? Mawaqit.formatTime(next.time, use24h, Plasmoid.configuration.labelLanguage)
        : ""

    /* What the panel and the Classic, Sundial, Cards and Horizon layouts
     * show: the day's six times, then at index 6 the one next to the first
     * prayer when there is one to show (todayExtra). dayOrder lists the shown
     * ones by index, in order of time. The Kaaba and the Qalam have the five
     * prayers only. */
    readonly property var dayExtra: todayExtra !== null
                                    && (todayExtra.kind === "subh"
                                        ? Plasmoid.configuration.showSubh
                                        : Plasmoid.configuration.showImsak)
                                    ? todayExtra : null
    readonly property var dayOrder: {
        var order = dayExtra === null ? [0] : dayExtra.kind === "imsak" ? [6, 0] : [0, 6];
        return order.concat(Plasmoid.configuration.showSunrise ? [1, 2, 3, 4, 5]
                                                               : [2, 3, 4, 5]);
    }
    readonly property var dayTimes: todayTimes && dayExtra !== null
                                    ? todayTimes.concat([dayExtra.time]) : todayTimes
    readonly property var dayNames: dayExtra !== null
                                    ? names.concat([Mawaqit.uiString(dayExtra.kind, Plasmoid.configuration.labelLanguage)])
                                    : names
    readonly property var dayLabels: {
        var out = [];
        for (var i = 0; dayTimes && i < dayTimes.length; ++i) {
            out.push(Mawaqit.formatTime(dayTimes[i], use24h,
                                        Plasmoid.configuration.labelLanguage));
        }
        return out;
    }

    Plasmoid.icon: Qt.resolvedUrl("../icons/mosque.svg").toString()

    // When the expanded view paints its own background (a custom one, or the
    // Sundial's Sky), drop the theme frame so ours is the only thing drawn
    // behind the content.
    Plasmoid.backgroundHints: appPaintsBackground
                              ? PlasmaCore.Types.NoBackground
                              : (PlasmaCore.Types.DefaultBackground
                                 | PlasmaCore.Types.ConfigurableBackground)

    /* --------------------------- cache / fetch -------------------------- */

    function loadFromCache() {
        calendar = null;
        calendarFromPreviousYear = false;
        var cached = Plasmoid.configuration.cachedCalendar;
        if (cached !== "") {
            try {
                calendar = JSON.parse(cached);
                // A calendar from an earlier year is still far better than
                // nothing: prayer times move by a couple of minutes year to
                // year, so on 1 January with no network the widget shows
                // near-correct times instead of an error over a full year of
                // usable data. recomputeDay() already refetches on a year
                // mismatch, so this is only what gets shown until that
                // succeeds. Same instinct as nextPrayer()'s Dec-31 estimate.
                calendarFromPreviousYear =
                    Plasmoid.configuration.cachedYear !== new Date().getFullYear();
            } catch (e) {
                calendar = null;
            }
        }
        recomputeDay(true);
    }

    function cacheIsStale() {
        if (calendar === null) {
            return true;
        }
        var last = Plasmoid.configuration.lastFetch;
        if (last === "") {
            return true;
        }
        var lastDate = new Date(last);
        if (isNaN(lastDate.getTime())) {
            return true;
        }
        var now = new Date();
        // Around the end of a Hijri month the admin updates hijriAdjustment
        // (or the force-30 flag) after the moon sighting, usually in the
        // evening. Refetch once per day from day 28 through day 1, so the
        // change shows up the next day instead of up to refreshDays later.
        // Day 1 is included because a 29-day month rolls from 29 straight
        // to 1, and a changed adjustment can land on either side of it.
        var h = Mawaqit.gregorianToHijri(now,
                                         Plasmoid.configuration.cachedHijriAdjustment,
                                         Plasmoid.configuration.cachedHijriForce30);
        if ((h.day >= 28 || h.day === 1) && dayKey(lastDate) !== dayKey(now)) {
            return true;
        }
        var ageDays = (now.getTime() - lastDate.getTime()) / 86400000;
        return ageDays >= Plasmoid.configuration.refreshDays;
    }

    function refetch(force) {
        if (!configured || fetching) {
            return;
        }
        if (!force && !cacheIsStale()) {
            return;
        }
        fetching = true;
        fetchForced = force === true;
        retryTimer.stop();
        var slug = mosqueSlug;
        var token = ++fetchToken;
        fetchWatchdog.restart();
        pendingRequest = Mawaqit.fetchConf(slug, function (conf) {
            if (token !== root.fetchToken) {
                return; // superseded or timed out
            }
            fetchWatchdog.stop();
            pendingRequest = null;
            fetching = false;
            if (slug !== root.mosqueSlug) {
                return; // config changed mid-flight
            }
            retryCount = 0;
            if (!conf.calendar) {
                errorMessage = i18n("This mosque does not publish a calendar on Mawaqit");
                return;
            }
            errorMessage = "";
            calendar = conf.calendar;
            Plasmoid.configuration.cachedCalendar = JSON.stringify(conf.calendar);
            Plasmoid.configuration.cachedYear = new Date().getFullYear();
            calendarFromPreviousYear = false;
            Plasmoid.configuration.lastFetch = new Date().toISOString();
            Plasmoid.configuration.cachedHijriAdjustment = conf.hijriAdjustment;
            Plasmoid.configuration.cachedHijriForce30 = conf.hijriForce30;
            Plasmoid.configuration.cachedImsakMinutes = conf.imsakMinutes;
            if (conf.name && conf.name !== slug) {
                fetchedName = conf.name;
                Plasmoid.configuration.mosqueName = conf.name;
            }
            recomputeDay(true);
        }, function (err) {
            if (token !== root.fetchToken) {
                return; // superseded or timed out
            }
            fetchWatchdog.stop();
            pendingRequest = null;
            fetching = false;
            errorMessage = err; // keep serving the cache on transient errors
            scheduleRetry();
        });
    }

    function scheduleRetry() {
        if (retryCount >= retryDelays.length) {
            return; // the hourly timer takes over
        }
        retryTimer.interval = retryDelays[retryCount];
        retryCount++;
        retryTimer.restart();
    }

    Timer {
        id: retryTimer
        repeat: false
        onTriggered: root.refetch(root.fetchForced)
    }

    // Drop the outstanding request: its callback becomes a no-op
    function cancelFetch() {
        fetchToken++;
        fetchWatchdog.stop();
        if (pendingRequest !== null) {
            var request = pendingRequest;
            pendingRequest = null;
            request.abort();
        }
        fetching = false;
    }

    Timer {
        id: fetchWatchdog
        interval: 30000
        onTriggered: {
            root.cancelFetch();
            root.errorMessage = i18n("mawaqit.net did not respond in time");
            root.scheduleRetry();
        }
    }

    /* ---------------------- per-day / per-second ------------------------ */

    function recomputeDay(force) {
        var now = new Date();
        if (force || dayKey(now) !== lastComputedDay) {
            lastComputedDay = dayKey(now);
            // The cached "next" belongs to the day that just ended. After
            // Isha it carries tomorrow: true, and at midnight that tomorrow
            // has become today - but tick() only recomputes when
            // now >= next.date, which is still hours away, so the stale
            // object would survive until Fajr and keep saying "tomorrow".
            next = null;
            todayTimes = Mawaqit.timesForDate(calendar, now);
            todayFirst = Mawaqit.firstPrayer(calendar, now);
            todayExtra = Mawaqit.extraTime(calendar, now,
                                           Plasmoid.configuration.cachedImsakMinutes);
            hijriDateText = Mawaqit.formatHijri(
                now,
                Plasmoid.configuration.cachedHijriAdjustment,
                Plasmoid.configuration.cachedHijriForce30,
                Plasmoid.configuration.labelLanguage);
            hijriDateNumeric = Mawaqit.formatHijriNumeric(
                now,
                Plasmoid.configuration.cachedHijriAdjustment,
                Plasmoid.configuration.cachedHijriForce30);
            if (calendar !== null
                    && Plasmoid.configuration.cachedYear !== now.getFullYear()) {
                // Until the new year's calendar arrives, last year's is
                // what is shown; say so, as loadFromCache() does at startup
                calendarFromPreviousYear = true;
                refetch(true); // year rollover
            } else if (!force) {
                // A new day: check right away rather than waiting up to an
                // hour for the hourly timer (matters at Hijri month end)
                refetch(false);
            }
        }
        tick();
    }

    function tick() {
        var now = new Date();
        if (dayKey(now) !== lastComputedDay) {
            recomputeDay(false);
            return;
        }
        if (calendar === null) {
            next = null;
            countdown = "";
            countdownFull = "";
            countdownHM = "";
            countdownMin = "";
            countdownClock = "";
            nextProgress = 0;
            return;
        }
        if (next === null || now >= next.date) {
            next = Mawaqit.nextPrayer(calendar, now);
        }
        countdown = next
            ? Mawaqit.formatCountdown(next.date - now, Plasmoid.configuration.labelLanguage)
            : "";
        countdownFull = next
            ? Mawaqit.formatCountdownFull(next.date - now, Plasmoid.configuration.labelLanguage)
            : "";
        countdownHM = next ? Mawaqit.formatCountdownHM(next.date - now) : "";
        countdownMin = next ? Mawaqit.formatCountdownMin(next.date - now) : "";
        countdownClock = next ? Dial.formatCountdown(next.date - now) : "";
        var since = Mawaqit.previousPrayerDate(calendar, next, now);
        nextProgress = since && next && next.date > since
            ? Math.max(0, Math.min(1, (now - since) / (next.date - since)))
            : 0;
    }

    Timer {
        interval: 1000
        running: root.configured && root.calendar !== null
        repeat: true
        onTriggered: root.tick()
    }

    Timer {
        interval: 3600 * 1000  // staleness check + retry-on-error, hourly
        running: root.configured
        repeat: true
        onTriggered: root.refetch(false)
    }

    Connections {
        target: Plasmoid.configuration
        function onLabelLanguageChanged() {
            root.recomputeDay(true);
        }
        function onMosqueSlugChanged() {
            root.errorMessage = "";
            root.next = null;
            // mosqueName prefers fetchedName over everything else, so leaving
            // it set made a failed switch keep showing the previous mosque's
            // name in the header and tooltip next to "Couldn't load prayer
            // times" - as if the right mosque were selected.
            root.fetchedName = "";
            root.retryCount = 0;
            retryTimer.stop();
            // A fetch still running for the previous mosque would make
            // refetch() below return at its "fetching" guard, and its own
            // result is discarded as belonging to another slug, so the new
            // mosque would stay on "Loading" until the hourly timer
            root.cancelFetch();
            Plasmoid.configuration.cachedCalendar = "";
            Plasmoid.configuration.cachedYear = 0;
            Plasmoid.configuration.lastFetch = "";
            root.calendar = null;
            root.loadFromCache();
            root.refetch(true);
        }
    }

    Component.onCompleted: {
        separatePanelAppearance();
        loadFromCache();
        // Force a fetch when the stored name is missing (e.g. clobbered by
        // the config dialog), so the real name appears without manual refresh
        refetch(configured && Plasmoid.configuration.mosqueName === "");
    }

    /* --------------------------- representations ------------------------ */

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                             || Plasmoid.formFactor === PlasmaCore.Types.Vertical
                             ? compactRepresentation
                             : fullRepresentation

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}

    toolTipMainText: configured ? mosqueName : i18n("Mawaqit Prayer Times")
    toolTipSubText: {
        if (!configured) {
            return i18n("Right-click → Configure to choose a mosque");
        }
        if (next) {
            var sub = hijriDateText + "\n"
                 + nextName + " " + nextTimeFormatted + " — "
                 + Mawaqit.inCountdown(countdown, Plasmoid.configuration.labelLanguage);
            if (calendarFromPreviousYear) {
                sub += "\n" + i18n("Estimated from last year's calendar");
            }
            return sub;
        }
        return errorMessage !== "" ? errorMessage : i18n("Loading prayer times…");
    }

    Plasmoid.busy: fetching

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh prayer times")
            icon.name: "view-refresh"
            enabled: root.configured && !root.fetching
            onTriggered: root.refetch(true)
        }
    ]
}
