.import "common.js" as COMM
.import "dbAsync.js" as LibDb
.import "v147/config.js" as Conf
.import "v147/sqlAcnt.js" as LibAcnt
.import "v147/sqlBalance.js" as LibBal
.import "v147/sqlBind.js" as LibBind
.import "v147/sqlItem.js" as LibItem

const ROW_CACHE = [];
const PROXY_ROW = [];
const TRADE_ACNT_ROW = [];
const SECTION_CACHE = new Map();
const FOLDER_CACHE = new Map();
const ATCL_CACHE = new Map();
const TRADE_REMAIN_CACHE = new Map(); // key = acnt:string/atcl:string
const PAGE_CAPACITY = 40;
const GRAND_TOTAL = []; // {name: string, amnt: real}


function sectInfo(sect) {
    const [tradeAcnt, pid] = sect.split('/');

    const folder = FOLDER_CACHE.get(String(pid || ""));
    const sectTotal = SECTION_CACHE.get(sect);
    // console.log("statistic.js#32e ",tradeAcnt, pid, JSON.stringify(folder));
    if (!folder) return null;
    return {
        id: folder.id,
        name: folder.name,
        sectTotal: sectTotal
    }
}

function populateFolders(resp){
    FOLDER_CACHE.clear();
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
                    const arr = Array(GRAND_TOTAL.length).fill(0.0);
                    folder.secTotal = arr;
      });
    tmp.forEach((folder, id) =>
                {if (folder.pathid.startsWith(rootPath)) FOLDER_CACHE.set(id, folder)});
}

/*
  * mode:string - profit* | amnt | eq
  */
