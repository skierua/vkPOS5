#include "print.h"
#include <QDir>
#include <QPainter>
#include <QPrinter>
#include <QProcess>
#include <QStandardPaths>

#include <QPdfWriter>
#include <QPageSize>
#include <QFont>
// #include <QVariantList>
// #include <QVariantMap>
// #include <QFile>
#include <QDate>
#include <QDir>
#include <QFileInfo>
#include <QFont>
#include <QLocale>
#include <QtNumeric>
#include <QPainter>
#include <QPageLayout>
#include <QPageSize>
#include <QPainterPath>
#include <QPdfWriter>
#include <QPen>
#include <QPixmap>
#include <QRectF>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QtMath>
#include <QtGlobal>


Print::Print(QObject *parent)
    : QObject{parent}
{}

void Print::setMode(int v) {
    // qDebug() << "II: print.cpp/setMode mode changed to=" << v;
    m_mode = v;
}

QString Print::getAbsoluteReportPath(const QString &subPath) const {
    const QString baseDir = QCoreApplication::applicationDirPath();

    // Створюємо папку report, якщо її ще немає на диску поруч із бінарником
    QDir().mkpath(baseDir + QStringLiteral("/report"));

    return QDir::cleanPath(baseDir + QStringLiteral("/") + subPath);
}

int Print::paintCheck(const QVariantMap &bind, int mode, int isCopy){
    QLocale locale = QLocale::system();
    QPrinter printer;
    QString reportPath = getAbsoluteReportPath(m_checkSubPath);
    // qDebug() << "II: print.cpp/paintCheck printerName=" << m_checkPrinter;
    if (mode) {
        // Друк на фізичний термопринтер каси
        printer.setPrinterName(m_checkPrinter);
    } else {
        printer.setOutputFileName(reportPath);
    }

    QPainter painter;

    if (!painter.begin(&printer)) {
        if (mode) {
            QString pn = printer.printerName();
            m_lastError = QString("Помилка QPainter для друку чеку. Принтер: %1")
                              .arg(pn.isEmpty() ? "N/A" : pn);
        } else {
            QString fn = printer.outputFileName();
            m_lastError = QString("Помилка QPainter для запису чеку. Каталог: %1")
                              .arg(fn.isEmpty() ? "N/A" : fn);
        }
        // const QString strErr = "Не вдалося відкрити QPainter. Перевірте права доступу або підключення принтера.";
        qWarning() << m_lastError;

        return 1;
    }

    int yoffset = 0;
    QString fontFamily = QStringLiteral("Arial");
    int fontStretch = QFont::SemiCondensed;
    // int fontStretch = 70;
    int fontSize = 10;

    QFont f = painter.font();
    f.setFamily(fontFamily);
    f.setPointSize(12);
    painter.setFont(f);

    // Завантаження логотипу із папки додатку
    QPixmap pxm(QStringLiteral("./logo.png"));
    if (!pxm.isNull()) {
        painter.drawPixmap(QPointF(0, yoffset), pxm);
        yoffset += 35;
    }

    QString checkTitle = QStringLiteral("Чек")
                         + (m_mode == 2 ? QString() : QStringLiteral(" - попередня"))
                         + (isCopy ? QStringLiteral(" (копія)") : QString());

    painter.drawText(QRect(0, yoffset, 170, 20), Qt::AlignHCenter | Qt::AlignVCenter, checkTitle);

    f.setPointSize(fontSize);
    f.setStretch(fontStretch);
    painter.setFont(f);

    painter.drawText(QRect(0, yoffset += 20, 170, 14), tr("Name") + QStringLiteral(": ") + m_termCode);
    painter.drawText(QRect(0, yoffset += 14, 170, 14), tr("Address") + QStringLiteral(": ") + m_termAddress);

    // Шапка таблиці чека
    painter.drawText(QRect(0, yoffset += 16, 140, 14), tr("Артикул"));

    if (m_mode == 2){
        painter.drawText(QRect(0, yoffset += 14, 50, 14), Qt::AlignHCenter, tr("К-сть"));
        painter.drawText(QRect(50, yoffset, 50, 14), Qt::AlignHCenter, tr("Ціна"));
        painter.drawText(QRect(100, yoffset, 70, 14), Qt::AlignHCenter, tr("Сума"));
        // painter.drawText(QRect(135, yoffset, 35, 14), Qt::AlignHCenter, tr("Знж"));
    } else {
        painter.drawText(QRect(0, yoffset += 14, 35, 14), Qt::AlignHCenter, tr("К-сть"));
        painter.drawText(QRect(35, yoffset, 45, 14), Qt::AlignHCenter, tr("Ціна"));
        painter.drawText(QRect(80, yoffset, 55, 14), Qt::AlignHCenter, tr("Сума"));
        painter.drawText(QRect(135, yoffset, 35, 14), Qt::AlignHCenter, tr("Знж"));
    }

    yoffset += 16;
    const QVariantList dcmsArray = bind.value(QStringLiteral("dcms")).toList();
    // int i = 0;
    for (const QVariant &v_dcm_val : dcmsArray) {
        QVariantMap v_dcm = v_dcm_val.toMap();
        // QVariantMap v_item = v_dcm.value(QStringLiteral("jitem")).toMap();
        if (v_dcm.isEmpty()) continue;

        double am = abs(v_dcm.value(QStringLiteral("amount")).toDouble());
        double eq = abs(v_dcm.value(QStringLiteral("eq")).toDouble());
        double ds = abs(v_dcm.value(QStringLiteral("dsc")).toDouble());
        int qty = v_dcm.value(QStringLiteral("qty"), 1).toInt();
        int mask = v_dcm.value(QStringLiteral("mask"), 0).toInt();
        int prec = v_dcm.value(QStringLiteral("prec"), 2).toInt(); // 2 — дефолтна точність, якщо prec відсутній
        QString noteStr = v_dcm.value(QStringLiteral("note")).toString().trimmed();
        QString crnStr = v_dcm.value(QStringLiteral("iid"), "").toString().trimmed();
        QString inoteStr = noteStr.indexOf(QStringLiteral("#")) < 0 ? QString() : noteStr.right(noteStr.indexOf(QStringLiteral("#")));
        QString dcmType = v_dcm.value(QStringLiteral("dcmtype")).toString();

        if (dcmType.startsWith("trade:")) {
            QString cleanNote = noteStr.left(noteStr.indexOf(QStringLiteral("#")));
            QString iidStr = (mask == 2) ? (QStringLiteral(" #") + crnStr) : QString();

            // ЗАХИСТ ВІД ДІЛЕННЯ НА НУЛЬ: Якщо am == 0, ставимо ціну 0.00
            QString priceStr = QStringLiteral("0.00");
            if (am != 0.0) {
                priceStr = QString::number(qty * (eq) / am, 'f', 2);
                // priceStr = QString::number(qty * (eq + ds) / am, 'f', 2);
            }

            QString qtySuffix = (qty == 1) ? QString() : QStringLiteral("/%1").arg(qty);

            painter.drawText(QRect(0, yoffset, 160, 14), (am > 0 ? QStringLiteral("+ ") : QStringLiteral("- ")) + cleanNote + iidStr);
            yoffset += 14;

            if (m_mode == 2){
                painter.drawText(QRect(0, yoffset, 50, 14), Qt::AlignRight, locale.toString(qAbs(am), 'f', prec));

                painter.drawText(QRect(50, yoffset, 50, 14), Qt::AlignRight, priceStr + qtySuffix);

                painter.drawText(QRect(100, yoffset, 70, 14), Qt::AlignRight, locale.toString(qAbs(eq), 'f', 2));
                // painter.drawText(QRect(135, yoffset, 35, 14), Qt::AlignRight, locale.toString(qAbs(ds), 'f', 2));

            } else {
                painter.drawText(QRect(0, yoffset, 35, 14), Qt::AlignRight, locale.toString(qAbs(am), 'f', prec));

                painter.drawText(QRect(35, yoffset, 45, 14), Qt::AlignRight, priceStr + qtySuffix);

                painter.drawText(QRect(80, yoffset, 55, 14), Qt::AlignRight, locale.toString(qAbs(eq), 'f', 2));
                painter.drawText(QRect(135, yoffset, 35, 14), Qt::AlignRight, locale.toString(qAbs(ds), 'f', 2));

            }

            if (noteStr.contains(QStringLiteral("#"))) {
                painter.drawText(QRect(0, yoffset += 14, 150, 14), inoteStr.mid(inoteStr.indexOf(QStringLiteral("#")) + 1));
            }
        } else {
            // Касові ордери (Внесення / Вилучення)
            QString icharStr = v_dcm.value(QStringLiteral("ichar"), "N/A").toString();
            QString iidStr = (mask == 2) ? (QStringLiteral(" #") + crnStr) : QString();

            painter.drawText(QRect(0, yoffset, 160, 14), (am > 0 ? QStringLiteral("+Отр ") : QStringLiteral("-Вид ")) + icharStr + inoteStr + iidStr);
            yoffset += 14;

            painter.drawText(QRect(0, yoffset, 55, 14), Qt::AlignRight, locale.toString(qAbs(am), 'f', prec));
            painter.drawText(QRect(60, yoffset, 110, 14), noteStr);
        }

        yoffset += 16;
    }

    // Підсумковий блок чека
    painter.drawText(QRect(0, yoffset, 170, 12), QStringLiteral("--------------------------------------------------------------------------"));
    painter.drawText(QRect(0, yoffset += 14, 60, 14), tr("Всього:"));

    double totalEq = bind.value(QStringLiteral("eq")).toString().toDouble();
    double totalDsc = bind.value(QStringLiteral("dsc")).toString().toDouble();
    double totalAmount = bind.value(QStringLiteral("amount")).toString().toDouble();

    painter.drawText(QRect(55, yoffset, 80, 14), Qt::AlignRight, locale.toString(qAbs(totalEq), 'f', 2));
    painter.drawText(QRect(135, yoffset, 35, 14), Qt::AlignRight, locale.toString(qAbs(totalEq), 'f', 2));

    painter.drawText(QRect(0, yoffset += 8, 170, 12), QStringLiteral("--------------------------------------------------------------------------"));

    f.setPointSize(11);
    f.setStretch(100);
    painter.setFont(f);

    painter.drawText(QRect(0, yoffset += 10, 50, 30), Qt::AlignLeft | Qt::AlignVCenter, ((totalEq + totalDsc) < 0 ? QStringLiteral("+") : QStringLiteral("-")) + tr("Сума"));

    f.setBold(true);
    f.setPointSize((qAbs(totalEq + totalDsc) < 1000000.0) ? 14 : 13);
    painter.setFont(f);

    painter.drawText(QRect(50, yoffset, 120, 30), Qt::AlignRight | Qt::AlignVCenter, locale.toString(qAbs(totalEq + totalDsc), 'f', 2));

    f.setBold(false);
    f.setStretch(fontStretch);
    f.setPointSize(fontSize);
    painter.setFont(f);

    painter.drawText(QRect(0, yoffset += 25, 75, 14), (totalAmount >= 0 ? QStringLiteral("+") : QStringLiteral("-")) + tr(" Готівка:"));
    painter.drawText(QRect(80, yoffset, 90, 14), Qt::AlignRight, locale.toString(qAbs(totalAmount), 'f', 2));

    painter.drawText(QRect(0, yoffset += 25, 100, 14), tr("Id:") + bind.value(QStringLiteral("id")).toString().rightJustified(6, '0'));
    painter.drawText(QRect(0, yoffset += 14, 150, 14), tr("TermId: ") + m_termCode); // + QStringLiteral(" ( ") + m_termUser + QStringLiteral(" )"));
    painter.drawText(QRect(0, yoffset += 14, 150, 14), tr("Time: ") + bind.value(QStringLiteral("dcmtime")).toString().left(16));

    f.setPointSize(12);
    painter.setFont(f);
    painter.drawText(QRect(0, yoffset += 18, 150, 20), Qt::AlignHCenter, tr("Дякуємо за співпрацю !"));

    painter.end();
    m_lastError = "";
    return 0;
}

