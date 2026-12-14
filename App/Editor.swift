import SwiftUI

struct Editor: View {
    let date: Date
    let zone: TimeZone
    let dateOnly: Bool
    let military: Bool
    let save: (Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var wall: Date
    @State private var later: Bool

    init(date: Date, zone: TimeZone, dateOnly: Bool, military: Bool, save: @escaping (Date) -> Void) {
        self.date = date
        self.zone = zone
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
                        Text("The clock skips this time in \(Meeting.name(zone)). Pick another time or date.")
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
            .navigationTitle(Meeting.name(zone))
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
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var ids: [String] { saved.split(separator: ",").map(String.init) }
    private static let all = Array(Set(TimeZone.knownTimeZoneIdentifiers + Meeting.defaults + ["UTC"])).sorted()
    private func label(_ id: String) -> String {
        if Meeting.defaults.prefix(4).contains(id) {
            return Meeting.place(id, short: true) + " · " + Meeting.city(id)
        }
        return Meeting.place(id)
    }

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
                                Text(label(id)).foregroundStyle(Color.ink)
                            }
                        }.accessibilityLabel("Remove " + label(id))
                    }
                    NavigationLink {
                        List(Self.all.filter {
                            !ids.contains($0) && (query.isEmpty || (label($0) + " " + $0).localizedStandardContains(query))
                        }, id: \.self) { id in
                            Button {
                                saved = (ids + [id]).joined(separator: ",")
                            } label: { Label(label(id), systemImage: "plus.circle") }
                        }.navigationTitle("Add time zones")
                            .searchable(text: $query, prompt: "City or region")
                    } label: { Label("Add time zones", systemImage: "plus") }
                } header: { Text("Shortlist") } footer: {
                    Text("Your local zone appears once in the picker, even if it’s saved here.")
                }
            }
            .navigationTitle("Settings")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
