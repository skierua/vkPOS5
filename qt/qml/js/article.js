.import "common.js" as COMM
.import "./dbAsync.js" as LibDb
.import "v147/sqlItem.js" as LibItem

const ROW_CACHE = []
const PROXY_ROW = [];
const FOLDERS_CACHE = new Map();    // FOLDERS
const PROXY_FOLDERS = new Set();

// const FOLDERS = new Map();
const UNITS = new Map();
let ROOT_ID = "";

const dummy_folder = () => {
    return {id:"",pid:"",name:"",mask:4,unitid:"pc",pathid:"/",pathname:"",deep:0};
}

function load(db){
    if (!db) return Promise.reject(new Error("Missing DB"));
    return Promise.all([
        LibDb.selectPromise(db, LibItem.FOLDER_SQL_STMT),
        LibDb.selectPromise(db, LibItem.SQL_STMT + ' WHERE folder = 0 AND (itemmask & 4)'),  // LIMIT 20
        LibDb.selectPromise(db, LibItem.UNIT_SQL_STMT),
    ])
    .then(([folderRows, itemRows, unitRows]) =>{
              ROW_CACHE.length = 0;
              UNITS.clear();
              populateFolders(folderRows);
              for (const atcl of itemRows){

              }
            const source = itemRows
                .map(v => {
                     const path = FOLDERS_CACHE.get(String(v.pid)) || dummy_folder();
                     return Object.assign({}, v, {pathname: path.pathname, deep: path.deep + 1});
                })
            unitRows.forEach(u => UNITS.set(u.id, u))
            if (source.length < 60000) {
              ROW_CACHE.push(...source);
            } else {
              for (let i = 0; i < source.length; i++) {
                  ROW_CACHE.push(source[i]);
              }
            }
              // console.info("II:#028w article.js/loadT", JSON.stringify(ROW_CACHE));

          })

}

function isAllowed(atcl, flt) {

    // return true;


    if (!flt || flt === "") return true;
    return COMM.isAtclAllowed(atcl, flt);
}


function filterData(model, filter = ''){
    model.clear();
    PROXY_ROW.length = 0;
    PROXY_FOLDERS.clear();
    const flt = (filter || "");
    const isFlt = (!!flt);
    const source = [];
    ROW_CACHE.forEach((atcl, r) => {
              if (isAllowed(atcl, flt) ) source.push(`atcl ${r}`);
          });
    const pidSet = new Set();
    source.forEach((v) => {
                       const rowId = v.split(" ")[1];
                       const atclObj = ROW_CACHE[rowId] || null;
                       if (atclObj && !PROXY_FOLDERS.has(atclObj.pid)){
                           const pathStr = FOLDERS_CACHE.get(atclObj.pid)?.pathid || ""
                           if(!!filter) {
                               const pathList = pathStr.split("/").filter(Boolean);
                               pathList.forEach( p => PROXY_FOLDERS.add(p));
                           }
                       }
                   });
    // console.info("II:#882 article.js/filterData", JSON.stringify(source));
    if(!filter) {
        // PROXY_FOLDERS.add(...FOLDERS_CACHE.keys());
        for (const key of FOLDERS_CACHE.keys()) {
            PROXY_FOLDERS.add(key);
        }   }

    PROXY_FOLDERS.forEach( v => {
                       const folder = FOLDERS_CACHE.get(v)
                       if (folder) {
                           source.push(`folder ${v}`);
                       }
                   })
    // console.info("II:#882 article.js/filterData", "111",  source.length, folderSource.length);
    const sorted = source.sort((a, b) => {
        // const aId = a.split(" ")[1];
        const aIsFolder = a.startsWith('folder');
        // const bId = b.split(" ")[1];
        const bIsFolder = b.startsWith('folder');
        // const aObj = (aIsFolder ? FOLDERS_CACHE.get(aId) : ROW_CACHE[aId]) || null;
        // const bObj = (bIsFolder ? FOLDERS_CACHE.get(bId) : ROW_CACHE[bId]) || null;
                                   const aObj = getProxyItem(a);
                                   const bObj = getProxyItem(b);
                                   const aStr = aObj.pathname + (aIsFolder ? "" : aObj.itemchar);
                                   const bStr = bObj.pathname + (bIsFolder ? "" : bObj.itemchar);
                                   // const aStr = aObj.pathname + (aObj.itemchar);
                                   // const bStr = bObj.pathname + (bObj.itemchar);
                                   return aStr.localeCompare(bStr);
        // return aObj.pathname.localeCompare(bObj.pathname)
        //     || aObj.itemchar.localeCompare(bObj.itemchar);
    });

    if (sorted.length < 60000) {
        PROXY_ROW.push(...sorted);
    } else {
        for (let i = 0; i < sorted.length; i++) {
            PROXY_ROW.push(sorted[i]);
        }
    }
    // PROXY_ROW.forEach((v,r) => {
    //                       if (r < 200)
    //                       console.info("II:#7271 article.js/filterData", JSON.stringify(getProxyItem(v).pathname), JSON.stringify(getProxyItem(v).itemchar));
    //                   });
    return populate(model)
}

