import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "js/statistic.js" as JS

Item {
    id: root
    width: 1200
    height: 700
    property string title: "Статистика"
    property string subtitle: ""
    property string codeid: "statistic"
    property int folderCount: 0
    property int atclCount: 0

    property var dbDriver: null
    onDbDriverChanged: {
        actionProfit.trigger();
    }
    property var grandTotals: [];

    property bool isProcessing: false
    property int countPage: 1

    property string dataMode: "profit"  // profit* | amnt | eq

    property string periodMode: "1"
    // onPeriodModeChanged: loadData()

    property string tradeAcnt: ""
    // onTradeAcntChanged: loadData()

    property list<Action> vkContextActions: [
        actionProfit,
        actionAmnt,
        actionEq,
        actionShowSection,
    ]

    // property list<Action> vkBatchActions: [
    //     actionCrntMonth,
    //     actionLast3Month,
    //     actionLast6Month,
    //     actionStartOfYear,
    // ]

    signal vkEvent(string id, var param)

    function textForMenu() { return `${root.title} [${root.subtitle}]`; }

    function loadData(){
        if (!root.dbDriver) return;
        root.isProcessing = true;
        vfilterEdit.text = "";
        const dateBase = new Date();
        const year = dateBase.getUTCFullYear();
        const month = dateBase.getUTCMonth(); // 0-indexed (0 = Jan, 11 = Dec)
        const dateFin = new Date(0);
        dateFin.setUTCFullYear(year, month + 1, 1);
        dateFin.setUTCHours(0, 0, 0, 0);
        const dateSta = new Date(0);
        dateSta.setUTCFullYear(year, month, 1);
        dateSta.setUTCHours(0, 0, 0, 0);
        const mCount = parseInt(periodMode) || 0;
        // if (periodMode === "last3Month") dateSta.setUTCFullYear(year, month - 3 +1, 1);
        // else if (periodMode === "last6Month") dateSta.setUTCFullYear(year, month - 6 +1, 1);
        // else if (periodMode === "startOfYear") dateSta.setUTCFullYear(year, 0, 1);
        dateSta.setUTCFullYear(year, month - mCount +1, 1);
        // console.log("Statistic.qml#78o",
        //             periodMode, mCount,
        //             dateSta.toISOString(),  //.substring(0,10),
        //             dateFin.toISOString(),  //.split('T')[0],
        //             );

        JS.load(dbDriver, dateSta, dateFin, root.dataMode)
        .then(() => {
            dataModel.clear();
            btnTradeAcnt.enabled = false
          if (JS.TRADE_ACNT_ROW.length){
              tradeAcnt = JS.TRADE_ACNT_ROW.length ? JS.TRADE_ACNT_ROW[0].id : "";
                      btnTradeAcnt.text = JS.TRADE_ACNT_ROW[0].name;
              if (JS.TRADE_ACNT_ROW.length > 1){
                btnTradeAcnt.enabled = true
                  // btnTradeAcnt.text = JS.TRADE_ACNT_ROW.length ? JS.TRADE_ACNT_ROW[0].name : "";
              }/* else btnTradeAcnt.text = ""*/

          } else tradeAcnt = "";

            // const t = JS.TRADE_ACNT_ROW.length ? JS.TRADE_ACNT_ROW[0].name : "";
            // console.log("Statistic.qml#te5", JS.TRADE_ACNT_ROW.length, t);
            populateData();
          })
        .catch( (msg) => {
                   vkEvent('error', "[Statistic] " + msg)
               })
        .finally(() => root.isProcessing = false );

    }

    function populateData(){
        const filter = vfilterEdit.text.trim();
        JS.filterData(dataModel, filter, actionShowSection.checked, tradeAcnt);
        root.grandTotals = JS.GRAND_TOTAL.map(item => ({ name: item.name, amnt: item.amnt }));            // root.folderCount = viewData.folderCount
        root.countPage = (JS && JS.PAGE_CAPACITY > 0)
            ? Math.max(1, Math.ceil(JS.PROXY_ROW.length / JS.PAGE_CAPACITY))
            : 1;
        if (typeof vcrntEdit !== "undefined") vcrntEdit.text = "1";
    }

    function goToPage(pageNum) {
        const maxPage = Math.max(1, root.countPage);
        let target = parseInt(pageNum);

        if (isNaN(target) || target < 1) target = 1;
        if (target > maxPage) target = maxPage;

        vcrntEdit.text = String(target);
        JS?.populate?.(dataModel, target);
    }

    Action {
        id: actionShowSection
        text: qsTr("Групувати")
        checkable: true
        checked: true
        onTriggered: {
            dataModel.clear();
            if (!!vw) vw.section.property = (checked ? "bind" : "");
            populateData();
        }
    }

    Action {
        id: actionProfit
        text: "Дохід"
        onTriggered: {
            root.dataMode = "profit"
            root.subtitle = actionProfit.text
            loadData();
            vkEvent('titleChanged', textForMenu());
        }
    }

    Action {
        id: actionAmnt
        text: "Продаж к-сть"
        onTriggered: {
            root.dataMode = "amnt"
            root.subtitle = actionAmnt.text
            loadData();
            vkEvent('titleChanged', textForMenu());
        }
    }

    Action {
        id: actionEq
        text: "Продаж виручка"
        onTriggered: {
            root.dataMode = "eq"
            root.subtitle = actionEq.text
            loadData();
            vkEvent('titleChanged', textForMenu());
        }
    }

/*    Action {
        id: actionCrntMonth
        property string code: "crntMonth"
        checkable: true
        checked: periodMode === actionCrntMonth.code
        text: qsTr("current month")
        onTriggered: periodMode = actionCrntMonth.code;
    }

    Action {
        id: actionLast3Month
        property string code: "last3Month"
        checkable: true
        checked: periodMode === actionLast3Month.code
        text: qsTr("last 3 months")
        onTriggered: periodMode = actionLast3Month.code;
    }

    Action {
        id: actionLast6Month
        property string code: "last6Month"
        checkable: true
        checked: periodMode === actionLast6Month.code
        text: qsTr("last 6 months")
        onTriggered: periodMode = actionLast6Month.code;
    }

    Action {
        id: actionStartOfYear
        property string code: "startOfYear"
        checkable: true
        checked: periodMode === actionStartOfYear.code
        text: qsTr("start of year")
        onTriggered: periodMode = actionStartOfYear.code;
    }
*/

    Action {
        id: previousAction
        enabled: (parseInt(vcrntEdit.text) || 1) > 1
        text: "❮"
        onTriggered: {
            const currentPage = parseInt(vcrntEdit.text) || 1;
            goToPage(currentPage - 1);
        }
    }

    Action {
        id: nextAction
        enabled: (parseInt(vcrntEdit.text) || 1) < Math.max(1, root.countPage)
        text: "❯"
        onTriggered: {
            const currentPage = parseInt(vcrntEdit.text) || 1;
            goToPage(currentPage + 1);
        }
    }

    Component {
        id: vwHeader

        Rectangle {
            id: headerRoot
            readonly property var viewObj: headerRoot.ListView.view
            readonly property var amntObj: root.grandTotals ? root.grandTotals.slice(1) : []
            z: 2

            width: viewObj ? viewObj.width : 0
            height: 48
            color: "#F8FAFC"

            // Нижня роздільна лінія шапки
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: "#CBD5E1"
            }

            RowLayout {
                id: headerLayout
                anchors { fill: parent; leftMargin: 8; rightMargin: 8; topMargin: 4; bottomMargin: 4 }
                spacing: 8

                // --- КОЛОНКА ID ---
                Item {
                    Layout.minimumWidth: 60
                    Layout.maximumWidth: 60
                    Layout.fillHeight: true

                    Label {
                        anchors.centerIn: parent
                        text: "ID"
                        font { pixelSize: 11; bold: true; letterSpacing: 0.5 }
                        color: "#64748B"
                    }
                }

                // Вертикальний розділювач
                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; Layout.topMargin: 4; Layout.bottomMargin: 4; color: "#E2E8F0" }

                // --- КОЛОНКА НАЗВА ---
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Label {
                        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
                        text: qsTr("НАЗВА")
                        font { pixelSize: 11; bold: true; letterSpacing: 0.5 }
                        color: "#64748B"
                    }
                }
                Item {
                    Layout.preferredWidth: 80
                    Layout.fillHeight: true
                    Label {
                        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
                        text: qsTr("TRADE")
                        font { pixelSize: 11;  bold: true; letterSpacing: 0.5}
                        color: "#64748B"
                    }
                }

                // --- АКЦЕНТНА КАРТКА "ВСЬОГО" ---
                Rectangle {
                    readonly property real headerTotalVal: (root.grandTotals && root.grandTotals.length) ? Number(root.grandTotals[0].amnt || 0) : 0

                    Layout.minimumWidth: 88
                    Layout.maximumWidth: 88
                    Layout.fillHeight: true
                    radius: 6
                    color: headerTotalVal < 0 ? "#FEF2F2" : "#EFF6FF"
                    border.color: headerTotalVal < 0 ? "#FECACA" : "#BFDBFE"
                    border.width: 1

                    ColumnLayout {
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6; topMargin: 2; bottomMargin: 2 }
                        spacing: 1

                        Label {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: qsTr("ВСЬОГО")
                            font { pixelSize: 9; bold: true; letterSpacing: 0.5 }
                            color: parent.parent.headerTotalVal < 0 ? "#991B1B" : "#1E40AF"
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                            text: Math.abs(parent.parent.headerTotalVal).toLocaleString(Qt.locale(), 'f', 0)
                            font { pixelSize: 13; bold: true }
                            color: parent.parent.headerTotalVal < 0 ? "#DC2626" : "#1D4ED8"
                        }
                    }
                }

                // --- КОЛОНКИ МІСЯЦІВ (Єдиний Repeater) ---
                RowLayout {
                    spacing: 6
                    Layout.fillHeight: true

                    Repeater {
                        model: headerRoot.amntObj

                        Rectangle {
                            required property var modelData
                            readonly property real val: Number(modelData.amnt || 0)

                            Layout.minimumWidth: 68
                            Layout.maximumWidth: 68
                            Layout.fillHeight: true
                            radius: 5
                            color: "#FFFFFF"
                            border.color: "#E2E8F0"
                            border.width: 1

                            ColumnLayout {
                                anchors { fill: parent; leftMargin: 5; rightMargin: 5; topMargin: 2; bottomMargin: 2 }
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    elide: Text.ElideRight
                                    text: String(modelData.name || "").toUpperCase()
                                    font { pixelSize: 9; bold: true }
                                    color: "#64748B"
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    elide: Text.ElideRight
                                    text: Math.abs(parent.parent.val).toLocaleString(Qt.locale(), 'f', 0)
                                    font { pixelSize: 12; bold: true }
                                    color: parent.parent.val < 0 ? "#DC2626" : "#0F172A"
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: dlg

        FocusScope {
            id: delegateRoot
            width: vw.width
            height: 30 // Трохи збільшимо висоту рядка для кращої читаності сум касирами

            required property int index;
            required property string itemid;
            required property string itemchar;
            required property real total;
            required property var amntListJson;
            required property real remain
            required property int prec

            Rectangle {
                anchors.fill: parent
                // Ефект «зебри»: підсвічуємо парні рядки для кращої Usability
                color: (index % 2 === 0) ? "#FFFFFF" : "#F9FAFB"
                clip: true

                // Тонка роздільна лінія між рядками
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: "#F3F4F6"
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 8
                        rightMargin: 8
                    }
                    spacing: 8

                    // --- КОЛОНКА ID (напр. код валюти USD/EUR) ---
                    Text {
                        Layout.preferredWidth: 60
                        text: itemid
                        font.pixelSize: 12
                        color: "#4B5563"
                        verticalAlignment: Text.AlignVCenter
                    }

                    // --- КОЛОНКА NAME (Назва валюти) ---
                    Text {
                        Layout.fillWidth: true
                        text: itemchar
                        clip: true
                        font { pixelSize: 12; /*bold: true*/ }
                        color: "#1F2937"
                        verticalAlignment: Text.AlignVCenter
                    }
                    Text {
                        Layout.preferredWidth: 80
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: Math.abs(remain).toLocaleString(Qt.locale(), 'f', prec);
                        color: remain < 0 ? "#DC2626" : "#111827"
                        font { pixelSize: 12; bold: true }
                        clip: true
                    }

                    Text {
                        Layout.preferredWidth: 80
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                        text: Math.abs(total).toLocaleString(Qt.locale(), 'f', 0);
                        color: total < 0 ? "#DC2626" : "#111827"
                        font { pixelSize: 12; bold: true }
                        clip: true
                    }

                    RowLayout {
                        id: monthList
                        spacing: 8

                        // Parse once for this row so Repeater gets a clean JS array
                        readonly property var monthAmounts: {
                            try {
                                const parsed = JSON.parse(amntListJson || "[]")
                                return Array.isArray(parsed) ? parsed : []
                            } catch (e) {
                                return []
                            }
                        }

                        // One Text component per month in amntList
                        Repeater {
                            model: monthList.monthAmounts

                            /*delegate: */Text {
                                readonly property real val: Number(modelData) || 0

                                Layout.preferredWidth: 65
                                horizontalAlignment: Text.AlignRight
                                verticalAlignment: Text.AlignVCenter
                                text: Math.abs(val).toLocaleString(Qt.locale(), 'f', 0)
                                color: val < 0 ? "#DC2626" : "#111827"
                                clip: true
                            }
                        }

                    }
                }
            }
        }
    }

    Component {
        id: sectDlg

        Rectangle {
            id: rootSect
            width: vw.width
            height: 32
            color: "#E5E7EB" // Сучасний світло-сірий фон роздільника (Tailwind Gray 200)
            // readonly property var viewObj: rootSect.ListView.view
            readonly property var infoObj: JS?.sectInfo?.(section) || null
            readonly property real total: infoObj?.sectTotal[0] ?? 0
            readonly property var totalList: infoObj?.sectTotal.slice(1)
            // readonly property var sectName: section.includes("/") ? section.substring(section.lastIndexOf("/") + 1) : section

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 8
                    rightMargin: 8
                }
                spacing: 8

                Text {
                    Layout.preferredWidth: 60
                    text: rootSect.infoObj?.id ?? "-"
                    font{pixelSize: 12; bold: true}
                    color: "#4B5563"
                    verticalAlignment: Text.AlignVCenter
                }

                Text {
                    Layout.fillWidth: true
                    verticalAlignment: Text.AlignVCenter
                    // Безпечне відсікання назви каси з рядка секції
                    text: rootSect.infoObj?.name ?? "N/A"
                    font { pixelSize: 13; bold: true }
                    color: "#374151"
                }
                Text {
                    Layout.preferredWidth: 80
                    horizontalAlignment: Text.AlignRight
                    verticalAlignment: Text.AlignVCenter
                    text: Math.abs(rootSect.total).toLocaleString(Qt.locale(), 'f', 0);
                    color: rootSect.total < 0 ? "#DC2626" : "#111827"
                    font { pixelSize: 12; bold: true }
                    clip: true
                }

                RowLayout {
                    id: sectAmntList
                    spacing: 8

                    Repeater {
                        model: rootSect.totalList

                        /*delegate: */Text {
                            readonly property real val: Number(modelData) || 0

                            Layout.preferredWidth: 65
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                            text: Math.abs(val).toLocaleString(Qt.locale(), 'f', 0)
                            color: val < 0 ? "#DC2626" : "#111827"
                            clip: true
                        }
                    }

                }
            }
        }
    }


    ListModel { id: dataModel }

    Pane{
        anchors.fill: parent;
        ColumnLayout{
            anchors.fill: parent;

            ListView{
                id: vw
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 1
                clip: true
                model: dataModel
                header: vwHeader
                delegate: dlg
                add: Transition {
                    NumberAnimation { properties: "x,y"; from: 100; duration: 250; easing.type: Easing.OutQuad }
                }
                addDisplaced: Transition {
                    NumberAnimation { properties: "x,y"; duration: 250; easing.type: Easing.OutQuad }
                }
                remove: Transition {
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; to: 0; duration: 200 }
                        NumberAnimation { properties: "x,y"; to: 100; duration: 200 }
                    }
                }
                removeDisplaced: Transition {
                    NumberAnimation { properties: "x,y"; duration: 200 }
                }
                section.property: "bind"
                section.criteria: ViewSection.FullString
                section.delegate: sectDlg

                function humanDate(vdate) {
                    if (!vdate) return "";

                    const now = new Date();
                    const checkDate = new Date(String(vdate).substring(0, 10));

                    // Обчислюємо різницю в днях
                    const diffTime = Math.abs(now.getTime() - checkDate.getTime());
                    const vdiff = Math.floor(diffTime / (1000 * 60 * 60 * 24));

                    // Витягуємо час HH:MM із ISO-рядка "YYYY-MM-DD HH:MM:SS"
                    const timeStr = String(vdate).substring(11, 16);

                    if (vdiff === 0) {
                        return timeStr;
                    } else if (vdiff === 1) {
                        return "вч " + timeStr;
                    } else {
                        // Чистий кросплатформовий JS формат для старших дат замість видаленого Qt.formatDate
                        return checkDate.toLocaleDateString("uk-UA", { month: "short", day: "numeric" });
                    }
                }
            }

            Rectangle { // footer
                Layout.fillWidth: true
                Layout.preferredHeight: footerLayout.implicitHeight + 4
                color: "#f8f9fa"

                RowLayout {
                    id: footerLayout
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    UIBtn{
                        id: btnTradeAcnt
                        text: ""
                        // visible: !!text
                        onClicked: {
                            selectPopup.jsdata.length = 0;
                            selectPopup.jsdata.push(...JS.TRADE_ACNT_ROW);
                            selectPopup.open();
                        }
                    }

                    UIBtn{
                        id: btnInterval
                        text: parseInt(periodMode) !== 1 ? `за ${periodMode} міс.` : "поточний міс."
                        // visible: !!text
                        onClicked: {
                            selIntervalPopup.open();
                        }
                    }

                    // Пошуковий фільтр
                    UIFindEdit {
                        id: vfilterEdit
                        expanded: false
                        // Layout.fillWidth: true
                        Layout.preferredWidth: 80
                        Layout.preferredHeight: 32
                        // placeholderText: "🔍 Фільтр ..."
                        onAccepted: {
                            populateData()
                        }
                    }

                    Item { Layout.fillWidth: true }
                    ToolButton { action: previousAction }

                    Rectangle {
                        Layout.preferredWidth: 44
                        height: 32
                        color: "white"
                        radius: 4
                        border.color: vcrntEdit.activeFocus ? "#0288d1" : "#bdbdbd"

                        TextField {
                            id: vcrntEdit
                            anchors.fill: parent
                            font.pixelSize: 12
                            font.bold: true
                            selectByMouse: true
                            background: null
                            // Захист на випадок, якщо countPage === 0
                            validator: IntValidator { bottom: 1; top: Math.max(1, root.countPage) }
                            horizontalAlignment: Text.AlignHCenter
                            text: "1"

                            onActiveFocusChanged: {
                                if (activeFocus) {
                                    selectAll();
                                } else {
                                    // Якщо користувач ввів номер і клікнув мишею в інше місце — теж переходимо
                                    goToPage(text);
                                }
                            }

                            // Перехоплюємо Enter напряму, щоб працювало навіть якщо введено число > countPage
                            Keys.onReturnPressed: goToPage(text)
                            Keys.onEnterPressed: goToPage(text)
                        }
                    }

                    ToolButton { action: nextAction }

                    Label {
                        id: footerCount
                        font.pixelSize: 11
                        color: "#546e7a"
                        text: ` з ${Math.max(1, root.countPage)}`
                    }
                }
            }
        }

        // Блокувальник інтерфейсу під час транзакцій
        Rectangle {
            anchors.fill: parent; color: "#60ffffff"; visible: root.isProcessing
            BusyIndicator { anchors.centerIn: parent; running: root.isProcessing }
            MouseArea { anchors.fill: parent }
        }
    }

    UIPopupSelect{
        id: selectPopup
        // width: 360
        height: 300     //editItemGroup.height * 0.85
        x: (root.width - width) / 2
        y: (root.height - height) / 2 // Центруємо також по вертикалі
        onSelected: (code, id) => {
            if (code === "tradeAcnt"){
                root.tradeAcnt = id;
                loadData()
            } else {
                vkEvent('warn', "selectPopup bad code, nothing to do")
            }
            selectPopup.close()

        }
    }

    Popup {
        id: selIntervalPopup
        focus: true

        function confirmSelection() {
            const parsed = parseInt(selIntervalTxt.text.trim()) || 1;
            root.periodMode = Math.min(12, Math.max(1, parsed));
            loadData();
            selIntervalPopup.close();
        }

        onOpened: {
            selIntervalTxt.text = '1';
            selIntervalTxt.forceActiveFocus();
            if (typeof selIntervalTxt.selectAll === "function") {
                selIntervalTxt.selectAll();
            }
        }

        width: 380
        height: 240
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2

        modal: true
        dim: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        // Обробка Enter, навіть якщо фокус перейшов з поля вводу на сам Popup
        Keys.onReturnPressed: confirmSelection()
        Keys.onEnterPressed: confirmSelection()

        background: Rectangle {
            color: "#ffffff"
            radius: 12
            border.color: "#e5e7eb"
            border.width: 1
            Rectangle {
                anchors.fill: parent
                anchors.margins: -2
                color: "transparent"
                border.color: "#0a000000"
                border.width: 2
                radius: 14
                z: -1
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            Label { text: "Фільтр даних"; font.pixelSize: 24 }

            UITextField {
                id: selIntervalTxt
                Layout.fillWidth: true
                validator: IntValidator { bottom: 1; top: 12 }
                title: "За попередні Х місяців (1 за поточний):"

                // Перехоплюємо натискання обох клавіш Enter безпосередньо в полі вводу
                Keys.onReturnPressed: selIntervalPopup.confirmSelection()
                Keys.onEnterPressed: selIntervalPopup.confirmSelection()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Layout.preferredHeight: 40

                UIBtn {
                    id: selIntervalCancelBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    text: "Скасувати"
                    onClicked: selIntervalPopup.close()
                }

                UIBtn {
                    id: selIntervalConfirmBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    palette: enabled ? "blue" : ""
                    text: "Завантажити"
                    onClicked: selIntervalPopup.confirmSelection()
                }
            }
        }
    }

/*    Popup {
        id: old_selIntervalPopup
        focus: true

        onOpened: {
            selIntervalTxt.text = '1'
            selIntervalTxt.forceActiveFocus();
            if (typeof selIntervalTxt.selectAll === "function") {
                selIntervalTxt.selectAll();
            }
        }

        // onClosed: if (typeof quitTimer !== "undefined")  quitTimer.start();
        // Component.onCompleted: pupScanTxt.forceActiveFocus()
        // Центруємо вікно на екрані каси
        width: 380
        height: 240
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2

        modal: true
        dim: true
        closePolicy:  Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color: "#ffffff"
            radius: 12
            border.color: "#e5e7eb"
            border.width: 1
            // Легка преміальна тінь
            Rectangle { anchors.fill: parent; anchors.margins: -2; color: "transparent"; border.color: "#0a000000"; border.width: 2; radius: 14; z: -1 }
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14
            Label { text: "Фільтр даних"; font.pixelSize: 24 }
            UITextField{
                id: selIntervalTxt;
                Layout.fillWidth: true;
                validator: IntValidator { bottom: 1; top: 12 }
                title: "За попередні Х місяців (1 за поточний):"
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Layout.preferredHeight: 40

                UIBtn{
                    id: selIntervalCancelBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    text: "Скасувати";
                    onClicked: selIntervalPopup.close()
                }

                UIBtn{
                    id: selIntervalConfirmBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    palette: enabled ? "blue" : ""
                    text: "Завантажити";
                    onClicked: {
                        root.periodMode = Math.min(12,Math.max(1, parseInt(selIntervalTxt.text)));
                        loadData();
                        selIntervalPopup.close();
                    }
                }
            }
        }
    } */

}
