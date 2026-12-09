// price.js
.import "common.js" as COMM
.import "./dbAsync.js" as LibDb
.import "v147/config.js" as Conf
.import "v147/sqlBalance.js" as LibBal
.import "v147/sqlItem.js" as LibItem
.import "v147/sqlPrice.js" as LibPrice

const ROW_CACHE = []
const SECTION_CACHE = new Map();    // FOLDERS
const PROXY_ROW = [];
const PROXY_SECTION = new Set();
const PAGE_CAPACITY = 30;

const TRADE_ACNTNO = `${Conf.TRADE_ACNT_PREFIX}00`;
const STOCK_ACNTNO = `${Conf.CASH_ACNT_PREFIX}00`;

const dummy_bsc = (atcl, acntno) => {
    return {acntno: String(acntno ?? ''), article:String(atcl),bscprice:0,lastpricebuy:0,lastpricesell:0};
}
const dummy_price = (atcl) => {
    return {id:0, item:String(atcl), prbidask:-1, price:0, dflt: 0, print: false, pricetime:"", prtype:"", qty:1};
}
const dummy_dsc = (atcl) => {
    return {article:String(atcl), price:0, dflt: 0, print: false, pricetime:""};
}
const dummy_offer = (atcl) => {
    return {article:String(atcl), price:0, dflt: 0, print: false, pricetime:"", qty:1};
}

function populateFolders(resp){
    let rootPath = "/";
    for (const vv of resp){
      if (!vv.pid && vv.mask === 4){
          rootPath += vv.id;
          break;
      }
    }
    const tmp = new Map();
    for (const v of resp) tmp.set(v.id, {id: v.id, pid:v.pid, name: v.itemchar, mask: v.mask, unitid: v.unitid });
    tmp.forEach((folder, id) => {
          let current = folder;
          let pathIds = [];
          let pathNames = [];

          while (current) {
              pathIds.unshift(current.id);
              pathNames.unshift(current.name);
              current = tmp.get(current.pid);
          }

          folder.pathid = "/" + pathIds.join("/") + "/";
          folder.pathname = pathNames.slice(1).join(" ➔ ");
        folder.deep = pathIds.length -1;
      });
    tmp.forEach((folder, id) =>
                {if (folder.pathid.startsWith(rootPath)) SECTION_CACHE.set(id, folder)});
}

const itemIdList_fromDcm = (t) => {
    const tbl = !t ? "docum" : t       //"strgdocum";
    // console.info("II:#lanbda price.js", t, tbl);
    const res = `
        SELECT DISTINCT ${tbl}.item AS idflt
        FROM ${tbl}
        JOIN item ON (${tbl}.item = item.pkey)
    `;
    return res;
}