function load(db, sta, fin, mode) {
    if (!db) return Promise.reject(new Error("Missing DB"));
    if (!(sta instanceof Date ) || !(sta instanceof Date ))
         return Promise.reject(new Error("Date parameter error"));
    const modeVal = mode ?? "profit";

    const year = fin.getUTCFullYear();
    const month = fin.getUTCMonth(); // 0-indexed (0 = Jan, 11 = Dec)

    const staISO = COMM.toIsoDate(sta);
    const finISO = COMM.toIsoDate(fin);
    const monthDiff = (fin.getFullYear() - sta.getFullYear()) * 12 + (fin.getMonth() - sta.getMonth());

    GRAND_TOTAL.length = 0;
    GRAND_TOTAL.push({name: "total", amnt: 0.0});
    for (let m =0; m < monthDiff; ++m){
        const d = new Date(0);
        d.setUTCFullYear(year, month - m - 1, 1);
        d.setUTCHours(0, 0, 0, 0);
        GRAND_TOTAL.push({name: COMM.monthFromDate(d), amnt: 0.0});
    }
    // console.log("statistic.js#78o",
    //             mode, modeVal,
    //             // year, month,
    //             // monthDiff,
    //             staISO,  //.substring(0,10),
    //             finISO,  //.split('T')[0],
    //             );

    const cond = [];
    const params = [];
    if (mode === "amnt" || mode === "eq"){
        cond.push("acntcdt LIKE ? ");
        params.push(`${Conf.TRADE_ACNT_PREFIX}%`);
        cond.push("dcmtype = ? ")
        params.push(`trade:sell`)
    } else {
        cond.push("acntcdt LIKE ? ");
        params.push(`${Conf.TRADE_RESULT_PREFIX}.%`);
        cond.push("dcmnote LIKE ? ")
        params.push(`%reval%`)
    }

    cond.push("dcmtime > ? ")
    params.push(staISO)
    cond.push("dcmtime < ? ")
    params.push(finISO)
    const condStr = COMM.buildWhereClause(cond);
    const vsql = LibBind.selStmt(true);
    // console.log("statistic.js#02j ", `${vsql} ${condStr}`, JSON.stringify(params));

    const condTrade = [`acntno LIKE ? `];
    const paramsTrade = [`${Conf.TRADE_ACNT_PREFIX}%`];
    condTrade.push("mask != ?");
    paramsTrade.push(0);
    const condTradeStr = COMM.buildWhereClause(condTrade);
    const condRemain = [`acntno LIKE ? `];
    const paramsRemain = [`${Conf.TRADE_ACNT_PREFIX}%`];
    // condRemain.push( "total != 0" );
    const condRemainStr = COMM.buildWhereClause(condRemain);
    return Promise.all([
                           // LibDb.selectPromise(db, `${vsql} ${condStr} LIMIT 100`, params),
                           LibDb.selectPromise(db, `${vsql} ${condStr}`, params),
                           LibDb.selectPromise(db, LibItem.FOLDER_SQL_STMT),
                           LibDb.selectPromise(db, `${LibAcnt.SQL_ACNT_STMT} ${condTradeStr}`, paramsTrade),
                           LibDb.selectPromise(db, `${LibBal.SQL_AMNT_STMT} ${condRemainStr}`, paramsRemain),
                       ])
    .then( ([source, folderRows, tradeRows, remainRows]) => {
        // console.log("statistic.js#366t ", JSON.stringify(source));
        PROXY_ROW.length = 0;
        ROW_CACHE.length = 0;
        TRADE_ACNT_ROW.length = 0;
        populateFolders(folderRows);
        // let testAmnt = 0.0;
        const tmp = new Map();
        for (const dcm of source){
                  // testAmnt += Number(dcm.amount ?? 0.0);
                  let tradeAcnt = "";
                  let atcl = "";

                  if (modeVal === "profit") {
                      const parts = String(dcm?.acntcdt || "").split(/[./]/);
                      tradeAcnt = String(parts[1] ?? "");
                      atcl = String(parts[2] ?? "");
                  } else {
                      tradeAcnt = String(dcm?.acntcdt ?? "");
                      atcl = String(dcm?.itemid ?? "").replace(/^'+|'+$/g, "");;
                  }
                  const keyVal = `${tradeAcnt}/${atcl}`
                if (!tmp.has(keyVal)){
                      if (!ATCL_CACHE.has(atcl)){
                          const crntItem = LibItem.getItemById(db, atcl);
                          ATCL_CACHE.set(String(crntItem.id), crntItem)
                          if (!crntItem.id) console.log("statistic.js#112 missing", atcl, JSON.stringify(dcm))
                      }

                    const arr = Array(GRAND_TOTAL.length).fill(0.0);
                    tmp.set(keyVal, {
                               tradeAcnt: tradeAcnt,
                                atclid: atcl,
                                agrTotal: arr,
                                dcmtime: dcm.dcmtime
                            })
                }

                const diff = COMM.monthDiff(dcm.dcmtime, fin)
                // console.log("statistic.js#51r ",
                //             // dcm.amount,
                //             diff,
                //             dcm.dcmtime.substring(0,10),
                //             finISO.substring(0,10),
                //             staISO.substring(0,10)
                //             );
                const tmpVal = tmp.get(keyVal);
                if (modeVal === "profit"){
                    tmpVal.agrTotal[0] += Number(dcm.amount ?? 0.0);
                    tmpVal.agrTotal[diff] += Number(dcm.amount ?? 0.0);
                } else if (modeVal === "amnt"){
                    tmpVal.agrTotal[0] -= Number(dcm.amount ?? 0.0);
                    tmpVal.agrTotal[diff] -= Number(dcm.amount ?? 0.0);
                } else if (modeVal === "eq"){
                    tmpVal.agrTotal[0] -= (Number(dcm.eqamount ?? 0.0) + Number(dcm.discount ?? 0.0));
                    tmpVal.agrTotal[diff] -= (Number(dcm.eqamount ?? 0.0) + Number(dcm.discount ?? 0.0));
                }

        }
        for (const trade of tradeRows){
            const row = Object.assign({}, {id: trade.acntno, name: (trade.note || trade.acntno), code: "tradeAcnt"});
            TRADE_ACNT_ROW.push(row)
        }

        TRADE_REMAIN_CACHE.clear();
        for (const remain of remainRows){
            const key = String(remain.acntno || "") + "/" + String(remain.itemid || "");
            const remainAtcl = ATCL_CACHE.get(String(remain.itemid || ""));
            TRADE_REMAIN_CACHE.set(key, 0 - Number(remain.total));
          }
        // TRADE_REMAIN_CACHE.forEach(v => console.log("statistic.js#76g ", JSON.stringify(v)))
        if (tmp.size < 60000) {
            ROW_CACHE.push(...tmp.values());
        } else {
            for (const v of tmp.values()) {
                ROW_CACHE.push(v);
            }
        }
        // ROW_CACHE.forEach((v,r) => {if (r < 10) console.log("statistic.js#223 ", JSON.stringify(v))})
        // return Promise.resolve();
    });

}

function isAllowed(atclid, flt) {
    if (!flt || flt === "") return true;
    const atcl = ATCL_CACHE.get(String(atclid ?? ""));
    if (atcl) return COMM.isAtclAllowed(atcl, flt);
    return false;
}