function old_populateFolders(rows) {
    FOLDERS_CACHE.clear();

    // Створюємо індексну мапу для миттєвого доступу до папок за O(1)
    const folderMap = rows.reduce((map, row) => {
        map[row.id] = row;
        return map;
    }, {});

    // Збираємо повні шляхи для кожної папки
    for (let i = 0; i < rows.length; ++i) {
        const current = rows[i];
        let vpid = current.pid;
        let vpathid = "/";
        let vpathname = "/";

        let depthLimit = 0;

        while (vpid !== "" && depthLimit < 10) {
            const parent = folderMap[vpid];
            if (!parent) break;

            vpathid = "/" + parent.id + vpathid;
            vpathname = "/" + parent.itemchar + vpathname;
            vpid = parent.pid;

            depthLimit++; // Страхує касу від зациклення при пошкодженні зв'язків у SQLite
        }
        FOLDERS_CACHE.set(current.id,
            {
                id: current.id,
                pid: current.pid,
                itemchar: current.itemchar,
                itemname: current.itemname,
                itemnote: current.itemnote,
                mask: current.mask,
                unitid: current.unitid,
                pathid: vpathid,
                pathname: vpathname,
            });
    }
    FOLDERS_CACHE.forEach(v =>  console.info("II:#424r3 article.js/filterData", JSON.stringify(v))
                      );
}

function populateFolders(folderRows){
    FOLDERS_CACHE.clear();
    let rootPath = "/";
    for (const vv of folderRows){
      if (!vv.pid && vv.mask === 4){
          rootPath += vv.id;
          break;
      }
    }
    const tmp = new Map();
    for (const v of folderRows)
        tmp.set(v.id,
                {id: v.id,
                    pid:v.pid,
                    itemchar: v.itemchar,
                    itemname: v.itemname,
                    itemnote: v.itemnote,
                    mask: v.mask,
                    unitid: v.unitid });
    tmp.forEach((folder, id) => {
          let current = folder;
          let pathIds = [];
          let pathNames = [];

          while (current) {
              pathIds.unshift(current.id);
              pathNames.unshift(current.itemchar);
              current = tmp.get(current.pid);
          }

          folder.pathid = "/" + pathIds.join("/") + "/";
          folder.pathname = pathNames.join(" ➔ "); //pathNames.slice(1).join(" ➔ ");
        folder.deep = pathIds.length -1;
      });
    tmp.forEach((folder, id) =>
                {if (folder.pathid.startsWith(rootPath)) FOLDERS_CACHE.set(id, folder)});
    // FOLDERS_CACHE.forEach(v => console.log("#738 article.js ", JSON.stringify(v)));
}

