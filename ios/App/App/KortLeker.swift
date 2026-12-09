import Foundation

/// Kortlekene som leser rommet selv. Hver lek er bare domenet sitt (se KortKjerne.swift): hvilke blokker rommet gir,
/// og hva et trykk betyr. Tekstene og reglene er de samme som nettsidens (rom.js), så TV-en og telefonene sier det samme.

/// Jeg har aldri: alle svarer i hemmelighet, så snus svarene samtidig (aldriSpill i rom.js)
enum JegHarAldri: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard let a = k.s["aldri"], a.objekt != nil else { return nil }
        let T = k.T
        let nr: String = T("Jeg har aldri · kort ", "Never have I ever · card ") + "\(k.pos + 1)" + T(" av ", " of ") + "\(k.antall)"
        let avslort: Bool = a["fase"]?.tekst == "avslort"
        var ut: [[String: Any]] = []

        // Kortet uten «Jeg har aldri» foran – det står over teksten, så selve påstanden blir stor
        func kortet(liten: Bool) -> [String: Any] {
            let tekst: String = k.s["kort"]?["t"]?.tekst ?? ""
            var pre: String = T("Jeg har aldri", "Never have I ever"), rest = tekst
            for start in ["Jeg har aldri ", "Never have I ever "] where tekst.lowercased().hasPrefix(start.lowercased()) {
                pre = String(tekst.prefix(start.count - 1)); rest = String(tekst.dropFirst(start.count))
            }
            return Blokk.kort(rest, pre: pre + " …", tag: k.s["kort"]?["k"]?.tekst ?? "", liten: liten)
        }

        if !avslort {
            // Svarrunden: hvem som har svart (ikke hva)
            let svart = k.ider(a["harSvart"])
            let mitt: String = a["mitt"]?.tekst ?? ""
            ut.append(Blokk.topp(nr, T("Svar i hemmelighet", "Answer in secret"), frist: k.s["frist"]?.tall ?? 0))
            ut.append(kortet(liten: false))
            ut.append(Blokk.rad([
                Blokk.knapp("aldri-svar", T("Jeg har", "I have"), under: T("og drikker", "and drink"), attrs: ["v": "har"], stil: "ja", paa: mitt == "har"),
                Blokk.knapp("aldri-svar", T("Aldri", "Never"), under: T("går fri", "off the hook"), attrs: ["v": "aldri"], stil: "nei", paa: mitt == "aldri")
            ]))
            var mangler: [String] = []
            for p in k.t.spillere where !svart.contains(p.id) { mangler.append(p.navn) }
            if mitt.isEmpty {
                ut.append(Blokk.tekst(T("Ingen ser hva du svarer før alle har svart.", "Nobody sees your answer until everyone has answered.")))
            } else if !mangler.isEmpty {
                var hvem: String = mangler.prefix(3).joined(separator: ", ")
                if mangler.count > 3 { hvem += T(" og ", " and ") + "\(mangler.count - 3)" + T(" til", " more") }
                ut.append(Blokk.tekst(T("Venter på ", "Waiting for ") + hvem + T(". Du kan bytte svar så lenge.", ". You can still change your answer.")))
            }
            if k.vert && !svart.isEmpty { ut.append(Blokk.knapp("avslor", T("Vis svarene nå", "Show the answers now"), stil: "link")) }
            let status: String = "\(svart.count)" + T(" av ", " of ") + "\(k.t.spillere.count)" + T(" har svart", " answered")
            ut.append(Blokk.benk(k, status: status, oppe: Set(svart)))
        } else {
            let har = k.ider(a["har"])
            let n = k.t.spillere.count
            let sisteKort: Bool = k.pos + 1 >= k.antall
            let videre = Blokk.videre(k, sisteKort ? T("Til oppsummeringen", "To the recap") : T("Neste kort", "Next card"))
            ut.append(Blokk.topp(nr, T("Snudd!", "Flipped!"), gul: true))
            ut.append(kortet(liten: true))
            if let ulv = a["ulv"]?.tekst, !ulv.isEmpty {
                // Bare én har gjort det: søkelyset og historien
                let jeg: Bool = ulv == k.meg
                let nektet: Bool = a["nektet"]?.bool ?? false
                var tekst: String
                if nektet { tekst = (jeg ? T("Du nektet. Fire ", "You refused. Four ") : k.navn(ulv) + T(" nektet. Fire ", " refused. Four ")) + k.slurkOrd(4) + "." }
                else if jeg { tekst = T("Du drikker to. Nekter du å fortelle, blir det fire.", "You drink two. Refuse to tell and it’s four.") }
                else { tekst = k.navn(ulv) + T(" drikker to. Nekter hen å fortelle, blir det fire.", " drinks two. Refuse to tell and it’s four.") }
                var b: [String: Any] = ["type": "ulv", "etikett": T("Bare én har gjort det", "Only one has done it"), "navn": k.duNavn(ulv),
                                        "be": T("Fortell historien!", "Tell the story!"), "tekst": tekst, "png": k.png(ulv, "oi")]
                if (jeg || k.vert) && !nektet {
                    b["knapp"] = Blokk.knapp("aldri-nekt", jeg ? T("Jeg nekter (+2)", "I refuse (+2)") : T("Nekter å fortelle (+2)", "Refuses to tell (+2)"), stil: "link")
                }
                ut.append(b); ut.append(videre)
                ut.append(Blokk.benk(k, oi: ulv, flat: true))
            } else {
                let kjedelig: String? = a["kjedelig"]?.tekst
                var dom: String
                if har.isEmpty {
                    dom = T("Ingen har gjort det.", "Nobody has.") + " " + T("Et uskyldig rom.", "What an innocent room.")
                    if let kj = kjedelig, !kj.isEmpty {
                        dom += " " + (kj == k.meg ? T("Du trakk kortet og drikker én for å ha valgt et kjedelig kort.", "You drew it, so you drink one for picking a boring card.")
                                                  : k.navn(kj) + T(" trakk kortet og drikker én for å ha valgt et kjedelig kort.", " drew it and drinks one for picking a boring card."))
                    }
                } else if har.count == n && n > 1 {
                    dom = T("Alle har gjort det.", "Everyone has.") + " " + T("Skål – dere er like ille alle sammen.", "Cheers – you’re all as bad as each other.")
                } else {
                    let hvem: String = har.contains(k.meg) ? T("dere drikker én.", "you drink one.") : T("de drikker én.", "they drink one.")
                    dom = "\(har.count)" + T(" av ", " of ") + "\(n)" + T(" har gjort det", " have done it") + " – " + hvem
                }
                ut.append(Blokk.tekst(dom, "dom"))
                if let mest = a["mest"], let id = mest["id"]?.tekst {
                    let ganger = Int(mest["n"]?.tall ?? 0)
                    ut.append(Blokk.tekst(k.navn(id) + T(" har gjort det ", " has done it ") + "\(ganger)" + T(" ganger i kveld. Mest av alle.", " times tonight. More than anyone."), "merk"))
                }
                ut.append(videre)
                ut.append(Blokk.benk(k, oi: (kjedelig ?? "").isEmpty ? nil : kjedelig, flat: true))
            }
        }
        if let bryter = Blokk.bryter(k) { ut.append(bryter) }
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "aldri-svar":
            guard let v = attrs["v"], v == "har" || v == "aldri" else { return nil }
            return ["handling": "aldri-svar", "v": v]
        case "aldri-nekt": return ["handling": "aldri-nekt"]
        default: return nil
        }
    }
}
