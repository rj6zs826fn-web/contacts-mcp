// Dauerhafter Helfer fuer server.py. Je Zeile eine Anfrage rein, eine Antwort raus:
//   {"op": "list|get|groups|members|delete|restore", ...}  -> Contacts-Framework (schnell, Contacts-App nicht noetig)
//   {"s": "<JXA-Quelltext>"}                             -> OSAKit (Notizen und Schreiben: beides geht im Framework ohne Sonderrecht nicht)
// Antwort: {"ok": true, "r": ...} oder {"ok": false, "e": "<Fehler>"}
// Bauen (macht server.py automatisch): xcrun swiftc -O helper.swift -o helper
import Contacts
import Foundation
import OSAKit

let lang = OSALanguage(forName: "JavaScript")!
let store = CNContactStore()

struct Fail: Error { let msg: String; init(_ m: String) { msg = m } }

func reply(_ obj: [String: Any]) {
    var data = try! JSONSerialization.data(withJSONObject: obj)
    data.append(0x0A)
    FileHandle.standardOutput.write(data)
}

func access() throws {
    var st = CNContactStore.authorizationStatus(for: .contacts)
    if st == .notDetermined {  // Abfrage mit Zeitlimit, damit niemand vor einem haengenden Aufruf sitzt
        let sem = DispatchSemaphore(value: 0)
        store.requestAccess(for: .contacts) { _, _ in sem.signal() }
        _ = sem.wait(timeout: .now() + 20)
        st = CNContactStore.authorizationStatus(for: .contacts)
    }
    if st == .denied || st == .restricted || st == .notDetermined {
        throw Fail("Kein Zugriff auf Kontakte. Erlauben: Systemeinstellungen > Datenschutz & Sicherheit > Kontakte")
    }
}

func keys(_ k: [String]) -> [CNKeyDescriptor] { k.map { $0 as CNKeyDescriptor } }
let listKeys = keys([CNContactIdentifierKey, CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey,
                     CNContactOrganizationNameKey, CNContactPhoneNumbersKey, CNContactEmailAddressesKey])
let allKeys = listKeys + keys([CNContactNamePrefixKey, CNContactMiddleNameKey, CNContactNameSuffixKey,
    CNContactDepartmentNameKey, CNContactJobTitleKey, CNContactPostalAddressesKey, CNContactUrlAddressesKey,
    CNContactBirthdayKey, CNContactDatesKey, CNContactRelationsKey, CNContactSocialProfilesKey,
    CNContactInstantMessageAddressesKey])

func row(_ c: CNContact) -> [Any] {
    [c.identifier, [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " "), c.organizationName,
     c.phoneNumbers.map { $0.value.stringValue }, c.emailAddresses.map { $0.value as String }, c.nickname]
}

// Genau EIN Datensatz (nicht vereinigt): so trifft Aendern/Loeschen nie verknuepfte Karten mit
func record(_ id: String, _ k: [CNKeyDescriptor]) throws -> CNContact? {
    let r = CNContactFetchRequest(keysToFetch: k)
    r.unifyResults = false
    r.predicate = CNContact.predicateForContacts(withIdentifiers: [id, id + ":ABPerson"])
    var hit: CNContact?
    try store.enumerateContacts(with: r) { c, stop in hit = c; stop.pointee = true }
    return hit
}

func day(_ d: DateComponents) -> String {
    let y = d.year.map { $0 > 0 && $0 < 9999 ? String(format: "%04d", $0) : "-" } ?? "-"
    return String(format: "%@-%02d-%02d", y, d.month ?? 0, d.day ?? 0)
}

func label(_ l: String?) -> String {
    guard let l = l, !l.isEmpty else { return "" }
    return CNLabeledValue<NSString>.localizedString(forLabel: l) + " "
}