// "" for all, dcmBased, priceBased, dscBased, offerBased
function load(db, ui) {
    // console.info("II:#000 price.js", JSON.stringify(ui));
    if (!db) return Promise.reject("Missing DB");
    if (!ui) return Promise.reject("Missing bridge");
    // const sourceMode = !!ui.mode && ui.mode === 'priceBased'
    //                  ? 'priceBased'
    //                  : ((!!ui.mode && ui.mode === 'dcmBased')
    //                     ? 'dcmBased'
    //                     : '');
    const sourceMode = !ui.mode ? 'dcmBased' : ui.mode;
    const condId = [];
    const paramId = [];
    let fltSql;

    if (sourceMode === 'priceBased') {

    } else if (sourceMode === 'dcmBased') {
        const isDate = COMM.isValidDateString(ui.tm);
        const tmVal = isDate ? ui.tm : "";
        const tbl = tmVal ? "documall" : "docum";
        condId.push('item.itemmask = ? ');
        paramId.push( 4 );
        condId.push( `${tbl}.dcmtype = ? ` );
        paramId.push( 'trade:buy' );
        if (!!tmVal){
            condId.push( `${tbl}.dcmtime > ? ` );
            paramId.push( tmVal );
        }
        const condStr = COMM.buildWhereClause(condId);
        fltSql = `${itemIdList_fromDcm(tbl)} ${condStr}`;
    } else if (sourceMode === 'dscBased') {
        fltSql = "SELECT article AS idflt FROM selldsc";
    } else if (sourceMode === 'offerBased') {
        fltSql = "SELECT article AS idflt FROM selloffer";
    } else {
        condId.push('item.itemmask = ? ');
        paramId.push( 4 );
        const condAllStr = COMM.buildWhereClause(condId);
        fltSql = `SELECT pkey AS idflt FROM item ${condAllStr}`;
    }

    // console.info("II:#555 price.js", fltSql, JSON.stringify(paramId));

    return LibDb.selectPromise(db, fltSql, paramId)
    .then((idRows) => {
        // console.info("II:#4433 price.js", idRows.length, JSON.stringify(idRows))
        if (!idRows || idRows.length === 0) {
          return Promise.all([
              LibDb.selectPromise(db, LibItem.FOLDER_SQL_STMT),
              [], [], [], [], [], []
          ]);
        }
        const params = [];
        let placeholders;
        const condItem = [];
        const condBase = [];
        const condDscOfr = [];
        const condBsc = [];
        const condStock = [];
              // console.info("II:#888 price.js", JSON.stringify(params))

        if (idRows.length > 0 && idRows.length < 1000) {
          params.push(...idRows.map(r => r.idflt));
          placeholders = params.map(() => '?').join(', ');
        } else {
            params.push(...paramId)
        }

        const idList = placeholders ?? fltSql;

        // if (!!sourceMode){
            condItem.push(`item.pkey IN ( ${idList} )`);
            condBase.push(`item IN ( ${idList} )`);
            condDscOfr.push(`article IN ( ${idList} )`);
            condBsc.push(`article IN ( ${idList} )`);
            condStock.push(`acnt.item IN ( ${idList} )`);
        // } else params.length = 0;
        condItem.push("folder = 0");
        condBase.push(`prbidask = -1`);
        condBsc.push(`acntno = '${TRADE_ACNTNO}'`);
        condStock.push(`acntno = '${STOCK_ACNTNO}'`);

        const condItemStr = COMM.buildWhereClause(condItem);
        const sqlItem  = `${LibItem.SQL_STMT} ${condItemStr}`;

        const condBaseStr = COMM.buildWhereClause(condBase);
        const sqlBase  = `${LibPrice.RATE_STMT} ${condBaseStr}`;

        const condDscOfrStr = COMM.buildWhereClause(condDscOfr);
        const sqlDsc   = `${LibPrice.DISCOUNT_STMT} ${condDscOfrStr} `;
        const sqlOffer = `${LibPrice.OFFER_STMT} ${condDscOfrStr} `;

        const condBscStr = COMM.buildWhereClause(condBsc);
        const sqlBsc = `${LibPrice.LASTRATE_STMT} ${condBscStr}`;

        const condStockStr = COMM.buildWhereClause(condStock);
        const sqlStock = `${LibBal.SQL_STMT} ${condStockStr}`;
        // const sqlItem  = `${LibItem.SQL_STMT} WHERE item.pkey IN ( ${idList} ) AND folder = 0`;
        // const sqlBase  = `${LibPrice.RATE_STMT} WHERE item IN ( ${idList} ) AND prbidask = -1`;
        // const sqlDsc   = `${LibPrice.DISCOUNT_STMT} WHERE article IN ( ${idList} )`;
        // const sqlOffer = `${LibPrice.OFFER_STMT} WHERE article IN ( ${idList} )`;
        // const sqlBsc = `${LibPrice.LASTRATE_STMT} WHERE article IN ( ${idList} ) AND acntno = '${TRADE_ACNTNO}'`;

        // console.info("II:#782 price.js", sqlItem, "\n", params.length, JSON.stringify(params))

        return Promise.all([
            LibDb.selectPromise(db, LibItem.FOLDER_SQL_STMT),
            LibDb.selectPromise(db, sqlItem, params),
            LibDb.selectPromise(db, sqlBase, params),
            LibDb.selectPromise(db, sqlDsc, params),
            LibDb.selectPromise(db, sqlOffer, params),
            LibDb.selectPromise(db, sqlBsc, params),
            LibDb.selectPromise(db, sqlStock, params)
        ])
    }).then(([folderRows, itemRows, baseRows, dscRows, offerRows, bscRows, stockRows]) => {
        // console.info("II:#6655 price.js", itemRows.length, baseRows.length, bscRows.length, stockRows.length)
        // Очищаємо кеш тільки після успішного отримання всіх даних
        ROW_CACHE.length = 0;

        populateFolders(folderRows);

        const tmp = new Map();
        for (const item of itemRows) {
            tmp.set(String(item.id), item);
        }

        // Одна актуальна ціна продажу (prbidask = -1) на товар
        for (const base of baseRows) {
                    const baseItem = tmp.get(String(base.item));
                    if (baseItem) {
                        baseItem.price = base;
                        baseItem.price.dflt = Number(base.price ?? 0.0);
                        baseItem.price.print = false;
                    }
        }
        for (const dsc of dscRows) {
            const dscItem = tmp.get(String(dsc.article));
            if (dscItem) {
                dscItem.dsc = dsc;
                dscItem.dsc.dflt = Number(dsc.price ?? 0.0);
                dscItem.dsc.print = false;
            }
        }

        for (const offer of offerRows) {
            const offerItem = tmp.get(String(offer.article));
            if (offerItem) {
                offerItem.offer = offer;
                offerItem.offer.dflt = Number(offer.price ?? 0.0);
                offerItem.offer.print = false;
            }
        }

        for (const bscSource of bscRows) {
            const bsc = Object.assign({}, bscSource, {bscprice: Math.round((bscSource.bscprice ?? 0) * 100) / 100 })
            // const bsc = Object.assign({}, bscSource, {bscprice: Number((bscSource.bscprice).toFixed(2))})
            const bscItem = tmp.get(String(bsc.article));
            if (bscItem) bscItem.bsc = bsc;
        }

        for (const stock of stockRows) {
            const stockItem = tmp.get(String(stock.itemid));
            if (stockItem) stockItem.stock = Math.round((stock.total ?? 0) * 100) / 100 ;
        }

        // Безпечна конвертація ітератора для Qt/QML та захист від null при сортуванні
        const source = Array.from(tmp.values()).sort((a, b) => {
            const aPath = SECTION_CACHE.get(a.pid)?.pathname || ""
            const bPath = SECTION_CACHE.get(b.pid)?.pathname || ""
            const aName = String(a.itemchar || "");
            const bName = String(b.itemchar || "");
            return aPath.localeCompare(bPath)
                || aName.localeCompare(bName);
        });

        if (source.length < 60000) {
            ROW_CACHE.push(...source);
        } else {
            for (let i = 0; i < source.length; i++) {
                ROW_CACHE.push(source[i]);
            }
        }
        // console.info("II:#39 price.js", JSON.stringify(ROW_CACHE))
    });
}

