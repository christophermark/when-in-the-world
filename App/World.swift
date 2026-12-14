import SwiftUI
import UIKit

@main
struct WorldApp: App {
    #if DEBUG
    // Simulator tests use independent preferences across launches.
    private let preferences: UserDefaults = {
        let env = ProcessInfo.processInfo.environment
        guard env["PLANNER_UI_TEST"] == "1" else { return .standard }
        let suite = "WorldUITests"
        let store = UserDefaults(suiteName: suite)!
        if env["RESET_PLANNER"] == "1" {
            store.removePersistentDomain(forName: suite)
            if let timestamp = env["TEST_MEETING"].flatMap(Double.init) {
                store.set(timestamp, forKey: "meetingTimestamp")
            }
        }
        return store
    }()
    #endif

    var body: some Scene {
        WindowGroup {
            Planner().preferredColorScheme(.light).tint(.ink)
                #if DEBUG
                .defaultAppStorage(preferences)
                #endif
        }
    }
}

enum Sheet: Int, Identifiable {
    case date, first, second, settings, addTop, addBottom
    var id: Int { rawValue }
}

struct Planner: View {
    @AppStorage("zones") private var saved = Meeting.defaults.joined(separator: ",")
    @AppStorage("top") private var top = ""
    @AppStorage("bottom") private var savedBottom: String?
    @AppStorage("24h") private var military = false
    @Environment(\.timeZone) private var local
    // Both clocks share one instant. An absent timestamp means live time.
    @AppStorage("meetingTimestamp") private var meetingTimestamp: Double?
    private var selection: Date? {
        get { meetingTimestamp.map(Date.init(timeIntervalSince1970:)) }
        nonmutating set { meetingTimestamp = newValue?.timeIntervalSince1970 }
    }
    @State private var sheet: Sheet?
    @State private var copied = false
    @State private var warning = false

    private var ids: [String] {
        saved.split(separator: ",").map(String.init).filter { Meeting.savedZone($0) != nil }
    }

    private var choices: [String] { [""] + ids.filter { $0 != local.identifier } }
    // Leave the default unsaved so it follows the phone when traveling.
    private var bottom: String {
        get {
            savedBottom ?? Meeting.defaultPartner(local: local.identifier, top: top, choices: choices)
        }
        nonmutating set { savedBottom = newValue }
    }
    private func zone(_ id: String) -> TimeZone {
        guard choices.contains(id) else { return local }
        return Meeting.savedZone(id) ?? local
    }

    private func title(_ id: String) -> String {
        Meeting.savedTitle(id) ?? Meeting.name(local)
    }

    private func select(_ key: String, first: Bool) {
        if key == (first ? bottom : top) { (top, bottom) = (bottom, top) }
        else if first { top = key } else { bottom = key }
    }

    private func normalize() {
        if !choices.contains(top) { top = "" }
        if let savedBottom, !choices.contains(savedBottom) || savedBottom == top {
            self.savedBottom = nil
        }
    }

