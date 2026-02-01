//
//  CustomAlbumTable.swift
//  DataBase
//
//  Created by Zander Wangon 2018/9/20.
//

import Foundation
import SQLite

class CustomAlbumTable {
    let table = Table("CustomAlbumTable")
    let id = SQLite.Expression<Int64>("id")
    let locations = SQLite.Expression<String?>("locations")
    let things = SQLite.Expression<String?>("things")
    let name = SQLite.Expression<String>("name")
    let startDate = SQLite.Expression<Date?>("startDate")
    let endDate = SQLite.Expression<Date?>("endDate")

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
            tbl.column(locations)
            tbl.column(things)
            tbl.column(name)
            tbl.column(startDate)
            tbl.column(endDate)
        }
    }
}
