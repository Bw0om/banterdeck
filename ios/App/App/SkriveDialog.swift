import UIKit

/// iPhonens egen dialog med tekstfelt, for skrivingen i lekene som leser rommet selv (skrøne, låt, ord, egen kortregel).
/// Tastaturet håndteres av iOS, og svaret går tilbake til leken – ikke via et skjema på nettsiden.
@MainActor
enum SkriveDialog {
    struct Felt {
        /// Navnet svaret kommer tilbake under
        let navn: String
        let plass: String
        let maks: Int
        let verdi: String
    }

    /// Klipper teksten til feltets lengde mens du skriver
    @MainActor
    private final class Klipper: NSObject {
        let maks: Int
        init(maks: Int) { self.maks = maks; super.init() }
        @objc func klipp(_ f: UITextField) {
            if let t = f.text, t.count > maks { f.text = String(t.prefix(maks)) }
        }
    }

    /// Viser dialogen over det som er øverst på skjermen. `ferdig` får feltene (trimmet) når du sender; avbryt gir ingenting.
    static func vis(tittel: String, felter: [Felt], knapp: String, avbryt: String, ferdig: @escaping @MainActor ([String: String]) -> Void) {
        guard !felter.isEmpty, let topp = toppKontroller() else { return }
        let a = UIAlertController(title: tittel.isEmpty ? nil : tittel, message: nil, preferredStyle: .alert)
        var klippere: [Klipper] = []
        for f in felter {
            let klipper = Klipper(maks: f.maks)
            klippere.append(klipper)
            a.addTextField { t in
                t.placeholder = f.plass
                t.text = f.verdi
                t.autocapitalizationType = .sentences
                t.returnKeyType = felter.count > 1 ? .next : .send
                t.addTarget(klipper, action: #selector(Klipper.klipp(_:)), for: .editingChanged)
            }
        }
        // Feltene holder ikke på klipperne selv: dialogens knapp gjør det så lenge dialogen lever
        let holdt: [Klipper] = klippere
        a.addAction(UIAlertAction(title: avbryt, style: .cancel))
        let send = UIAlertAction(title: knapp, style: .default) { [weak a] _ in
            MainActor.assumeIsolated {
                _ = holdt.count
                var svar: [String: String] = [:]
                for (i, f) in felter.enumerated() {
                    svar[f.navn] = (a?.textFields?[i].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                }
                ferdig(svar)
            }
        }
        a.addAction(send)
        a.preferredAction = send
        Haptikk.valg()
        topp.present(a, animated: true)
    }

    /// Det som ligger øverst i appens vindu (et ark kan være oppe)
    private static func toppKontroller() -> UIViewController? {
        var vindu: UIWindow? = nil
        for scene in UIApplication.shared.connectedScenes {
            guard let ws = scene as? UIWindowScene else { continue }
            if let n = ws.windows.first(where: { $0.isKeyWindow }) { vindu = n; break }
            if vindu == nil { vindu = ws.windows.first }
        }
        var topp: UIViewController? = vindu?.rootViewController
        while let neste = topp?.presentedViewController { topp = neste }
        return topp
    }
}