int Print::saveOrder(const QVariantMap &bind)
{
    QLocale locale = QLocale::system();
    QPrinter printer;

    // Отримуємо абсолютний шлях до файлу звіту
    QString reportPath = getAbsoluteReportPath(m_orderSubPath);
    printer.setOutputFileName(reportPath);

    QPainter painter;
    if (!painter.begin(&printer)) {
        // Лог помилки тепер використовує безпечний метод збірки шляху
        m_lastError = QString("Не вдалося відкрити QPainter для запису накладної. Перевірте права доступу папки: %1")
                          .arg(getAbsoluteReportPath(m_orderSubPath));
        // qDebug() << QStringLiteral("Print::saveOrder err: ") << getAbsoluteReportPath(m_orderSubPath);
        qWarning() << m_lastError;;
        return 1;
    }

    QPen pen;
    pen.setWidthF(1.5);
    painter.setPen(pen);

    double price = 0;
    int lmrg = 50;     // лівий відступ
    int xofs = lmrg;
    int yoffset = 20;
    int ylt = 0;       // y лівого верхнього кута таблиці
    int tblw = 680;    // загальна ширина таблиці
    int tbrlh = 20;    // висота рядка

    int wid = 24;
    int war = 50;
    int wam = 40;
    int wun = 30;
    int wpr = 60;
    int weq = 80;
    int wsps = 4;       // інтервал між колонками
    int wnm = tblw - wid - war - wun - wam - wpr - weq - 6 * wsps;

    QString fontFamily = QStringLiteral("Arial");
    int fontSize = 10;

    QFont f = painter.font();
    f.setFamily(fontFamily);
    f.setPointSize(12);
    f.setBold(true);
    painter.setFont(f);

    painter.drawText(QRect(xofs, yoffset, tblw, 20), Qt::AlignHCenter | Qt::AlignVCenter,
                     QStringLiteral("Видаткова накладна №___________ від __________________"));

    yoffset += 30;
    f.setPointSize(fontSize);
    f.setBold(false);
    painter.setFont(f);

    // Блок контрагентів
    painter.drawText(QRect(xofs, yoffset, 2 * war, 14), QStringLiteral("Постачальник:")); yoffset += 14;
    painter.drawLine(xofs + 2 * war, yoffset, xofs + tblw, yoffset); yoffset += 25;
    painter.drawLine(xofs + 2 * war, yoffset, xofs + tblw, yoffset); yoffset += 18;

    painter.drawText(QRect(xofs, yoffset, 2 * war, 14), QStringLiteral("Покупець: ")); yoffset += 14;
    painter.drawLine(xofs + 2 * war, yoffset, xofs + tblw, yoffset); yoffset += 25;
    painter.drawLine(xofs + 2 * war, yoffset, xofs + tblw, yoffset); yoffset += 25;

    ylt = yoffset;

    // Шапка таблиці накладної
    painter.drawText(QRect(xofs, yoffset, wid, 24), Qt::AlignHCenter | Qt::AlignVCenter, QStringLiteral("No")); xofs += wid + wsps;
    painter.drawText(QRect(xofs, yoffset, war, 24), Qt::AlignHCenter | Qt::AlignVCenter, QStringLiteral("Арт")); xofs += war + wsps;
    painter.drawText(QRect(xofs, yoffset, wnm, 24), Qt::AlignVCenter, QStringLiteral("Назва")); xofs += wnm + wsps;
    painter.drawText(QRect(xofs, yoffset, wam, 24), Qt::AlignHCenter | Qt::AlignVCenter, QStringLiteral("К-сть")); xofs += wam + wsps;
    painter.drawText(QRect(xofs, yoffset, wun, 24), Qt::AlignHCenter | Qt::AlignVCenter, QStringLiteral("Од")); xofs += wun + wsps;
    painter.drawText(QRect(xofs, yoffset, wpr, 24), Qt::AlignHCenter | Qt::AlignVCenter, QStringLiteral("Ціна")); xofs += wpr + wsps;
    painter.drawText(QRect(xofs, yoffset, weq, 24), Qt::AlignHCenter | Qt::AlignVCenter, QStringLiteral("Сума"));

    yoffset += 24;
    xofs = lmrg;

    pen.setWidthF(2);
    painter.setPen(pen);
    painter.drawLine(xofs, yoffset, xofs + tblw, yoffset);

    pen.setWidthF(1);
    painter.setPen(pen);
    yoffset += 4;

    const QVariantList dcmsArray = bind.value(QStringLiteral("dcms")).toList();
    int i = 0;
    for (const QVariant &v_dcm_val : dcmsArray) {
        QVariantMap v_dcm = v_dcm_val.toMap();
        QVariantMap v_item = v_dcm.value(QStringLiteral("jitem")).toMap();
        if (v_dcm.isEmpty()) continue;

        double am = abs(v_dcm.value(QStringLiteral("amount")).toDouble());
        double eq = abs(v_dcm.value(QStringLiteral("eq")).toDouble());
        int qty = v_dcm.value(QStringLiteral("qty"), 1).toInt();
        int prec = v_dcm.value(QStringLiteral("prec"), 2).toInt(); // 2 — дефолтна точність, якщо prec відсутній
        QString iidStr = v_dcm.value(QStringLiteral("iid"), "").toString().trimmed();
        QString icharStr = v_dcm.value(QStringLiteral("ichar"), "n/a").toString().trimmed();
        QString ucharStr = v_dcm.value(QStringLiteral("uchar"), "").toString().trimmed();

        QString priceStr = QStringLiteral("0.00");
        if (am != 0.0) {
            price = qty * (eq) / am;
            priceStr = locale.toString(price, 'f', price < 10 ? 3 : (price < 100 ? 2 : 1));
            if (qty != 1) { priceStr += QStringLiteral("/%1").arg(qty); }
        }

        painter.drawText(QRect(xofs, yoffset, wid, tbrlh), Qt::AlignRight | Qt::AlignVCenter,
                         QString::number(i + 1)); xofs += wid + wsps;
        painter.drawText(QRect(xofs, yoffset, war, tbrlh), Qt::AlignHCenter | Qt::AlignVCenter,
                         iidStr); xofs += war + wsps;
        painter.drawText(QRect(xofs, yoffset, wnm, tbrlh), Qt::AlignVCenter,
                         icharStr); xofs += wnm + wsps;
        painter.drawText(QRect(xofs, yoffset, wam, tbrlh), Qt::AlignRight | Qt::AlignVCenter,
                         locale.toString(am, 'f', prec)); xofs += wam + wsps;
        painter.drawText(QRect(xofs, yoffset, wun, tbrlh), Qt::AlignHCenter | Qt::AlignVCenter,
                         ucharStr); xofs += wun + wsps;
        painter.drawText(QRect(xofs, yoffset, wpr, tbrlh), Qt::AlignRight | Qt::AlignVCenter,
                         priceStr); xofs += wpr + wsps;
        painter.drawText(QRect(xofs, yoffset, weq, tbrlh), Qt::AlignRight | Qt::AlignVCenter,
                         locale.toString(eq, 'f', 2));

        xofs = lmrg;
        yoffset += tbrlh + 2;
        painter.drawLine(xofs, yoffset, xofs + tblw + wsps, yoffset);

        i++;
    }

    // Малювання вертикальних ліній сітки накладної
    pen.setWidthF(2);
    painter.setPen(pen);
    painter.drawRect(xofs, ylt, tblw + wsps, yoffset - ylt); xofs += wid + wsps / 2;
    painter.drawLine(xofs, ylt, xofs, yoffset); xofs += war + wsps;
    painter.drawLine(xofs, ylt, xofs, yoffset); xofs += wnm + wsps;
    painter.drawLine(xofs, ylt, xofs, yoffset); xofs += wam + wsps;
    painter.drawLine(xofs, ylt, xofs, yoffset); xofs += wun + wsps;
    painter.drawLine(xofs, ylt, xofs, yoffset); xofs += wpr + wsps;
    painter.drawLine(xofs, ylt, xofs, yoffset);

    // Нижній блок підсумків
    xofs = lmrg + tblw - 250;
    pen.setWidthF(1.5);
    painter.setPen(pen);
    f.setPointSize(12);
    f.setStretch(100);
    painter.setFont(f);

    painter.drawText(QRect(xofs, yoffset, 70, 30), Qt::AlignLeft | Qt::AlignVCenter, tr("Разом:")); xofs += 102;

    f.setBold(true);
    f.setPointSize(14);
    painter.setFont(f);

    double bindEq = bind.value(QStringLiteral("eq")).toDouble();
    painter.drawText(QRect(xofs, yoffset, 140, 30), Qt::AlignRight | Qt::AlignVCenter, locale.toString(qAbs(bindEq), 'f', 2));

    f.setBold(false);
    xofs = lmrg;
    f.setPointSize(12);
    painter.setFont(f);
    yoffset += 30;

    painter.drawText(QRect(xofs, yoffset, tblw, 24),
                     tr("Всього найменувань %1 на суму %2 грн.")
                         .arg(QString::number(dcmsArray.size()), locale.toString(qAbs(bindEq), 'f', 2)));

    yoffset += 45;
    painter.drawLine(xofs, yoffset, xofs + tblw, yoffset);

    yoffset += 30;
    f.setPointSize(fontSize);
    painter.setFont(f);

    // Підписи сторін
    painter.drawText(QRect(xofs, yoffset, tblw / 2, 18), tr("Відвантажив(ла):__________________________"));
    painter.drawText(QRect(xofs + tblw / 2, yoffset, tblw / 2, 18), tr("Отримав(ла):_______________________________"));

    painter.end();
    return 0;
}

