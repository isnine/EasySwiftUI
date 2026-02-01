//
//  LocationTable.swift
//  DataBase
//
//  Created by Zander Wangon 2018/9/20.
//

import Foundation
import SQLite

class LocationTable {
    let table = Table("LocationTable")
    let id = SQLite.Expression<Int64>("id")
    let name = SQLite.Expression<String>("name")

    func setupTable() {
        do {
            guard let cmd = createTableCMD() else { return }
            try DataBase.db?.run(cmd)
        }
        catch let err {
            logger.error("\(err.localizedDescription)")
        }
    }

    func createTableCMD() -> String? {
        table.create(ifNotExists: true) { tbl in
            tbl.column(id, primaryKey: true)
            tbl.column(name, unique: true)
        }
    }
}
