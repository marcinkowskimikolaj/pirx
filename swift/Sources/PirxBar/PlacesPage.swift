import AppKit
import PirxCore
import PirxSession
import SwiftUI

/// Konfiguracja › Miejsca: czego Pirx trzyma się w danej aplikacji albo na stronie.
struct PlacesPage: View {
    @ObservedObject var model: SettingsModel
    @State private var open: String?
    @State private var nearby: [(place: AppPlace, pid: pid_t)] = []
    @State private var isWriting = false
    @State private var chosen: AppPlace?
    @State private var rule = ""

    var body: some View {
        let maps = AppMaps.shared.all.sorted { $0.made > $1.made }, hints = AppHints.shared.all
        PageTitle(title: L("Miejsca"), fact: L("Zasady i skróty dla konkretnych aplikacji i stron. Pirx dostaje je, gdy w nich pracuje"))
        rules(hints.filter { $0.isOwn == true })
        Card(title: L("Mapy"), detail: L("Pirx rozgląda się przez ok. 30 s, niczego nie zmienia i zapisuje, gdzie jest szukanie, zaznaczanie i główne przyciski. Potem idzie tam od razu"), trailing: { EmptyView() }) {
            ForEach(Array(maps.enumerated()), id: \.element.id) { index, map in known(map, isFirst: index == 0) }
            ForEach(Array(nearby.prefix(6).enumerated()), id: \.element.place.key) { index, one in
                Row(logo: .app(one.place.bundleId), name: name(one.place), detail: L("Otwarte teraz"), isFirst: maps.isEmpty && index == 0) {
                    Button(L("Poznaj")) { model.learn(one.place, one.pid) }.buttonStyle(.pirx).disabled(model.prefs.brain == .here).accessibilityLabel(L("Poznaj: \(name(one.place))"))
                }
            }
            Row(name: L("Proponuj w nowych miejscach"), detail: L("Gdy otworzysz pole Pirxa w aplikacji, której nie zna"), isFirst: maps.isEmpty && nearby.isEmpty) {
                Toggle(L("Proponuj w nowych miejscach"), isOn: model.binding({ model.prefs.offersMaps }, { model.prefs.offersMaps = $0 })).toggleStyle(PirxSwitch())
            }
        }
        learned(hints.filter { $0.isOwn != true })
        Card(L("Znane od razu"), L("Szukanie i skróty w tych miejscach Pirx zna bez uczenia")) {
            Text(KnownPlaces.names.joined(separator: ", ")).font(Look.sans(13)).foregroundStyle(Look.nav).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 20).padding(.bottom, 16)
        }
        .task(id: model.version) {
            let look = model.placesToLearn
            nearby = await Task.detached { look() }.value
        }
    }

    private func name(_ place: AppPlace) -> String { place.key == place.bundleId ? shownName(place.bundleId) ?? place.name : place.name }

    private func rules(_ own: [AppHints.Hint]) -> some View {
        Card(title: L("Twoje zasady"), detail: L("Na przykład w Poczcie: „faktury odkładaj do folderu Księgowość”"), trailing: {
            if !isWriting { Button { isWriting = true; chosen = nearby.first?.place } label: { ButtonText(text: L("Dodaj"), icon: "plus") }.buttonStyle(.pirx) }
        }) {
            if isWriting {
                let places = nearby.map(\.place) + AppMaps.shared.all.map(\.place)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(L("Gdzie")).font(Look.sans(12, .medium)).foregroundStyle(Look.muted)
                        Menu(chosen.map(name) ?? L("Wybierz")) { ForEach(places, id: \.key) { place in Button(name(place)) { chosen = place } } }.menuStyle(.button).buttonStyle(.pirx).fixedSize()
                        Text(L("Są tu aplikacje i strony, które masz teraz otwarte")).font(Look.sans(12)).foregroundStyle(Look.muted)
                    }
                    Field(label: L("Zasada"), prompt: L("Co ma tu robić po Twojemu"), text: $rule, showsLabel: true, lines: 2...5)
                    HStack(spacing: 8) {
                        Spacer()
                        Button(L("Anuluj")) { (isWriting, rule) = (false, "") }.buttonStyle(.pirx)
                        Button(L("Zapisz")) {
                            guard let chosen else { return }
                            AppHints.shared.write(rule, app: name(chosen), key: chosen.key)
                            (isWriting, rule) = (false, "")
                            model.changed()
                        }.buttonStyle(.pirxMain).disabled(chosen == nil || rule.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 16)
            }
            ForEach(Array(own.enumerated()), id: \.element.id) { index, hint in
                Row(logo: .app(hint.bundleId), name: hint.app, detail: hint.text, isFirst: index == 0) { bin(L("Usuń zasadę")) { AppHints.shared.remove(hint.id) } }
            }
        }
    }

    private func known(_ map: AppMap, isFirst: Bool) -> some View {
        let uses = AppMaps.shared.uses(of: map.id)
        return VStack(alignment: .leading, spacing: 0) {
            Row(logo: .app(map.place.bundleId), name: name(map.place), detail: uses == 0 ? L("Poznane, przyda się przy następnym poleceniu") : L("Użyta w \(uses) \(polishCount(uses, L("poleceniu"), L("poleceniach"), L("poleceniach")))"), isFirst: isFirst) {
                Button(open == map.id ? L("Zwiń") : L("Pokaż")) { open = open == map.id ? nil : map.id }.buttonStyle(.pirx)
                bin(L("Usuń mapę: \(map.place.name)")) { AppMaps.shared.remove(map.id) }
            }
            if open == map.id {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(map.lines, id: \.self) { Text($0).font(Look.sans(12)).foregroundStyle(Look.nav).fixedSize(horizontal: false, vertical: true) }
                }
                .textSelection(.enabled).padding(.horizontal, 20).padding(.bottom, 16)
            }
        }
    }

    private func learned(_ hints: [AppHints.Hint]) -> some View {
        Card(title: L("Czego się nauczył"), detail: L("Gdy zadanie poszło okrężną drogą, Pirx zapisuje krótszą. Używa tylko tych, które zachowasz"), trailing: {
            Toggle(L("Uczy się"), isOn: model.binding({ model.prefs.learns }, { model.prefs.learns = $0 })).toggleStyle(PirxSwitch())
        }) {
            ForEach(Array(hints.enumerated()), id: \.element.id) { index, hint in
                Row(logo: .app(hint.bundleId), name: hint.app, detail: hint.text, isFirst: index == 0) {
                    if hint.isKept { Pill(text: L("Używana"), tone: .good) } else {
                        Button(L("Zachowaj")) { AppHints.shared.keep(hint.id); model.changed() }.buttonStyle(.pirx)
                    }
                    bin(L("Usuń wskazówkę")) { AppHints.shared.remove(hint.id) }
                }
            }
        }
    }

    private func bin(_ label: String, _ action: @escaping () -> Void) -> some View {
        Button { action(); model.changed() } label: { Icon(name: "trash-2", size: 15) }.buttonStyle(.pirx).accessibilityLabel(label)
    }
}