bool Print::savePdf(const QByteArray &data) const {
    if (data.isEmpty()) return false;

    // Зберігаємо у папку документів або завантажень
    // QString path = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + "/" + fileName;

    QString path = getAbsoluteReportPath(m_TAXcheckSubPath);
    QFile file(path);

    if (!file.open(QIODevice::WriteOnly)) return false;
    file.write(data);
    file.close();
    return true;
}

bool Print::printPdf(const QByteArray &data) const {
    if (data.isEmpty()) return false;

    // Тимчасово зберігаємо файл для друку
    // QString tempPath = QStandardPaths::writableLocation(QStandardPaths::TempLocation) + "/temp_print.pdf";
    QString path = getAbsoluteReportPath(m_TAXcheckSubPath);
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly)) return false;
    file.write(data);
    file.close();

    // Відправляємо на дефолтний системний принтер через утиліту lp (Linux/Ubuntu каси)
    QProcess printProcess;
    QStringList args;

    // -o fit-to-page автоматично масштабує PDF під ширину стрічки/паперу принтера
    args << "-d" << m_checkPrinter << "-o" << "fit-to-page" << path ;

    // Запускаємо стандартну утиліту друку Linux
    printProcess.start("lp", args);

    // Чекаємо завершення відправки в чергу друку (таймаут 5 секунд)
    return printProcess.waitForFinished(2000);
}

