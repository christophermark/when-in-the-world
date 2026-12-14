import SwiftUI

struct Editor: View {
    let date: Date
    let zone: TimeZone
    let title: String
    let dateOnly: Bool
    let military: Bool
    let save: (Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var wall: Date
    @State private var later: Bool

    init(date: Date, zone: TimeZone, title: String, dateOnly: Bool, military: Bool, save: @escaping (Date) -> Void) {
        self.date = date
        self.zone = zone
        self.title = title
        self.dateOnly = dateOnly
        self.military = military
        self.save = save
        let local = Meeting.wall(date, zone)
        _wall = State(initialValue: local)
        _later = State(initialValue: Meeting.candidates(local, zone).first.map { date.timeIntervalSince($0) >= 60 } ?? false)
    }

    var body: some View {
        let options = Meeting.candidates(wall, zone)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if dateOnly {
                        DatePicker("Date", selection: $wall, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                    } else {
                        DatePicker("Date", selection: $wall, displayedComponents: .date)
                        DatePicker("Time", selection: $wall, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.wheel).labelsHidden()
                    }
                    if options.isEmpty {
                        Text("The clock skips this time in \(title). Pick another time or date.")
                            .foregroundStyle(.red)
                    } else if options.count > 1 {
                        Text("This time occurs twice. Which one?")
                        Picker("Occurrence", selection: $later) {
                            Text("First · " + Meeting.offset(options[0], zone)).tag(false)
                            Text("Second · " + Meeting.offset(options[1], zone)).tag(true)
                        }.pickerStyle(.segmented)
                    }
                }
                .environment(\.locale, Locale(identifier: military ? "en_GB" : "en_US"))
                .environment(\.calendar, Meeting.calendar(Meeting.utc))
                .environment(\.timeZone, Meeting.utc)
                .padding()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if let result = later ? options.last : options.first { save(result); dismiss() }
                    }.disabled(options.isEmpty)
                }
            }
        }.presentationDetents([.height(dateOnly ? 550 : 480), .large])
    }
}

struct SettingsView: View {
    @Binding var saved: String
    @Binding var military: Bool
    let local: TimeZone
    @State private var addingPlace = false
    @Environment(\.dismiss) private var dismiss

    private var ids: [String] { saved.split(separator: ",").map(String.init) }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("24-hour time", isOn: $military)
                }
                Section("Always available") {
                    Label("Local · " + Meeting.place(local.identifier), systemImage: "location.fill")
                }
                Section {
                    ForEach(ids, id: \.self) { id in
                        Button(role: .destructive) {
                            saved = ids.filter { $0 != id }.joined(separator: ",")
                        } label: {
                            HStack {
                                Image(systemName: "minus.circle.fill")
                                Text(PlaceSearch.label(id)).foregroundStyle(Color.ink)
                            }
                        }.accessibilityLabel("Remove " + PlaceSearch.label(id))
                    }
                    Button {
                        addingPlace = true
                    } label: { Label("Add city or country", systemImage: "plus") }
                } header: { Text("Shortlist") } footer: {
                    Text("Your local zone appears once in the picker, even if it’s saved here.")
                }
            }
            .navigationTitle("Settings")
            .toolbar { Button("Done") { dismiss() } }
            .sheet(isPresented: $addingPlace) {
                NavigationStack {
                    PlaceSearch(saved: $saved, selecting: false) { _ in }
                        .toolbar { Button("Cancel") { addingPlace = false } }
                }
            }
        }
    }
}

struct PlaceSearch: View {
    @Binding var saved: String
    let selecting: Bool
    let onAdd: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var cities: [City] = []
    private static let all = Array(Set(TimeZone.knownTimeZoneIdentifiers + Meeting.defaults + ["UTC"])).sorted()
    static func label(_ id: String) -> String {
        if let country = Country.saved(id) { return country.name }
        if let city = City(id) { return city.label }
        if Meeting.defaults.prefix(4).contains(id) {
            return Meeting.place(id, short: true) + " · " + Meeting.city(id)
        }
        return Meeting.place(id)
    }

    private func add(_ id: String) {
        if !saved.split(separator: ",").contains(Substring(id)) {
            saved = saved.isEmpty ? id : saved + "," + id
        }
        onAdd(id)
        dismiss()
    }

    private func option(_ id: String, saved: Bool) -> some View {
        Button { add(id) } label: {
            Label(Self.label(id), systemImage: saved ? "checkmark" : "plus.circle")
        }.disabled(saved && !selecting)
    }

    var body: some View {
        let ids = Set(saved.split(separator: ",").map(String.init))
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let countries = Array(Country.search(term).prefix(6))
        let regionalIDs = Set(countries.flatMap(\.zones))
        let zones = Self.all.filter {
            !ids.contains($0) && !regionalIDs.contains($0) &&
                (term.isEmpty || (Meeting.city($0) + " " + $0).localizedStandardContains(term))
        }
        List {
            if !countries.isEmpty {
                Section("Countries") {
                    ForEach(countries) { country in
                        if let id = country.savedID {
                            option(id, saved: ids.contains(id))
                        } else {
                            DisclosureGroup(country.name) {
                                ForEach(country.zones, id: \.self) { id in
                                    option(id, saved: ids.contains(id))
                                }
                            }
                        }
                    }
                }
            }
            if !cities.isEmpty {
                Section("Cities") {
                    ForEach(cities) { city in
                        let added = ids.contains(city.id)
                        Button { add(city.id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(city.name).font(.headline)
                                    Text(city.detail).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: added ? "checkmark" : "plus.circle")
                            }
                        }
                        .disabled(added && !selecting)
                        .accessibilityLabel(city.label + (added ? ", saved" : ""))
                    }
                }
            }
            if !zones.isEmpty {
                Section("Time zones") {
                    ForEach(zones, id: \.self) { id in
                        option(id, saved: false)
                    }
                }
            }
            if countries.isEmpty && cities.isEmpty && zones.isEmpty {
                ContentUnavailableView.search(text: term)
            }
            Section {
                Link("City data by GeoNames", destination: URL(string: "https://www.geonames.org/")!)
                Link("Adapted under CC BY 4.0", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
            }.font(.footnote)
        }
        .navigationTitle("Add city or country")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "City, country, or time zone")
        .autocorrectionDisabled()
        .task(id: term) {
            cities = []
            guard !term.isEmpty else { return }
            let results = await Task.detached(priority: .userInitiated) {
                CityDirectory.shared.search(term)
            }.value
            if !Task.isCancelled { cities = results }
        }
    }
}