function isAllowed(row, flt) {
    if (!flt || flt === "") return true;
    return COMM.isAtclAllowed(ROW_CACHE[row], flt);
}

function filterData(model, filter = ''){
    model.clear();
    PROXY_ROW.length = 0;
    PROXY_SECTION.clear();
    const flt = (filter || "");
    const isFlt = (!!flt);
    if (isFlt){
        for ( let r =0; r < ROW_CACHE.length; ++r){
            // console.info("II: dcmview.js/filterData ", r,  JSON.stringify(ROW_CACHE[r]));
            if (isAllowed(r, flt) ){
                PROXY_SECTION.add(ROW_CACHE[r].pid)
                PROXY_ROW.push(r);
            }
        }
    } else {
        for (const k of SECTION_CACHE.keys()) {
            PROXY_SECTION.add(k);
        }
        ROW_CACHE.forEach((v,i) => PROXY_ROW.push(i));
    }

    populate(model)
}

function populate(model, page = 1) {
    if (!model) return;
    model.clear();

    const pageNum = Math.max(1, parseInt(page) || 1);
    const ofs = PAGE_CAPACITY * (pageNum - 1);
    const lim = Math.min(PROXY_ROW.length, PAGE_CAPACITY * pageNum);

    for (let r = ofs; r < lim; ++r) {
        const rowid = PROXY_ROW[r];
        if (rowid === undefined || rowid === null) continue;

        const row = ROW_CACHE[rowid];
        if (!row) continue;

        const bind = SECTION_CACHE.get(String(row.pid || ""));

        const priceObj = row.price;
        const dscObj   = row.dsc;
        const offerObj = row.offer;

        const dcm = {
            rowid: rowid,
            bind: bind ? String(bind.name || "") : "",
            id: String(row.id || ""),
            atcl: String(row.itemchar || ""),
            scancode: String(row.scancode || ""),
            qty: Number(priceObj?.qty || 1),
            stock: row.stock || 0,
            bsc: Number(row.bsc?.bscprice ?? 0.0),
            price: Number(priceObj?.price ?? 0.0),
            dsc: Number(dscObj?.price ?? 0.0),
            offer: Number(offerObj?.price ?? 0.0),
            priceChanged: priceObj ? (Number(priceObj.price) !== Number(priceObj.dflt)) : false,
            dscChanged:   dscObj   ? (Number(dscObj.price) !== Number(dscObj.dflt))     : false,
            offerChanged: offerObj ? (Number(offerObj.price) !== Number(offerObj.dflt)) : false,
            printPrice:   Boolean(priceObj?.print),
            printDsc:     Boolean(dscObj?.print),
            printOffer:   Boolean(offerObj?.print),
        };
        model.append(dcm);
    }
}