// FOR TESTING
bool Print::printPosPdf(const QByteArray &pdfData) const {
    if (pdfData.isEmpty()) return false;

    // Тимчасово зберігаємо отриманий бінарний ArrayBuffer як файл .pdf
    // QString tempPdf = QStandardPaths::writableLocation(QStandardPaths::TempLocation) + "/pos_report.pdf";
    QString tempPdf = getAbsoluteReportPath(m_TAXcheckSubPath);
    QFile file(tempPdf);
    if (!file.open(QIODevice::WriteOnly)) return false;
    file.write(pdfData);
    file.close();

    // Шлях для майбутньої картинки (pdftoppm автоматично додасть "-1.png" до префіксу)
    // QString tempImgPrefix = QStandardPaths::writableLocation(QStandardPaths::TempLocation) + "/pos_page";
    QString tempImgPrefix = getAbsoluteReportPath("report/lastTAXimg");
    QString finalImgPath = tempImgPrefix + "-1.png";

    // Рендеримо PDF в PNG картинку з високою чіткістю (300 DPI для термопринтерів)
    QProcess convertProcess;
    QStringList convertArgs;
    convertArgs << "-png" << "-r" << "300" << "-singlefile" << tempPdf << tempImgPrefix;

    convertProcess.start("pdftoppm", convertArgs);
    if (!convertProcess.waitForFinished()) return false;

    // Відправляємо згенеровану картинку на чековий принтер через систему CUPS (lp)
    // QProcess printProcess;
    // QStringList printArgs;

    // // -o fit-to-page змушує драйвер Epson TM автоматично підігнати ширину картинки під 58/80мм стрічку
    // printArgs << "-o" << "fit-to-page" << finalImgPath;

    // printProcess.start("lp", printArgs);
    // bool success = printProcess.waitForFinished();

    // Очищаємо тимчасові файли на диску каси
    // QFile::remove(tempPdf);
    // QFile::remove(finalImgPath);
    bool success = true;
    return success;
}

// currently developing

void Print::printStandardPriceTags(const QVariantList &items, int pt)
{
    Q_UNUSED(pt) // Standard tag (pt == 0) reference implementation

    QString outputFilePath = getAbsoluteReportPath(m_standartPriceSubPath);
    const QFileInfo outInfo(outputFilePath);
    if (!outInfo.dir().exists()) {
        QDir().mkpath(outInfo.dir().absolutePath());
    }

    QPdfWriter writer(outputFilePath);
    writer.setPageSize(QPageSize(QPageSize::A4));
    writer.setPageOrientation(QPageLayout::Portrait);
    // Use margins in points (1 pt = 1/72 inch); QPainter on QPdfWriter works in device pixels/points
    writer.setPageMargins(QMarginsF(12, 12, 12, 12), QPageLayout::Point);
    writer.setResolution(72);

    QPainter painter;
    if (!painter.begin(&writer)) {
        qWarning("Failed to open PDF file for writing: %s", qPrintable(outputFilePath));
        return;
    }

    // Layout configuration: strictly 3 price tags per row on A4
    constexpr int cols = 3;
    const qreal colGap = 1.5;
    const qreal rowGap = 1.5;

    // Usable drawing area in painter logical units
    const QRectF pageRect = painter.viewport();
    const qreal usableWidth = pageRect.width();
    const qreal usableHeight = pageRect.height();

    const qreal tagWidth = (usableWidth - colGap * (cols - 1)) / cols;

    // Optimize row count from page height while keeping a comfortable tag height (e.g., ~105 units min)
    constexpr qreal minComfortableTagHeight = 105.0;
    int rowsPerPage = static_cast<int>((usableHeight + rowGap) / (minComfortableTagHeight + rowGap));
    rowsPerPage = qBound(1, rowsPerPage, 12); // sensible lower/upper guard

    const qreal tagHeight = (usableHeight - rowGap * (rowsPerPage - 1)) / rowsPerPage;
    const int tagsPerPage = cols * rowsPerPage;

    QPen borderPen(Qt::black);
    borderPen.setWidthF(1.2);
    painter.setPen(borderPen);

    const QPixmap logoPixmap(QStringLiteral("icon/logo.svg"));
    const QString dateStr = QDate::currentDate().toString(Qt::ISODate);
    // const QLocale locale;

    int placedOnPage = 0;
    bool hasAnyTag = false;

    for (const QVariant &entryVar : items) {
        const QVariantMap item = entryVar.toMap();
        const int copies = item.value(QStringLiteral("printCount"), 0).toInt();
        if (copies <= 0) {
            continue;
        }

        const QString articleName = item.value(QStringLiteral("name")).toString();
        const QString articleId = item.value(QStringLiteral("articleId")).toString();
        // const double priceVal = 0; //item.value(QStringLiteral("price"), 0.0).toDouble();
        const double unitQty = item.value(QStringLiteral("unitQty"), 1.0).toDouble();
        const QString unitChar = item.value(QStringLiteral("unitName")).toString();

        // Split price cleanly into major and 2-digit minor parts
        // const qint64 totalMinor = qRound64(priceVal * 100.0);
        // const bool isNeg = totalMinor < 0;
        // const qint64 absMinor = qAbs(totalMinor);
        // const qint64 majorNum = absMinor / 100;
        // const int minorNum = static_cast<int>(absMinor % 100);

        // const QString majorStr = (isNeg ? QStringLiteral("-") : QString())
        //                          + locale.toString(majorNum);
        // const QString minorStr = QString::number(minorNum).rightJustified(2, QLatin1Char('0'));

        const QString majorStr = item.value(QStringLiteral("major")).toString();
        const QString minorStr = item.value(QStringLiteral("minor")).toString();

        const QString qtyPrefix = qFuzzyCompare(unitQty, 1.0)
                                      ? QString()
                                      : QLocale().toString(unitQty);
        const QString unitLabel = QStringLiteral("грн/%1%2").arg(qtyPrefix, unitChar);

        for (int c = 0; c < copies; ++c) {
            if (hasAnyTag && (placedOnPage % tagsPerPage == 0)) {
                writer.newPage();
                placedOnPage = 0;
            }

            const int indexInPage = placedOnPage % tagsPerPage;
            const int row = indexInPage / cols;
            const int col = indexInPage % cols;

            const qreal xo = pageRect.left() + col * (tagWidth + colGap);
            const qreal yo = pageRect.top() + row * (tagHeight + rowGap);
            const QRectF tagRect(xo, yo, tagWidth, tagHeight);

            painter.save();
            painter.setPen(borderPen);
            painter.drawRect(tagRect);

            // Header bar
            const qreal headerHeight = tagHeight * 0.165;
            const QRectF headerRect(xo, yo, tagWidth, headerHeight);
            painter.setPen(borderPen);
            painter.fillRect(headerRect, Qt::lightGray);
            painter.drawRect(headerRect);

            // if (!logoPixmap.isNull()) {
            //     const qreal logoSize = qMin(headerHeight - 4.0, tagWidth * 0.10);
            //     const QRectF logoRect(xo + 4.0, yo + (headerHeight - logoSize) / 2.0,
            //                           logoSize, logoSize);
            //     painter.drawPixmap(logoRect, logoPixmap, logoPixmap.rect());
            // }

            QFont headerFont(QStringLiteral("FreeSerif"));
            headerFont.setPointSizeF(qMax(8.0, headerHeight * 0.48));
            headerFont.setBold(true);
            painter.setFont(headerFont);
            const qreal termLeft = xo + tagWidth * 0.13;
            const QRectF termRect(termLeft, yo, tagWidth - (termLeft - xo) - 4.0, headerHeight);
            painter.drawText(termRect, Qt::AlignVCenter | Qt::AlignLeft, m_termName);
            // qDebug() << "#87w print.cpp usableHeight tagHeight headerHeight\n" << usableHeight << tagHeight << headerHeight;

            // Article title
            QFont titleFont(QStringLiteral("FreeSerif"));
            titleFont.setPointSizeF(qMax(9.0, tagHeight * 0.11));
            titleFont.setBold(false);
            painter.setFont(titleFont);
            const QRectF titleRect(xo + 4.0, yo + headerHeight + 2.0,
                                   tagWidth - 8.0, tagHeight * 0.30);
            painter.drawText(titleRect, Qt::AlignTop | Qt::AlignLeft | Qt::TextWordWrap, articleName);

            // Left column: label + unit
            const qreal priceBandTop = yo + tagHeight * 0.48;
            const qreal priceBandHeight = tagHeight * 0.36;
            const qreal leftColWidth = tagWidth * 0.31;

            QFont labelFont(QStringLiteral("FreeSerif"));
            labelFont.setPointSizeF(qMax(8.5, tagHeight * 0.095));
            labelFont.setBold(false);
            painter.setFont(labelFont);
            painter.drawText(QRectF(xo + 4.0, priceBandTop, leftColWidth, priceBandHeight * 0.45),
                             Qt::AlignVCenter | Qt::AlignLeft,
                             QStringLiteral("Ціна"));

            QFont unitFont(QStringLiteral("FreeSerif"));
            unitFont.setPointSizeF(qMax(7.5, tagHeight * 0.075));
            painter.setFont(unitFont);
            painter.drawText(QRectF(xo + 4.0, priceBandTop + priceBandHeight * 0.45,
                                    leftColWidth, priceBandHeight * 0.55),
                             Qt::AlignVCenter | Qt::AlignLeft,
                             unitLabel);

            // Right side: major price + minor decimal
            const qreal minorColWidth = tagWidth * 0.16;
            const qreal majorColLeft = xo + leftColWidth + 2.0;
            const qreal majorColWidth = qMax(20.0, (xo + tagWidth - 4.0 - minorColWidth) - majorColLeft);

            QFont majorFont(QStringLiteral("FreeSerif"));
            const bool isLargePrice = majorStr.size() > 3;
            majorFont.setPointSizeF(qMax(14.0, tagHeight * (isLargePrice ? 0.23 : 0.28)));
            majorFont.setBold(true);
            painter.setFont(majorFont);
            painter.drawText(QRectF(majorColLeft, priceBandTop, majorColWidth, priceBandHeight),
                             Qt::AlignBottom | Qt::AlignRight,
                             majorStr);

            QFont minorFont(QStringLiteral("FreeSerif"));
            minorFont.setPointSizeF(qMax(8.0, tagHeight * 0.11));
            minorFont.setBold(true);
            painter.setFont(minorFont);
            painter.drawText(QRectF(majorColLeft + majorColWidth + 2.0, priceBandTop,
                                    minorColWidth - 2.0, priceBandHeight * 0.55),
                             Qt::AlignTop | Qt::AlignLeft,
                             minorStr);

            // Footer: article ID + current date
            const qreal footerTop = yo + tagHeight * 0.86;
            const qreal footerHeight = tagHeight * 0.12;
            QFont footerFont(QStringLiteral("FreeMono"));
            footerFont.setPointSizeF(qMax(6.5, footerHeight * 0.65));
            footerFont.setBold(false);
            painter.setFont(footerFont);

            painter.drawText(QRectF(xo + 4.0, footerTop, tagWidth * 0.50, footerHeight),
                             Qt::AlignBottom | Qt::AlignLeft,
                             articleId);
            painter.drawText(QRectF(xo + tagWidth * 0.45, footerTop, tagWidth * 0.55 - 4.0, footerHeight),
                             Qt::AlignBottom | Qt::AlignRight,
                             dateStr);

            painter.restore();
            ++placedOnPage;
            hasAnyTag = true;
        }
    }

    painter.end();
}

