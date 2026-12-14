.import "./common.js" as COMM
.import "./dbAsync.js" as LibDb
.import "v147/config.js" as Conf
.import "v147/sqlAcnt.js" as LibAcnt
.import "v147/sqlBalance.js" as LibBal
.import "v147/sqlClient.js" as LibClient
.import "v147/sqlItem.js" as LibItem

const ROW_CACHE = []
const SECTION_CACHE = new Map();

function sectInfo(sect) {
    return SECTION_CACHE.get(String(sect || ""));
}

function load(db, mode) {
    if (!db) return Promise.reject("Missing DB");
    const balList = [];
    let mask = 0;
    let reverse =false;
    if (String(mode ?? "cash") === "cash"){
        mask = 3;
        balList.push("30");
    } else if (String(mode ?? "cash") === "debt"){
        mask = 3;
        balList.push(...["36", "38", "42"]);
        reverse = true;
    } else if (String(mode ?? "cash") === "trade"){
        mask = 3;
        balList.push("35");
        reverse = true;
    } else if (String(mode ?? "cash") === "stock"){
        mask = 4;
        balList.push("30");
    } else if (String(mode ?? "cash") === "trade_atcl"){
        mask = 4;
        balList.push("35");
        reverse = true;
    }
    if (!balList || balList.length < 1) return Promise.reject("Missing parameter");;

    const balCond = balList.map(v => ` acntno LIKE ? `).join(" OR ");
    const params = balList.map(v => `${v}%`);
    const parts = ["MAX(ABS(beginamnt), ABS(turndbt), ABS(turncdt)) > 0.0001"];

    if (Number(mask) < 4) {
        parts.push("(item IS NULL OR length(item) < 4)");
    }
    if (balCond) {
        parts.push(`(${balCond})`);
    }

    const condition = COMM.buildWhereClause(parts);
    const vsql = `${LibBal.SQL_STMT} ${condition}`;
    return LibDb.selectPromise(db, vsql, params)
    .then( source => {
        ROW_CACHE.length = 0;
        SECTION_CACHE.clear();
        for (let acnt of source){
          const code = acnt?.note || acnt?.balname || "";
          if (!SECTION_CACHE.has(code)) SECTION_CACHE.set(code, {"name": code});
          const item = LibItem.getItemById(db, acnt.itemid);
          // console.log(`ModelDrawer/load item=${JSON.stringify(item)}`)
          if (!(mask & (item?.mask || 0))) continue;
          const client = LibClient.client(db, acnt.clid);
          const total = reverse ? 0 - Number(acnt?.total || 0.0) : Number(acnt?.total || 0.0);
          const income = reverse ? 0 - Number(acnt?.income || 0.0) : Number(acnt?.income || 0.0);
          const outcome = reverse ? 0 - Number(acnt?.outcome || 0.0) : Number(acnt?.outcome || 0.0);
          const clnt = !!(acnt?.clid || "")? `${client?.name}[${acnt.clid}]` : "";
          const nameVal = (item?.itemchar || "???")
                      + ((acnt.acntno.startsWith(String(Conf.glDepoPrefix || "")) || acnt.acntno.startsWith(String(Conf.glInitPrefix || ""))) ? ` ${(acnt?.note || "")}` : "")
                      + (!!(acnt?.clid || "")? `${client?.name}[${acnt.clid}]` : "");
          const rowData = {
              "bind": code,
              "name": nameVal,
              "subname":`[${acnt?.acntno || ""}][${ item?.id || ""}] ${ item?.itemname || ""}`,
              "total": total,
              "income": income,
              "outcome": outcome,
              "key": item?.id || "",
              "prec": item?.unitprec ?? 2,
              "scan": item?.scancode || "",
              "totaleq": 0,
              "clid": acnt?.clid || "",
              "clchar": client?.name || "",
              "acntno": acnt?.acntno || "",
              "mask": item?.mask || 0,
              "so": item?.itemnote || "",
          };
          ROW_CACHE.push(rowData);
          // console.log(`drawer.js/load source=${JSON.stringify(source)}`)
        }

        ROW_CACHE.sort((a,b) => {
                   const compBind = (a.acntno || "").localeCompare(b.acntno || "");
                   if (compBind !== 0) return compBind;

                   const maskA = Number(a.mask);
                   const maskB = Number(b.mask);
                   if (!isNaN(maskA) && !isNaN(maskB) && maskA !== maskB) {
                       return maskA - maskB;
                   }

                   const numA = Number(a.so);
                   const numB = Number(b.so);
                   if (!isNaN(numA) && !isNaN(numB) && numA !== numB) {
                       return numA - numB;
                   }
                   const compSo = (a.so || "").localeCompare(b.so || "");
                   if (compSo !== 0) return compSo;

                   return (a.acntno || "").localeCompare(b.acntno || "");
               });
        })
}