func details(_ c: CNContact) -> [[String]] {
    var out = [["name", [c.namePrefix, c.givenName, c.middleName, c.familyName, c.nameSuffix].filter { !$0.isEmpty }.joined(separator: " ")]]
    func add(_ k: String, _ v: String) { if !v.isEmpty { out.append([k, v]) } }
    add("nickname", c.nickname); add("org", c.organizationName); add("department", c.departmentName); add("job", c.jobTitle)
    for p in c.phoneNumbers { add("phone", label(p.label) + p.value.stringValue) }
    for e in c.emailAddresses { add("email", label(e.label) + (e.value as String)) }
    for a in c.postalAddresses {
        let v = a.value
        add("address", label(a.label) + [v.street, "\(v.postalCode) \(v.city)".trimmingCharacters(in: .whitespaces), v.state, v.country]
            .filter { !$0.isEmpty }.joined(separator: ", ").replacingOccurrences(of: "\n", with: ", "))
    }
    for u in c.urlAddresses { add("url", label(u.label) + (u.value as String)) }
    if let b = c.birthday { add("birthday", day(b)) }
    for d in c.dates { add("date", label(d.label) + day(d.value as DateComponents)) }
    for r in c.contactRelations { add("relation", label(r.label) + r.value.name) }
    for s in c.socialProfiles { add("social", "\(s.value.service) \(s.value.username.isEmpty ? s.value.urlString : s.value.username)") }
    for i in c.instantMessageAddresses { add("im", "\(i.value.service) \(i.value.username)") }
    return out
}

func contacts(_ op: String, _ q: [String: Any]) throws -> Any {
    try access()
    let id = q["id"] as? String ?? ""
    let missing = Fail("Keine Person mit id '\(id)' (ids kommen aus contacts_search)")
    switch op {
    case "list":
        var out: [Any] = []
        try store.enumerateContacts(with: CNContactFetchRequest(keysToFetch: listKeys)) { c, _ in out.append(row(c)) }
        return out
    case "get":
        // vereinigte Karte (zeigt Daten verknuepfter Karten mit); record() liefert dafuer die volle id
        let full = try record(id, [])?.identifier ?? id
        guard let c = try? store.unifiedContact(withIdentifier: full, keysToFetch: allKeys) else { throw missing }
        return ["id": full, "lines": details(c)]
    case "groups":
        return try store.groups(matching: nil).map { g -> [Any] in
            let m = try store.unifiedContacts(matching: CNContact.predicateForContactsInGroup(withIdentifier: g.identifier), keysToFetch: [])
            return [g.name, m.count, g.identifier]
        }
    case "members":
        return try store.unifiedContacts(matching: CNContact.predicateForContactsInGroup(withIdentifier: id), keysToFetch: listKeys).map(row)
    case "delete":
        // Sicherungskopie (vCard) geht mit zurueck; server.py legt sie vor dem Loeschen im Papierkorb ab
        guard let old = try record(id, listKeys + [CNContactVCardSerialization.descriptorForRequiredKeys()]) else { throw missing }
        let card = String(data: try CNContactVCardSerialization.data(with: [old]), encoding: .utf8) ?? ""
        if q["dry"] as? Bool == true { return ["row": row(old), "vcard": card] }
        let req = CNSaveRequest()
        req.delete(old.mutableCopy() as! CNMutableContact)
        try store.execute(req)
        return ["row": row(old), "vcard": card]
    case "restore":
        guard let data = (q["vcard"] as? String)?.data(using: .utf8), let c = try CNContactVCardSerialization.contacts(with: data).first
        else { throw Fail("vCard unlesbar") }
        let req = CNSaveRequest()
        req.add(c.mutableCopy() as! CNMutableContact, toContainerWithIdentifier: nil)
        try store.execute(req)
        return c.identifier
    default:
        throw Fail("unbekannte Anfrage")
    }
}

while let line = readLine() {
    guard let d = line.data(using: .utf8),
          let req = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else {
        reply(["ok": false, "e": "ungueltige Anfrage"])
        continue
    }
    autoreleasepool {
        if let op = req["op"] as? String {
            do { reply(["ok": true, "r": try contacts(op, req)]) }
            catch let f as Fail { reply(["ok": false, "e": f.msg]) }
            catch { reply(["ok": false, "e": error.localizedDescription]) }
        } else if let src = req["s"] as? String {
            var err: NSDictionary?
            if let res = OSAScript(source: src, language: lang).executeAndReturnError(&err) {
                reply(["ok": true, "r": res.stringValue ?? ""])
            } else {
                reply(["ok": false, "e": (err?[OSAScriptErrorMessageKey] as? String) ?? String(describing: err)])
            }
        } else {
            reply(["ok": false, "e": "ungueltige Anfrage"])
        }
    }
}