/*
function populate(model) {
    if (!model) return;
    model.clear();

    // Ініціалізуємо стан expanded лише один раз, якщо він ще не заданий
    FOLDERS_CACHE.forEach((v) => {
        if (v.expanded === undefined) {
            v.expanded = (v.deep === 0);
        }
    });

    let excludePath = "";

    PROXY_ROW.forEach((v) => {
        const idPart = v.split(" ");
        const isFolder = idPart[0].startsWith('folder');
        const rowObj = getItem(idPart[1], isFolder);
        if (!rowObj) return;

        const currentPath = String(rowObj.pathid || "");

        // 1. Якщо ми зараз всередині згорнутої гілки
        if (excludePath !== "") {
            // Перевіряємо, чи належить поточний елемент (папка або товар) до згорнутої гілки
            const isChildOfExcluded = isFolder
                ? currentPath.startsWith(excludePath + "/")
                : (currentPath === excludePath || currentPath.startsWith(excludePath + "/"));

            if (isChildOfExcluded) {
                return; // Пропускаємо прихований елемент
            } else {
                // Ми вийшли за межі згорнутої гілки — скидаємо фільтр
                excludePath = "";
            }
        }

        // 2. Якщо це згорнута папка — сама папка показується, але її вміст ховаємо
        if (isFolder && !rowObj.expanded) {
            excludePath = currentPath;
        }

        // 3. Додаємо видимий елемент у модель
        model.append({
            id: rowObj.id,
            pid: rowObj.pid,
            folder: isFolder,
            expanded: isFolder ? Boolean(rowObj.expanded) : false,
            itemchar: rowObj.itemchar || "",
            itemname: rowObj.itemname || "",
            itemnote: rowObj.itemnote || "",
            scancode: rowObj.scancode || "",
            unitchar: rowObj.unitchar || "",
            unitid: rowObj.unitid ?? "",
            deep: rowObj.deep ?? 0
        });
    });
}

// Функція для кліку по папці у QML (розгортання / згортання)
function toggleFolder(model, folderId) {
    const folder = FOLDERS_CACHE.get(String(folderId));
    if (!folder) return;

    folder.expanded = !folder.expanded;
    populate(model);
}
*/

function populate(model) {
    if (!model) return;
    model.clear();

    // for(const v of PROXY_ROW){
    let excludePath = "";
    PROXY_ROW.forEach((v) => {
        const idPart = v.split(" ");
        const isFolder = idPart[0].startsWith('folder');
        const rowObj = getItem(idPart[1], v.startsWith('folder'));
        if (rowObj){
            const row = {
              id: rowObj.id,
              pid: rowObj.pid,
              folder: v.startsWith('folder'),
              itemchar: rowObj.itemchar || "",
              itemname: rowObj.itemname || "",
              itemnote: rowObj.itemnote || "",
              scancode: rowObj.scancode || "",
              unitchar: rowObj.unitchar || "",
              unitid: rowObj.unitid ?? "",
              deep: rowObj.deep ?? 0
            }
            model.append(row);
      }

    })
    return {folderCount: PROXY_FOLDERS.size, atclCount:PROXY_ROW.length - PROXY_FOLDERS.size};
}

function getItem(id, isFolder = false) {
    // const idPart = id.split(" ")
    // const isFolder = idPart[0].startsWith('folder');
    const rowObj = isFolder ? (FOLDERS_CACHE.get(id) ?? null) : (ROW_CACHE[id] ?? null);
    return rowObj;
}

function getProxyItem(id) {
    const isFolder = id.startsWith('folder');
    const rowId = id.split(" ")[1]
    const rowObj = isFolder ? (FOLDERS_CACHE.get(rowId) ?? null) : (ROW_CACHE[rowId] ?? null);
    return rowObj;
}

function findModelIndex(model, id) {
    if (!model || id === undefined || id === null || id === "") {
        return -1;
    }

    const target = String(id);
    for (let r = 0; r < model.count; ++r) {
        const item = model.get(r);
        if (item && String(item.id) === target) {
            return r;
        }
    }

    return -1;
}