function loadProfit(db) {
    if (!db) return Promise.reject("Missing DB");
    const mask = 3;
    const reverse = true;

    const parts = ["MAX(ABS(beginamnt), ABS(turndbt), ABS(turncdt)) > 1"];
    parts.push("acntno LIKE ? ");
    const params = [`${Conf.TRADE_RESULT_PREFIX}.%`];
    const condition = COMM.buildWhereClause(parts);
    const vsql = `${LibBal.SQL_STMT} ${condition}`;
    return LibDb.selectPromise(db, vsql, params)
    .then( source => {
        ROW_CACHE.length = 0;
        SECTION_CACHE.clear();
              let testSum = 0.0;
            for (let acnt of source){
              const [prefix, code, suffix] = acnt.acntno.split(/\.|\//);
                  // console.info("II: drawer.js/loadProfit", code, acnt.acntno, acnt.total);
                testSum -= Number(acnt.total || 0);
              if (SECTION_CACHE.has(code)) {
                  const mapAcnt = SECTION_CACHE.get(code);
                  mapAcnt.total -= Number(acnt.total || 0);
                  // SECTION_CACHE.set(code, mapAcnt);
              } else {
                  const balAcnt = LibAcnt.acntbal(db, code);
                  // console.info(`II: drawer.js/loadProfit#823 ${JSON.stringify(balAcnt)}`);
                  SECTION_CACHE.set(code,
                                    { name: balAcnt?.note || balAcnt?.name || "", total: 0 - Number(acnt.total || 0)});
                  // SECTION_CACHE.set(code, {"name":code, "total": 0 - Number(acnt.total || 0)});
              }

              const item = LibItem.getItemById(db, (suffix || ""));
              const total = (reverse ? -1 : 1) * Number(acnt?.total || 0.0);
              const income = (reverse ? -1 : 1) * Number(acnt?.income || 0.0);
              const outcome = (reverse ? -1 : 1) * Number(acnt?.outcome || 0.0);

              const rowData = {
                  "bind": code || "",
                  "name": item?.itemchar || "",
                  "subname":`[${ item?.id || ""}] ${ item?.itemname || ""}`,
                  "total": total,
                  "income": income,
                  "outcome": outcome,
                  "key": item?.id || "",
                  "prec": item?.unitprec ?? 2,
                  "scan": item?.scancode || "",
                  "totaleq": 0,
                  "clid": "",
                  "clchar": "",
                  "acntno": acnt?.acntno || "",
                  "mask": item?.mask || 0,
                  "so": item?.itemnote || "",
              };
              ROW_CACHE.push(rowData);
            }
              // console.info("II: drawer.js#41t SUM", testSum);
            ROW_CACHE.sort((a,b) => {
                     const maskSort = (Number(a.mask) === 2 && Number(b.mask) === 2)
                     ?  (a.so || "").localeCompare(b.so || "") : 0;
                     return (a.bind || "").localeCompare(b.bind || "")
                     || (Number(a.mask) - Number(b.mask))
                     || maskSort
                   || (Number(b.total) - Number(a.total))
                   ;
                 });

              const t = SECTION_CACHE.values();
              for (const v of t) console.info("II: drawer.js#98wh SUM", testSum, JSON.stringify(v));
        });

//     ROW_CACHE.length = 0;
//     SECTION_CACHE.clear();
//     const bal = `${Conf.TRADE_RESULT_PREFIX}.`;
//     const source = LibBal.balBalance(db, bal) || [];
//     // const acntMap = new Map();
// // console.info(`II: drawer.js/loadProfit ${JSON.stringify([...SECTION_CACHE.entries()])}`)
//     // sortData();
//     filterData(model)
//     return;
}

function isAllowed(row, flt) {
    if (!row) return false;
    if (!flt || flt === "") return true;

    const filterLower = flt.trim().toLowerCase();
    const scancodeStr = String(row.scan || "").toLowerCase();
    const charStr = String(row.name || "").toLowerCase();
    const nameStr = String(row.subname || "").toLowerCase();
    const clStr = String(row.clchar || "").toLowerCase();

    // console.log(`ModelDrawer/isAllowed flt=${filterLower} name=${charStr}`)
    return (row.acntno === flt
            || row.clid === flt
            || scancodeStr.includes(filterLower)
            || charStr.includes(filterLower)
            || nameStr.includes(filterLower)
            || clStr.includes(filterLower));
}


function filterData(model, flt =""){

    for ( let r =0; r < ROW_CACHE.length; ++r){
        if (flt === undefined || flt === "" || isAllowed(ROW_CACHE[r], flt) ){
            ROW_CACHE[r].flt = true;
        } else  { ROW_CACHE[r].flt = false; }
    }

    populate(model)
}

function populate(model){
    model.clear();

    for (let ofs = 0; ofs < ROW_CACHE.length; ++ofs) {
        if (!ROW_CACHE[ofs].flt) continue;
        model.append(ROW_CACHE[ofs]);
    }
}


