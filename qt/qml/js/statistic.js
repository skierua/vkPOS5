.import "common.js" as COMM
.import "dbAsync.js" as LibDb
.import "v147/config.js" as Conf
.import "v147/sqlBind.js" as LibBind
.import "v147/sqlItem.js" as LibItem

const ROW_CACHE = [];
const PROXY_ROW = [];
const SECTION_CACHE = new Map();
const FOLDER_CACHE = new Map();
const ATCL_CACHE = new Map();
const PAGE_CAPACITY = 40;
const MONTH_COUNT = 6;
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

function load(db, tm) {
    if (!db) return Promise.reject(new Error("Missing DB"));
    const base = (tm instanceof Date) ? new Date(tm.getTime()) : new Date(tm);

    if (Number.isNaN(base.getTime())) {
        return Promise.reject(new Error("Invalid tm date value"));
    }

    const year = base.getFullYear();
    const month = base.getMonth(); // 0-indexed (0 = Jan, 11 = Dec)

    const dateFinish = new Date(year, month + 1, 1);
    const finishISO = COMM.toIsoDate(dateFinish);
    // 1st of 3 months before tm's month
    const dateStart = new Date(year, month - MONTH_COUNT + 1, 1);
    const startISO = COMM.toIsoDate(dateStart);
    GRAND_TOTAL.push({name: "total", amnt: 0.0});
    for (let m =0; m < MONTH_COUNT; ++m){
        const d = new Date(year, month - m, 1);
        GRAND_TOTAL.push({name: COMM.monthFromDate(d), amnt: 0.0});
    }

    const cond = [`acntcdt LIKE ? `];
    const params = [`${Conf.TRADE_RESULT_PREFIX}.%`];
    cond.push("dcmnote LIKE ? ")
    params.push(`%reval%`)
    cond.push("dcmtime > ? ")
    params.push(startISO)
    cond.push("dcmtime < ? ")
    params.push(finishISO)
    const condStr = COMM.buildWhereClause(cond);
    const vsql = LibBind.selStmt(true);
    return Promise.all([
                           // LibDb.selectPromise(db, `${vsql} ${condStr} LIMIT 100`, params),
                           LibDb.selectPromise(db, `${vsql} ${condStr}`, params),
                           LibDb.selectPromise(db, LibItem.FOLDER_SQL_STMT),
                       ])
    .then( ([source, folderRows]) => {
        // console.log("statistic.js#366t ", JSON.stringify(source));
        PROXY_ROW.length = 0;
        ROW_CACHE.length = 0;
              populateFolders(folderRows);
              let testAmnt = 0.0;
        const tmp = new Map();
        for (const dcm of source){
                  testAmnt += Number(dcm.amount ?? 0.0);
                const keyVal = String(dcm.acntcdt ?? "");
                if (!tmp.has(keyVal)){
                    const [prefix, tradeAcnt, atcl] = keyVal.split(/\.|\//);
                    if (!ATCL_CACHE.has(atcl)){
                        const crntItem = LibItem.getItemById(db, atcl);
                        ATCL_CACHE.set(String(crntItem.id), crntItem)
                    }

                    const arr = Array(GRAND_TOTAL.length).fill(0.0);
                    tmp.set(keyVal, {
                               tradeAcnt: tradeAcnt,
                                atclid: atcl,
                                // pid: dcm.pid,
                                agrTotal: arr,
                                dcmtime: dcm.dcmtime
                            })
                }

                const diff = COMM.monthDiff(dcm.dcmtime, dateFinish)
                // console.log("statistic.js#51r ",
                //             // dcm.amount,
                //             MONTH_COUNT,
                //             diff,
                //             dcm.dcmtime.substring(0,10),
                //             finishISO.substring(0,10),
                //             startISO.substring(0,10)
                //             );
                const tmpVal = tmp.get(keyVal);
                tmpVal.agrTotal[0] += Number(dcm.amount ?? 0.0);
                tmpVal.agrTotal[diff] += Number(dcm.amount ?? 0.0);
        }
        if (tmp.size < 60000) {
            ROW_CACHE.push(...tmp.values());
        } else {
            for (const v of tmp.values()) {
                ROW_CACHE.push(v);
            }
        }
    });

}

function isAllowed(atclid, flt) {
    if (!flt || flt === "") return true;
    const atcl = ATCL_CACHE.get(String(atclid ?? ""));
    if (atcl) return COMM.isAtclAllowed(atcl, flt);
    return false;
}

function filterData(model, filter = ''){
    model.clear();
    PROXY_ROW.length = 0;
    GRAND_TOTAL.forEach( v => v.amnt = 0.0 );
    SECTION_CACHE.clear();
    const flt = (filter || "");
    const isFlt = (!!flt);
    const source = [];
    const crntDate = new Date();
    const testRow = ROW_CACHE.reduce((sum, item) => sum + Number(item.agrTotal[0]), 0);
// console.log("statistic.js#5t2 FILTERtestAmnt", testRow, JSON.stringify(GRAND_TOTAL));
    let testAmnt = 0.0;
    ROW_CACHE.forEach((v, r) => {
              testAmnt += Number(v.amount || 0);
            if (!isFlt || isAllowed(v.atclid, flt)) {
                source.push(r);

                              const diff = COMM.monthDiff(v.dcmtime, crntDate);
                              const atcl = ATCL_CACHE.get(v.atclid);
                              const sectKey = v.tradeAcnt + "/" + atcl.pid;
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
              const aFolder = SECTION_CACHE.get(String(aAtcl.pid ?? ""));
              const bFolder = SECTION_CACHE.get(String(bAtcl.pid ?? ""));
            const aTotal = aObj.agrTotal[0] //Math.abs(aObj.agrTotal[0]);
            const bTotal = bObj.agrTotal[0] //Math.abs(bObj.agrTotal[0]);
            return 0
              // || (bFolder.secTotal[0] - aFolder.secTotal[0])
              || (aAtcl.pathname.localeCompare(bAtcl.pathname))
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
        // console.log("statistic.js#26y", JSON.stringify(atcl))
        // console.log("statistic.js#26y", amntList.length, JSON.stringify(amntList))
        const row = {
            bind: sectKey,
            itemid: sourceRow.atclid || "",
            itemchar: atcl?.itemchar || "N/A",
            total: sourceRow.agrTotal[0] || 0.0,
            amntListJson: JSON.stringify(amntList),
        }
        model.append(row);    }
}