function refreshArticlesList(db, model, crntPid) {
    // console.info("II:#45f article.js/refreshArticlesList START")
    if (!LibItem) return Promise.reject("Missing DB");
    const pid = crntPid || '';
    const vsql = LibItem.SQL_STMT + " WHERE item.parentid = ?  ORDER BY folder DESC, itemchar ASC;"
    // const vsql = LibItem.SQL_STMT + " WHERE folder = 0 AND (itemmask & 4) AND item.parentid = ?  ORDER BY itemname ASC;"
    const params = [pid];

    return LibDb.selectPromise(db, vsql, params)
    .then((resp) =>{
        model.clear();
        resp.forEach(v => model.append(v))
    })
    .catch((err) =>{
        console.error("Failed to load articles:", err);
        throw err;
    });
}

function getUnit(id){
    const res = UNITS.get(id);
    if (!!res) return res;
    return {id: '', uchar: '', uprec: 2, uname: '[money]', ucode: ''};
}

/*function getUnitsList() {
    const list = Array.from(UNITS.values()).sort((a,b) => a.uname.localeCompare(b.uname));
    return list;
}*/

/*function getProductPathInfo(pid) {
    let f = FOLDERS_CACHE.get(String(pid));
    return f || { pathid: "", pathname: "Корінь", name:"", mask: 0 };
} */

function insItem(db, itemData){
    if (!db) return Promise.reject("Missing DB");
    let itemId = '';
    // START DB TRANSACTIONS
    if (!db.dbTransaction()) {
        const err = "Не вдалося розпочати транзакцію БД";
        return Promise.reject(err);
    }
    return LibDb.selectPromise(db, LibItem.NEW_ID_SQL_STMT)
    .then((keyData) => {
        if (!keyData.length) throw "Неможливо отримати код артикулу";
        itemId = String(Math.round(keyData[0].pkey));

        const fieldsName = ["pkey", "folder", "itemchar", "itemmask", "parentid", "defunit"];
        const params = [
          itemId,
          String(itemData.folder || "0"),
          String(itemData.itemchar ?? `[${itemId}]`),
          String(itemData.itemmask || 4),
          itemData.parentid === "" ? null : (itemData.parentid ?? null),
          itemData.defunit === "" ? null : (itemData.defunit || null)
        ];
        if (itemData.scancode !== undefined) { fieldsName.push("scancode"); params.push(String(itemData.scancode || "")); }
        if (itemData.itemname !== undefined) { fieldsName.push("itemname"); params.push(String(itemData.itemname || "")); }
        if (itemData.itemnote !== undefined) { fieldsName.push("itemnote"); params.push(String(itemData.itemnote || "")); }
        if (itemData.uktzed !== undefined) { fieldsName.push("uktzed"); params.push(String(itemData.uktzed || "")); }
        if (itemData.taxchar !== undefined) { fieldsName.push("taxchar"); params.push(String(itemData.taxchar || "")); }
        if (itemData.taxprc !== undefined) { fieldsName.push("taxprc"); params.push(String(itemData.taxprc || "")); }

        const placeholders = Array(fieldsName.length).fill("?").join(", ");
        const vsql = `INSERT INTO item ( ${fieldsName.join(", ")} ) VALUES (${placeholders});`;
              // console.info("II:#32r article.js params", JSON.stringify(params));
        return LibDb.insertPromise(db, vsql, params)
    })
    .then((rowid) => {
              // console.info("II:#t45 article.js COMMIT DB TRANSACTIONS");
        db.dbCommit();  // COMMIT DB TRANSACTIONS
        return itemId;
    })
    .catch(err => {
               // console.info("II:#t45 article.js ROLLBACK DB TRANSACTIONS");
        db.dbRollback();  // ROLLBACK DB TRANSACTIONS
        console.error("EE:#53r article.js Failed to add:", err);
        throw err;
    });
}

