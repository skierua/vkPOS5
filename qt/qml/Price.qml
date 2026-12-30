// ArticlePriceEditor.qml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "js/price.js" as JS

Item {
    id: rootItem
    // anchors.fill: parent
    implicitWidth: 440
    implicitHeight: 720 //contentColumn.implicitHeight

    property string codeid: "price"
    property string title: "Ціни товарів"
    property string subtitle: "прихід за зміну"
    property var requestData: null
    onRequestDataChanged: {
        // console.info("II:#553 Price.qml", JSON.stringify(requestData))
        loadData();
    }

    property var dbDriver: null
    onDbDriverChanged: {
        // console.info("II:#83 Price.qml")
        loadData();
        // if (loadAction) loadAction.trigger();
    }

    property var prnDriver: null

    property list<Action> vkContextActions: [
        saveModifiedAction,
        printAction,
        flushPrintAction,
    ]

    property list<Action> vkBatchActions: [
        loadIncomeAction,
        loadMarkupAction,
        loadAllAction,
        loadDscAction,
        loadOfferAction,
    ]

    property bool isProcessing: false
    property int countPage: 1

    signal vkEvent(string id, var param)

    Component.onCompleted: { requestData = {mode: "dcmBased", tm: "2026-10-01"} }

    function textForMenu() { return `${rootItem.title} [${rootItem.subtitle}]`; }

    function goToPage(pageNum) {
        const maxPage = Math.max(1, rootItem.countPage);
        let target = parseInt(pageNum);

        if (isNaN(target) || target < 1) target = 1;
        if (target > maxPage) target = maxPage;

        vcrntEdit.text = String(target);
        JS?.populate?.(priceModel, target);
    }

    function loadData() {
        if (!dbDriver) return;
        const data = rootItem.requestData;
        // console.info("II:#817 Price.qml", JSON.stringify(data) );
        const modeVal = (data && data.mode) ? data.mode : "dcmBased";
        const uiBridge = { mode: modeVal };

        if (data) {
            if (data.tm !== undefined && data.tm !== "") uiBridge.tm = data.tm;
            if (data.under !== undefined && data.under !== "") uiBridge.under = data.under;
            if (data.over !== undefined && data.over !== "")   uiBridge.over  = data.over;
        }

        rootItem.isProcessing = true;

        JS.load(dbDriver, uiBridge)
            .then(() => {
                if (typeof vfilterEdit !== "undefined") vfilterEdit.text = "";
                JS.filterData(priceModel, "");
            })
            .catch( msg => vkEvent('error', msg))
            .finally(() => {
                rootItem.countPage = (JS && JS.PAGE_CAPACITY > 0)
                    ? Math.max(1, Math.ceil(JS.PROXY_ROW.length / JS.PAGE_CAPACITY))
                    : 1;
                if (typeof vcrntEdit !== "undefined") vcrntEdit.text = "1";
                rootItem.isProcessing = false;
                vkEvent('titleChanged', textForMenu());
            });
    }

// всі товари
    // прихід за зміну
    // прихід за тиждень
    // прихід за місяць
    // за націнкою
    Action {
        id: loadAllAction
        text: "Всі товари"
        // icon.source: "qrc:/icon/reload.svg"
        onTriggered: {
            rootItem.requestData = {mode: 'all'};
            rootItem.subtitle = loadAllAction.text;
        }
    }
    Action {
        id: loadDscAction
        // enabled: false
        text: "Знижки | Акції"
        // icon.source: "qrc:/icon/reload.svg"
        onTriggered: {
            rootItem.requestData = {mode: 'dscBased'};
            rootItem.subtitle = loadDscAction.text;
        }
    }
    Action {
        id: loadOfferAction
        // enabled: false
        text: "Оферти | Розпродаж"
        // icon.source: "qrc:/icon/reload.svg"
        onTriggered: {
            rootItem.requestData = {mode: 'offerBased'};
            rootItem.subtitle = loadOfferAction.text;
        }
    }

    Action {
        id: loadIncomeAction
        text: "Прихід за період"
        // icon.source: "qrc:/icon/reload.svg"
        onTriggered: {
            rootItem.subtitle = '';
            selIntervalPopup.open();
        }
    }

    Action {
        id: loadMarkupAction
        enabled: false
        text: "На основі націнки"
        // icon.source: "qrc:/icon/reload.svg"
        onTriggered: {
            rootItem.subtitle = '';
            selIntervalPopup.open();
        }
    }

    Action {
        id: printAction
        text: "📄 Друкувати"
        onTriggered: {
            const response = JS.printPricesQueue();
            if (!prnDriver) {
                vkEvent('error', 'Printer is mossing')
                return
            }
            if (response.baseQueue && response.baseQueue.length) {
                // console.info("II:#222 Price.qml ", "PRINTING")
                prnDriver.printStandardPriceTags(response.baseQueue)
            }
            if (response.dscQueue && response.dscQueue.length) {
                prnDriver.printDscTags(response.dscQueue)
            }
            if (response.offerQueue && response.offerQueue.length) {
                prnDriver.printOfferTags(response.offerQueue)
            }
        }
    }
    Action {
        id: flushPrintAction
        text: "Скинути друк"
        onTriggered: {
            vw.currentIndex = -1;
            JS.flushPrint(priceModel, Number(vcrntEdit.text || 1))
        }
    }

    Action {
        id: saveModifiedAction
        text: "💾 Зберегти"
        onTriggered: {
            rootItem.isProcessing = true;
            JS.saveModifiedPrices(rootItem.dbDriver)
            .then((response) => {
              const savedCount = Number(response ?? 0);
              if (savedCount) {
                  JS.populate(priceModel, vcrntEdit.text);
                  vkEvent('info', `Успішно збережено позицій: ${savedCount}`);
              } else vkEvent('info', 'Nothing to do');
            })
            .catch(e => vkEvent('error', e.message))
            .finally(() => {
                rootItem.isProcessing = false;
            });
        }
    }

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
        enabled: (parseInt(vcrntEdit.text) || 1) < Math.max(1, rootItem.countPage)
        text: "❯"
        onTriggered: {
            const currentPage = parseInt(vcrntEdit.text) || 1;
            goToPage(currentPage + 1);
        }
    }


    ListModel { id: priceModel }

    Component {
        id: vwHeader

        Rectangle {
            id: headerRoot
            // Виправлено опечатку в назві та додано z: 2, щоб делегати не перекривали шапку при скролі
            readonly property var viewObj: headerRoot.ListView.view
            z: 20

            width: viewObj ? viewObj.width : 0
            height: 32
            color: "#F3F4F6"

            // Тонка роздільна лінія під шапкою
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: "#D1D5DB"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                spacing: 8

                Label {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("НАЗВА")
                    font { pixelSize: 11; bold: true }
                    color: "#4B5563"
                }

                Label {
                    Layout.preferredWidth: viewObj ? Math.max(0, viewObj.wQty - viewObj.spacing) : 0
                    Layout.fillHeight: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("К-СТЬ")
                    font { pixelSize: 11; bold: true }
                    color: "#4B5563"
                }

                Label {
                    id: colBsc
                    Layout.preferredWidth: viewObj ? Math.max(0, viewObj.wBsc - viewObj.spacing) : 0
                    Layout.fillHeight: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("ОБЛІКОВА")
                    font { pixelSize: 11; bold: true }
                    color: "#4B5563"
                }

                RowLayout {
                    id: priceGroupLayout
                    Layout.preferredWidth: viewObj ? Math.max(0, viewObj.wPrice - viewObj.spacing) : 0
                    Layout.fillHeight: true
                    spacing: 4

                    // Обчислюємо чисту доступну ширину без урахування двох проміжків (2 * spacing)
                    readonly property real netWidth: Math.max(0, width - 2 * spacing)

                    Label {
                        id: colPrice
                        Layout.preferredWidth: 0.50 * priceGroupLayout.netWidth
                        Layout.fillHeight: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: qsTr("ПРОДАЖНА")
                        font { pixelSize: 11; bold: true }
                        color: "#4B5563"
                    }

                    Label {
                        id: colDsc
                        Layout.preferredWidth: 0.30 * priceGroupLayout.netWidth
                        Layout.fillHeight: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: qsTr("ЗНИЖКА")
                        font { pixelSize: 11; bold: true }
                        color: "#4B5563"
                    }

                    Label {
                        id: colMarkup
                        Layout.preferredWidth: 0.20 * priceGroupLayout.netWidth
                        Layout.fillHeight: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: qsTr("НАЦІНКА")
                        font { pixelSize: 11; bold: true }
                        color: "#4B5563"
                    }
                }

                Label {
                    id: colOffer
                    Layout.preferredWidth: viewObj ? Math.max(0, viewObj.wOffer - viewObj.spacing) : 0
                    Layout.fillHeight: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("ОФЕРТА")
                    font { pixelSize: 11; bold: true }
                    color: "#4B5563"
                }
            }
        }
    }

    Component {
        id: dlg

        FocusScope {
            id: dlgRoot
            readonly property var viewObj: dlgRoot.ListView.view

            // Обов'язкові властивості моделі
            required property int index
            required property string id
            required property string atcl
            required property string scancode
            required property real stock
            required property real qty          // Змінено з int на real на випадок дробової кількості
            required property real bsc
            required property real price
            required property real dsc
            required property real offer
            required property bool priceChanged
            required property bool dscChanged
            required property bool offerChanged
            required property bool printPrice
            required property bool printDsc
            required property bool printOffer

            readonly property real markup: bsc > 0 ? 100 * ((price - price * dsc) - bsc) / bsc : 0

            width: viewObj ? viewObj.width : 400
            height: 40

            // Фон рядка з підсвічуванням вибраного елемента та нижньою лінією
            Rectangle {
                anchors.fill: parent
                color: dlgRoot.ListView.isCurrentItem ? "#E0F2FE" : (dlgRoot.index % 2 === 0 ? "#FFFFFF" : "#F9FAFB")

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: "#E5E7EB"
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (dlgRoot.viewObj) {
                        dlgRoot.viewObj.currentIndex = dlgRoot.index;
                    }
                }
                onDoubleClicked: {
                    if (dlgRoot.viewObj) {
                        dlgRoot.viewObj.currentIndex = dlgRoot.index;
                    }
                    editPopup.open();
                }
            }

            Item {
                anchors { fill: parent; leftMargin: 4; rightMargin: 4 }
                clip: true

                RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    // 1. НАЗВА
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: dlgRoot.atcl
                            font.bold: dlgRoot.priceChanged || dlgRoot.dscChanged || dlgRoot.offerChanged
                                        || dlgRoot.printPrice || dlgRoot.printDsc || dlgRoot.printOffer
                        }
                        Text {
                            Layout.fillWidth: true
                            text: `[${id}] Штрихкод: ${scancode || '—'}`;
                            elide: Text.ElideRight;
                            font.pixelSize: 11; color: "#666"
                            font.bold: dlgRoot.priceChanged || dlgRoot.dscChanged || dlgRoot.offerChanged
                                        || dlgRoot.printPrice || dlgRoot.printDsc || dlgRoot.printOffer
                        }
                    }

                    // 2. STOCK
                    Text {
                        Layout.preferredWidth: viewObj ? Math.max(0, viewObj.wQty - viewObj.spacing) : 0
                        horizontalAlignment: Text.AlignHCenter
                        text: Math.abs(dlgRoot.stock)
                        color: Number(dlgRoot.stock || 0) < 0 ? "#DC2626" : "#111827"
                    }

                    // 3. ОБЛІКОВА
                    Text {
                        id: dscItem
                        readonly property int prec: (Math.round(dlgRoot.bsc * 100) - 100 * Math.round(dlgRoot.bsc)) > 0 ? 2 : 0
                        Layout.preferredWidth: viewObj ? Math.max(0, viewObj.wBsc - viewObj.spacing) : 0
                        horizontalAlignment: Text.AlignRight
                        text: dlgRoot.bsc.toLocaleString(Qt.locale(), 'f', dscItem.prec)
                    }

                    // ГРУПА ЦІН (ПРОДАЖНА / ЗНИЖКА / НАЦІНКА)
                    RowLayout {
                        id: dlgPriceGroup
                        Layout.preferredWidth: viewObj ? Math.max(0, viewObj.wPrice - viewObj.spacing) : 0
                        spacing: 4

                        // Точно така ж формула чистої ширини, як у заголовку vwHeader
                        readonly property real netWidth: Math.max(0, width - 2 * spacing)

                        // ПРОДАЖНА
                        RowLayout {
                            id: sellItem
                            readonly property int prec: (Math.round(dlgRoot.price * 100) - 100* Math.round(dlgRoot.price)) > 0 ? 2 : 0
                            readonly property real w: 0.40 * dlgPriceGroup.netWidth
                            Layout.minimumWidth: w
                            Layout.maximumWidth: w
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: dlgRoot.price.toLocaleString(Qt.locale(), 'f', sellItem.prec)   //.toFixed(2)
                                font.bold: dlgRoot.priceChanged
                            }
                            Text {
                                visible: dlgRoot.printPrice
                                text: "📄"
                                font.pixelSize: 11
                            }
                        }

                        // ЗНИЖКА
                        RowLayout {
                            // Layout.preferredWidth: 0.30 * dlgPriceGroup.netWidth
                            readonly property real w: 0.30 * dlgPriceGroup.netWidth
                            Layout.minimumWidth: w
                            Layout.maximumWidth: w
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: dlgRoot.dsc > 0 ? String(Math.round(dlgRoot.dsc * 10000) / 100) + "%" : "—"
                                font.bold: dlgRoot.dscChanged
                            }
                            Text {
                                visible: dlgRoot.printDsc
                                text: "📄"
                                font.pixelSize: 11
                            }
                        }

                        // НАЦІНКА
                        Text {
                            // Layout.preferredWidth: 0.30 * dlgPriceGroup.netWidth
                            readonly property real w: 0.20 * dlgPriceGroup.netWidth
                            Layout.minimumWidth: w
                            Layout.maximumWidth: w
                            horizontalAlignment: Text.AlignRight
                            color: dlgRoot.markup < 0 ? "#DC2626" : "#111827" // Червоний колір, якщо продаж у мінус
                            text: dlgRoot.markup.toFixed(Math.abs(dlgRoot.markup) < 10 ? 2 : 0) + "%"
                        }
                    }

                    // ОФЕРТА
                    RowLayout {
                        // Layout.preferredWidth: viewObj ? Math.max(0, viewObj.wOffer - viewObj.spacing) : 0
                        readonly property real w: viewObj ? Math.max(0, viewObj.wOffer - viewObj.spacing) : 0
                        Layout.minimumWidth: w
                        Layout.maximumWidth: w
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: dlgRoot.offer > 0 ? dlgRoot.offer : "—"
                            font.bold: dlgRoot.offerChanged
                        }
                        Text {
                            visible: dlgRoot.printOffer
                            text: "📄"
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }

    ColumnLayout{
        anchors.fill: parent
        Item{
            Layout.fillWidth: true
            Layout.fillHeight: true
            Rectangle{
                // Layout.fillWidth: true
                // Layout.fillHeight: true
                anchors{ fill: parent; leftMargin:10; rightMargin: 10}
                ListView{
                    id: vw
                    readonly property int wQty: 40
                    readonly property int wBsc: 80
                    readonly property int wPrice: 250
                    readonly property int wOffer: 80
                    anchors.fill: parent
                    clip: true
                    model: priceModel
                    header: vwHeader
                    // Закріплюємо шапку зверху при прокручуванні списку
                    headerPositioning: ListView.OverlayHeader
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
                    section.delegate: Rectangle {
                        id: rootSect
                        width: ListView.view ? ListView.view.width : 0
                        height: 32
                        color: "#E5E7EB"

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: "#D1D5DB"
                        }

                        Text {
                            anchors.centerIn: parent
                            text: section
                            font.bold: true
                            color: "#374151"
                        }
                    }

                    highlight: Rectangle {
                        width: vw.width
                        // Висота точно збігається з висотою активного елемента (36px)
                        height: vw.currentItem ? vw.currentItem.height : 36
                        color: "#e3f2fd"
                        radius: 6
                        visible: vw.currentItem !== null

                        y: vw.currentItem ? vw.currentItem.y : 0

                        Behavior on y {
                            SpringAnimation {
                                spring: 3
                                damping: 0.3
                            }
                        }
                    }
                    highlightFollowsCurrentItem: false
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

                    // Пошуковий фільтр
                    UIFindEdit {
                        id: vfilterEdit
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        placeholderText: "🔍 Фільтр чеків..."
                        onAccepted: {
                            JS.filterData(priceModel, text.trim());
                            rootItem.countPage = (JS && JS.PAGE_CAPACITY > 0)
                                ? Math.max(1, Math.ceil(JS.PROXY_ROW.length / JS.PAGE_CAPACITY))
                                : 1;
                            vcrntEdit.text = "1";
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
                            validator: IntValidator { bottom: 1; top: Math.max(1, rootItem.countPage) }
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
                        text: ` з ${Math.max(1, rootItem.countPage)}`
                    }
                }
            }
/*        Rectangle {     // footer
            Layout.fillWidth: true
            Layout.preferredHeight: footerLayout.implicitHeight + 4
            // color: 'red'
            color: "#f8f9fa"
            // background: Rectangle { color: "#f8f9fa"; border.color: "#e0e0e0"; border.width: 1 }

            RowLayout {
                id: footerLayout
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 12
                spacing: 10
                // Пошуковий фільтр
                UIFindEdit{
                    id: vfilterEdit
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    placeholderText: "🔍 Фільтр чеків..."
                    // onEditingFinished: {
                    onAccepted: {
                        JS.filterData(priceModel, text.trim());
                        vcrntEdit.text = "1";
                    }
                }


                Item { Layout.fillWidth: true } // Розпірка простору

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
                        validator: IntValidator { bottom: 1; top: rootItem.countPage }
                        horizontalAlignment: Text.AlignHCenter
                        text: "1"
                        onActiveFocusChanged: if (activeFocus) selectAll();
                        onEditingFinished: {
                            if (!text || text === "") return;
                            const maxPage = rootItem.countPage;
                            console.info("II:#o3u Price.qml 111", maxPage);
                            if (Number(text) > maxPage) text = String(maxPage);
                        }

                        onAccepted: {
                            JS?.populate?.(priceModel, text);
                        }
                    }
                }

                ToolButton { action: nextAction }

                Label {
                    id: footerCount
                    font.pixelSize: 11
                    color: "#546e7a"
                    text: ` з ${rootItem.countPage}`
                }
            }
        }
*/
    }

    Rectangle {
        anchors.fill: parent
        color: "#60ffffff"
        visible: rootItem.isProcessing
        BusyIndicator { anchors.centerIn: parent; running: rootItem.isProcessing }
        MouseArea { anchors.fill: parent }
    }


    Popup {
        id: editPopup
        readonly property var crntModel: vw ? vw.model : null
        readonly property int crntIndex: vw ? vw.currentIndex : -1
        readonly property var crntItem: (crntModel && crntIndex >= 0 && crntIndex < crntModel.count)
                                        ? crntModel.get(crntIndex) : null

        readonly property real crntBsc: crntItem ? Number(crntItem.bsc) || 0 : 0
        readonly property string crntName: crntItem ? String(crntItem.atcl ?? "") : ""
        focus: true

        onOpened: {
            if (editPopup.crntIndex < 0 || !editPopup.crntModel) {
                pupPriceTxt.text = '';
                pupDscTxt.text = '';
                pupOfferTxt.text = '';
                // Виправлено: обов'язково звертаємось до .checked
                pupPriceSwitch.checked = false;
                pupDscSwitch.checked = false;
                pupOfferSwitch.checked = false;
            } else {
                const item = editPopup.crntModel.get(editPopup.crntIndex);
                pupPriceTxt.text = String(item.price || 0);
                // Захист від похибок float (наприклад, 14.00000000002 -> 14)
                pupDscTxt.text = String(Math.round((item.dsc || 0) * 100));
                pupOfferTxt.text = String(item.offer || 0);
                pupPriceSwitch.checked = Boolean(item.printPrice);
                pupDscSwitch.checked = Boolean(item.printDsc);
                pupOfferSwitch.checked = Boolean(item.printOffer);
            }

            pupPriceTxt.forceActiveFocus();
            if (typeof pupPriceTxt.selectAll === "function") {
                pupPriceTxt.selectAll();
            }
        }

        // Центруємо вікно на екрані каси та правильно рахуємо висоту (контент + верхній/нижній відступи 20*2)
        width: Math.max(360, Math.min(mainLayout.implicitWidth + 40, 450))
        height: mainLayout.implicitHeight + 40
        padding: 0
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2

        modal: true
        dim: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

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
            id: mainLayout
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            Label { text: "Редагувати ціну"; font.pixelSize: 24 }
            Text{
                text: editPopup.crntName
                font.pixelSize: 16
                elide: Text.ElideRight;
            }
            UITextField {
                // Layout.fillWidth: true
                title: "Облікова ціна (не редагується):"
                text: editPopup.crntBsc
                readOnly: true
                focus: false
            }


            // RowLayout {
            //     Layout.fillWidth: true
            //     spacing: 8
            //     Label {
            //         text: "Редагувати ціну"
            //         font.pixelSize: 22
            //         font.bold: true
            //         Layout.fillWidth: true
            //     }
            //     Text {
            //         text: "Облікова: " + editPopup.crntBsc.toFixed(2)
            //         font.pixelSize: 16
            //         color: "#4B5563"
            //     }
            // }

            RowLayout {
                Layout.fillWidth: true
                spacing: 20
                UITextField {
                    id: pupPriceTxt
                    Layout.fillWidth: true
                    title: "Ціна товару:"
                    validator: DoubleValidator { bottom: 0; decimals: 2 }
                }
                ColumnLayout {
                    spacing: 0
                    Label { text: "Друкувати:"; font.pixelSize: 11; font.bold: true; color: "#6b7280" }
                    Switch { id: pupPriceSwitch }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                UITextField {
                    id: pupDscTxt
                    Layout.fillWidth: true
                    title: "🏷️ Знижка %:"
                    validator: DoubleValidator { bottom: 0; top: 100; decimals: 2 }
                }
                ColumnLayout {
                    spacing: 0
                    Label { text: "Друкувати:"; font.pixelSize: 11; font.bold: true; color: "#6b7280" }
                    Switch { id: pupDscSwitch }

                }

            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                UITextField {
                    id: pupOfferTxt
                    Layout.fillWidth: true
                    title: "🔥 Акція/Оферта:"
                    validator: DoubleValidator { bottom: 0; decimals: 2 }
                }
                ColumnLayout {
                    spacing: 0
                    Label { text: "Друкувати:"; font.pixelSize: 11; font.bold: true; color: "#6b7280" }
                    Switch { id: pupOfferSwitch }
                }
            }

            RowLayout {
                id: buttonLayout
                Layout.fillWidth: true
                spacing: 10
                Layout.preferredHeight: 44

                UIBtn {
                    id: pupCancelBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    text: "Скасувати"
                    onClicked: editPopup.close()
                }

                UIBtn {
                    id: pupConfirmBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    palette: "blue"
                    text: "💾 Змінити"
                    onClicked: {
                        if (editPopup.crntIndex < 0 || !editPopup.crntModel) return;

                        const idx = editPopup.crntIndex;
                        const oldItem = editPopup.crntModel.get(idx);

                        // Заміна коми на крапку на випадок локалі (наприклад, 12,50 -> 12.50)
                        const priceVal = parseFloat(pupPriceTxt.text.replace(',', '.').trim()) || 0;
                        const dscVal = (parseFloat(pupDscTxt.text.replace(',', '.').trim()) || 0) / 100;
                        const offerVal = parseFloat(pupOfferTxt.text.replace(',', '.').trim()) || 0;
                        const uiBridge = {
                            price: priceVal,
                            dsc: dscVal,
                            offer: offerVal,
                            printPrice: pupPriceSwitch.checked,
                            printDsc: pupDscSwitch.checked,
                            printOffer: pupOfferSwitch.checked
                        }

                        JS.dataSync(uiBridge, editPopup.crntModel, idx);
                        editPopup.close();
                    }
                }
            }
        }
    }

    Popup {
        id: selIntervalPopup
        focus: true

        function confirmSelection() {
            const uiBridge = {mode: "dcmBased"}
            const daysVal = parseInt(selIntervalTxt.text.trim());
            if (!!daysVal) {
                const tm = new Date();
                tm.setDate(tm.getDate() - daysVal);
                const tmStr = tm.toISOString().split('T')[0];
                uiBridge.tm = tmStr;
            }
            rootItem.requestData = uiBridge;
            rootItem.subtitle = uiBridge.tm !== undefined && uiBridge.tm !== "" ?
                `прихід з ${uiBridge.tm}` : "прихід за зміну"
            selIntervalPopup.close();
        }

        onOpened: {
            selIntervalTxt.text = '0'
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

        // Обробка Enter, навіть якщо фокус перейшов з поля вводу на сам Popup
        Keys.onReturnPressed: confirmSelection()
        Keys.onEnterPressed: confirmSelection()

        background: Rectangle {
            color: "#ffffff"
            radius: 12
            border.color: "#e5e7eb"
            border.width: 1
            // Легка преміальна тінь
            Rectangle {
                anchors.fill: parent;
                anchors.margins: -2;
                color: "transparent";
                border.color: "#0a000000";
                border.width: 2;
                radius: 14;
                z: -1
            }
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14
            Label { text: "Фільтр даних"; font.pixelSize: 24 }
            UITextField{
                id: selIntervalTxt;
                Layout.fillWidth: true;
                validator: IntValidator { bottom: 0 }
                title: "За останні Х днів (0 за зміну):"
                Keys.onReturnPressed: selIntervalPopup.confirmSelection()
                Keys.onEnterPressed: selIntervalPopup.confirmSelection()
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
                    onClicked: selIntervalPopup.confirmSelection()
                }
            }
        }
    }


}



