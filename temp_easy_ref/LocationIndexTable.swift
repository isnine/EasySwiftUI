//
//  LocationIndexTable.swift
//  DataBase
//
//  Created by Zander Wangon 2018/9/20.
//

import Foundation
import SQLite

class LocationIndexTable {
    private let location = Table("LocationTable")

    let table = Table("LocationIndexTable")
    let id = SQLite.Expression<Int64>("id")
    let localIdentifier = SQLite.Expression<String>("localIdentifier")
    let location_id = SQLite.Expression<Int64?>("location_id")
    let latitude = SQLite.Expression<Double>("latitude")
    let longitude = SQLite.Expression<Double>("longitude")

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
            tbl.column(localIdentifier, primaryKey: true)
            tbl.column(location_id, references: location, id)
            tbl.column(latitude)
            tbl.column(longitude)
        }
    }
}
