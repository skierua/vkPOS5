#ifndef PRINT_H
#define PRINT_H

#include <QObject>
#include <QCoreApplication>
#include <QQmlEngine>

class Print : public QObject
{
    Q_OBJECT
    // QML_ELEMENT
    QML_NAMED_ELEMENT(Prn)
    QML_SINGLETON

public:
    explicit Print(QObject *parent = nullptr);
    ~Print() override = default; // Хороша практика для Qt6 синглтонів

    // Конструктори копіювання видаляємо через modern C++ style
    Print(const Print&) = delete;
    Print& operator=(const Print&) = delete;
    Print(Print&&) = delete;
    Print& operator=(Print&&) = delete;

    Q_INVOKABLE QString lastError() const { return m_lastError; }

    Q_INVOKABLE int printCheck(const QVariantMap &bind) { return paintCheck(bind, 1, 0);}
    Q_INVOKABLE int saveCheck(const QVariantMap &bind) { return paintCheck(bind, 0, 0);}
    Q_INVOKABLE int printCheckCopy(const QVariantMap &bind) { return paintCheck(bind, 1, 1);}
    Q_INVOKABLE int saveCheckCopy(const QVariantMap &bind) { return paintCheck(bind, 0, 1);}

    Q_INVOKABLE int saveOrder(const QVariantMap &bind);

    // Q_INVOKABLE QString savePdf(const QByteArray &base64Data, const QString &fileName = "report/lastTAXcheck.pdf");
    Q_INVOKABLE bool savePdf(const QByteArray &data) const;
    Q_INVOKABLE bool printPdf(const QByteArray &data) const;
    Q_INVOKABLE bool printPosPdf(const QByteArray &pdfData) const;
        // Q_INVOKABLE QString old_savePdf(const QString &base64Data, const QString &fileName = "report/lastTAXcheck.pdf");

    Q_INVOKABLE void setTerm(const QString &v) { m_termCode = v; }
    Q_INVOKABLE void setName(const QString &v) { m_termName = v; }
    Q_INVOKABLE void setAddress(const QString & v) { m_termAddress = v; }
    Q_INVOKABLE void setUser(const QString & v) { m_termUser = v; }
    Q_INVOKABLE void setMode(int v);
    // Q_INVOKABLE void setCheck(const QString & v) { m_check = v; }
    Q_INVOKABLE void setPrinterName(const QString &v) { m_checkPrinter = v; } // Додано сетер для зміни принтера з налаштувань QML

    // Q_INVOKABLE int printPriceTags(const QVariantList &printQueue);

    Q_INVOKABLE void printStandardPriceTags(const QVariantList &items, int pt = 0);
    Q_INVOKABLE bool printDscTags(const QVariantList &items) const;
    Q_INVOKABLE bool printOfferTags(const QVariantList &items);
    Q_INVOKABLE bool printPriceTags(const QVariantList &printQueue);

signals:
    void vkEvent(QString eventId, QVariant eventParam);
    void error(QString message);

private:
    QString m_lastError;

    QString m_termCode{"TEST"};
    QString m_termName{"TEST"};

    QString m_termAddress{""};

    QString m_termUser{""};

    int m_mode{2};   // 2 kantor, 1 shop
    // QString m_check{"check"};

    QString m_checkPrinter{"POSPrn"};

    // QLatin1StringView m_checkFile{ "report/lastcheck.pdf"};

    // QLatin1StringView m_orderFile{"report/order.pdf"};

    // Статичні суфікси шляхів (будуть збиратися в абсолютні шляхи всередині .cpp файлу)
    const QString m_checkSubPath{"report/lastcheck.pdf"};
    const QString m_orderSubPath{"report/order.pdf"};
    const QString m_TAXcheckSubPath{"report/lastTAXcheck.pdf"};
    const QString m_standartPriceSubPath{"report/priceTag_standart.pdf"};
    const QString m_dscPriceSubPath{"report/priceTag_dsc.pdf"};
    const QString m_offerPriceSubPath{"report/priceTag_offer.pdf"};

    // Головна функція рендеру (макетування) чека
    int paintCheck(const QVariantMap &bind, int mode = 1, int copy = 0);

    // Повертає абсолютний безпечний шлях до файлу звіту у папці додатку
    QString getAbsoluteReportPath(const QString &subPath) const;

signals:
};

#endif // PRINT_H