bool Print::printPriceTags(const QVariantList &printQueue) {
    qDebug() << "II:#636 print.cpp/printPriceTags " << printQueue;
    if (printQueue.isEmpty()) return false;

    QString tempPdf = getAbsoluteReportPath("report/price_tags.pdf");
    // QString tempPdf = QStandardPaths::writableLocation(QStandardPaths::TempLocation) + "/price_tags.pdf";

    QPdfWriter writer(tempPdf);
    // Розмір етикетки / відрізка стрічки: ширина 58 мм, висота 40 мм (налаштуйте під свою стрічку)
    writer.setPageSize(QPageSize(QSizeF(58, 40), QPageSize::Millimeter));
    writer.setPageMargins(QMarginsF(2, 2, 2, 2), QPageLayout::Millimeter);
    writer.setResolution(203); // Стандартна роздільна здатність термопринтерів Epson TM (203 DPI)

    QPainter painter(&writer);
    if (!painter.isActive()) return false;

    const int pageW = writer.width();
    const int pageH = writer.height();

    for (int i = 0; i < printQueue.size(); ++i) {
        if (i > 0) {
            writer.newPage(); // Кожен цінник — на новій сторінці (відрізку)
        }

        const QVariantMap item = printQueue[i].toMap();
        const QString name     = item.value("atcl").toString();
        const QString scancode = item.value("scancode").toString();
        const double price     = item.value("price").toDouble();
        const double dsc       = item.value("dsc").toDouble();   // Частка (напр., 0.15 = 15%)
        const double offer     = item.value("offer").toDouble();
        const bool printDsc    = item.value("printDsc").toBool();
        const bool printOffer  = item.value("printOffer").toBool();

        // 1. Назва товару (верхня частина, з перенесенням рядків)
        QFont nameFont("Sans", 9, QFont::Bold);
        painter.setFont(nameFont);
        QRect nameRect(0, 0, pageW, pageH * 0.35);
        painter.drawText(nameRect, Qt::AlignLeft | Qt::AlignTop | Qt::TextWordWrap, name);

        // 2. Розрахунок фінальної ціни для відображення
        double finalPrice = price;
        QString badgeText;

        if (printOffer && offer > 0) {
            finalPrice = offer;
            badgeText = QStringLiteral("АКЦІЯ");
        } else if (printDsc && dsc > 0) {
            finalPrice = price * (1.0 - dsc);
            badgeText = QStringLiteral("ЗНИЖКА -%1%").arg( qRound(dsc * 100));
        }

        // 3. Плашка акції або стара перекреслена ціна
        if (!badgeText.isEmpty()) {
            QFont badgeFont("Sans", 8, QFont::Bold);
            painter.setFont(badgeFont);
            QRect badgeRect(0, pageH * 0.36, pageW, pageH * 0.16);
            painter.drawText(badgeRect, Qt::AlignLeft | Qt::AlignVCenter,
                             QString("%1 (було %2)").arg(badgeText, QString::number(price, 'f', 2)));
        }

        // 4. Головна велика ціна по центру
        QFont priceFont("Sans", 22, QFont::Bold);
        painter.setFont(priceFont);
        QRect priceRect(0, pageH * 0.50, pageW, pageH * 0.35);
        painter.drawText(priceRect, Qt::AlignRight | Qt::AlignVCenter,
                         QString::number(finalPrice, 'f', 2) + QStringLiteral(" грн"));

        // 5. Штрих-код / артикул у нижньому рядку
        QFont codeFont("Monospace", 7);
        painter.setFont(codeFont);
        QRect codeRect(0, pageH * 0.85, pageW, pageH * 0.15);
        painter.drawText(codeRect, Qt::AlignLeft | Qt::AlignBottom,
                         scancode.isEmpty() ? QString("ID: %1").arg(item.value("id").toString()) : scancode);
    }

    painter.end();
/*
    // Відправляємо згенерований PDF на принтер через систему друку Linux (CUPS)
    QProcess printProcess;
    printProcess.start("lp", QStringList() << "-o" << "fit-to-page" << tempPdf);
    bool ok = printProcess.waitForFinished(5000);

    QFile::remove(tempPdf);
    */
    bool ok = true;
    return ok;
}