function updItem(db, itemData){
    if (!db) return Promise.reject("Missing DB");

    const itemId = String(itemData.id || '');
    if (!itemId) return Promise.reject("Missing item ID");

    const updateFields = {
        itemmask: 4,
    }
    if (itemData.scancode !== undefined) updateFields.scancode = String(itemData.scancode || '');
    if (itemData.parentid !== undefined) updateFields.parentid = String(itemData.parentid || '');
    if (itemData.itemchar !== undefined) updateFields.itemchar = String(itemData.itemchar || '');
    if (itemData.itemname !== undefined) updateFields.itemname = String(itemData.itemname || '');
    if (itemData.itemnote !== undefined) updateFields.itemnote = String(itemData.itemnote || '');
    if (itemData.defunit !== undefined) updateFields.defunit = String(itemData.defunit || '');
    if (itemData.uktzed !== undefined) updateFields.uktzed = String(itemData.uktzed || '');
    if (itemData.taxchar !== undefined) updateFields.taxchar = String(itemData.taxchar || '');
    if (itemData.taxprc !== undefined) updateFields.taxprc = String(itemData.taxprc || '');
    const setParts = [];
    const params = { ":condition_id": itemId };

    Object.keys(updateFields).forEach(key => {
        setParts.push(`${key} = :${key}`);
        params[`:${key}`] = updateFields[key];
    });

    const usql = `UPDATE item SET ${setParts.join(", ")} WHERE pkey = :condition_id`;
//     console.info("II:#73y article.js params", usql, JSON.stringify(itemData));
// return Promise.resolve("Missing DB");
    return LibDb.updatePromise(db, usql, params)
    .then((ok) => {
        return itemId;
    })

}

function unitPopupList(){
    const list = Array.from(UNITS.values())
    .sort((a,b) => a.uname.localeCompare(b.uname))
    .map(v => {
             return {
                 id: v.id,
                 name: v.uchar,
                 fullname: v.uname,
                 code: 'unit'
             };
         });
    // console.info(`II:#62t article.js`, JSON.stringify(list))
    return list || [];
}


function foldersPopupList(code,  proxyOnly = false ){
    const list = Array.from(FOLDERS_CACHE.values())
    .filter(f => proxyOnly ? PROXY_FOLDERS.has(f.id) : true)
    .sort((a,b) => a.pathname.localeCompare(b.pathname))
    .map(v => {
             return {
                 id: v.id,
                 name: "   ".repeat(v.deep || 0) + v.itemchar,
                 fullname: v.pathname,
                 code: code,    //'path'
             };
         });
    // console.info(`II:#62t article.js`, JSON.stringify(list))
    return list || [];
}

function newArticle(pid, dummy){
    const pidVal = String(pid || '');
    // const pathInfo = getProductPathInfo(pidVal);
    const pathInfo = getItem(pidVal, true)
    const res = {
        id: '',
        pid: pidVal,
        folder: dummy?.folder ?? 0,
        pathid: dummy?.pathid || pathInfo.pathid || '',
        pathname: dummy?.pathname || pathInfo.pathname || '',
        scancode: '',
        itemchar: dummy?.itemchar || '',
        itemname: dummy?.itemname || '',
        itemnote: dummy?.itemnote || '',
        mask: dummy?.mask || 4,
        uktzed: dummy?.uktzed || '',
        taxchar: dummy?.taxchar || '',
        taxprc: dummy?.taxprc || '',
        unitid: dummy?.unitid || pathInfo.unitid || 'pc',
        unitchar: '',
        unitprec: '',
        unitname: '',
        unitcode: ''
    };
    return res;
}

function newFolder(pid){
    const pidVal = String(pid || '');
    // const pathInfo = getProductPathInfo(pidVal);
    const pathInfo = getItem(pidVal, true)
    const res = {
        id: '',
        pid: pidVal,
        folder: 1,
        pathid: String(pathInfo.pathid || ''),
        pathname: String(pathInfo.pathname || ''),
        scancode: '',
        itemchar: '',
        itemname: '',
        itemnote: '',
        mask: 4,
        uktzed: '',
        taxchar: '',
        taxprc: '',
        unitid: String(pathInfo.unitid || 'pc') ,
        unitchar: '',
        unitprec: '',
        unitname: '',
        unitcode: ''
    };
    return res;
}

