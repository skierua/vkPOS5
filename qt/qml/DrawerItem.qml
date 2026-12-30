import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "js/drawer.js" as JS

Item {
    id: root
    width: 320
    height: 500
    property var dbDriver                 // Драйвер бази даних (C++)
    property int modeid: 3    // 2 kantor, 1 shop
    property bool isProcessing: false

    signal vkEvent(string id, var param)


    onVisibleChanged: {
        if (visible) {
            viewCashAction.trigger();
        } else {
            // if (typeof drawerModel.clear === "function")
            vw.model.clear();
            // dataFilter.expanded = false;
            // dataFilter.text = "";
        }
    }

    function loadData(mode){
        if (!root.dbDriver) return;
        root.isProcessing = true;

        JS.load(dbDriver, mode)
        .then(() => {
            const viewData = JS.filterData(vw.model);
            // root.folderCount = viewData.folderCount
            // root.atclCount = viewData.atclCount
          })
        .catch( (msg) => {
                   vkEvent('error', "[Drawer] " + msg)
               })
        .finally(() => root.isProcessing = false );

    }

    function loadProfit(){
        if (!root.dbDriver) return;
        root.isProcessing = true;

        JS.loadProfit(dbDriver)
        .then(() => {
            const viewData = JS.filterData(vw.model);
          })
        .catch( (msg) => {
                   vkEvent('error', "[Drawer] " + msg)
               })
        .finally(() => root.isProcessing = false );

    }

    // --- Блок логічних дій (Actions) з виправленим очищенням потрібного ID поля ---
    Action {
        id: viewCashAction
        text: "₴"    // "Каса"
        onTriggered: {
            dataFilter.text = "";
            vw.section.property = "bind";
            loadData("cash");
            // JS.load(dbDriver, vw.model, ["30"], 3);
        }
    }

    Action {
        id: viewDebtAction
        text: "Dbt"// "Дебітори"
        onTriggered: {
            dataFilter.text = "";
            vw.section.property = "";
            loadData("debt");
            // JS.load(dbDriver, vw.model, ["36", "38", "42"], 3, true);
        }
    }

    Action {
        id: viewTradeAction
        text: "📈"  //"TRADE"
        onTriggered: {
            dataFilter.text = "";
            vw.section.property = "bind";
            loadData("trade");
            // JS.load(dbDriver, vw.model, ["35"], 3, true);
        }
    }

    Action {
        id: viewStockAction
        enabled: (root.modeid&1) === 1
        text: "Stock"
        onTriggered: {
            dataFilter.text = "";
            vw.section.property = "bind";
            loadData("stock");
            // JS.load(dbDriver, vw.model, ["3000"], 4, false);
        }
    }
    Action {
        id: viewTradeAtclAction
        enabled: (root.modeid&1) === 1
        text: "📦TRADE"
        onTriggered: {
            dataFilter.text = "";
            vw.section.property = "bind";
            loadData("trade_atcl");
            // JS.load(dbDriver, vw.model, ["35"], 3, true);
        }
    }

    Action {
        id: viewDeffectiveAction
        enabled: false
        text: "Брак"
        onTriggered: {
            dataFilter.text = "";
            vw.section.property = "";
            JS.load(dbDriver, ["3020"], 4, false);
        }
    }

    Action {
        id: viewProfitAction
        text: "Prf"
        onTriggered: {
            dataFilter.text = "";
            vw.section.property = "bind";
            loadProfit();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            UIBtn{
                Layout.preferredHeight: 48
                Layout.minimumWidth: 36
                action: viewCashAction
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Каса"); }
            }
            UIBtn{
                Layout.preferredHeight: 48
                Layout.minimumWidth: 36
                action: viewStockAction
                visible: viewStockAction.enabled
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Товари в магазині"); }
            }
            UIBtn{
                Layout.preferredHeight: 48
                Layout.minimumWidth: 36
                action: viewTradeAction
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("TRADE"); }
            }
            UIBtn{
                Layout.preferredHeight: 48
                Layout.minimumWidth: 36
                action: viewTradeAtclAction
                visible: viewTradeAtclAction.enabled
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Товари куплені"); }
            }
            UIBtn{
                Layout.preferredHeight: 48
                Layout.minimumWidth: 36
                action: viewDebtAction
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Борги, депозити"); }
            }
            UIBtn{
                Layout.preferredHeight: 48
                Layout.minimumWidth: 36
                action: viewProfitAction
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Доходи(торгові)"); }
            }

 /*           Button {
                id: btnViewCash
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                action: viewCashAction

                background: Rectangle {
                    color: btnViewCash.pressed ? "#cfd8dc" : (btnViewCash.hovered ? "#e2e8f0" : "#eceff1")
                    radius: 8
                    border.color: "#b0bec5"
                    border.width: 1
                }
                contentItem: Text {
                    text: "₴"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#455a64"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                hoverEnabled: true
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Каса"); }
            }
            Button {
                id: btnViewTrade
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                action: viewTradeAction

                background: Rectangle {
                    color: btnViewTrade.pressed ? "#cfd8dc" : (btnViewTrade.hovered ? "#e2e8f0" : "#eceff1")
                    radius: 8
                    border.color: "#b0bec5"
                    border.width: 1
                }
                contentItem: Text {
                    text: "📈"
                    // text: "$€£"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#455a64"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                hoverEnabled: true
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("TRADE"); }
            }
            Button {
                id: btnViewDebt
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                action: viewDebtAction

                background: Rectangle {
                    color: btnViewDebt.pressed ? "#cfd8dc" : (btnViewDebt.hovered ? "#e2e8f0" : "#eceff1")
                    radius: 8
                    border.color: "#b0bec5"
                    border.width: 1
                }
                contentItem: Text {
                    text: "Dbt"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#455a64"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                hoverEnabled: true
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Борги, депозити"); }
            }
            Button {
                id: btnViewArticle
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                action: viewStockAction

                background: Rectangle {
                    color: btnViewArticle.pressed ? "#cfd8dc" : (btnViewArticle.hovered ? "#e2e8f0" : "#eceff1")
                    radius: 8
                    border.color: "#b0bec5"
                    border.width: 1
                }
                contentItem: Text {
                    text: "📦Товар"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#455a64"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                hoverEnabled: true
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Товари"); }
            }
            Button {
                id: btnViewTradeArticle
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                action: viewTradeAtclAction

                background: Rectangle {
                    color: btnViewArticle.pressed ? "#cfd8dc" : (btnViewArticle.hovered ? "#e2e8f0" : "#eceff1")
                    radius: 8
                    border.color: "#b0bec5"
                    border.width: 1
                }
                contentItem: Text {
                    text: "📦 TRADE"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#455a64"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                hoverEnabled: true
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Товари"); }
            }
            Button {
                id: btnViewProfit
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                action: viewProfitAction

                background: Rectangle {
                    color: btnViewProfit.pressed ? "#cfd8dc" : (btnViewProfit.hovered ? "#e2e8f0" : "#eceff1")
                    radius: 8
                    border.color: "#b0bec5"
                    border.width: 1
                }
                contentItem: Text {
                    text: "Prf"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#455a64"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                hoverEnabled: true
                ToolTip{ visible: parent.hovered; delay: 800; timeout: 4000; text: qsTr("Доходи(торгові)"); }
            }
*/
        }


        ListView {
            id: vw
            Layout.fillHeight: true
            Layout.fillWidth: true
            spacing: 4
            clip: true
            model: ListModel{}
            // model: drawerModel

            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                id: rowContainer
                width: vw.width - 4
                height: 48 // Збільшена висота для кращої читабельності
                radius: 6
                color: "#ffffff"
                border.color: "#eef0f2"
                border.width: 1
                MouseArea {
                    anchors.fill: parent
                    onDoubleClicked: {
                        const row = vw.model.get(index);
                        const v = {key: row.key,
                            acntno: row.acntno,
                            total: Number(row.total),
                            clid: row.clid};
                        vkEvent("rowDoubleClicked", v)
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    // Ліва колонка: Назва рахунку/товару та коди
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Layout.alignment: Qt.AlignVCenter

                        Text {
                            // Форматування тексту імені з виправленим синтаксисом .arg()
                            text: name
                            // text: `${model.name || ""}` + model.clchar !== "" ? String(" %1[%2]").arg(model.clchar).arg(model.clid) : model.bind || ""
                            font.pixelSize: 12
                            font.bold: true
                            color: "#2c3e50"
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        Text {
                            text: subname
                            font.pixelSize: 10
                            color: '#7f8c8d'
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                    }

                    // Права колонка: Баланс фінансів (Усього / Надходження / Видатки)
                    ColumnLayout {
                        Layout.preferredWidth: 90
                        spacing: 2
                        Layout.alignment: Qt.AlignVCenter

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: Math.abs(Number(model.total || 0)).toLocaleString(Qt.locale(), 'f', 0)
                            // text: Math.abs(Number(model.total || 0)).toLocaleString(Qt.locale(), 'f', Number(model.prec))
                            font.pixelSize: 13
                            font.bold: true
                            // Якщо баланс від'ємний (борг) — підсвічуємо червоним
                            color: Number(model.total || 0) < 0 ? '#d32f2f' : '#2e7d32'
                        }

                        // Рядок оборотів (Дебет / Кредит або Прихід / Розхід)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            visible: Number(model.income || 0) !== 0 || Number(model.outcome || 0) !== 0

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: Number(model.income || 0) === 0 ? "" : Number(model.income).toLocaleString(Qt.locale(), 'f', 0)
                                font.pixelSize: 9
                                // color: '#27ae60' // Зелений прихід
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: Number(model.outcome || 0) === 0 ? "" : Number(model.outcome).toLocaleString(Qt.locale(), 'f', 0)
                                font.pixelSize: 9
                                // color: '#7f8c8d' // Сірий розхід
                            }
                        }
                    }
                }
            }

            section.property: "bind"
            section.criteria: ViewSection.FullString
            section.delegate: Rectangle {
                width: vw.width
                height: section !== "" ? 26 : 0
                color: "transparent"
                visible: section !== ""
                readonly property var infoObj: JS.sectInfo(section)

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 4
                    height: 24
                    radius: 4
                    color: "#cfd8dc" // Ніжний сіро-блакитний роздільник

                    RowLayout{
                        anchors{fill: parent; leftMargin: 8; rightMargin: 8;verticalCenter: parent.verticalCenter}
                        // anchors.left: parent.left
                        // anchors.leftMargin: 8
                        // anchors.verticalCenter: parent.verticalCenter
                        Label {
                            Layout.fillWidth: true
                            text: !!infoObj ? infoObj.name : ""
                            // text: section.toUpperCase()
                            font.pixelSize: 14
                            font.bold: true
                            color: "#455a64"
                        }
                        Label {
                            text: !!infoObj && infoObj.total ? infoObj?.total.toLocaleString(Qt.locale(), 'f', 0) : ""
                            font.pixelSize: 14
                            font.bold: true
                            color: "#455a64"
                        }

                    }

                }
            }
        }


        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            Layout.maximumHeight: 38
            color: "#eaedf0"
            radius: 8
            // border.color: dataFilter.activeFocus ? "#0288d1" : "#e0e0e0"
            // border.width: dataFilter.activeFocus ? 2 : 1
            UIFindEdit{
                id: dataFilter
                expanded: true
                // placeholderText: "🔍 Фільтрувати..."
                // onTextChanged: JS.filterData(vw.model, text.trim())
                onAccepted: JS.filterData(vw.model, text.trim())
                onEditingFinished: JS.filterData(vw.model, text.trim())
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


