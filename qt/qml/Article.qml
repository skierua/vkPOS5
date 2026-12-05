import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "js/article.js" as JS;
// import "js/common.js" as Lib;

Item {
    id: root
    width: 1200
    height: 700
    property string title: "Каталог товарів"
    property string codeid: "article"
    property int folderCount: 0
    property int atclCount: 0

    property var dbDriver: null
    onDbDriverChanged: {
        loadData();
    }
    property bool isProcessing: false

    // Об'єкт для редагування, ініціалізований за структурою dummyItem
    property var editingItem: null
        onEditingItemChanged: {
            if (!editingItem) {
                folderPathView.model = [];
                // root.currentFolderId = "";
                return;
            }
            const pathList = (editingItem.pathid + (editingItem.folder ? editingItem.id : '')).split("/").filter(Boolean);
            folderPathView.model = pathList;
            // console.log("#2676 Article.qml", folderPathView.model[folderPathView.model.length - 1], JSON.stringify(editingItem))

            txtChar.text = editingItem.itemchar;
            txtName.text = editingItem.itemname;
            txtNote.text = editingItem.itemnote;
            scanView.model = !editingItem.scancode ? [] : editingItem.scancode.split(',')
            edUnit.unitId = editingItem.unitid ?? "";
            txtTaxChar.text = editingItem.taxchar ?? "";
            txtTaxPrc.text = editingItem.taxprc ?? "";
            txtUktzed.text = editingItem.uktzed ?? "";
            edParent.pid = editingItem.pid
            // edParent.text = JS.getItem(editingItem.pid, true).itemchar
        }

    // Список дій контекстного меню
    property list<Action> vkContextActions: [
        addNewAction,
        addNewCopyAction,
        addNewFolderAction,
    ]

    signal vkEvent(string id, var param)

    function textForMenu() { return root.title; }

    function loadData(){
        if (!root.dbDriver) return;
        root.isProcessing = true;

        JS.load(dbDriver)
        .then(() => {
            const viewData = JS.filterData(testModel);
            root.folderCount = viewData.folderCount
            root.atclCount = viewData.atclCount
          })
        .catch( (msg) => {
                   vkEvent('error', msg)
               })
        .finally(() => root.isProcessing = false );

    }

    Action {
        id: addNewAction
        enabled: folderPathView.model.length    //!!editingItem
        text: "+ Новий артикул"
        onTriggered: {
            root.editingItem = JS.newArticle(folderPathView.model[folderPathView.model.length - 1]);
        }
    }

    Action {
        id: addNewCopyAction
        enabled: folderPathView.model.length/*!!editingItem*/ && !editingItem.folder
        text: "+ Копіювати в новий артикул"
        onTriggered: {
            const dummy = Object.assign({}, editingItem);
            root.editingItem = JS.newArticle(folderPathView.model[folderPathView.model.length - 1], dummy);
        }
    }

    Action {
        id: addNewFolderAction
        enabled: folderPathView.model.length    //!!editingItem
        text: "+ Новий каталог"
        onTriggered: {
            root.editingItem = JS.newFolder(folderPathView.model[folderPathView.model.length - 1]);
        }
    }

    Action {
        id: foldersPopupAction
        text: "📦 каталог"
        onTriggered: {
            // console.info("II:#552t Article.qml", JSON.stringify(list));
            selectPopup.jsdata = JS.foldersPopupList('proxy', true);
            selectPopup.open();
        }
    }

    Component {
        id: folderViewHighlight

        Rectangle {
            width: foldersView.width
            height: 32
            color: "#e3f2fd" // Ніжний пастельно-блакитний колір Material Active
            radius: 6

            y: (foldersView.currentItem !== null && typeof foldersView.currentItem !== "undefined") ? foldersView.currentItem.y : 0

            Behavior on y {
                SpringAnimation {
                    spring: 3
                    damping: 0.3
                }
            }
        }
    }

    Component {
        id: highlightComponent

        Rectangle {
            width: articlesView.width
            height: 44
            color: "#e3f2fd" // Ніжний пастельно-блакитний колір Material Active
            radius: 6

            y: (articlesView.currentItem !== null && typeof articlesView.currentItem !== "undefined") ? articlesView.currentItem.y : 0

            Behavior on y {
                SpringAnimation {
                    spring: 2
                    damping: 0.3
                }
            }
        }
    }

    Component {
        id: atclViewDlg
        FocusScope {
            id: rootAtclDlg
            required property int index
            required property string pid
            required property bool folder
            required property string itemchar
            required property string id
            required property string scancode
            required property string unitchar
            required property int deep
            // readonly property string folderStr: {
            //     if (!folder) return '       '
            //     const fObj = JS.getItem(id, true);
            //     if (fObj) return fObj.expanded ? '+ 📁 ' : '- 📁 '
            //     return '       ';
            // }

            width: rootAtclDlg.ListView.view ? rootAtclDlg.ListView.view.width : 400
            height: 40

            Timer {
                id: clickTimer
                interval: Qt.styleHints.mouseDoubleClickInterval
                onTriggered: {
                    if (!!rootAtclDlg.ListView.view) {
                        rootAtclDlg.ListView.view.currentIndex = index;
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    clickTimer.restart();
                }
                onDoubleClicked: {
                    clickTimer.stop();
                    if (!folder) return;
                    // rootAtclDlg.ListView.view.currentIndex = -1;
                    // console.info("II:#w6e5 Article.qml START onDoubleClicked", root.isProcessing)
                }
            }

            Item {
                id: container
                anchors{fill: parent; margins: 5; leftMargin: deep * (!folder ? 12 : 10)}
                ColumnLayout {
                    Layout.fillWidth: true
                    // anchors{leftMargin: deep * 50}
                    spacing: 2
                    // Label { text: rootAtclDlg.folderStr +  itemchar; /*font.bold: true;*/ elide: Text.ElideRight }
                    // Label { text: rootAtclDlg.folderStr +  `[${id}] Штрихкод: ${scancode || '—'} | Од: ${unitchar}`; font.pixelSize: 11; color: "#666" }
                    Label { text: (!folder ? '' : '📁 ') +  itemchar; /*font.bold: true;*/ elide: Text.ElideRight }
                    Label { text: (!folder ? '' : '    ') +  `[${id}] Штрихкод: ${scancode || '—'} | Од: ${unitchar}`; font.pixelSize: 11; color: "#666" }
                }
            }
        }
    }

    // ----------------------------------------------------
    // СТРУКТУРА ЕКРАНУ (Layout)
    // ----------------------------------------------------

    ListModel { id: testModel }

    ColumnLayout{
        anchors.fill: parent
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            anchors.margins: 10
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Row {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 6

                    UIBtn {
                        action: foldersPopupAction
                        // font.bold: true
                    }

                    Repeater {
                        id: folderPathView
                        model: []

                         Rectangle {
                            required property string modelData
                            required property int index
                             MouseArea{
                                 anchors.fill: parent
                                 onClicked: {
                                     // console.log("#5r4 Article.qml", index, modelData)
                                     articlesView.currentIndex = JS.findModelIndex(testModel, modelData);
                                 }
                             }

                            // Автоматично вираховуємо ширину залежно від довжини тексту всередині
                            width: folderPathLabel.implicitWidth + 12
                            height: 20
                            radius: 4
                            anchors.verticalCenter: parent.verticalCenter

                            // М'який фон залежно від знаку (плюс/мінус/нуль)
                            color: "#e3f2fd"
                            border.color: "#bbdefb"
                            border.width: 1

                            Label {
                                id: folderPathLabel
                                readonly property var folderObj: JS.getItem(modelData, true)
                                anchors.centerIn: parent
                                font.pixelSize: 12
                                font.bold: true
                                font.family: "monospace" // Числа однакової ширини виглядають акуратніше

                                // Контрастний глибокий колір тексту
                                color: "#1565c0"
                                text: folderObj?.itemchar ?? ""
                            }
                        }
                    }
                }

                Frame {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    background: Rectangle { border.color: "#ccc" }

                    ListView {
                        id: articlesView
                        anchors.fill: parent
                        model: testModel
                        clip: true

                        highlight: highlightComponent
                        highlightFollowsCurrentItem: true
                        // focus: true

                        delegate: atclViewDlg

                        ScrollIndicator.vertical: ScrollIndicator { }

                        onCurrentIndexChanged: {
                            if (currentIndex < 0) {
                                root.editingItem = null;
                                return;
                            }
                            const crnt = model.get(currentIndex);
                            // const itemObj = JS.getItem(crnt.id, crnt.folder);
                            // root.editingItem = itemObj;


                            // root.currentFolderId = crnt.folder ? crnt.id : crnt.pid;
                            // console.log(`#35f Article.qml index=[${articlesView.currentIndex}] [${crnt.id}] [${root.currentFolderId}]`)

                            const folderObj = JS.getItem(crnt.pid, true);
                            root.editingItem = Object.assign({}, crnt, {pathid: folderObj?.pathid ?? "", pathname: folderObj?.pathname ?? ""})
                            // console.log("#35f Article.qml", crnt.id, crnt.folder, JSON.stringify(editingItem))
                        }

                        onCountChanged: {
                            articlesView.currentIndex = -1;
                        }


                /*        function setCrntFolderId(id){
                            console.log("#7ey Article.qml", id)
                            // root.currentFolderId = id;
                            for (let i =0; i < model.count; ++i){
                                if (model.get(i).id === id) {
                                    currentIndex = i;
                                    break;
                                }
                            }

                            // folderPathView.model.push(String(id));
                        } */
                    }
                }
            }

            // ПРАВА ПАНЕЛЬ: Велика форма редагування за структурою dummyItem
            ScrollView {
                id: editItemGroup
                Layout.preferredWidth: 460  //380
                Layout.fillHeight: true
                clip: true
                visible: root.editingItem !== null
                contentWidth: availableWidth
                contentHeight: layoutColumn.implicitHeight + 20 // +20 для нижнього відступу

                // Фон можна задати напряму через background, щоб не плодити зайві Rectangle
                background: Rectangle {
                    color: "#f3f4f6"
                }

                ColumnLayout {
                    id: layoutColumn
                    width: editItemGroup.availableWidth - 16
                    anchors{ horizontalCenter: parent.horizontalCenter;}
                    spacing: 10

                    Label {
                        text: root.editingItem ? `📝 Редагування ID: ${root.editingItem.id}` : ""
                        font.bold: true; font.pixelSize: 15; color: "#2196F3"
                    }

                    Label {
                        text: root.editingItem ? `📍 Шлях: ${root.editingItem.pathname}` : ""
                        font.pixelSize: 11; color: "#777"; wrapMode: Text.Wrap; Layout.fillWidth: true
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: layoutMainColumn.implicitHeight + 32
                        color: "#ffffff"
                        radius: 12
                        border.color: "#e5e7eb"
                        border.width: 1
                        ColumnLayout {
                            id: layoutMainColumn
                            anchors{fill: parent; margins: 8}
                            spacing: 8
                            Label{ text: "Основні параметри"; font{bold:false; pixelSize:16 } }
                            UITextField{
                                id: txtChar;
                                Layout.fillWidth: true;
                                title: "Артикул / Коротка назва:"
                            }
                            UITextField{
                                id: txtName;
                                Layout.fillWidth: true;
                                title: "Повна назва артикулу:"
                            }
                            UITextField{
                                id: txtNote;
                                Layout.fillWidth: true;
                                title: "Опис / Примітка внутрішня:"
                            }
                            ColumnLayout{
                                Label{text:"Штрихкод :"; font.pixelSize: 11; font.bold: true; color: "#6b7280"}
                                RowLayout {
                                    Layout.fillWidth: true
                                    // Layout.preferredHeight: 44
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 6

                                    UIBtn{
                                        // id:
                                        Layout.preferredHeight: 24
                                        Layout.preferredWidth: 24
                                        palette: "green"
                                        text: "+";
                                        onClicked: scancodePopup.open();
                                    }

                                    ListView {
                                        id: scanView
                                        Layout.preferredHeight: 24
                                        Layout.fillWidth: true
                                        orientation: ListView.Horizontal
                                        spacing: 4
                                        model: []
                                        delegate: Rectangle {
                                            required property string modelData
                                            required property int index

                                            width: scanLabel.implicitWidth + 12
                                            height: scanLabel.implicitHeight + 12
                                            radius: 4
                                            // anchors.verticalCenter: parent.verticalCenter
                                            color: "#f5f5f5"
                                            border.color: "#e0e0e0"
                                            border.width: 1

                                            Label {
                                                id: scanLabel
                                                anchors.centerIn: parent
                                                font.pixelSize: 12
                                                font.bold: true
                                                font.family: "monospace" // Числа однакової ширини виглядають акуратніше

                                                color: "#616161"
                                                text: modelData //`${modelData.amnt > 0 ? "+" : ""}${Number(modelData.amnt || 0).toLocaleString(Qt.locale(), 'f', 0)} ${modelData.itemchar}`
                                            }
                                            MouseArea{
                                                anchors.fill: parent
                                                onClicked: {
                                                    // console.info("II:#09o Article.qml", index);
                                                    scancodePopup.idx = index;
                                                    scancodePopup.open();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout{
                                Layout.fillWidth: true
                                spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label{ text: "Одиниці виміру"; }
                                    UIBtn{
                                        id:edUnit
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 44
                                        property string unitId: ''  // editingItem?.unitid || ''
                                        readonly property var unitObj: JS.getUnit(unitId)
                                        toolTip: "Одиниця виміру"
                                        text: `[${unitObj.id}] / ${unitObj.uchar} / ${unitObj.uname}`
                                        onClicked: {
                                            selectPopup.jsdata = JS.unitPopupList();
                                            selectPopup.open();
                                        }
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label { text: "📁 Поточне розташування:"; } //font.bold: true; font.pixelSize: 11
                                    UIBtn{
                                        id:edParent
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 44
                                        property string pid: '' //editingItem?.pid || ''
                                        readonly property var folderObj: {
                                            const f = JS.getItem(pid, true);
                                            // console.log("#772 Article.qml ", edParent.pid, JSON.stringify(f))
                                            return JS.getItem(pid, true);
                                        }
                                        toolTip: "Каталог розміщення"
                                        text: folderObj?.itemchar ?? "N/A"
                                        onClicked: {
                                            selectPopup.jsdata = JS.foldersPopupList('path');
                                            selectPopup.open();
                                        }
                                    }
                                }
                            }

                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: layoutTAXColumn.implicitHeight + 32
                        color: "#ffffff"
                        radius: 12
                        border.color: "#e5e7eb"
                        border.width: 1
                        ColumnLayout {
                            id: layoutTAXColumn
                            anchors{fill: parent; margins: 8}
                            spacing: 8
                            Label{ text: "Податковий та державний облік"; font{bold:false; pixelSize:16 } }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                UITextField{
                                    id: txtTaxChar;
                                    Layout.fillWidth: true
                                    title: "Група ПДВ:"
                                }
                                UITextField{
                                    id: txtTaxPrc;
                                    Layout.fillWidth: true
                                    title: "Ставка ПДВ (%):"
                                }
                                UITextField{
                                    id: txtUktzed;
                                    Layout.fillWidth: true
                                    title: "Код УКТЗЕД:"
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 10; anchors.margins: 8;
                        UIBtn{
                            Layout.preferredHeight: 44
                            Layout.fillWidth: true;
                            // palette: enabled ? "pink" : ""
                            text: "Скасувати";
                            onClicked: articlesView.currentIndex = -1;  //root.editingItem = null
                        }
                        UIBtn {
                            Layout.fillWidth: true;
                            Layout.preferredHeight: 44
                            highlighted: true;
                            palette: enabled ? "blue" : ""
                            text: "💾 Зберегти";
                            onClicked: {
                                const uiBridge = {
                                    id: editingItem.id,
                                    itemmask: 4,
                                    folder: Number(editingItem.folder ?? 0),
                                    scancode: scanView.model.join(','),
                                };
                                if (!editingItem.id || txtChar.text !== String(editingItem.itemchar || '')) uiBridge.itemchar = txtChar.text.trim();
                                if (!editingItem.id || txtName.text !== String(editingItem.itemname || '')) uiBridge.itemname = txtName.text.trim();
                                if (!editingItem.id || txtNote.text !== String(editingItem.itemnote || '')) uiBridge.itemnote = txtNote.text.trim();
                                if (!editingItem.id || edUnit.unitId !== String(editingItem.unitid || '')) uiBridge.defunit = edUnit.unitId;
                                if (!editingItem.id || edParent.pid !== String(editingItem.pid || '')) uiBridge.parentid = edParent.pid;
                                if (!editingItem.id || txtUktzed.text !== String(editingItem.uktzed || '')) uiBridge.uktzed = txtUktzed.text.trim();
                                if (!editingItem.id || txtTaxChar.text !== String(editingItem.taxchar || '')) uiBridge.taxchar = txtTaxChar.text.trim();
                                if (!editingItem.id || txtTaxPrc.text !== String(editingItem.taxprc || '')) uiBridge.taxprc = txtTaxPrc.text.trim();

                                let targetId = editingItem.id;
                                if (!!editingItem.id) {
                                    root.isProcessing = true;
                                    JS.updItem(root.dbDriver, uiBridge)
                                        .then((itemId) => {
                                            vkEvent('info',`#${itemId} успішно оновлено`)
                                            root.editingItem = null;
                                            articlesView.currentIndex = -1;
                                            return JS.load(dbDriver)
                                        })
                                    .then(() => {
                                        const viewData = JS.filterData(testModel);
                                        root.folderCount = viewData.folderCount
                                        root.atclCount = viewData.atclCount
                                        articlesView.currentIndex = JS.findModelIndex(testModel, targetId);
                                      })
                                        .catch( (msg) => vkEvent('error',msg) )
                                        .finally(() => root.isProcessing = false );
                                } else {
                                    root.isProcessing = true;
                                    JS.insItem(root.dbDriver, uiBridge)
                                        .then((itemId) => {
                                                  targetId = itemId;
                                            vkEvent('info',`#${itemId} успішно додано`)
                                            root.editingItem = null;
                                            // articlesView.currentIndex = -1;
                                            return JS.load(dbDriver)
                                           })
                                    .then(() => {
                                        const viewData = JS.filterData(testModel);
                                        root.folderCount = viewData.folderCount
                                        root.atclCount = viewData.atclCount
                                        articlesView.currentIndex = JS.findModelIndex(testModel, targetId);
                                      })
                                    .catch( (msg) => vkEvent('error',msg) )
                                    .finally(() => root.isProcessing = false );
                                }

                            }
                        }

                    }
                    Item { height: 20 } // Відступ знизу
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
                    expanded: true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    placeholderText: "🔍 Фільтр чеків..."
                    onAccepted: {
                        const viewData = JS.filterData(testModel, text.trim());
                        root.folderCount = viewData.folderCount
                        root.atclCount = viewData.atclCount
                        // rootItem.countPage = (JS && JS.PAGE_CAPACITY > 0)
                        //     ? Math.max(1, Math.ceil(JS.PROXY_ROW.length / JS.PAGE_CAPACITY))
                        //     : 1;
                        // vcrntEdit.text = "1";
                    }
                }

                Item { Layout.fillWidth: true }

                RowLayout {
                    spacing: 12

                    Label {
                        text: qsTr("Всього:")
                        font.pixelSize: 12
                        font.bold: true
                        color: "#6b7280"
                        Layout.alignment: Qt.AlignVCenter
                    }

                    // Бейдж для каталогів
                    Rectangle {
                        height: 26
                        implicitWidth: foldersBadgeLayout.implicitWidth + 16
                        radius: 6
                        color: "#ffffff"
                        border.color: "#d1d5db"
                        border.width: 1

                        RowLayout {
                            id: foldersBadgeLayout
                            anchors.centerIn: parent
                            spacing: 6

                            Label {
                                text: "📁"
                                font.pixelSize: 12
                            }
                            Label {
                                text: qsTr("Каталогів:")
                                font.pixelSize: 12
                                color: "#4b5563"
                            }
                            Label {
                                text: Number(root.folderCount || 0).toLocaleString(Qt.locale(), 'f', 0)
                                font.pixelSize: 12
                                font.bold: true
                                color: "#111827"
                            }
                        }
                    }

                    // Бейдж для товарів
                    Rectangle {
                        height: 26
                        implicitWidth: itemsBadgeLayout.implicitWidth + 16
                        radius: 6
                        color: "#eff6ff"
                        border.color: "#bfdbfe"
                        border.width: 1

                        RowLayout {
                            id: itemsBadgeLayout
                            anchors.centerIn: parent
                            spacing: 6

                            Label {
                                text: "📦"
                                font.pixelSize: 12
                            }
                            Label {
                                text: qsTr("Товарів:")
                                font.pixelSize: 12
                                color: "#1e40af"
                            }
                            Label {
                                text: Number(root.atclCount || 0).toLocaleString(Qt.locale(), 'f', 0)
                                font.pixelSize: 12
                                font.bold: true
                                color: "#1d4ed8"
                            }
                        }
                    }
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
    // Системний логер для повідомлень про ПДВ чи успішні інсерти
/*    ColumnLayout {
        id: logView
        anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 10
        visible: statusLabel.text !== ""
        function error(msg) { statusLabel.text = "❌ " + msg; statusColor.color = "#FFEBEE"; timer.restart(); }
        function warn(msg) { statusLabel.text = "⚠️ " + msg; statusColor.color = "#FFF3E0"; timer.restart(); }
        function info(msg) { statusLabel.text = "🧾 " + msg; statusColor.color = "#E8F5E9"; timer.restart(); }
        Rectangle {
            id: statusColor; Layout.fillWidth: true; height: 30; radius: 4; border.color: "#ccc"
            Label { id: statusLabel; anchors.centerIn: parent; font.pixelSize: 11 }
        }
        Timer { id: timer; interval: 3500; onTriggered: statusLabel.text = "" }
    } */

    UIPopupSelect{
        id: selectPopup
        // width: 360
        height: editItemGroup.height * 0.85
        x: (root.width - width) / 2
        y: (root.height - height) / 2 // Центруємо також по вертикалі
        onSelected: (code, id) => {
            if (code==="unit"){
                edUnit.unitId = id;
            } else if (code === "path") {
                edParent.pid = id
            } else if (code === "proxy") {
                articlesView.currentIndex = JS.findModelIndex(testModel, id);
                // articlesView.setCrntFolderId(id);
            } else {
                vkEvent('warn', "[Article] selectPopup bad code, nothing to do")
            }
            selectPopup.close()

        }
    }

    Popup {
        id: scancodePopup
        property int idx: -1
        focus: true

        onOpened: {
            pupScanTxt.forceActiveFocus();
            if (typeof pupScanTxt.selectAll === "function") {
                pupScanTxt.selectAll();
            }
        }
        onIdxChanged: {
            if (scancodePopup.idx < 0) pupScanTxt.text = ''
            else pupScanTxt.text = scanView.model[idx]
        }

        // onClosed: if (typeof quitTimer !== "undefined")  quitTimer.start();
        Component.onCompleted: pupScanTxt.forceActiveFocus()
        // Центруємо вікно на екрані каси
        width: 380
        height: 240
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
            // Легка преміальна тінь
            Rectangle { anchors.fill: parent; anchors.margins: -2; color: "transparent"; border.color: "#0a000000"; border.width: 2; radius: 14; z: -1 }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14
            Label { text: "Штрихкод"; font.pixelSize: 24 }
            UITextField{
                id: pupScanTxt;
                Layout.fillWidth: true;
                title: "Штрихкод товару:"
                // focus: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Layout.preferredHeight: 40

                UIBtn{
                    id: pupCancelBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    text: "Скасувати";
                    onClicked: scancodePopup.close()
                }

                UIBtn{
                    id: pupDeleteBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    palette: 'pink'
                    enabled: !(scancodePopup.idx < 0)
                    text: "❌ Видалити";
                    onClicked: {
                        // console.info("II:#524d Article.qml count", scanView.count, scanView.model.length);
                        if (scancodePopup.idx >= 0 && scancodePopup.idx < scanView.count){
                            scanView.model.splice(scancodePopup.idx,1)
                            // console.info("II:#524d Article.qml count", scanView.count, scanView.model.length);
                        }
                        if (scancodePopup.idx < 0) pupScanTxt.text = '';
                        else scancodePopup.idx = -1;

                        scancodePopup.close();
                    }
                }

                UIBtn{
                    id: pupConfirmBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    palette: enabled ? "blue" : ""
                    text: scancodePopup.idx < 0 ? "💾 Додати" : "💾 Змінити";
                    onClicked: {
                        const scanVal = pupScanTxt.text.trim();
                        if (scancodePopup.idx < 0){
                            if (!!scanVal)  scanView.model.push(scanVal);
                        } else {
                            if (!!scanVal) scanView.model.splice(scancodePopup.idx,1,scanVal);
                            else scanView.model.splice(scancodePopup.idx,1);
                        }
                        if (scancodePopup.idx < 0) pupScanTxt.text = '';
                        else scancodePopup.idx = -1;

                        scancodePopup.close();
                    }
                }
            }
        }
    }

}