// ui{price, dsc, offer, printPrice, printDsc, printOffer}
function dataSync(ui, model, modelIndex){
    // console.info("II:#515 price.js", modelIndex, '\n', JSON.stringify(ui));
    if (!ui) return false;
    const idx = (modelIndex < model.count && modelIndex > -1) ? modelIndex : -1;
    if (idx < 0) return false;
    const modelRow = model.get(idx);
    const rowid = modelRow.rowid;
    const edited = ROW_CACHE[rowid];
    const articleId = edited.id;

    // console.info("II:#477 price.js", JSON.stringify(edited));
    if (!edited.price){
        edited.price = dummy_price(modelRow.atcl)
    }
    if (!edited.bsc){
        edited.bsc = dummy_bsc(modelRow.atcl, TRADE_ACNTNO)
    }
    if (ui.printPrice !== undefined) {
        edited.price.print = Boolean(ui.printPrice);
    }
    if (ui.price !== undefined && !isNaN(ui.price)) {
        if (edited.price.price !== Number(ui.price)){
            edited.price.price = Number(ui.price);
            edited.price.print = true;
        }
    }
    // if (!!ui.price) edited.price.price = ui.price;

    // if (ui.printPrice !== undefined) edited.price.print = ui.printPrice ;

    if (ui.dsc !== undefined && !isNaN(ui.dsc)) {
        const dscNum = Number(ui.dsc);
        if (!edited.dsc && dscNum > 0) {
            edited.dsc = dummy_dsc(articleId);
            edited.dsc.print = Boolean(dscNum);
        }
        if (edited.dsc) {
            if (ui.printDsc !== undefined) edited.dsc.print = Boolean(ui.printDsc);
            if (edited.dsc.price !== dscNum){
                edited.dsc.price = dscNum;
                edited.dsc.print = Boolean(dscNum);
            }

        }
    } else if (edited.dsc && ui.printDsc !== undefined) {
        edited.dsc.print = Boolean(ui.printDsc);
    }
    if (ui.offer !== undefined && !isNaN(ui.offer)) {
        const offerNum = Number(ui.offer);
        if (!edited.offer && offerNum > 0) {
            edited.offer = dummy_offer(articleId);
            edited.offer.print = Boolean(offerNum);
        }
        if (edited.offer) {
            if (ui.printOffer !== undefined) edited.offer.print = Boolean(ui.printOffer);
            if (edited.offer.price !== offerNum){
                edited.offer.price = offerNum;
                edited.offer.print = Boolean(offerNum);
            }
        }
    } else if (edited.offer && ui.printOffer !== undefined) {
        edited.offer.print = Boolean(ui.printOffer);
    }

    if (edited.price) {
            model.setProperty(idx, 'price', Number(edited.price.price || 0));
            model.setProperty(idx, 'priceChanged', edited.price.price !== edited.price.dflt);
            model.setProperty(idx, 'printPrice', Boolean(edited.price.print));
        }

    if (edited.dsc) {
        model.setProperty(idx, 'dsc', Number(edited.dsc.price || 0));
        model.setProperty(idx, 'dscChanged', edited.dsc.price !== edited.dsc.dflt);
        model.setProperty(idx, 'printDsc', Boolean(edited.dsc.print));
    }

    if (edited.offer) {
        model.setProperty(idx, 'offer', Number(edited.offer.price || 0));
        model.setProperty(idx, 'offerChanged', edited.offer.price !== edited.offer.dflt);
        model.setProperty(idx, 'printOffer', Boolean(edited.offer.print));
    }
}

