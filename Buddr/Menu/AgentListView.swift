import SwiftUI

/// Content of the menu bar window: all agents grouped by source and workspace, the settings and "Quit".
///
/// Information only – the rows can't be clicked to focus an agent.
struct AgentListView: View {
    let store: SnapshotStore
    @Bindable var preferences: Preferences
    let hiding: BuddyHiding
    let updates: UpdateChecker
    /// Called when the list is shown, to poll right away.
    let onOpen: @MainActor () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let snapshot = store.snapshot {
                let overview = AgentOverview(snapshot)
                HStack {
                    Text(Self.summary(overview.statusCounts))
                        .font(.headline)
                    Spacer()
                    if hiding.isHidden {
                        Button("Show \(preferences.shownBuddy.name)") {
                            hiding.show()
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                Divider()
                OverviewList(overview: overview)
            } else {
                Text("Loading…")
                    .foregroundStyle(.secondary)
                    .padding(12)
            }
            Divider()
            #if DEBUG
                DebugSection()
                    .padding(8)
                Divider()
            #endif
            VStack(alignment: .leading, spacing: 8) {
                if BuddyID.allCases.count > 1 {
                    BuddySettings(preferences: preferences)
                }
                BackendSettings(preferences: preferences)
                AnimationSettings(preferences: preferences)
                HideSettings(preferences: preferences)
                HoverSettings(preferences: preferences)
                NamePlateSettings(preferences: preferences)
                UpdateSettings(preferences: preferences, updates: updates)
                HStack {
                    Toggle("Watch Remote Machines", isOn: $preferences.watchesRemoteMachines)
                        .toggleStyle(.checkbox)
                    Spacer()
                    Button("Quit Buddr") {
                        NSApplication.shared.terminate(nil)
                    }
                    .keyboardShortcut("q")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(width: 360)
        // A `MenuBarExtra` window calls `onAppear` every time it opens (checked in the running app).
        .onAppear(perform: onOpen)
    }

    /// "1 blocked · 2 working", or "No agents".
    private static func summary(_ counts: [AgentOverview.StatusCount]) -> String {
        counts.isEmpty ? "No agents" : counts.map { "\($0.count) \($0.status.rawValue)" }.joined(separator: " · ")
    }
}

/// "Buddy: Earth / … / Take Turns", and how often they take turns. Shown only when there is more than one buddy.
private struct BuddySettings: View {
    @Bindable var preferences: Preferences

    var body: some View {
        HStack {
            Picker("Buddy", selection: $preferences.buddyChoice) {
                ForEach(BuddyID.menuOrder, id: \.self) { id in
                    Text(id.name).tag(BuddyChoice.one(id))
                }
                Divider()
                Text("Take Turns").tag(BuddyChoice.takingTurns)
            }
            .fixedSize()
            if preferences.buddyChoice == .takingTurns {
                Picker("Turn", selection: $preferences.buddyTurnMinutes) {
                    ForEach(Preferences.buddyTurnMinutesChoices, id: \.self) { minutes in
                        Text("every \(minutes) min").tag(minutes)
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
        }
    }
}

/// "Agents from:" and a checkbox per backend, named by its CLI as in the list's section headers. The last checked one
/// can't be unchecked.
private struct BackendSettings: View {
    @Bindable var preferences: Preferences

    var body: some View {
        HStack {
            Text("Agents from:")
            ForEach(Backend.allCases, id: \.self) { backend in
                Toggle(backend.rawValue, isOn: reads(backend))
                    .disabled(!preferences.canStopReading(backend))
            }
        }
        .toggleStyle(.checkbox)
    }

    private func reads(_ backend: Backend) -> Binding<Bool> {
        Binding {
            preferences.backends.contains(backend)
        } set: { read in
            preferences.setBackend(backend, read: read)
        }
    }
}

/// "Animation: Off / On Change / Always", and how long after a change in the `onChange` mode.
private struct AnimationSettings: View {
    @Bindable var preferences: Preferences

    var body: some View {
        HStack {
            Picker("Animation", selection: $preferences.animationMode) {
                ForEach(AnimationMode.allCases, id: \.self) { mode in
                    Text(Self.title(mode)).tag(mode)
                }
            }
            .fixedSize()
            if preferences.animationMode == .onChange {
                Picker("Animated for", selection: $preferences.animationSeconds) {
                    ForEach(Preferences.animationSecondsChoices, id: \.self) { seconds in
                        Text(Self.title(seconds: seconds)).tag(seconds)
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
        }
    }

    private static func title(_ mode: AnimationMode) -> String {
        switch mode {
        case .off: "Off"
        case .onChange: "On Change"
        case .always: "Always"
        }
    }

    /// "for 5 s", "for 1 min".
    private static func title(seconds: Int) -> String {
        seconds.isMultiple(of: 60) ? "for \(seconds / 60) min" : "for \(seconds) s"
    }
}

/// "Hide: Never / When Idle / Unless Needed", and after how long.
private struct HideSettings: View {
    @Bindable var preferences: Preferences

    var body: some View {
        HStack {
            Picker("Hide", selection: $preferences.hideMode) {
                ForEach(HideMode.allCases, id: \.self) { mode in
                    Text(Self.title(mode)).tag(mode)
                }
            }
            .fixedSize()
            if preferences.hideMode != .never {
                Picker("Hide after", selection: $preferences.hideMinutes) {
                    ForEach(Preferences.hideMinutesChoices, id: \.self) { minutes in
                        Text("after \(minutes) min").tag(minutes)
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
        }
    }

    private static func title(_ mode: HideMode) -> String {
        switch mode {
        case .never: "Never"
        case .whenIdle: "When Idle"
        case .unlessNeeded: "Unless Needed"
        }
    }
}

/// "On Hover: Stay / Fade / Fade & Click Through", and how to grab a buddy that lets clicks through (press ⌥ once).
private struct HoverSettings: View {
    @Bindable var preferences: Preferences

    var body: some View {
        HStack {
            Picker("On Hover", selection: $preferences.hoverMode) {
                ForEach(HoverMode.allCases, id: \.self) { mode in
                    Text(Self.title(mode)).tag(mode)
                }
            }
            .fixedSize()
            if preferences.hoverMode == .fadeAndClickThrough {
                Text("⌥ to grab")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private static func title(_ mode: HoverMode) -> String {
        switch mode {
        case .stay: "Stay"
        case .fade: "Fade"
        case .fadeAndClickThrough: "Fade & Click Through"
        }
    }
}

/// "Name Plate" and, while it is on, which parts it shows. Unchecking the last part turns the plate off.
private struct NamePlateSettings: View {
    @Bindable var preferences: Preferences

    var body: some View {
        HStack {
            Toggle("Name Plate:", isOn: $preferences.showsNamePlate)
            if preferences.showsNamePlate {
                ForEach(NamePlate.Field.allCases, id: \.self) { field in
                    Toggle(Self.title(field), isOn: shows(field))
                }
            }
        }
        .toggleStyle(.checkbox)
    }

    private func shows(_ field: NamePlate.Field) -> Binding<Bool> {
        Binding {
            preferences.namePlateFields.contains(field)
        } set: { shown in
            preferences.setNamePlate(field, shown: shown)
        }
    }

    private static func title(_ field: NamePlate.Field) -> String {
        switch field {
        case .machine: "Machine"
        case .workspace: "Workspace"
        case .title: "Title"
        }
    }
}

/// The running version with its commit, "Check for Updates Daily", "Check Now" and what the last check found.
private struct UpdateSettings: View {
    @Bindable var preferences: Preferences
    let updates: UpdateChecker

    var body: some View {
        Text("Version \(RuntimeEnvironment.versionDescription)")
            .font(.callout)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
        HStack {
            Toggle("Check for Updates Daily", isOn: $preferences.checksForUpdates)
                .toggleStyle(.checkbox)
            Spacer()
            Button("Check Now") {
                Task { await updates.checkNow() }
            }
            .disabled(updates.state == .checking)
        }
        UpdateStatus(state: updates.state)
    }
}

/// What the last update check found; nothing before the first one.
private struct UpdateStatus: View {
    let state: UpdateChecker.State

    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            switch state {
            case .unchecked:
                EmptyView()
            case .checking:
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Checking for updates…")
                }
                .foregroundStyle(.secondary)
            case .upToDate(let version):
                Label {
                    Text("Buddr \(version.description) is up to date")
                } icon: {
                    Image(systemName: "checkmark.circle")
                }
                .foregroundStyle(.secondary)
            case .available(let release):
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Label {
                            Text("Buddr \(release.version.description) is available")
                        } icon: {
                            Image(systemName: "arrow.down.circle.fill")
                                .foregroundStyle(.blue)
                        }
                        Spacer()
                        Button("Download") {
                            openURL(release.pageURL)
                        }
                    }
                    if HomebrewCask.isInstalled {
                        Text("With Homebrew: \(Text(HomebrewCask.upgradeCommand).monospaced())")
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            case .failed(let message):
                FailureRow(message: message)
            }
        }
        .font(.callout)
    }
}

/// The sections, as tall as their content up to `maxHeight`; taller lists scroll.
private struct OverviewList: View {
    let overview: AgentOverview

    private static let maxHeight: CGFloat = 480

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            sections
                .padding(12)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
        }
        .frame(height: min(contentHeight, Self.maxHeight))
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(overview.generalFailures, id: \.self) { message in
                FailureRow(message: message)
            }
            ForEach(overview.sections) { section in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(section.title.uppercased())
                            .font(.caption.weight(.semibold))
                        Spacer()
                        if let tag = section.tag {
                            Text(tag)
                                .font(.caption)
                        }
                    }
                    .foregroundStyle(.secondary)
                    if let failure = section.failure {
                        FailureRow(message: failure)
                    } else if section.workspaces.isEmpty {
                        Text("No agents")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(section.workspaces) { workspace in
                        WorkspaceView(workspace: workspace)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct WorkspaceView: View {
    let workspace: AgentOverview.WorkspaceGroup

    @State private var unfolded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(workspace.label)
                .font(.callout.weight(.semibold))
            let folded = workspace.foldsIdleAgents && !unfolded
            ForEach(folded ? workspace.activeAgents : workspace.agents, id: \.paneID) { agent in
                AgentRow(agent: agent)
            }
            if workspace.foldsIdleAgents {
                Button {
                    unfolded.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: folded ? "chevron.right" : "chevron.down")
                            .frame(width: 14)
                        Text(folded ? "\(workspace.idleCount) idle" : "Fold idle")
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 4)
    }
}

private struct AgentRow: View {
    let agent: AgentRecord

    var body: some View {
        HStack(spacing: 6) {
            StatusIcon(status: agent.status)
            Text(agent.displayTitle)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            Text([agent.agent, agent.status.rawValue].compactMap(\.self).joined(separator: " · "))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
        }
        .font(.callout)
        .help(agent.cwd ?? agent.displayTitle)
    }
}

/// A status told apart by shape as well as by color.
private struct StatusIcon: View {
    let status: AgentStatus

    var body: some View {
        Image(systemName: symbol)
            .foregroundStyle(color)
            .frame(width: 14)
            .accessibilityLabel(status.rawValue)
    }

    private var symbol: String {
        switch status {
        case .blocked: "exclamationmark.circle.fill"
        case .done: "checkmark.circle.fill"
        case .working: "ellipsis.circle.fill"
        case .idle: "circle"
        case .unknown: "questionmark.circle"
        }
    }

    private var color: Color {
        switch status {
        case .blocked: .red
        case .done: .green
        case .working: .blue
        case .idle, .unknown: .secondary
        }
    }
}

private struct FailureRow: View {
    let message: String

    var body: some View {
        Label {
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
        }
        .help(message)
    }
}