    var body: some View {
        TimelineView(.everyMinute) { tick in
            let date = selection ?? tick.date
            let a = zone(top), b = zone(bottom)
            GeometryReader { proxy in
                let height = min(232, max(172, (proxy.size.height - 286) / 2))
                ScrollView {
                    VStack(spacing: 0) {
                        header
                        Spacer(minLength: 18)
                        dateBar(date, a)
                        Spacer(minLength: 18)
                        card(date, top, height, true)
                        difference(date, a, b)
                        card(date, bottom, height, false)
                        Spacer(minLength: 24)
                        Button {
                            UIPasteboard.general.string = Meeting.clipboardText(date, [(a, title(top)), (b, title(bottom))], military)
                            copied = true
                        } label: {
                            Label(copied ? "Times copied" : "Copy both times",
                                  systemImage: copied ? "checkmark" : "doc.on.doc")
                                .font(.headline).foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 58)
                                .background(Color.ink, in: Capsule())
                        }
                        #if DEBUG
                        // The simulator runner cannot read another app's clipboard directly.
                        .accessibilityValue(copied && ProcessInfo.processInfo.environment["PLANNER_UI_TEST"] == "1"
                                            ? UIPasteboard.general.string ?? "" : "")
                        #endif
                        .sensoryFeedback(.success, trigger: copied) { _, new in new }
                        .task(id: copied) {
                            guard copied else { return }
                            #if DEBUG
                            // Slow simulator runners can take longer than the feedback
                            // interval to query the label and read the clipboard value.
                            if ProcessInfo.processInfo.environment["PLANNER_UI_TEST"] == "1" { return }
                            #endif
                            try? await Task.sleep(for: .seconds(2))
                            if !Task.isCancelled { copied = false }
                        }
                    }
                    .frame(minHeight: max(0, proxy.size.height-32))
                    .padding(.horizontal, 20).padding(.vertical, 16)
                }.scrollBounceBehavior(.basedOnSize)
            }
            .background(Color.paper.ignoresSafeArea())
            .foregroundStyle(Color.ink)
            .sheet(item: $sheet) { item in
                if item == .settings {
                    SettingsView(saved: $saved, military: $military, local: local)
                } else if item == .addTop || item == .addBottom {
                    NavigationStack {
                        PlaceSearch(saved: $saved, selecting: true) { id in
                            select(id == local.identifier ? "" : id, first: item == .addTop)
                        }
                        .toolbar { Button("Cancel") { sheet = nil } }
                    }
                } else {
                    Editor(date: date, zone: item == .second ? b : a,
                           title: title(item == .second ? bottom : top), dateOnly: item == .date,
                           military: military) { selection = $0 }
                }
            }
        }
        .onChange(of: choices, initial: true) { normalize() }
        .onChange(of: top + bottom + String(military)) { copied = false }
        .onChange(of: selection) { copied = false }
        .alert("That local time doesn’t exist", isPresented: $warning) {
            Button("Pick another time") { sheet = .first }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The clocks change on that date. Choose another date or time.") }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("When in the World").font(.system(size: 24, weight: .bold, design: .rounded))
                .tracking(-0.7).lineLimit(1).minimumScaleFactor(0.65)
            Spacer(minLength: 0)
            Button { selection = nil } label: {
                Label("Now", systemImage: "clock.arrow.circlepath").font(.subheadline.bold())
                    .padding(.horizontal, 12).frame(minHeight: 40)
                    .background(.white, in: Capsule())
            }
            Button { sheet = .settings } label: {
                Image(systemName: "gearshape").font(.title3).frame(width: 42,height: 44)
            }.accessibilityLabel("Settings")
        }
    }

    private func shift(_ date: Date, _ zone: TimeZone, _ days: Int) {
        let wall = Meeting.wall(date, zone).addingTimeInterval(Double(days * 86400))
        guard let next = Meeting.candidates(wall, zone).first else { warning = true; return }
        selection = next
    }

    private func dateBar(_ date: Date, _ zone: TimeZone) -> some View {
        HStack {
            Button { shift(date, zone, -1) } label: {
                Image(systemName: "chevron.left").frame(width: 46,height: 52)
            }.accessibilityLabel("Previous day")
            Button { sheet = .date } label: {
                Label(Meeting.format(date, zone, "EEE, MMM d, yyyy"), systemImage: "calendar")
                    .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 52)
            }.accessibilityHint("Choose a date in \(title(top))")
            Button { shift(date, zone, 1) } label: {
                Image(systemName: "chevron.right").frame(width: 46,height: 52)
            }.accessibilityLabel("Next day")
        }.font(.headline).background(.white, in: RoundedRectangle(cornerRadius: 18))
    }

    private func difference(_ date: Date, _ a: TimeZone, _ b: TimeZone) -> some View {
        HStack(spacing: 10) {
            Rectangle().fill(.quaternary).frame(height: 1)
            Text(Meeting.comparison(date, from: a, to: b, title: title(bottom)))
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Button { (top, bottom) = (bottom, top) } label: {
                Image(systemName: "arrow.up.arrow.down").font(.subheadline.bold())
                    .frame(width: 38,height: 38).background(.white, in: Circle()).padding(3)
            }.fixedSize().layoutPriority(2).accessibilityLabel("Swap time zones")
            Rectangle().fill(.quaternary).frame(height: 1)
        }.padding(.vertical, 5)
    }

    private func card(_ date: Date, _ id: String, _ height: CGFloat, _ first: Bool) -> some View {
        let z = zone(id)
        let hour = Meeting.calendar(z).component(.hour, from: date)
        let scene = Landscape(hour: hour)
        let title = self.title(id)
        let days = first ? 0 : Meeting.dayDifference(date, from: zone(top), to: z)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(choices, id: \.self) { key in
                        let name = key.isEmpty ? "Local · " + Meeting.name(local) : (City(key)?.label ?? self.title(key))
                        Button {
                            select(key, first: first)
                        } label: {
                            if key == id { Label(name, systemImage: "checkmark") }
                            else { Text(name) }
                        }
                    }
                    Divider()
                    Button("Add city or country", systemImage: "plus") { sheet = first ? .addTop : .addBottom }
                    Button("Manage time zones", systemImage: "gearshape") { sheet = .settings }
                } label: {
                    HStack(spacing: 7) {
                        if id.isEmpty { Image(systemName: "location.fill").font(.caption) }
                        Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                        Image(systemName: "chevron.down").font(.caption.bold())
                    }.padding(.horizontal, 13).frame(minHeight: 36)
                        .background(.white.opacity(scene.night ? 0.17 : 0.5), in: Capsule())
                        .frame(minHeight: 44)
                }.accessibilityLabel((id.isEmpty ? "Local, " : "") + title + ", change time zone")
                .accessibilityIdentifier(first ? "topZone" : "bottomZone")
                Spacer(minLength: 12)
            }
            Button { sheet = first ? .first : .second } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Spacer(minLength: 0)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Meeting.format(date,z,military ? "HH:mm" : "h:mm"))
                            .font(.system(size: 66,weight: .medium,design: .rounded)).tracking(-2)
                        if !military {
                            Text(Meeting.format(date,z,"a")).font(.system(size: 21,weight: .semibold,design: .rounded))
                        }
                        Image(systemName: "pencil").font(.body)
                    }.lineLimit(1).minimumScaleFactor(0.55).frame(maxWidth: 205, alignment: .leading)
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        Text(Meeting.format(date, z, "EEE, MMM d"))
                        if days != 0 {
                            let count = abs(days)
                            let unit = count == 1 ? "day" : "days"
                            Text((days > 0 ? "+" : "−") + "\(count) \(unit)")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.ink)
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(Color(hex: 0xFFDA61), in: Capsule())
                                .fixedSize()
                                .accessibilityLabel("\(count) \(unit) " + (days > 0 ? "later" : "earlier"))
                        }
                        if days == 0 {
                            Text("· " + Meeting.offset(date, z))
                        } else {
                            Text(Meeting.offset(date, z))
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(scene.night ? Color.ink.opacity(0.65) : Color.white.opacity(0.75), in: Capsule())
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(minHeight: 25)
                }.frame(maxWidth: .infinity,alignment: .leading)
                    .contentShape(Rectangle())
            }.accessibilityIdentifier(first ? "topTime" : "bottomTime").accessibilityHint("Edit the time in " + title)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 19)
        .frame(height: height).background(scene)
        .foregroundStyle(scene.night ? Color.white : Color.ink)
        .clipShape(RoundedRectangle(cornerRadius: 30,style: .continuous))
    }
}