function saveModifiedPrices(db) {
    if (!db) return Promise.reject(new Error("Missing DB"));

    const modifiedItems = [];

    for (let i = 0; i < ROW_CACHE.length; i++) {
        const row = ROW_CACHE[i];
        if (!row) continue;

        const isPriceMod = row.price && (Number(row.price.price) !== Number(row.price.dflt));
        const isDscMod   = row.dsc && (Number(row.dsc.price) !== Number(row.dsc.dflt));
        const isOfferMod = row.offer && (Number(row.offer.price) !== Number(row.offer.dflt));

        if (isPriceMod || isDscMod || isOfferMod) {
            modifiedItems.push({ row, isPriceMod, isDscMod, isOfferMod });
        }
    }

    // Якщо в БД нічого змінювати — одразу повертаємо список для друку
    if (modifiedItems.length === 0) {
        return Promise.resolve(0);
    }

    if (!db.dbTransaction()) {
        return Promise.reject(new Error("Не вдалося розпочати транзакцію SQLite"));
    }

    const now = new Date().toISOString().slice(0, 19);
    const queries = [];

    for (const item of modifiedItems) {
        const { row, isPriceMod, isDscMod, isOfferMod } = item;
        const articleId = String(row.id);

        // --- Таблиця "price" (Продаж: prbidask = -1) ---
        if (isPriceMod) {
            const pVal = Number(row.price.price);
            const qVal = Number(row.price.qty || 1);

            if (row.price.id > 0) {
                const sql = `UPDATE price SET price = ?, qtty = ?, pricetime = ? WHERE id = ?;`;
                queries.push(LibDb.updatePromise(db, sql, [pVal, qVal, now, row.price.id]));
            } else {
                const sql = `INSERT INTO price (item, prbidask, qtty, price, pricetime) VALUES (?, -1, ?, ?, ?);`;
                queries.push(
                    LibDb.insertPromise(db, sql, [articleId, qVal, pVal, now]).then(newId => {
                        if (newId > 0) row.price.id = newId;
                    })
                );
            }
        }

        // --- Таблиця "selldsc" ---
        if (isDscMod) {
            const dVal = Number(row.dsc.price);
            if (dVal <= 0) {
                queries.push(LibDb.updatePromise(db, `DELETE FROM selldsc WHERE article = ?;`, [articleId]));
            } else {
                const sql = `INSERT OR REPLACE INTO selldsc (article, price, pricetime) VALUES (?, ?, ?);`;
                queries.push(LibDb.updatePromise(db, sql, [articleId, dVal, now]));
            }
        }

        // --- Таблиця "selloffer" ---
        if (isOfferMod) {
            const oVal = Number(row.offer.price);
            const oQty = Number(row.offer.qty || 1);
            if (oVal <= 0) {
                queries.push(LibDb.updatePromise(db, `DELETE FROM selloffer WHERE article = ?;`, [articleId]));
            } else {
                const sql = `INSERT OR REPLACE INTO selloffer (article, qtty, price, pricetime) VALUES (?, ?, ?, ?);`;
                queries.push(LibDb.updatePromise(db, sql, [articleId, oQty, oVal, now]));
            }
        }
    }

    return Promise.all(queries)
        .then(() => {
            if (!db.dbCommit()) {
                throw new Error("Помилка фіксації транзакції (COMMIT)");
            }

            // Оновлюємо dflt у кеші, щоб скинути прапорці "змінено"
            for (const item of modifiedItems) {
                const { row, isPriceMod, isDscMod, isOfferMod } = item;
                if (isPriceMod) row.price.dflt = Number(row.price.price);
                if (isDscMod)   row.dsc.dflt   = Number(row.dsc.price);
                if (isOfferMod) row.offer.dflt = Number(row.offer.price);
            }

            return modifiedItems.length;
        })
        .catch(err => {
            db.dbRollback();
            console.error("EE: saveModifiedPrices rollback:", err);
            throw err;
        });
}