\
bool Print::printOfferTags(const QVariantList &items)
{
    if (items.isEmpty()) {
        return false;
    }
    constexpr QRgb colCutLine   = 0x9CA3AF; // QColor("#9CA3AF")	QColor(0x9CA3AF)	Пунктирна рамка відрізу
    constexpr QRgb colDarkBg    = 0x1F2937; // QColor("#1F2937")	QColor(0x1F2937)	Темна акційна шапка та контур картки
    constexpr QRgb colTextMain  = 0x111827; // QColor("#111827")	QColor(0x111827)	Основний темний текст і ціна
    constexpr QRgb colDivider   = 0xE5E7EB; // QColor("#E5E7EB")	QColor(0xE5E7EB)	Тонка роздільна лінія
    constexpr QRgb colTextMuted = 0x6B7280; // QColor("#6B7280")	QColor(0x6B7280)	Підписи та футер
    constexpr QRgb colOldPrice  = 0x4B5563; // QColor("#4B5563")	QColor(0x4B5563)	Перекреслена стара ціна
    constexpr QRgb colCurrency  = 0x374151; // QColor("#374151")	QColor(0x374151)	Підпис валюти «грн»

    QString outputFilePath = getAbsoluteReportPath(m_offerPriceSubPath);
    const QFileInfo outInfo(outputFilePath);
    if (!outInfo.dir().exists()) {
        QDir().mkpath(outInfo.dir().absolutePath());
    }
    // QDir().mkpath(QStringLiteral("report"));
    // const QString outPath = QStringLiteral("report/printoffer.pdf");

    QPdfWriter writer(outputFilePath);
    writer.setPageSize(QPageSize(QPageSize::A4));
    writer.setPageOrientation(QPageLayout::Portrait);
    // writer.setPageMargins(QMarginsF(12, 12, 12, 12), QPageLayout::Point);
    writer.setPageMargins(QMarginsF(0, 0, 0, 0));
    writer.setResolution(72);
    // writer.setResolution(96);

    QPainter painter;
    if (!painter.begin(&writer)) {
        qWarning("Failed to open PDF file for writing: %s", qPrintable(outputFilePath));
        return false;
    }

    painter.setRenderHint(QPainter::Antialiasing, true);
    painter.setRenderHint(QPainter::TextAntialiasing, true);

    const int pageWidth = writer.width();
    const int pageHeight = writer.height();

    const double marginX = 24.0;
    const double marginY = 20.0;
    const double gap = 1.5; //6.0;

    const double pwidth = (pageWidth - 2.0 * marginX - 2.0 * gap) / 3.0;
    const double pheight = (pageHeight - 2.0 * marginY - 3.0 * gap) / 4.0;

    int r = 0;
    const QLocale locale;
    const QString currentDateStr = QDate::currentDate().toString(QStringLiteral("dd.MM.yyyy"));
    const QString mainFontFamily = QStringLiteral("DejaVu Sans");

    for (const QVariant &varItem : items) {
        const QVariantMap item = varItem.toMap();

        // Підтримуємо можливість друку кількох копій цінника (за замовчуванням 1)
        const int copies = qMax(1, item.value(QStringLiteral("copies"), 1).toInt());

        const QString articleId   = item.value(QStringLiteral("id")).toString();
        const QString articleName = item.value(QStringLiteral("atcl"), item.value(QStringLiteral("itemname")).toString()).toString();
        const double oldPriceVal  = item.value(QStringLiteral("price")).toDouble();
        const double offerPriceVal = item.value(QStringLiteral("offer")).toDouble();

        // Пропускаємо позиції без акційної ціни
        if (offerPriceVal <= 0.0) {
            continue;
        }

        for (int c = 0; c < copies; ++c) {
            if ((r % 12 == 0) && (r != 0)) {
                writer.newPage();
            }

            const int col = (r % 12) % 3;
            const int row = (r % 12) / 3;
            const double xo = marginX + col * (pwidth + gap);
            const double yo = marginY + row * (pheight + gap);

            const QRectF cardRect(xo, yo, pwidth, pheight);

            // Зовнішня пунктирна лінія відрізу
            QPen cutPen(QColor(0x9CA3AF), 1, Qt::DashLine);
            painter.setPen(cutPen);
            painter.setBrush(Qt::white);
            painter.drawRect(cardRect);

            // Внутрішня картка зі скругленими кутами
            const QRectF innerRect = cardRect.adjusted(4, 4, -4, -4);
            QPainterPath cardPath;
            cardPath.addRoundedRect(innerRect, 8, 8);

            painter.setPen(QPen(QColor(0x1F2937), 1.5));
            painter.fillPath(cardPath, Qt::white);
            painter.drawPath(cardPath);

            // Контрастна темна шапка ("АКЦІЯ" + бейдж знижки %)
            const double headerH = innerRect.height() * 0.18;
            const QRectF headerRect(innerRect.left(), innerRect.top(), innerRect.width(), headerH);

            painter.save();
            painter.setClipPath(cardPath);
            painter.fillRect(headerRect, QColor(0x1F2937));

            QFont headerFont(mainFontFamily, 15, QFont::Bold);
            headerFont.setLetterSpacing(QFont::AbsoluteSpacing, 2.0);
            painter.setFont(headerFont);
            painter.setPen(Qt::white);
            painter.drawText(headerRect.adjusted(10, 0, -10, 0), Qt::AlignLeft | Qt::AlignVCenter, QStringLiteral("АКЦІЯ"));

            // Бейдж вигоди праворуч у шапці
            if (oldPriceVal > offerPriceVal && oldPriceVal > 0.0) {
                const int discountPct = qRound(((oldPriceVal - offerPriceVal) / oldPriceVal) * 100.0);
                if (discountPct > 0) {
                    const QRectF badgeRect(headerRect.right() - 62, headerRect.top() + 4, 54, headerH - 8);
                    painter.setBrush(Qt::white);
                    painter.setPen(Qt::NoPen);
                    painter.drawRoundedRect(badgeRect, 4, 4);

                    QFont badgeFont(mainFontFamily, 11, QFont::Bold);
                    painter.setFont(badgeFont);
                    painter.setPen(QColor(0x111827));
                    painter.drawText(badgeRect, Qt::AlignCenter, QStringLiteral("-%1%").arg(discountPct));
                }
            }
            painter.restore();

            // Назва товару
            const QRectF nameRect(innerRect.left() + 8, headerRect.bottom() + 4, innerRect.width() - 16, innerRect.height() * 0.25);
            QFont nameFont(mainFontFamily, 11, QFont::Bold);
            painter.setFont(nameFont);
            painter.setPen(QColor(0x111827));
            painter.drawText(nameRect, Qt::AlignLeft | Qt::AlignVCenter | Qt::TextWordWrap, articleName);

            // Тонка роздільна лінія
            const double sepY = nameRect.bottom() + 2;
            painter.setPen(QPen(QColor(0xE5E7EB), 1));
            painter.drawLine(QPointF(innerRect.left() + 8, sepY), QPointF(innerRect.right() - 8, sepY));

            // Звичайна (стара) перекреслена ціна
            const QRectF oldPriceArea(innerRect.left() + 8, sepY + 4, innerRect.width() - 16, innerRect.height() * 0.14);
            if (oldPriceVal > offerPriceVal) {
                QFont lblFont(mainFontFamily, 8, QFont::Normal);
                painter.setFont(lblFont);
                painter.setPen(QColor(0x6B7280));
                painter.drawText(oldPriceArea, Qt::AlignLeft | Qt::AlignVCenter, QStringLiteral("Звичайна ціна:"));

                QFont oldFont(mainFontFamily, 13, QFont::Bold);
                oldFont.setStrikeOut(true);
                painter.setFont(oldFont);
                painter.setPen(QColor(0x4B5563));
                painter.drawText(oldPriceArea, Qt::AlignRight | Qt::AlignVCenter,
                                 locale.toString(oldPriceVal, 'f', 2) + QStringLiteral(" грн"));
            }

            // Акційна ціна (великі гривні + копійки та "грн")
            const int wholePart = qFloor(offerPriceVal);
            const int kopPart = qRound((offerPriceVal - wholePart) * 100.0);

            const QRectF priceArea(innerRect.left() + 8, oldPriceArea.bottom() + 2, innerRect.width() - 16, innerRect.height() * 0.30);
            const double kopBoxWidth = 46.0;
            const QRectF wholeRect(priceArea.left(), priceArea.top(), priceArea.width() - kopBoxWidth - 4, priceArea.height());
            const QRectF kopRect(wholeRect.right() + 4, priceArea.top() + 4, kopBoxWidth, priceArea.height() * 0.48);
            const QRectF currRect(wholeRect.right() + 4, kopRect.bottom(), kopBoxWidth, priceArea.height() * 0.42);

            QFont wholeFont(mainFontFamily, offerPriceVal >= 1000.0 ? 34 : 44, QFont::Black);
            painter.setFont(wholeFont);
            painter.setPen(QColor("#111827"));
            painter.drawText(wholeRect, Qt::AlignRight | Qt::AlignVCenter,
                             locale.toString(static_cast<double>(wholePart), 'f', 0));

            QFont kopFont(mainFontFamily, 16, QFont::Bold);
            kopFont.setUnderline(true);
            painter.setFont(kopFont);
            painter.drawText(kopRect, Qt::AlignLeft | Qt::AlignBottom,
                             QString::number(kopPart).rightJustified(2, QLatin1Char('0')));

            QFont currFont(mainFontFamily, 9, QFont::Bold);
            painter.setFont(currFont);
            painter.setPen(QColor("#374151"));
            painter.drawText(currRect, Qt::AlignLeft | Qt::AlignTop, QStringLiteral("грн"));

            // Футер картки: ID артикулу та дата
            const QRectF footerRect(innerRect.left() + 8, innerRect.bottom() - 16, innerRect.width() - 16, 13);
            QFont footerFont(QStringLiteral("DejaVu Sans Mono"), 7);
            painter.setFont(footerFont);
            painter.setPen(QColor("#6B7280"));
            painter.drawText(footerRect, Qt::AlignLeft | Qt::AlignVCenter, QStringLiteral("Арт: ") + articleId);
            painter.drawText(footerRect, Qt::AlignRight | Qt::AlignVCenter, currentDateStr);

            ++r;
        }
    }

    painter.end();
    return (r > 0);
}