function filterData(model, filter = '', showSection, tradeAcnt){
    model.clear();
    PROXY_ROW.length = 0;
    GRAND_TOTAL.forEach( v => v.amnt = 0.0 );
    SECTION_CACHE.clear();
    const tradeAcntVal = tradeAcnt ?? (TRADE_ACNT_ROW.length
                        ? TRADE_ACNT_ROW[0].id : "");
    const flt = (filter || "");
    const isFlt = (!!flt);
    const source = [];
    const crntDate = new Date();
    const testRow = ROW_CACHE.reduce((sum, item) => sum + Number(item.agrTotal[0]), 0);
// console.log("statistic.js#5t2 FILTERtestAmnt", testRow, JSON.stringify(GRAND_TOTAL));
    let testAmnt = 0.0;
    ROW_CACHE.forEach((v, r) => {
            testAmnt += Number(v.amount || 0);
            // if (tradeAcntVal && !v.tradeAcnt.startsWith(tradeAcntVal)) continue;
            if (!isFlt || isAllowed(v.atclid, flt)) {
                source.push(r);

                              const diff = COMM.monthDiff(v.dcmtime, crntDate);
                              const atcl = ATCL_CACHE.get(String(v.atclid));
                              if (!atcl) console.log("statistic.js#8u missing", v.atclid)
                              const sectKey = v.tradeAcnt + "/" + (atcl?.pid ?? "");
                              if (!SECTION_CACHE.has(sectKey)){
                                  const arr = Array(GRAND_TOTAL.length).fill(0.0);
                                  SECTION_CACHE.set(sectKey, arr)
                              }

                              const folder = SECTION_CACHE.get(sectKey);
                              // console.info("II:#223 statistic.js ALLOWED", diff, atcl.id, atcl.pid);
                              if (!!folder){
                                  v.agrTotal.forEach((v, r) => {
                                                         folder[r] += v;
                                                         GRAND_TOTAL[r].amnt += v;
                                                     });
                              }
            }
        });
    // console.info("II:#882 article.js/filterData", "111",  source.length);
    const sorted = source
    .sort((a, b) => {
            const aObj = ROW_CACHE[a];
            const bObj = ROW_CACHE[b];
              const aAtcl = ATCL_CACHE.get(aObj.atclid);
              const bAtcl = ATCL_CACHE.get(bObj.atclid);
              const aKey = String(aObj.tradeAcnt ?? "") + "/" + String(aAtcl.pid ?? "")
              const bKey = String(bObj.tradeAcnt ?? "") + "/" + String(bAtcl.pid ?? "")
              const aSect = SECTION_CACHE.get(aKey);
              const bSect = SECTION_CACHE.get(bKey);
            const aTotal = aObj.agrTotal[0] //Math.abs(aObj.agrTotal[0]);
            const bTotal = bObj.agrTotal[0] //Math.abs(bObj.agrTotal[0]);
            return 0
              || ((showSection ?? true) ? (bSect[0] - aSect[0]) : 0)
              || ((showSection ?? true) ? (aAtcl.pathname.localeCompare(bAtcl.pathname)) : 0)
              || (bTotal - aTotal);
    });

    if (sorted.length < 60000) {
        PROXY_ROW.push(...sorted);
    } else {
        for (let i = 0; i < sorted.length; i++) {
            PROXY_ROW.push(sorted[i]);
        }
    }
    return populate(model)
}

function populate(model, page =1){
    // console.info(`II: balance.js/populate page=${page}`)
    model.clear();

    const pageNum = Number(page);
    const startIndex = (pageNum < 2) ? 0 : (pageNum - 1) * PAGE_CAPACITY;
    let endIndex = pageNum * PAGE_CAPACITY;

    for (let offset = startIndex; offset < PROXY_ROW.length && offset < endIndex; ++offset) {
        const sourceRow = ROW_CACHE[PROXY_ROW[offset]];
        if (!sourceRow) continue;
        const atcl = ATCL_CACHE.get(String(sourceRow.atclid ?? ""));
        const amntList = sourceRow.agrTotal.slice(1);
        const sectKey = (sourceRow.tradeAcnt || "") + "/" + (atcl.pid ?? "");
        // console.log("statistic.js#26y", amntList.length, JSON.stringify(amntList))
        const remKey = String(sourceRow.tradeAcnt ?? "") + "/" + String(sourceRow.atclid ?? "")
        const remain = TRADE_REMAIN_CACHE.get(remKey);
        // console.log("statistic.js#35t", remKey, JSON.stringify(remain))
        const row = {
            bind: sectKey,
            itemid: sourceRow.atclid || "",
            itemchar: atcl?.itemchar || "N/A",
            remain: Number(remain ?? 0),
            prec: parseInt(atcl?.unitprec ?? 0),
            total: sourceRow.agrTotal[0] || 0.0,
            amntListJson: JSON.stringify(amntList),
        }
        model.append(row);    }
}