function printPricesQueue(){
    const baseQueue = [];
    const dscQueue = [];
    const offerQueue = [];
    for (const row of ROW_CACHE) {
        if (row.price && row.price.print) {
            const priceObj = formatPriceParts(row.price.price)
            if ( !priceObj.isZero ) {
                baseQueue.push({
                    articleId: row.id,
                    name: row.itemchar,
                    major: priceObj.major,
                    minor: priceObj.minor,
                    unitQty: row.qty,
                    unitName: row.unitchar,
                    printCount: 1,
                });
            }
        }
        if (row.dsc && row.dsc.print) {
            const dscObj = formatPriceParts(row.dsc.price)
            if ( !dscObj.isZero ) {
                dscQueue.push({
                    id: row.id,
                    atcl: row.itemchar,
                    scancode: row.scancode,
                    price: row.price.price,
                    dsc: row.dsc.price,
                    major: dscObj.major,
                    minor: dscObj.minor,
                    qty: row.qty,
                    unitname: row.unitchar,
                });
            }
        }
        if (row.offer && row.offer.print) {
            const offerObj = formatPriceParts(row.offer.price)
            if ( !offerObj.isZero ) {
                offerQueue.push({
                    id: row.id,
                    atcl: row.itemchar,
                    scancode: row.scancode,
                    price: row.price.price,
                    offer: row.offer.price,
                    major: offerObj.major,
                    minor: offerObj.minor,
                    qty: row.qty,
                    unitname: row.unitchar,
                });
            }
        }

    }

    // console.info("II:#1222 price.js",
    //              JSON.stringify(baseQueue), '\n',
    //              JSON.stringify(dscQueue), '\n',
    //              JSON.stringify(offerQueue));
    return { baseQueue: baseQueue, dscQueue: dscQueue, offerQueue: offerQueue };

}

function flushPrint(model, page = 1){
    if (!model) return;
    for (let item of ROW_CACHE){
        if (item.price) item.price.print = false;
        if (item.dsc) item.dsc.print = false;
        if (item.offer) item.offer.print = false;
    }
    populate(model, page);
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