// #include <QPdfWriter>
// #include <QPainter>
// #include <QPainterPath>
// #include <QPageSize>
// #include <QDir>
// #include <QLocale>
// #include <QDate>
// #include <QtMath>
// #include <QVariantList>
// #include <QVariantMap>
// #include <QDebug>

/*
 * Генерує PDF-файл зі знижковими цінниками (сітка 3x4 на аркуші A4) у "report/printdsc.pdf".
 *
 * Параметри:
 *   items (QVariantList) - список товарів (QVariantMap), де кожен елемент містить:
 *     - "id"       (QString/int) : унікальний код / артикул товару
 *     - "atcl"     (QString)     : назва товару (альтернативний ключ: "itemname")
 *     - "price"    (double)      : базова (звичайна) ціна продажу до знижки
 *     - "dsc"      (double)      : розмір знижки у вигляді частки (напр., 0.15 для 15%)
 *     - "copies"   (int, опц.)   : кількість копій цінника для друку (за замовчуванням 1)
 *
 * Повертає:
 *   bool - true, якщо сформовано хоча б один цінник і файл успішно збережено; інакше false.
 */
bool Print::printDscTags(const QVariantList &items) const
{
    if (items.isEmpty()) {
        return false;
    }

    QString outputFilePath = getAbsoluteReportPath(m_dscPriceSubPath);
    const QFileInfo outInfo(outputFilePath);
    if (!outInfo.dir().exists()) {
        QDir().mkpath(outInfo.dir().absolutePath());
    }
    // QDir().mkpath(QStringLiteral("report"));
    // const QString outPath = QStringLiteral("report/printdsc.pdf");

    QPdfWriter writer(outputFilePath);
    writer.setPageSize(QPageSize(QPageSize::A4));
    // writer.setPageMargins(QMarginsF(12, 12, 12, 12), QPageLayout::Point);
    writer.setPageMargins(QMarginsF(0, 0, 0, 0));
    writer.setResolution(96);

    QPainter painter;
    if (!painter.begin(&writer)) {
        qWarning() << "Print::printDscTags: failed to open" << outputFilePath;
        return false;
    }

    painter.setRenderHint(QPainter::Antialiasing, true);
    painter.setRenderHint(QPainter::TextAntialiasing, true);

    // Кольори у форматі QRgb (без парсингу рядків, чисто для Clazy)
    constexpr QRgb colCutLine   = 0x9CA3AF;
    constexpr QRgb colHeaderBg  = 0x374151; // Графітовий фон шапки знижки
    constexpr QRgb colBadgeBg   = 0x111827; // Темний бейдж відсотка
    constexpr QRgb colTextMain  = 0x111827;
    constexpr QRgb colDivider   = 0xE5E7EB;
    constexpr QRgb colTextMuted = 0x6B7280;
    constexpr QRgb colOldPrice  = 0x4B5563;
    constexpr QRgb colCurrency  = 0x374151;

    const int pageWidth = writer.width();
    const int pageHeight = writer.height();

    const double marginX = 24.0;
    const double marginY = 20.0;
    const double gap = 1.5; //6.0;

    const double pwidth = (pageWidth - 2.0 * marginX - 2.0 * gap) / 3.0;
    const double pheight = (pageHeight - 2.0 * marginY - 3.0 * gap) / 4.0;

    int r = 0;
    const QLocale locale;
    const QString currentDateStr = QDate::currentDate().toString(QStringLiteral("dd.MM.yyyy"));
    const QString mainFontFamily = QStringLiteral("DejaVu Sans");
    const QString monoFontFamily = QStringLiteral("DejaVu Sans Mono");

    for (const QVariant &varItem : items) {
        const QVariantMap item = varItem.toMap();

        const int copies = qMax(1, item.value(QStringLiteral("copies"), 1).toInt());
        const QString articleId = item.value(QStringLiteral("id")).toString();
        const QString articleName = item.value(QStringLiteral("atcl"),
                                               item.value(QStringLiteral("itemname")).toString()).toString();
        const double oldPriceVal = item.value(QStringLiteral("price")).toDouble();
        const double dscFraction = item.value(QStringLiteral("dsc")).toDouble(); // напр. 0.15

        // Пропускаємо позиції без базової ціни або без знижки
        if (oldPriceVal <= 0.0 || dscFraction <= 0.0 || dscFraction >= 1.0) {
            continue;
        }

        const double finalPriceVal = oldPriceVal * (1.0 - dscFraction);
        const int discountPct = qRound(dscFraction * 100.0);

        for (int c = 0; c < copies; ++c) {
            if ((r % 12 == 0) && (r != 0)) {
                writer.newPage();
            }

            const int col = (r % 12) % 3;
            const int row = (r % 12) / 3;
            const double xo = marginX + col * (pwidth + gap);
            const double yo = marginY + row * (pheight + gap);

            const QRectF cardRect(xo, yo, pwidth, pheight);

            // 1. Зовнішня пунктирна лінія відрізу
            QPen cutPen(QColor(colCutLine), 1, Qt::DashLine);
            painter.setPen(cutPen);
            painter.setBrush(Qt::white);
            painter.drawRect(cardRect);

            // Внутрішня картка зі скругленими кутами
            const QRectF innerRect = cardRect.adjusted(4, 4, -4, -4);
            QPainterPath cardPath;
            cardPath.addRoundedRect(innerRect, 8, 8);

            painter.setPen(QPen(QColor(colHeaderBg), 1.5));
            painter.fillPath(cardPath, Qt::white);
            painter.drawPath(cardPath);

            // 2. Шапка "ЗНИЖКА" зі світлою плашкою та контрастним бейджем "-XX%"
            const double headerH = innerRect.height() * 0.18;
            const QRectF headerRect(innerRect.left(), innerRect.top(), innerRect.width(), headerH);

            painter.save();
            painter.setClipPath(cardPath);
            painter.fillRect(headerRect, QColor(colDivider));

            // Нижня межа шапки
            painter.setPen(QPen(QColor(colHeaderBg), 1.5));
            painter.drawLine(QPointF(headerRect.left(), headerRect.bottom()),
                             QPointF(headerRect.right(), headerRect.bottom()));

            QFont headerFont(mainFontFamily, 14, QFont::Bold);
            headerFont.setLetterSpacing(QFont::AbsoluteSpacing, 1.5);
            painter.setFont(headerFont);
            painter.setPen(QColor(colTextMain));
            painter.drawText(headerRect.adjusted(10, 0, -10, 0), Qt::AlignLeft | Qt::AlignVCenter,
                             QStringLiteral("ЗНИЖКА"));

            // Темний бейдж відсотка знижки праворуч у шапці
            if (discountPct > 0) {
                const QRectF badgeRect(headerRect.right() - 64, headerRect.top() + 4, 56, headerH - 8);
                painter.setBrush(QColor(colBadgeBg));
                painter.setPen(Qt::NoPen);
                painter.drawRoundedRect(badgeRect, 4, 4);

                QFont badgeFont(mainFontFamily, 11, QFont::Bold);
                painter.setFont(badgeFont);
                painter.setPen(Qt::white);
                painter.drawText(badgeRect, Qt::AlignCenter, QStringLiteral("-%1%").arg(discountPct));
            }
            painter.restore();

            // 3. Назва товару
            const QRectF nameRect(innerRect.left() + 8, headerRect.bottom() + 4,
                                  innerRect.width() - 16, innerRect.height() * 0.25);
            QFont nameFont(mainFontFamily, 11, QFont::Bold);
            painter.setFont(nameFont);
            painter.setPen(QColor(colTextMain));
            painter.drawText(nameRect, Qt::AlignLeft | Qt::AlignVCenter | Qt::TextWordWrap, articleName);

            // Роздільна лінія під назвою
            const double sepY = nameRect.bottom() + 2;
            painter.setPen(QPen(QColor(colDivider), 1));
            painter.drawLine(QPointF(innerRect.left() + 8, sepY), QPointF(innerRect.right() - 8, sepY));

            // 4. Стара перекреслена ціна
            const QRectF oldPriceArea(innerRect.left() + 8, sepY + 4,
                                      innerRect.width() - 16, innerRect.height() * 0.14);
            QFont lblFont(mainFontFamily, 8, QFont::Normal);
            painter.setFont(lblFont);
            painter.setPen(QColor(colTextMuted));
            painter.drawText(oldPriceArea, Qt::AlignLeft | Qt::AlignVCenter, QStringLiteral("Стара ціна:"));

            QFont oldFont(mainFontFamily, 13, QFont::Bold);
            oldFont.setStrikeOut(true);
            painter.setFont(oldFont);
            painter.setPen(QColor(colOldPrice));
            painter.drawText(oldPriceArea, Qt::AlignRight | Qt::AlignVCenter,
                             locale.toString(oldPriceVal, 'f', 2) + QStringLiteral(" грн"));

            // 5. Нова ціна зі знижкою (гривні великим шрифтом + копійки та "грн")
            const int wholePart = qFloor(finalPriceVal);
            const int kopPart = qRound((finalPriceVal - wholePart) * 100.0);

            const QRectF priceArea(innerRect.left() + 8, oldPriceArea.bottom() + 2,
                                   innerRect.width() - 16, innerRect.height() * 0.30);
            const double kopBoxWidth = 46.0;
            const QRectF wholeRect(priceArea.left(), priceArea.top(),
                                   priceArea.width() - kopBoxWidth - 4, priceArea.height());
            const QRectF kopRect(wholeRect.right() + 4, priceArea.top() + 4,
                                 kopBoxWidth, priceArea.height() * 0.48);
            const QRectF currRect(wholeRect.right() + 4, kopRect.bottom(),
                                  kopBoxWidth, priceArea.height() * 0.42);

            QFont wholeFont(mainFontFamily, finalPriceVal >= 1000.0 ? 34 : 44, QFont::Black);
            painter.setFont(wholeFont);
            painter.setPen(QColor(colTextMain));
            painter.drawText(wholeRect, Qt::AlignRight | Qt::AlignVCenter,
                             locale.toString(static_cast<double>(wholePart), 'f', 0));

            QFont kopFont(mainFontFamily, 16, QFont::Bold);
            kopFont.setUnderline(true);
            painter.setFont(kopFont);
            painter.drawText(kopRect, Qt::AlignLeft | Qt::AlignBottom,
                             QString::number(kopPart).rightJustified(2, QLatin1Char('0')));

            QFont currFont(mainFontFamily, 9, QFont::Bold);
            painter.setFont(currFont);
            painter.setPen(QColor(colCurrency));
            painter.drawText(currRect, Qt::AlignLeft | Qt::AlignTop, QStringLiteral("грн"));

            // 6. Футер картки
            const QRectF footerRect(innerRect.left() + 8, innerRect.bottom() - 16,
                                    innerRect.width() - 16, 13);
            QFont footerFont(monoFontFamily, 7);
            painter.setFont(footerFont);
            painter.setPen(QColor(colTextMuted));
            painter.drawText(footerRect, Qt::AlignLeft | Qt::AlignVCenter, QStringLiteral("Арт: ") + articleId);
            painter.drawText(footerRect, Qt::AlignRight | Qt::AlignVCenter, currentDateStr);
            ++r;
        }
    }
    painter.end();
    return (r > 0);
}
/*QString Print::old_savePdf(const QString &base64Data, const QString &fileName){
// QString Print::savePdf(const QByteArray &base64Data, const QString &fileName){
    // qDebug() << "II: print.cpp#38u" << base64Data;
    // QByteArray cleanData = base64Data.toUtf8();
    // if (cleanData.contains("base64,")) {
    //     cleanData = cleanData.mid(cleanData.indexOf("base64,") + 7);
    // }

    // Decode Base64
    QByteArray pdfBytes = QByteArray::fromBase64(base64Data.toUtf8());
    // if (pdfBytes.isEmpty()) {
    //     qWarning() << "Failed to decode PDF Base64 string.";
    //     return QString();
    // }

    // Determine save path (e.g., App Local Data or Temp directory)
    // QString path = QStandardPaths::writableLocation(QStandardPaths::TempLocation) + "/" + fileName;
    QString path = getAbsoluteReportPath(fileName);

    QFile file(path);
    if (file.open(QIODevice::WriteOnly)) {
        file.write(pdfBytes);
        file.close();
        qDebug() << "PDF saved to:" << path;
        return path; // Return file path so QML can open it if needed
    }

    qWarning() << "Could not write PDF file to:" << path;
    return QString();
}*/

