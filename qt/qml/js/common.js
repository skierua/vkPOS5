.pragma library

function parse(raw){
    try {
        return JSON.parse(raw);
    } catch (err) {
        return null;
    }
}

const  buildWhereClause = (conditionsArray) => {
    if (!conditionsArray || conditionsArray.length === 0) return "";
    return "WHERE " + conditionsArray.join(" AND ");
}

function isValidDateString(str) {
    // Check strict YYYY-MM-DD format
    if (typeof str !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(str)) {
        return false;
    }

    // Parse into numbers
    const [year, month, day] = str.split('-').map(Number);

    const date = new Date(year, month - 1, day);
    return (
    date.getFullYear() === year &&
    date.getMonth() === month - 1 &&
    date.getDate() === day
    );
    // Construct a UTC date and verify it didn't roll over
    // const date = new Date(Date.UTC(year, month - 1, day));
    // return (
    //   date.getUTCFullYear() === year &&
    //   date.getUTCMonth() === month - 1 &&
    //   date.getUTCDate() === day
    // );
}

// This treats months as calendar buckets (e.g., Jan 31 to Feb 1 is 1 month apart;
// Jan 2026 to Apr 2026 is 3 months apart):
function monthDiff(d1, d2) {
    const a = new Date(d1);
    const b = new Date(d2);

    return (b.getFullYear() - a.getFullYear()) * 12 + (b.getMonth() - a.getMonth());
}

function toIsoDate(d) {
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, "0");
    const day = String(d.getDate()).padStart(2, "0");
    return `${y}-${m}-${day}`; // e.g., "2027-01-01"
}

function monthFromDate(tm){
    // if (!isValidDateString) return "";
    const dict = ["Січ","Лют","Бер","Кві","Тра","Чер","Лип","Сер","Вер","Жов","Лис","Гру",]
    const m = tm.getMonth();
    // console.log("common.js#8eu ", m, tm)
    if (m >= 0 && m < dict.length) return dict[m];
    return "";
}

function monthFromIso(tm){
    if (!isValidDateString) return "";
    const dict = ["Січ","Лют","Бер","Кві","Тра","Чер","Лип","Сер","Вер","Жов","Лис","Гру",]
    const dVal = tm.substring(0,10);
    const [y,m,d] = dVal.split("-");
    if (m > 0 && m <= dict.length) return dict[m-1];
    return "";
}

function isAtclAllowed(atcl, flt){
    // console.info("II:#872 common.js", flt, JSON.stringify(atcl));
    if (!flt || flt === "") return true;
    if (!atcl) return false;
    const filterLower = flt.toLowerCase();
    const atclStr = String(atcl.itemchar || "").toLowerCase();
    const atclFStr = String(atcl.itemname || "").toLowerCase();
    const atclNote = String(atcl.itemnote || "").toLowerCase();
    const atclScan = String(atcl.scancode || "").toLowerCase();
    return atcl.id === filterLower
            || atcl.mask === filterLower
            || atclStr.includes(filterLower)
            || atclFStr.includes(filterLower)
            || atclNote.includes(filterLower)
            || atclScan.includes(filterLower)
    ;
}

function formatPriceParts(rawPrice, locale = Qt.locale()) {
    const priceVal = Number(rawPrice);
    if (!Number.isFinite(priceVal)) {
        return { major: "", minor: "", isZero: false };
    }

    const totalMinor = Math.round(priceVal * 100);
    if (totalMinor === 0) {
        return { major: "0", minor: "00", isZero: true };
    }

    const sign = totalMinor < 0 ? "-" : "";
    const absMinor = Math.abs(totalMinor);
    const majorNum = Math.floor(absMinor / 100);
    const minorNum = absMinor % 100;

    // Qt's Locale.toString formats numbers using Qt's locale rules
    const major = sign + locale.toString(majorNum, "f", 0);
    const minor = String(minorNum).padStart(2, "0");

    return { major: major, minor: minor, isZero: false };
}

// FOR TESTING
function formatPriceTag_unit(rawPrice, rawUnit, locale = Qt.locale()) {
    const priceVal = Number(rawPrice);
    const unit = typeof rawUnit === "string" && rawUnit.trim().length > 0
        ? `/${rawUnit.trim()}`
        : "";

    if (!Number.isFinite(priceVal)) {
        return { major: "", minor: "", unit: "", isZero: false };
    }

    const totalMinor = Math.round(priceVal * 100);
    if (totalMinor === 0) {
        return { major: "0", minor: "00", unit: unit, isZero: true };
    }

    const sign = totalMinor < 0 ? "-" : "";
    const absMinor = Math.abs(totalMinor);
    const majorNum = Math.floor(absMinor / 100);
    const minorNum = absMinor % 100;

    return {
        major: sign + locale.toString(majorNum, "f", 0),
        minor: String(minorNum).padStart(2, "0"),
        unit: unit,
        isZero: false
    };
}

// QML object stringify
function safeStringify(obj) {
    const seen = new WeakSet();
    return JSON.stringify(obj, (key, value) => {
        // Skip common QML cyclic references if present
        if (key === 'parent' || key === 'children' || key === 'window') {
            return undefined;
        }
        if (typeof value === "object" && value !== null) {
            if (seen.has(value)) {
                return "[Circular]"; // Replace circular reference with a string tag
            }
            seen.add(value);
        }
        return value;
    }, 2);
}

