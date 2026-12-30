import QtQuick
import QtQuick.Controls
// import QtQuick.Controls.Fusion
import QtQuick.Layouts
import "js/bind.js" as JS


Item {
    id: root
//    width: 480; height: 480
    property string title: "ЧЕК"
    property string codeid: "bind"
    property var dbDriver                 // DataBase driver
    property var prnDriver                 // printer manager
    property int autoPrint: 0

    property alias bindModel: bindView.model
    property alias selectClientAction: selectClientAction
    property alias startBindAction: startBindAction

    property list<Action> vkContextActions: [
        uahToAcntAction,
        curToAcntAction,
    ]

    property list<Action> vkBatchActions: [
        actionRsltToProfit,
        actionRevaluation,
    ]

    property string bindNote: ""
    property string bindCdt: ""
    property int dfltAmnt: 1

    property real totalPmnt: 0
    property real totalEq: 0
    property real totalDsc: 0
    property real totalBns: 0

    property int crntAmnt
    property var crntAcnt: null
    property var crntClient: null   //{'id':'', 'name':'', "bonusTotal": 0, "bonusAcnt":''};

    onVisibleChanged: if (visible && typeof newRowAction !== "undefined") newRowAction.trigger();


    signal vkEvent(string id, var param)

    states: [
        State {
            name: ""
            PropertyChanges { target: root; title: "ЧЕК" }
            PropertyChanges { target: dscbnsColumn; visible: true }
            PropertyChanges { target: rateColumn; visible: false }
            PropertyChanges { target: actionRsltToProfit; enabled: false }
            PropertyChanges { target: actionRevaluation; enabled: false }
        },
        State {
            name: "facture"
            PropertyChanges { target: root; title: "ФАКТУРА" }
            PropertyChanges { target: dscbnsColumn; visible: true }
            PropertyChanges { target: rateColumn; visible: true }
            PropertyChanges { target: actionRsltToProfit; enabled: false }
            PropertyChanges { target: actionRevaluation; enabled: false }
        },
        State {
            name: "folder"
            PropertyChanges { target: root; title: "Внутрішні операції" }
            PropertyChanges { target: dscbnsColumn; visible: false }
            PropertyChanges { target: rateColumn; visible: false }
            PropertyChanges { target: actionRsltToProfit; enabled: true }
            PropertyChanges { target: actionRevaluation; enabled: true }
        },
        State {
            name: "taxcheck"
            PropertyChanges { target: root; title: "ФІСКАЛЬНИЙ" }
            PropertyChanges { target: dscbnsColumn; visible: true }
            PropertyChanges { target: rateColumn; visible: false }
            PropertyChanges { target: actionRsltToProfit; enabled: false }
            PropertyChanges { target: actionRevaluation; enabled: false }
    }
        ]

    function textForMenu() {
        const pmnt = Math.round(100 * root.totalPmnt) / 100;
        return `${root.title} (${pmnt}грн/${bindModel.count})`;
    }

    Action {
        id: tranAutoPrn
        property int code: 2        // print code
        icon.name: "save"
        icon.source: "qrc:/icon/save.svg"
        onTriggered: root.executeTransaction(2)
        // onTriggered: tranAction.trigger(tranAutoPrn)
    }

    Action {
        id: tranForcePrn
        property int code: 1        // print code
        icon.name: "save"
        icon.source: "qrc:/icon/save.svg"
        onTriggered: root.executeTransaction(1)
        // onTriggered: tranAction.trigger(tranForcePrn)
    }

    Action {
        id: tranNoPrn
        property int code: 0        // print code
        icon.name: "save"
        icon.source: "qrc:/icon/save.svg"
        onTriggered: root.executeTransaction(0)
        // onTriggered: tranAction.trigger(tranNoPrn)
    }

    function executeTransaction(printCode) {
        const uiBridge = {
            error: (v) => { vkEvent("error", `${v || "???"}`); },
            warn: (v) => { vkEvent("warn", `${v || "???"}`); },
            state: root.state,
            clid: root.crntClient?.id || "",
            bindCdt: root.bindCdt || "",
            bindNote: root.bindNote || "",
            printMode: root.autoPrint || 0,
            printCode: Number(printCode || 0),
        };
        const res = JS.handleTranAction(dbDriver, prnDriver, bindModel, uiBridge);
        // if (!res) startBindAction.trigger();
        // else if (Number(res) === -1) newRowAction.trigger();
        if (Number(res) < 0)  newRowAction.trigger();
        else startBindAction.trigger();
    }

    Action {
        id: uahToAcntAction
        enabled: Number(root.crntAcnt?.trade ?? 0) === 0 && (Number(root.crntAcnt?.mask ?? 0)&1) === 1
        text: "ГРН на рахунок"
        onTriggered: {
            JS.handleDomToAcnt(dbDriver, bindModel, root.crntAcnt.acntno, root.totalPmnt);
            // bindModel.addDcm(dbDriver, "", crntAcnt, -1 * root.totalPmnt);
            // bindView.restart();
            newRowAction.trigger();
        }
    }

    Action {
        id: curToAcntAction
        enabled: Number(root.crntAcnt?.trade ?? 0) === 0 && (Number(root.crntAcnt?.mask ?? 0)&2) === 2
        text: "ВАЛЮТА на рахунок"
        onTriggered: {
            // console.log(`II: Bind.qml#8e7 acnt=${JSON.stringify(root.crntAcnt)}`)
            JS.handleCrnToAcnt(dbDriver,
                               // totalCurrencyView.model,
                               bindModel,
                               root.crntAcnt.acntno);
            // bindView.restart();
            newRowAction.trigger();
        }
    }

    Action {
        id: drawerAction
        icon.source: "qrc:/icon/drawer.svg"
        onTriggered: {vkEvent("openDrawer", null)}
        // onTriggered: drawer2Right.open()
    }

    Action {
        id: selectClientAction
        onTriggered: JS.handleSelectClientAction( dbDriver, selectPopup );
    }

    Action {
        id: selectAcntAction
        text: crntAcnt?.note || crntAcnt?.name || ""
        onTriggered: {
            const uiBridge = {
                clid: root.crntClient?.id || "",
            };
           JS.handleSelectAcntAction( dbDriver, selectPopup, uiBridge );
       }
    }

    Action {
        id: resetAcntAction
        text: "⌫"
        onTriggered: {
            root.crntAcnt = JS.getAcnt(dbDriver);
            newRowAction.trigger();
        }
    }

    Action {
        id: newRowAction
        onTriggered: {
            root.crntAmnt = root.dfltAmnt
            calculateTotal();
            if (typeof fldMainInput !== "undefined") {
                fldMainInput.text = '';
                fldMainInput.forceActiveFocus();
            }
        }
    }

    Action {
        id: startBindAction
        onTriggered: {
            const uiBridge = {
                // startNewRow: () => { newRowAction.trigger(); },
                setDfltClient: () => { root.crntClient = null; },
                setAcnt: (v) => { root.crntAcnt = v; },
                // state: root.state
            };
            root.bindCdt = ""
            root.bindNote = ""
            JS.handleStartBindAction(dbDriver, bindModel, uiBridge);
            vkEvent("clientChanged", null);
            newRowAction.trigger();
        }
    }

    Action {
        id: actionRsltToProfit
        enabled: false  //root.state === "folder"
        text: "Збалансувати TRADE"
        onTriggered: {
            root.bindCdt = "blnc"
            root.bindNote = "rslt>profit"
            bindModel.rsltToProfit(dbDriver);
            bindView.currentIndex = -1;
            newRowAction.trigger();
        }
    }

    Action {
        id: actionRevaluation
        enabled: false  //root.state === "folder"
        text: "Переоцінка (дохід за день)"
        onTriggered: {
            root.bindCdt = "rslt"
            root.bindNote = "reval"
            bindModel.tradeRevaluation(dbDriver);
            bindView.currentIndex = -1;
            newRowAction.trigger();
        }
    }

    function newDcm(atclid, amnt, forceEdit = true){
        // console.log(`Bind.qml#he52 atclid=${atclid}  amnt=${amnt}`)
        // const acntVal = !!acntno ? JS.getAcnt(dbDriver, acntno) : root.crntAcnt;
        const acntVal = root.crntAcnt;
        const uiBridge = {
            atclid: atclid || "",
            acnt: acntVal || null,
            amnt: amnt || root.crntAmnt,
            state: String(root.state || "check"),
        };
        if (!!forceEdit){
            bindView.autoFocusNewRow = true;
        }
        const ok = JS.handleNewDcm(root.dbDriver, bindModel, uiBridge)
        // console.log(`Bind.qml#d7j4 state=${root.state}  uiBridge=${uiBridge.state} ${ok} `)
        // const ok = bindModel.addDcm(root.dbDriver, atclid, acntno, amnt, price)
        if (!ok) {
            vkEvent("error", bindModel.lastError);
            return;
        }
        // console.log("bindView.model")
        // for (let r =0; r < bindView.model.count; ++r) console.warn(`8sjn#Bind.qml ${JSON.stringify(bindView.model.get(r))}`)
        // const rtest = bindModel.get(0);
        // const test = Number(rtest.jprice.offer || rtest.jprice.price || rtest.jprice.bsc || 0)
        // console.log(`bind.qml#yq65 price=${test}\n rtest=${JSON.stringify(rtest.jprice)}`)
        if (!!forceEdit){
            // console.log(`bind.qml#yq65 currentIndex=${bindView.currentIndex}\n autoFocusNewRow=${bindView.autoFocusNewRow}`)
            bindView.currentIndex = 0
            // bindView.autoFocusNewRow = true;
            bindView.forceActiveFocus()
        } else {
            bindView.currentIndex = -1;
            calculateTotal();
        }

    }

    function newRefused(dcm){
        // console.log(`Bind#js8/newRefused ${JSON.stringify(dcm)}`)
        if (root.state !== ""
                || !dcm) {

            vkEvent("error", "Document can't be refused.");
            return;
        }

        // console.log(`Bind#js8/newRefused ok=[${ok}]`)
        if (typeof bindModel.addRefused === "function") {
            const ok = bindModel.addRefused(root.dbDriver, dcm);
            if (!ok) {
                vkEvent("error", bindModel.lastError);
                return;
            }
        } else vkEvent("error", "Відсутня функція повернення");

        bindView.currentIndex = -1
        newRowAction.trigger();
    }

    function setCrntClient(clid){
        root.crntAcnt = JS.getAcnt(dbDriver)    // set default account
        root.crntClient = (!!clid ? JS.getClient(dbDriver, clid) : null);
        newRowAction.trigger();
        vkEvent("clientChanged", root.crntClient)
    }

    function calculateTotal(){
        const total = bindModel ? bindModel.total() : null;
        root.totalPmnt = total?.pmnt ?? 0;
        root.totalEq = total?.eq ?? 0;
        root.totalDsc = total?.dsc ?? 0;
        root.totalBns = total?.bns ?? 0;
        totalCurrencyView.model = JS.crnTotalList(root.dbDriver, bindModel)
    }

    Component {
        id: bindDlg

        FocusScope {
            id: dlgRoot
            // Яке поле зараз редагується в цьому рядку: "", "amnt", "price" або "eq"
            readonly property string test: 'for testing'
            readonly property bool isAmntEditable: (model.retfor || "") === ""
            readonly property bool isPriceEditable: model.disTrade && isAmntEditable && model.dpriceType !== 'offer'
            readonly property bool isEqEditable: model.disTrade && !model.priceDsc

            // Звертаємося до властивостей ListView через вбудований ListView.view контекст
            width: dlgRoot.ListView.view ? dlgRoot.ListView.view.width : 400;
            height: 44 // Трохи збільшимо висоту рядка для кращого тач-UX

            property string activeField: ""

            Component.onCompleted: {
                const view = dlgRoot.ListView.view;
                // Спрацьовує ТІЛЬКИ один раз при створенні нового рядка, якщо це передбачено сценарієм
                // console.log("#--0 Bind.qml bindDlg", view.autoFocusNewRow, index)
                if (view && view.autoFocusNewRow && index === 0) {
                    view.autoFocusNewRow = false; // Одразу вимикаємо, щоб надалі працювало лише по кліку
                    view.currentIndex = index;

                    // Використовуємо Qt.callLater, щоб дочекатися завершення анімації/рендерингу нового делегата
                    Qt.callLater(() => {
                        if (dlgRoot && fldAmntEdit) {
                            dlgRoot.activeField = "amnt";
                            fldAmntEdit.forceActiveFocus();
                        }
                    });
                }
            }
            // Якщо користувач перейшов на інший рядок — закриваємо всі поля в поточному
            Connections {
                target: dlgRoot.ListView.view
                function onCurrentIndexChanged() {
                    if (dlgRoot.ListView.view && dlgRoot.ListView.view.currentIndex !== index) {
                        dlgRoot.activeField = "";
                    }
                }
            }

            // Єдина безпечна функція збереження для всіх трьох полів
            function commitField(fieldType, rawText, isEnterPressed) {
                // console.log("#3e3h Bind.qml", dlgRoot.activeField, fieldType, rawText, isEnterPressed)
                if (dlgRoot.activeField !== fieldType) return; // Захист від подвійного виклику
                dlgRoot.activeField = "";

                const view = dlgRoot.ListView.view;
                const inputVal = Number(rawText.replace(',', '.'));

                if (!isNaN(inputVal) && inputVal > 0 && view && view.model) {
                    const currentModel = view.model;

                    if (fieldType === "amnt") {
                        const rndAmnt = Number.isInteger(inputVal) ? inputVal : Math.round(inputVal * 1000) / 1000;
                        if (typeof currentModel.setProperty === "function") currentModel.setProperty(index, "damnt", rndAmnt);
                        else model.damnt = rndAmnt;
                    }
                    else if (fieldType === "price") {
                        const minPrice = (model.darticleMask === 2 ? 0.98 : 0.90) * model.dprice;
                        const maxPrice = (model.darticleMask === 2 ? 1.02 : 1.10) * model.dprice;
                        if (inputVal < minPrice) vkEvent("warn", "Ціна.Перевищення мінімальної маржі");
                        if (inputVal > maxPrice) vkEvent("warn", "Ціна.Перевищення максимальної маржі");
                        model.dprice = inputVal;
                    }
                    else if (fieldType === "eq") {
                        const calculatedAmount = (inputVal * model.dpriceQty) / model.dprice;
                        if (typeof currentModel.setProperty === "function") currentModel.setProperty(index, "damnt", calculatedAmount);
                        else model.damnt = calculatedAmount;
                    }

                    currentModel.setDcmTradeData(index);
                    // Перезапускаємо рядок ТІЛЬКИ якщо натиснуто Enter, і відкладаємо через Qt.callLater
                    if (isEnterPressed) {
                        Qt.callLater(() => {
                            if (view) view.restart();
                            if (typeof fldMainInput !== "undefined") fldMainInput.forceActiveFocus();
                        });
                    }
                } else if (isEnterPressed && typeof fldMainInput !== "undefined") {
                    fldMainInput.forceActiveFocus();
                }
            }



            Rectangle {
                anchors.fill: parent
                radius: 6
                // Гарне підсвічування обраного рядка товару
                color: dlgRoot.ListView.view && dlgRoot.ListView.view.currentIndex === index ? "#EFF6FF" : ((index % 2 === 0) ? "#FFFFFF" : "#F9FAFB")
                border.width: 1
                border.color: dlgRoot.ListView.view && dlgRoot.ListView.view.currentIndex === index ? "#BFDBFE" : "#F3F4F6"

                RowLayout {
                    id: mainLayout
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6
                    clip: true

                    // 1. Бейдж помилки (якщо РРО або база повернули err)
                    Text {
                        font { pointSize: 18; bold: true }
                        visible: !!model.err
                        color: "tomato"
                        text: "⚠"
                        Layout.alignment: Qt.AlignVCenter

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            ToolTip.delay: 500
                            ToolTip.timeout: 4000
                            ToolTip.visible: containsMouse
                            ToolTip.text: model.err || ""
                        }
                    }

                    // 2. Знак операції (+ / -)
                    Text {
                        id: fldSgn
                        Layout.preferredWidth: 20
                        Layout.fillHeight: true
                        font.pointSize: 16
                        font.bold: true
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        color: model.dsign < 0 ? "#B22222" : "#000080"   // FireBrick / Navy
                        // color: model.dsign < 0 ? "#d32f2f" : "#2e7d32"
                        text: model.dsign < 0 ? '−' : '＋'
                    }

                    // 3. Блок Назви Товару / Нотатки та супровідних тегів
                    Item {
                        id: noteContainer
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 1
                            clip: true
                            Layout.alignment: Qt.AlignVCenter

                            Text {
                                text: model.dnote || "Без назви"
                                font.pointSize: 11
                                font.bold: true
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                // readonly property string dtag: (model.dpriceType === 'offer') ? "#АКЦІЯ!" : ((model.dpriceDsc ?? 0) ? "#ЗНИЖКА!" : "")
                                text: `#${model.darticleId || ""} ${model.disTrade ? "" : ` [${model.dacntNo || ""}/${model.dacntNote || ""}]`} ${model.dnotetag}`
                                color: (model.dpriceType === 'offer') ? "#e65100" : 'dimgray' // Акція підсвічується помаранчевим
                                font.pointSize: 9
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !model.disTrade
                            onClicked: {
                                fldNoteEdit.text = model.dnote || "";
                                fldNoteEdit.visible = true;
                                fldNoteEdit.forceActiveFocus();
                            }
                        }

                        TextField {
                            id: fldNoteEdit
                            anchors.fill: parent
                            visible: false
                            selectByMouse: true
                            font.pixelSize: 12
                            onActiveFocusChanged: if (activeFocus) selectAll(); else visible = false
                            onAccepted: {
                                let cleanText = text.replace(/\\/g, "/");
                                if (dlgRoot.ListView.view && dlgRoot.ListView.view.model) {
                                    if (typeof dlgRoot.ListView.view.model.setProperty === "function") {
                                        dlgRoot.ListView.view.model.setProperty(index, "dnote", cleanText);
                                    } else {
                                        model.dnote = cleanText; // fallback
                                    }
                                    dlgRoot.ListView.view.restart();
                                }
                                visible = false;
                            }
                        }
                    }

                    // 4. Блок КІЛЬКОСТІ та ЦІНИ товара
                    Item {
                        id: amntPriceContainer
                        Layout.preferredWidth: 160
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0
                            Layout.alignment: Qt.AlignVCenter

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                // Відображення кількості (з урахуванням точності одиниці виміру)
                                Text {
                                    id: fldAmnt
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: Number(model.damnt || 0).toLocaleString(Qt.locale(), 'f', model.darticlePrec)
                                    font.pointSize: 12
                                    font.bold: true
                                    color: "#212121"
                                    elide: Text.ElideLeft

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: dlgRoot.isAmntEditable
                                        onClicked: {
                                            if (dlgRoot.ListView.view) {
                                                dlgRoot.ListView.view.currentIndex = index;
                                                dlgRoot.activeField = "amnt";
                                                fldAmntEdit.forceActiveFocus();
                                            }
                                        }                                    }
                                }

                                // Відображення ціни за одиницю
                                Text {
                                    id: fldPrice

                                    readonly property int pricePrecision: {
                                        return model.dprice < 10 ? 4 : (model.dprice < 100 ? 3 : 2)
                                        // return Math.abs((model.dprice * 100) - Math.round(model.dprice * 100)) > 0.0001 ? 4 : 2;
                                    }
                                    Layout.fillWidth: true
                                    visible: model.disTrade
                                    font.pointSize: 11
                                    color: (model.dpriceType === 'offer') ? "#e65100" : "#424242"
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: (model.dprice).toFixed(pricePrecision)

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: dlgRoot.isPriceEditable
                                        onClicked: {
                                            if (dlgRoot.ListView.view) {
                                                dlgRoot.ListView.view.currentIndex = index;
                                                dlgRoot.activeField = "price";
                                                fldPriceEdit.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }

                            // Локальний підрядковий блок для знижок/еквівалентів на рівні позиції
                            RowLayout {
                                Layout.fillWidth: true
                                visible: model.disTrade

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Layout.topMargin: 2 // Невеличкий відступ від верхнього рядка ціни

                                    // 1. Еквівалент суми в іноземній валюті
                                    Text {
                                        id: fldRowEq
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter

                                        // Безпечно форматуємо число з бази даних
                                        text: Math.abs((model.moneyEq + model.moneyDsc)/ (model.drate || 1)).toLocaleString(Qt.locale(), 'f', 2)
                                        font.pointSize: 9
                                        color: 'dimgray'

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: dlgRoot.isEqEditable
                                            onClicked: {
                                                if (dlgRoot.ListView.view) {
                                                    dlgRoot.ListView.view.currentIndex = index;
                                                    dlgRoot.activeField = "eq";
                                                    fldEqEdit.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }

                                    // 2. Індивідуальна знижка на позицію товару
                                    Text {
                                        id: fldRowDsc
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter

                                        // Форматування тексту знижки
                                        text: (model.dpriceDsc || 0) !== 0 ? `${(100 * model.dpriceDsc).toFixed(0)}%` : 'знижка'
                                        font.pointSize: 9
                                        // Текст стає блідим, якщо знижка відсутня
                                        color: (model.moneyDsc ?? 0) !== 0 ? '#d32f2f' : 'lightgray' // Червонуватий відтінок, якщо знижка є
                                    }

                                    // 3. Нараховані чи списані бонуси на позицію товару
                                    Text {
                                        id: fldRowBns
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter

                                        // Форматування тексту бонусів
                                        text: (model.dpriceBns ?? 0) !== 0 ? `${(100 * model.dpriceBns).toFixed(0)}%` : 'бонус'
                                        font.pointSize: 9
                                        color: (model.moneyBns ?? 0) !== 0 ? '#ff8f00' : 'lightgray' // Теплий золотий колір для бонусів
                                    }
                                }
                            }
                        }

                        TextField {
                            id: fldAmntEdit
                            anchors.fill: parent
                            // Більше ніяких currentIndex === index та ручних visible = false!
                            visible: dlgRoot.activeField === "amnt"
                            selectByMouse: true
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 18
                            font.bold: true
                            color: "#1565c0"
                            focus: true

                            validator: DoubleValidator {
                                bottom: 0
                                decimals: model.darticlePrec ?? 2
                                notation: "StandardNotation"
                                locale: "en_US"
                            }

                            onActiveFocusChanged: {
                                if (activeFocus) {
                                    text = Number(model.damnt || 0).toFixed(model.darticlePrec ?? 2);
                                    selectAll();
                                } else if (dlgRoot.activeField === "amnt") {
                                    dlgRoot.commitField("amnt", text, false);
                                }
                            }
                            Keys.onReturnPressed: dlgRoot.commitField("amnt", text, true)
                            Keys.onEnterPressed: dlgRoot.commitField("amnt", text, true)
                            Keys.onEscapePressed: { dlgRoot.activeField = ""; fldMainInput.forceActiveFocus(); }
                        }

                        TextField {
                            id: fldPriceEdit
                            anchors.fill: parent
                            visible: dlgRoot.activeField === "price"
                            selectByMouse: true
                            font.pixelSize: 15
                            color: "#212121"
                            leftPadding: 10
                            rightPadding: suffix.visible ? 65 : 10
                            verticalAlignment: TextInput.AlignVCenter
                            placeholderText: "Ціна, курс ..."

                            validator: DoubleValidator { bottom: 0; notation: "StandardNotation"; locale: "en_US" }

                            onActiveFocusChanged: {
                                if (activeFocus) {
                                    text = String(model.dprice || 0);
                                    selectAll();
                                } else if (dlgRoot.activeField === "price") {
                                    dlgRoot.commitField("price", text, false);
                                }
                            }
                            Keys.onReturnPressed: dlgRoot.commitField("price", text, true)
                            Keys.onEnterPressed: dlgRoot.commitField("price", text, true)
                            Keys.onEscapePressed: { dlgRoot.activeField = ""; fldMainInput.forceActiveFocus(); }

                            Text {
                                id: suffix
                                text: model.dpriceQty !== 1 ? `/${model.dpriceQty}` : ""
                                visible: text !== ""
                                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                font { pixelSize: 12; weight: Font.Medium }
                                color: "#e65100"
                            }
                        }

                        TextField {
                            id: fldEqEdit
                            anchors.fill: parent
                            visible: dlgRoot.activeField === "eq"
                            selectByMouse: true
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 16
                            validator: DoubleValidator { bottom: 0; decimals: 2; notation: "StandardNotation"; locale: "en_US" }

                            onActiveFocusChanged: {
                                if (activeFocus) {
                                    // Підтягуємо поточну суму рядка при відкритті
                                    text = Number((model.damnt * model.dprice) / (model.dpriceQty || 1)).toFixed(2);
                                    selectAll();
                                } else if (dlgRoot.activeField === "eq") {
                                    dlgRoot.commitField("eq", text, false);
                                }
                            }
                            Keys.onReturnPressed: dlgRoot.commitField("eq", text, true)
                            Keys.onEnterPressed: dlgRoot.commitField("eq", text, true)
                            Keys.onEscapePressed: { dlgRoot.activeField = ""; fldMainInput.forceActiveFocus(); }
                        }
                    }

                    ToolButton {
                        id: btnDeleteRow
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        Layout.alignment: Qt.AlignVCenter

                        background: Rectangle {
                            color: btnDeleteRow.pressed ? "#ffcbd2" : (btnDeleteRow.hovered ? "#ffebee" : "transparent")
                            radius: 4
                        }

                        contentItem: Text {
                            text: "✕"
                            font.pixelSize: 12
                            font.bold: true
                            color: btnDeleteRow.hovered ? "#d32f2f" : "#757575"
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: {
                            if (dlgRoot.ListView.view && dlgRoot.ListView.view.model){
                                dlgRoot.ListView.view.model.remove(index);
                                dlgRoot.ListView.view.restart();
                            }
                        }
                    }
                }
            }
        }
    }


    Component {
        id: dlg0

        FocusScope {
            id: dlgRoot

            readonly property string test: 'for testing'
            readonly property bool isAmntEditable: (model.retfor || "") === ""
            // readonly property bool isTrade: Number(model.dacnt?.trade ?? 0) === 1
            readonly property bool isPriceEditable: model.disTrade && isAmntEditable && model.dpriceType !== 'offer'
            readonly property bool isEqEditable: model.disTrade && !model.priceDsc

            // Звертаємося до властивостей ListView через вбудований ListView.view контекст
            width: dlgRoot.ListView.view ? dlgRoot.ListView.view.width : 400;
            height: 44 // Трохи збільшимо висоту рядка для кращого тач-UX

            Rectangle {
                anchors.fill: parent
                radius: 6
                // Гарне підсвічування обраного рядка товару
                color: dlgRoot.ListView.view && dlgRoot.ListView.view.currentIndex === index ? "#EFF6FF" : ((index % 2 === 0) ? "#FFFFFF" : "#F9FAFB")
                border.width: 1
                border.color: dlgRoot.ListView.view && dlgRoot.ListView.view.currentIndex === index ? "#BFDBFE" : "#F3F4F6"

                RowLayout {
                    id: mainLayout
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6
                    clip: true

                    // 1. Бейдж помилки (якщо РРО або база повернули err)
                    Text {
                        font { pointSize: 18; bold: true }
                        visible: !!model.err
                        color: "tomato"
                        text: "⚠"
                        Layout.alignment: Qt.AlignVCenter

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            ToolTip.delay: 500
                            ToolTip.timeout: 4000
                            ToolTip.visible: containsMouse
                            ToolTip.text: model.err || ""
                        }
                    }

                    // 2. Знак операції (+ / -)
                    Text {
                        id: fldSgn
                        Layout.preferredWidth: 20
                        Layout.fillHeight: true
                        font.pointSize: 16
                        font.bold: true
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        color: model.dsign < 0 ? "#B22222" : "#000080"   // FireBrick / Navy
                        // color: model.dsign < 0 ? "#d32f2f" : "#2e7d32"
                        text: model.dsign < 0 ? '−' : '＋'
                    }

                    // 3. Блок Назви Товару / Нотатки та супровідних тегів
                    Item {
                        id: noteContainer
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 1
                            clip: true
                            Layout.alignment: Qt.AlignVCenter

                            Text {
                                text: model.dnote || "Без назви"
                                font.pointSize: 11
                                font.bold: true
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                // readonly property string dtag: (model.dpriceType === 'offer') ? "#АКЦІЯ!" : ((model.dpriceDsc ?? 0) ? "#ЗНИЖКА!" : "")
                                text: `#${model.darticleId || ""} ${model.disTrade ? "" : ` [${model.dacntNo || ""}/${model.dacntNote || ""}]`} ${model.dnotetag}`
                                color: (model.dpriceType === 'offer') ? "#e65100" : 'dimgray' // Акція підсвічується помаранчевим
                                font.pointSize: 9
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !model.disTrade
                            onClicked: {
                                fldNoteEdit.text = model.dnote || "";
                                fldNoteEdit.visible = true;
                                fldNoteEdit.forceActiveFocus();
                            }
                        }

                        TextField {
                            id: fldNoteEdit
                            anchors.fill: parent
                            visible: false
                            selectByMouse: true
                            font.pixelSize: 12
                            onActiveFocusChanged: if (activeFocus) selectAll(); else visible = false
                            onAccepted: {
                                let cleanText = text.replace(/\\/g, "/");
                                if (dlgRoot.ListView.view && dlgRoot.ListView.view.model) {
                                    if (typeof dlgRoot.ListView.view.model.setProperty === "function") {
                                        dlgRoot.ListView.view.model.setProperty(index, "dnote", cleanText);
                                    } else {
                                        model.dnote = cleanText; // fallback
                                    }
                                    dlgRoot.ListView.view.restart();
                                }
                                visible = false;
                            }
                        }
                    }

                    // 4. Блок КІЛЬКОСТІ та ЦІНИ товара
                    Item {
                        id: amntPriceContainer
                        Layout.preferredWidth: 160
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0
                            Layout.alignment: Qt.AlignVCenter

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                // Відображення кількості (з урахуванням точності одиниці виміру)
                                Text {
                                    id: fldAmnt
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: Number(model.damnt || 0).toLocaleString(Qt.locale(), 'f', model.darticlePrec)
                                    font.pointSize: 12
                                    font.bold: true
                                    color: "#212121"
                                    elide: Text.ElideLeft

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: dlgRoot.isAmntEditable
                                        onClicked: {
                                            if (dlgRoot.ListView.view) {
                                                dlgRoot.ListView.view.currentIndex = index;
                                                fldAmntEdit.visible = true;
                                                fldAmntEdit.forceActiveFocus();
                                            }
                                        }
                                    }
                                }

                                // Відображення ціни за одиницю
                                Text {
                                    id: fldPrice

                                    readonly property int pricePrecision: {
                                        return model.dprice < 10 ? 4 : (model.dprice < 100 ? 3 : 2)
                                        // return Math.abs((model.dprice * 100) - Math.round(model.dprice * 100)) > 0.0001 ? 4 : 2;
                                    }
                                    Layout.fillWidth: true
                                    visible: model.disTrade
                                    font.pointSize: 11
                                    color: (model.dpriceType === 'offer') ? "#e65100" : "#424242"
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: (model.dprice).toFixed(pricePrecision)

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: dlgRoot.isPriceEditable
                                        onClicked: {
                                            // console.info(`II:#8e6 fldPrice/onClicked`, dlgRoot.isPriceEditable)
                                            if (dlgRoot.ListView.view) {
                                                dlgRoot.ListView.view.currentIndex = index;
                                                const prec = (100 * model.dprice) - Math.round(100 * model.dprice) < 0.1 ? 2 : 4;
                                                fldPriceEdit.text = model.dprice.toFixed(prec)
                                                fldPriceEdit.visible = true;
                                                fldPriceEdit.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }

                            // Локальний підрядковий блок для знижок/еквівалентів на рівні позиції
                            RowLayout {
                                Layout.fillWidth: true
                                visible: model.disTrade

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Layout.topMargin: 2 // Невеличкий відступ від верхнього рядка ціни

                                    // 1. Еквівалент суми в іноземній валюті
                                    Text {
                                        id: fldRowEq
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter

                                        // Безпечно форматуємо число з бази даних
                                        text: Math.abs((model.moneyEq + model.moneyDsc)/ (model.drate || 1)).toLocaleString(Qt.locale(), 'f', 2)
                                        font.pointSize: 9
                                        color: 'dimgray'

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: dlgRoot.isEqEditable
                                            onClicked: {
                                                // Перевіряємо можливість редагування та наявність віджета введення
                                                if (dlgRoot.isAmntEditable && dlgRoot.ListView.view) {
                                                    dlgRoot.ListView.view.currentIndex = index;

                                                    // Безпечний виклик поля редагування еквівалента (якщо воно оголошене в делегаті)
                                                    if (typeof fldEqEdit !== "undefined") {
                                                        fldEqEdit.text = Math.abs((model.moneyEq ?? 0)/model.drate).toFixed(2);
                                                        fldEqEdit.visible = true;
                                                        fldEqEdit.forceActiveFocus();
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // 2. Індивідуальна знижка на позицію товару
                                    Text {
                                        id: fldRowDsc
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter

                                        // Форматування тексту знижки
                                        text: (model.dpriceDsc || 0) !== 0 ? `${(100 * model.dpriceDsc).toFixed(0)}%` : 'знижка'
                                        font.pointSize: 9
                                        // Текст стає блідим, якщо знижка відсутня
                                        color: (model.moneyDsc ?? 0) !== 0 ? '#d32f2f' : 'lightgray' // Червонуватий відтінок, якщо знижка є
                                    }

                                    // 3. Нараховані чи списані бонуси на позицію товару
                                    Text {
                                        id: fldRowBns
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter

                                        // Форматування тексту бонусів
                                        text: (model.dpriceBns ?? 0) !== 0 ? `${(100 * model.dpriceBns).toFixed(0)}%` : 'бонус'
                                        font.pointSize: 9
                                        color: (model.moneyBns ?? 0) !== 0 ? '#ff8f00' : 'lightgray' // Теплий золотий колір для бонусів
                                    }
                                }
                            }
                        }

                        TextField {
                            id: fldAmntEdit
                            anchors.fill: parent
                            focus: true
                            visible: dlgRoot.ListView.view.currentIndex === index;
                            selectByMouse: true
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 18
                            font.bold: true
                            color: "#1565c0" // Виділяємо колір введення кількості синім

                            // Динамічний валідатор на основі точності товару з бази даних (ваговий/штучний)
                            validator: DoubleValidator {
                                bottom: 0
                                decimals: model.darticlePrec ?? 2
                                notation: "StandardNotation"
                                locale: "en_US"
                            }

                            onActiveFocusChanged: {
                                if (activeFocus) {
                                    // При відкритті підтягуємо свіже значення кількості
                                    text = Number(model.damnt || 0).toFixed(model.darticlePrec ?? 2);
                                    selectAll();
                                } else {
                                    // Захист: якщо касир просто клікнув в інше місце, ховаємо поле безпечно
                                    visible = false;
                                }
                            }

                            onEditingFinished: {
                                if (!visible) return; // Захист від подвійного спрацювання в Qt 6

                                const inputVal = Number(text);
                                if (inputVal !== 0 && dlgRoot.ListView.view && dlgRoot.ListView.view.model) {
                                    const currentModel = dlgRoot.ListView.view.model;
                                    const rndAmnt = Number.isInteger(inputVal) ? inputVal : Math.round(inputVal * 1000) / 1000;
                                    if (typeof currentModel.setProperty === "function") {
                                        currentModel.setProperty(index, "damnt", rndAmnt);
                                    } else {
                                        model.damnt = rndAmnt;
                                    }

                                    currentModel.setDcmTradeData(index);
                                    dlgRoot.ListView.view.restart();
                                }
                                visible = false;
                                fldMainInput.forceActiveFocus(); // Повертаємо фокус на головний сканер
                            }
                            onAccepted: visible = false
                        }

                        TextField {
                            id: fldPriceEdit
                            anchors.fill: parent
                            visible: false
                            selectByMouse: true
                            font.pixelSize: 15
                            color: "#212121"
                            leftPadding: 10
                            rightPadding: suffix.visible ? 65 : 10
                            verticalAlignment: TextInput.AlignVCenter
                            placeholderText: "Ціна, курс ..."

                            readonly property int pqty: model.jprice?.qty || (model.darticle ? Number(model.darticle.qty ?? 1) : 1)

                            validator: DoubleValidator { bottom: 0; /*decimals: 4;*/ notation: "StandardNotation"; locale: "en_US" }

                            onActiveFocusChanged: {
                                if (activeFocus) selectAll();
                                else visible = false;
                            }

                            onEditingFinished: {
                                if (!visible) return;

                                const inputVal = Number(text);
                                if (inputVal !== 0 && dlgRoot.ListView.view && dlgRoot.ListView.view.model) {
                                    const minPrice = (model.darticleMask === 2 ? 0.98 : 0.90) * model.dprice;
                                    const maxPrice = (model.darticleMask === 2 ? 1.02 : 1.10) * model.dprice;
                                    if ( inputVal < minPrice ) vkEvent("warn", "Ціна.Перевищення мінімальної маржі");
                                    if ( inputVal > maxPrice ) vkEvent("warn", "Ціна.Перевищення максимальної маржі");
    // console.info("II:#624 Bind.qml inputVal,dprice",inputVal,model.dprice);
                                    model.dprice = inputVal;
                                    dlgRoot.ListView.view.model.setDcmTradeData(index);
                                    dlgRoot.ListView.view.restart();

                                }
                                visible = false;
                                fldMainInput.forceActiveFocus();
                            }
                            onAccepted: visible = false

                            // Текст кратності пакування (наприклад: x 12), притиснутий праворуч зсередини поля ціни
                            Text {
                                id: suffix
                                text: model.dpriceQty !== 1 ? `/${model.dpriceQty}` : ""
                                visible: text !== ""
                                anchors {
                                    right: parent.right
                                    rightMargin: 8
                                    verticalCenter: parent.verticalCenter
                                }
                                font { pixelSize: 12; weight: Font.Medium }
                                color: "#e65100"
                            }
                        }

                        TextField {
                            id: fldEqEdit
                            anchors.fill: parent
                            visible: false
                            selectByMouse: true
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 16
                            validator: DoubleValidator { bottom: 0; decimals: 2; notation: "StandardNotation"; locale: "en_US" }

                            onActiveFocusChanged: {
                                if (activeFocus) selectAll();
                                else visible = false;
                            }

                            onEditingFinished: {
                                if (!visible) return;

                                const inputVal = Number(text);
                                if (inputVal !== 0 && dlgRoot.ListView.view && dlgRoot.ListView.view.model) {
                                    const currentModel = dlgRoot.ListView.view.model;
                                    const calculatedAmount = (inputVal * model.dpriceQty) / model.dprice;

                                    if (typeof currentModel.setProperty === "function") {
                                        currentModel.setProperty(index, "damnt", calculatedAmount);
                                    } else {
                                        model.damnt = calculatedAmount;
                                    }

                                    currentModel.setDcmTradeData(index);
                                    dlgRoot.ListView.view.restart();
                                }
                                visible = false;
                                fldMainInput.forceActiveFocus();
                            }
                            onAccepted: visible = false
                        }
                    }

                    ToolButton {
                        id: btnDeleteRow
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        Layout.alignment: Qt.AlignVCenter

                        background: Rectangle {
                            color: btnDeleteRow.pressed ? "#ffcbd2" : (btnDeleteRow.hovered ? "#ffebee" : "transparent")
                            radius: 4
                        }

                        contentItem: Text {
                            text: "✕"
                            font.pixelSize: 12
                            font.bold: true
                            color: btnDeleteRow.hovered ? "#d32f2f" : "#757575"
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: {
                            if (dlgRoot.ListView.view && dlgRoot.ListView.view.model){
                                dlgRoot.ListView.view.model.remove(index);
                                dlgRoot.ListView.view.restart();
                            }
                        }
                    }
                }
            }
        }
    }



    ColumnLayout{
        anchors{fill: parent; margins: 5}

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            Layout.maximumHeight: 46
            // anchors{leftMargin: 16; rightMargin: 16;}
            spacing: 16

            // Кнопка управління знаком кількості (+ / -)
            UIBtn{
                // id: btnAmnt
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                palette: Number(root.crntAmnt) < 0 ? "pink" : "skyblue"
                font.pixelSize: 32
                text: Number(root.crntAmnt) < 0 ? '−' : '＋'
                onClicked: {
                    root.crntAmnt = -1 * Number(root.crntAmnt);
                    fldMainInput.forceActiveFocus();
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "white"
                radius: 6
                border.color: fldMainInput.activeFocus ? "#0288d1" : "#bdbdbd"
                border.width: fldMainInput.activeFocus ? 2 : 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 4
                    spacing: 4

                    TextField {
                        id: fldMainInput
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        focus: true
                        selectByMouse: true
                        font.pixelSize: 16
                        placeholderText: "Штрихкод, код товару або команда (*)..."

                        // Прибираємо стандартну рамку TextField, бо контейнером є Rectangle
                        background: null

                        onAccepted: {
                            let cleanText = text.trim();
                            // if (cleanText === "") return;

                            // Обробка гарячих команд швидкого друку транзакцій
                            if (cleanText === '*') {
                                tranAutoPrn.trigger();
                                return;
                            } else if (cleanText === '*8') {
                                tranForcePrn.trigger();
                                return;
                            } else if (cleanText === '*9') {
                                tranNoPrn.trigger();
                                return;
                            }

                            let signChanged = false;
                            while (cleanText.length > 0 && (cleanText[0] === '+' || cleanText[0] === '-')) {
                                if (cleanText[0] === '+') {
                                    root.crntAmnt = Math.abs(root.crntAmnt);
                                } else if (cleanText[0] === '-') {
                                    root.crntAmnt = -Math.abs(root.crntAmnt);
                                }
                                cleanText = cleanText.substring(1).trim();
                                signChanged = true;
                            }

                            // Якщо ввели ТІЛЬКИ знак без тексту — повертаємо фокус і не пускаємо далі
                            if (cleanText === "" && signChanged) {
                                text = "";
                                return;
                            }

                            // Обробка чистого результату введення
                            if (cleanText === "" && (Number(root.crntAcnt?.mask ?? 0) & 1) === 1) {
                                root.newDcm();
                            } else if (cleanText !== "") {
                                const uiBridge = {
                                    vkEvent: (type, msg) => { root.vkEvent(type, msg); },
                                    setAcnt: (v) => { root.crntAcnt = v; },
                                    setClient: (v) => { setCrntClient(v) },
                                    startNewRow: () => { newRowAction.trigger(); },
                                    mask: root.crntAcnt?.mask || 0,
                                    createDocum: (v) => { root.newDcm(v); },
                                };
                                JS.handleFind(dbDriver, cleanText, selectPopup, uiBridge);
                            } else {
                                root.vkEvent("warn", "Недоступна операція або відсутній код");
                            }
                        }
                    }

                    UIBtn{
                        id: btnGrnShortcut
                        Layout.preferredWidth: 50
                        Layout.preferredHeight: 32
                        Layout.alignment: Qt.AlignVCenter
                        visible: (Number(root.crntAcnt?.mask ?? 0) & 1) === 1 // Перевірка фіскальної маски
                        text: 'ГРН'
                        onClicked: root.newDcm();
                        toolTip: qsTr("Створити документ у НАЦ.ВАЛЮТІ")
                    }

                }
            }

            // Блок вибору та скидання рахунків (Рахунок / Бонуси)
            RowLayout {
                Layout.fillHeight: true
                spacing: 6

                UIBtn{
                    id: btnCreditAcnt
                    Layout.fillHeight: true
                    Layout.preferredWidth: Math.max(100, implicitWidth) // Захист від занадто вузької кнопки
                    action: selectAcntAction
                    toolTip: qsTr("Кореспондуючий рахунок")
                }

                UIBtn{
                    id: btnCreditAcntReset
                    Layout.preferredWidth: 40
                    Layout.fillHeight: true
                    visible: (root.crntAcnt?.acntno || "").substring(0, 2) !== '35'
                    action: resetAcntAction
                    toolTip: qsTr("Поврнути до типового рахунку")
                }
            }
        }



        Rectangle{   // bindItem
            id: viewArea
            Layout.minimumWidth: 400
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip:true

            ListView{
                id: bindView
                property bool autoFocusNewRow: false
                anchors.fill: parent
                spacing: 2
                // model: ListModel{ }
                model: ModelBind{}

                delegate: bindDlg   //dlg0

                function restart(){
                    currentIndex = -1;
                    newRowAction.trigger();
                }
            }
        }
        Rectangle {
            id: statusBarArea
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            Layout.maximumHeight: 28

            // Сучасний світлий мінімалістичний фон з тонкою лінією зверху
            color: "#f8f9fa"
            Rectangle {
                anchors.top: parent.top
                width: parent.width
                height: 1
                color: "#e0e0e0"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                // ЛІВА ЧАСТИНА: Список балансу валют (тепер вони обгорнуті в гарні мікро-плашки)
                Row {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 6

                    Repeater {
                        id: totalCurrencyView
                        model: [] // Передається масив типу [{amnt: 100, itemchar: '$'}, {amnt: -20, itemchar: '€'}]

                        // Кожна валюта — це охайний кольоровий бейдж
                        Rectangle {
                            required property var modelData

                            // Автоматично вираховуємо ширину залежно від довжини тексту всередині
                            width: currencyLabel.implicitWidth + 12
                            height: 18
                            radius: 4
                            anchors.verticalCenter: parent.verticalCenter

                            // М'який фон залежно від знаку (плюс/мінус/нуль)
                            color: modelData.amnt > 0 ? "#e3f2fd" : (modelData.amnt < 0 ? "#ffebee" : "#f5f5f5")
                            border.color: modelData.amnt > 0 ? "#bbdefb" : (modelData.amnt < 0 ? "#ffcdd2" : "#e0e0e0")
                            border.width: 1

                            Label {
                                id: currencyLabel
                                anchors.centerIn: parent
                                font.pixelSize: 10
                                font.bold: true
                                font.family: "monospace" // Числа однакової ширини виглядають акуратніше

                                // Контрастний глибокий колір тексту
                                color: modelData.amnt > 0 ? "#1565c0" : (modelData.amnt < 0 ? "#c62828" : "#616161")
                                text: `${modelData.amnt > 0 ? "+" : ""}${Number(modelData.amnt || 0).toLocaleString(Qt.locale(), 'f', 0)} ${modelData.itemchar}`
                            }
                        }
                    }
                }

                // ПРАВА ЧАСТИНА: Лічильник кількості унікальних позицій (товарів) у чеку
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: itemsCountRow.implicitWidth + 12
                    Layout.preferredHeight: 18
                    color: "#eceff1" // Нейтральний сіро-блакитний колір
                    radius: 4
                    border.color: "#b0bec5"
                    border.width: 1

                    RowLayout {
                        id: itemsCountRow
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: "📦 Позицій:"
                            font.pixelSize: 10
                            color: "#455a64"
                        }

                        Text {
                            text: String(bindView.count)
                            font.pixelSize: 11
                            font.bold: true
                            color: "#37474f"
                        }
                    }
                }
            }
        }



        Rectangle {
            id: totalArea
            readonly property real threshold: 600;
            Layout.preferredHeight: width < threshold ? 90 : 60 // Збільшимо висоту для кращого UX на сенсорних екранах
            // Layout.preferredHeight: width < 600 ? 128 : 64 // Збільшимо висоту для кращого UX на сенсорних екранах
            // Layout.maximumHeight: 64
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            // ✨ Сучасний м'який фон із контрастною верхньою межею
            color: "#f8f9fa"
            Rectangle {
                anchors.top: parent.top
                width: parent.width
                height: 1
                color: "#e0e0e0" // Тонка лінія-роздільник між списком товарів та підсумком
            }

            RowLayout {
                id: totalAreaLayout
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 16

                // КНОПКА ТРАНЗАКЦІЇ (Велика, акцентна, закруглена)
                UIBtn{
                    // id: btnDrawer
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 48
                    Layout.alignment: Qt.AlignVCenter
                    palette: "green"
                    action: tranAutoPrn
                    font.pixelSize: 20
                    text: "✔"
                    toolTip: qsTr("Провести/Записати чек")
                }
                GridLayout {
                    // id: totalAreaLayout
                    Layout.fillWidth: true

                    flow: totalArea.width < totalArea.threshold ? GridLayout.TopToBottom : GridLayout.LeftToRight

                    // Задаємо кількість колонок динамічно
                    columns: totalArea.width < totalArea.threshold ? 1 : 2
                    // spacing: 10

                    RowLayout {
                        id: elem1
                        Layout.fillWidth: true

                        // 2. ✨ КОНТРАСТНЕ ТАБЛО ДО СПЛАТИ (Стиль електронного чека)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 48
                            Layout.alignment: Qt.AlignVCenter
                            color: root.totalPmnt < 0 ? "#ffebee" : "#e3f2fd"  // Ніжно-червоний або ніжно-синій фон
                            radius: 8
                            border.color: root.totalPmnt < 0 ? "#ffcdd2" : "#bbdefb"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14

                                Label {
                                    text: "РАЗОМ:"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: root.totalPmnt < 0 ? "#c62828" : "#1565c0"
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                Label {
                                    id: lblTotalSum
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    verticalAlignment: Text.AlignVCenter
                                    color: root.totalPmnt < 0 ? "#b71c1c" : "#0d47a1"  // Глибокий фінансовий колір
                                    // text: (root.totalPmnt < 0 ? "- " : "")
                                    //       + Math.abs(root.totalPmnt / (bindModel?.rate ?? 1)).toLocaleString(Qt.locale(), 'f', 2)
                                    //       + (bindModel.rate === 1 ? " грн" : " 💱")
                                    // text: ((root.totalEq + root.totalDsc) > 0 ? "- " : "")
                                    //       +`${(Math.abs(root.totalEq + root.totalDsc)).toFixed(2)} грн`
                                    // text: ((root.totalEq + root.totalDsc) > 0 ? "- " : "")
                                    // +`${(Math.abs(root.totalEq + root.totalDsc)).toFixed(2)} грн`
                                    text: (root.totalPmnt < 0 ? "- " : "") + Math.abs(root.totalPmnt).toLocaleString(Qt.locale(), 'f', 2) + " грн"
                                    font.pixelSize: 24
                                    font.bold: true
                                }
                            }
                        }
                    }

                    // 3. ✨ БЛОК ЗНИЖОК, БОНУСІВ ТА КУРСІВ (Картковий стиль з іконками)
                    RowLayout {
                        id: dbrArea
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 12

                        // Стовпчик Знижок та Бонусів
                        GridLayout {
                            id: dscbnsColumn
                            Layout.fillWidth: true
                            flow: totalArea.width < totalArea.threshold ? GridLayout.LeftToRight : GridLayout.TopToBottom
                            columns: totalArea.width < totalArea.threshold ? 2 : 1
                            // spacing: 4

                            // Блок Знижки
                            Item {
                                Layout.preferredWidth: 120
                                Layout.preferredHeight: 22

                                Rectangle {
                                    id: dscBadge
                                    anchors.fill: parent
                                    radius: 4
                                    color: fldDscEdit.visible ? "#ffffff" : (fldMainInput.activeFocus ? "transparent" : "#f1f3f4")
                                    border.color: fldDscEdit.visible ? "#0288d1" : "transparent"
                                    border.width: 1

                                    Label {
                                        id: fldDsc
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        verticalAlignment: Text.AlignVCenter
                                        visible: !fldDscEdit.visible
                                        readonly property string moneyString: root.totalDsc === 0 ? ''
                                                                                                     : Math.abs(root.totalDsc / (bindModel?.rate || 1)).toFixed(2)
                                        text: !(bindModel?.crntDsc ?? 0) ? '🏷 Знижка'
                                                                         : `🏷${(100 * (bindModel?.crntDsc ?? 0))}% ${moneyString}`
                                        font.pixelSize: 11
                                        color: "#424242"

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: {
                                                fldDscEdit.text = (100 * Math.abs(bindModel?.crntDsc ?? 0));
                                                fldDscEdit.visible = true;
                                                fldDscEdit.forceActiveFocus();
                                            }
                                        }
                                    }

                                    TextField {
                                        id: fldDscEdit
                                        anchors.fill: parent
                                        anchors.leftMargin: 4
                                        visible: false
                                        selectByMouse: true
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#0288d1"
                                        background: null // Прибираємо стандартне біле поле
                                        validator: DoubleValidator { bottom: 0; top: 100; decimals: 1; notation: "StandardNotation"; locale: "en_US" }
                                        onActiveFocusChanged: if (activeFocus) selectAll();
                                        onEditingFinished: {
                                            const val = Number(text.trim()) / 100
                                            bindModel.setBindDsc(val);
                                            visible = false;
                                            newRowAction.trigger();
                                        }
                                        onAccepted: visible = false
                                    }
                                }
                            }

                            // Блок Бонусів
                            Item {
                                Layout.preferredWidth: 120
                                Layout.preferredHeight: 22

                                Rectangle {
                                    id: bnsBadge
                                    property bool  hasClient: !!root.crntClient && String(root.crntClient.id ?? "") !== ""
                                    anchors.fill: parent
                                    radius: 4
                                    // Якщо клієнта немає — плашка стає напівпрозорою (disabled стиль)
                                    color: fldBnsEdit.visible ? "#ffffff" : (hasClient ? "#fff8e1" : "#f1f3f4")
                                    border.color: fldBnsEdit.visible ? "#ffb300" : "transparent"
                                    border.width: 1
                                    opacity: hasClient ? 1.0 : 0.5

                                    Label {
                                        id: fldBns
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        verticalAlignment: Text.AlignVCenter
                                        visible: !fldBnsEdit.visible
                                        readonly property string moneyString: root.totalBns === 0 ? ''
                                                                                                     : Math.abs(root.totalBns / (bindModel?.rate || 1)).toFixed(2)
                                        text: !(bindModel?.crntBns ?? 0) ? '⭐ Бонуси'
                                                                         : `⭐${(100 * (bindModel?.crntBns ?? 0))}% ${moneyString}`
                                        font.pixelSize: 11
                                        color: "#5d4037"

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: !!root.crntClient && String(root.crntClient.id ?? "") !== ""
                                            onClicked: {
                                                fldBnsEdit.text = (100 * Math.abs(bindModel?.crntBns ?? 0));
                                                fldBnsEdit.visible = true;
                                                fldBnsEdit.forceActiveFocus();
                                            }
                                        }
                                    }

                                    TextField {
                                        id: fldBnsEdit
                                        anchors.fill: parent
                                        anchors.leftMargin: 4
                                        visible: false
                                        selectByMouse: true
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#ff8f00"
                                        background: null
                                        validator: DoubleValidator { bottom: 0; top: 100; decimals: 1; notation: "StandardNotation"; locale: "en_US" }
                                        onActiveFocusChanged: if (activeFocus) selectAll();
                                        onEditingFinished: {
                                            const val = Number(text.trim()) / 100
                                            bindModel.setBindBns(val);
                                            visible = false;
                                            newRowAction.trigger();
                                        }
                                        onAccepted: visible = false
                                    }
                                }
                            }
                        }
                        // Блок Курсу
                        ColumnLayout {
                            id: rateColumn
                            visible: false
                            spacing: 4
                            Item {
                                Layout.preferredWidth: 120
                                Layout.preferredHeight: 22
                                Rectangle {
                                    id: fldRate
                                    anchors.fill: parent
                                    radius: 4
                                    color: fldRateEdit.visible ? "#ffffff" : "#efebe9"
                                    border.color: fldRateEdit.visible ? "#7e57c2" : "transparent"
                                    border.width: 1
                                    Label {
                                        id: fldRateLabel
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        verticalAlignment: Text.AlignVCenter
                                        visible: !fldRateEdit.visible
                                        text: `💱 Курс: ${(bindModel?.rate || 1).toFixed(2)}`
                                        font.pixelSize: 11
                                        color: "#4e342e"
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                fldRateEdit.text = String(bindModel?.rate || 1);
                                                fldRateEdit.visible = true;
                                                fldRateEdit.forceActiveFocus();
                                            }
                                        }
                                    }
                                    TextField {
                                        id: fldRateEdit
                                        anchors.fill: parent
                                        anchors.leftMargin: 4
                                        visible: false
                                        selectByMouse: true
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#5e35b1"
                                        background: null
                                        validator: DoubleValidator { bottom: 0; decimals: 4; notation: "StandardNotation"; locale: "en_US" }
                                        onActiveFocusChanged: if (activeFocus) selectAll();
                                        onEditingFinished: {
                                            const val = text.trim()
                                            bindModel.setRate(val);
                                            visible = false;
                                            newRowAction.trigger();
                                        }
                                        onAccepted: visible = false
                                    }
                                }
                            }
                            // Еквівалент у валюті
                            Label {
                                Layout.preferredWidth: 120
                                Layout.preferredHeight: 22
                                verticalAlignment: Text.AlignVCenter
                                horizontalAlignment: Text.AlignRight
                                anchors.rightMargin: 4
                                color: "#78909c"
                                font.pixelSize: 11
                                font.bold: true
                                // text: bindModel.rate === 1
                                //       ? ''
                                //       : `₴ ${((root.totalEq + root.totalDsc)).toFixed(2)}`
                                text: (root.totalPmnt / (bindModel?.rate || 1)).toLocaleString(Qt.locale(), 'f', 2)
                                // text: (root.totalPmnt < 0 ? "- " : "")
                                //       + Math.abs(root.totalPmnt / (bindModel?.rate ?? 1)).toLocaleString(Qt.locale(), 'f', 2)
                                //       + (bindModel.rate === 1 ? " грн" : " 💱")
                            }
                        }
                    }
                }

                UIBtn{
                    // id: btnDrawer
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 48
                    Layout.alignment: Qt.AlignVCenter
                    font.pixelSize: 20
                    action: drawerAction
                    text: "⌂" // Або іконка скриньки
                    toolTip: qsTr("Швидкі залишки")
                }
            }
        }
    }

    UIPopupSelect{
        id: selectPopup
        // width: 360
        height: root.height * 0.85
        x: (root.width - width) / 2
        y: (root.height - height) / 2 // Центруємо також по вертикалі
        onSelected: (code, id) => {
            if (code==="client"){                  // client
                // root.crntAcnt = JS.getAcnt(dbDriver)    // set default account
                // const clnt = JS.getClient(dbDriver, id);
                // root.crntClient = clnt;
                setCrntClient(id);
                // console.log(`w82j$Bind.qml HERE 1111`)
                // newRowAction.trigger();
            } else if (code === "acntno") {        // acntno
                root.crntAcnt = JS.getAcnt(dbDriver, id)
                newRowAction.trigger();
            } else if (code==="article") {        // acntno
                newDcm(id);
            } else {
                vkEvent("warn", "[Bind] selectPopup bad code, nothing to do")
            }
            selectPopup.close()

        }
    }
    // Component.onCompleted: {
    //     startBindAction.trigger();
    // }
}
