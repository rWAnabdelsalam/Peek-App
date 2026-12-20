import SwiftData
import SwiftUI

/// One screen to check a program: the event on top, then only what needs you, then everything that's ready.
/// Conflicts are resolved right on the card; nothing is guessed.
struct ReviewView: View {
    @Bindable var model: ReviewViewModel
    var onSaved: () -> Void
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: EditTarget?
    @State private var saveError: String?
    @State private var showingReady = false
    @State private var editingDetails = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: PeekMetrics.gap) {
                eventCard

                if model.blockingCount > 0 {
                    HStack {
                        Text("Needs you")
                        Text(verbatim: "\(model.blockingCount)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.ink)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Color.accentSoft, in: Capsule())
                            .contentTransition(.numericText(value: Double(model.blockingCount)))
                    }
                    .peekSectionTitle()
                    ForEach(model.conflicts) { draft in
                        ConflictCard(draft: draft, dayLabel: model.dayLabel(draft.dayIndex),
                                     onRoom: { room in choose { model.chooseRoom(draft.id, room) } },
                                     onTime: { minutes in choose { model.chooseStart(draft.id, minutes) } },
                                     onOpen: { editing = EditTarget(id: draft.id) })
                            .transition(.scale(scale: 0.96).combined(with: .opacity))
                    }
                    ForEach(model.toCheck) { draft in
                        CheckCard(draft: draft, dayLabel: model.dayLabel(draft.dayIndex),
                                  onConfirm: { choose { model.confirm(draft.id) } },
                                  onOpen: { editing = EditTarget(id: draft.id) })
                            .transition(.scale(scale: 0.96).combined(with: .opacity))
                    }
                }

                readySection
            }
            .padding(PeekMetrics.padding)
            .padding(.bottom, 12)
            .animation(PeekMotion.animation(reduceMotion), value: model.drafts)
        }
        .background(PeekBackdrop().ignoresSafeArea())
        .navigationTitle("Check the Program")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { saveBar }
        .onAppear { showingReady = model.blockingCount == 0 }
        .onChange(of: model.blockingCount) { _, count in
            if count == 0 { withAnimation(PeekMotion.animation(reduceMotion)) { showingReady = true } }
        }
        .onChange(of: model.firstDay) { model.redraft() }
        .onChange(of: model.dayCount) { model.redraft() }
        .onChange(of: model.timeZone) { model.redraft() }
        .sheet(item: $editing) { target in
            let id = target.id
            if let index = model.index(of: id) {
                NavigationStack {
                    DraftEditorView(draft: $model.drafts[index], dayCount: model.dayCount, dayLabel: model.dayLabel,
                                    onDelete: { editing = nil; model.delete(id) })
                }
            }
        }
        .alert("Couldn't save", isPresented: .constant(saveError != nil), presenting: saveError) { _ in
            Button("OK") { saveError = nil }
        } message: { Text($0) }
    }

    private func choose(_ change: () -> Void) {
        withAnimation(PeekMotion.animation(reduceMotion)) { change() }
    }

    // MARK: Event

    private var eventCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Event name", text: $model.eventName, axis: .vertical)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .tint(.white)
            Text("\(model.drafts.count) sessions found. Tap a session to see the original text.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
            if let rejected = model.outcome?.rejected.count, rejected > 0 {
                Label("\(rejected) items weren't in the program's text and were left out.", systemImage: "eye.slash")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.75))
            }

            Button {
                withAnimation(PeekMotion.animation(reduceMotion)) { editingDetails.toggle() }
            } label: {
                HStack(alignment: .top, spacing: 8) {
                    FlowRow {
                        detailChip(PeekFormat.day(model.firstDay, in: .current), systemImage: "calendar")
                        detailChip(String(localized: "\(model.dayCount) days", locale: PeekFormat.locale), systemImage: "square.stack")
                        detailChip(PeekFormat.timeZoneName(model.timeZone), systemImage: "globe")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(editingDetails ? 180 : 0))
                        .padding(.top, 8)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Event dates and time zone"))
            .accessibilityHint(Text("Peek guessed these from the program."))

            if editingDetails {
                VStack(spacing: 0) {
                    DatePicker("First day", selection: $model.firstDay, displayedComponents: .date)
                        .padding(.vertical, 8)
                    Divider()
                    Stepper(value: $model.dayCount, in: 1...14) {
                        Text("\(model.dayCount) days")
                    }
                    .padding(.vertical, 8)
                    Divider()
                    NavigationLink {
                        TimeZonePicker(selection: $model.timeZone)
                    } label: {
                        LabeledContent("Time zone", value: PeekFormat.timeZoneName(model.timeZone))
                            .padding(.vertical, 12)
                    }
                    Text("Times are kept in the event's time zone, so they stay right when you travel. Changing these reads the program again.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.surface, in: RoundedRectangle(cornerRadius: PeekMetrics.smallRadius, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(PeekMetrics.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PeekBrandGradient().clipShape(RoundedRectangle(cornerRadius: PeekMetrics.cardRadius, style: .continuous)) }
    }

    private func detailChip(_ text: String, systemImage: String) -> some View {
        Label { Text(verbatim: text).lineLimit(1) } icon: { Image(systemName: systemImage) }
            .labelStyle(TightLabelStyle())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .glassEffect(.regular.tint(.white.opacity(0.08)), in: .capsule)
    }

    // MARK: Ready

    @ViewBuilder private var readySection: some View {
        Button {
            withAnimation(PeekMotion.animation(reduceMotion)) { showingReady.toggle() }
        } label: {
            HStack {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityHidden(true)
                Text("Ready")
                Text(verbatim: "\(model.ready.count)")
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(model.ready.count)))
                Spacer()
                Image(systemName: "chevron.down")
                    .rotationEffect(.degrees(showingReady ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .peekSectionTitle()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(showingReady ? Text("Shown") : Text("Hidden"))

        if showingReady {
            VStack(spacing: 0) {
                ForEach(model.ready) { draft in
                    Button { editing = EditTarget(id: draft.id) } label: {
                        ReadyRow(draft: draft, dayLabel: model.dayLabel(draft.dayIndex))
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) { model.delete(draft.id) }
                    }
                    if draft.id != model.ready.last?.id { Divider().padding(.leading, 16) }
                }
            }
            .background(Color.surface, in: RoundedRectangle(cornerRadius: PeekMetrics.cardRadius, style: .continuous))
        }

        Button {
            editing = EditTarget(id: model.addManualSession())
        } label: {
            Label("Add a Session", systemImage: "plus")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Color.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.brandBlue)
        .accessibilityIdentifier("review.add")
    }

    // MARK: Save

    private var saveBar: some View {
        Button {
            save()
        } label: {
            Group {
                if model.canSave {
                    Text("Save \(model.savableDrafts.count) sessions")
                } else {
                    Text("Check \(model.blockingCount) more to save")
                }
            }
            .contentTransition(.numericText())
        }
        .buttonStyle(PillButtonStyle(systemImage: model.canSave ? "checkmark" : "hand.point.up.left"))
        .disabled(!model.canSave)
        .animation(PeekMotion.animation(reduceMotion), value: model.canSave)
        .padding(.horizontal, PeekMetrics.padding)
        .padding(.bottom, 8)
        .accessibilityIdentifier("review.save")
    }

    private func save() {
        do {
            try services.scheduleService(modelContext).save(name: model.eventName, eventContext: model.context,
                                                            drafts: model.savableDrafts)
            onSaved()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

/// Which draft the editor sheet shows.
struct EditTarget: Identifiable { let id: UUID }

// MARK: Cards

/// Day and time as two separate pieces, so they order correctly in right-to-left languages.
struct DraftWhen: View {
    let draft: SessionDraft
    let dayLabel: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { pieces }
            VStack(alignment: .leading, spacing: 4) { pieces }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder private var pieces: some View {
        Label { Text(verbatim: dayLabel) } icon: { Image(systemName: "calendar") }
            .labelStyle(TightLabelStyle())
        Label { Text(verbatim: PeekFormat.minutesRange(draft.startMinutes, draft.endMinutes)) } icon: { Image(systemName: "clock") }
            .labelStyle(TightLabelStyle())
            .monospacedDigit()
    }
}

/// The program printed two rooms or two times. The user taps the right one here; Peek never picks.
struct ConflictCard: View {
    let draft: SessionDraft
    let dayLabel: String
    var onRoom: (String) -> Void
    var onTime: (Int) -> Void
    var onOpen: () -> Void
    @Namespace private var selection

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            StatusLabel(title: "Pick one", systemImage: "arrow.triangle.branch", tint: .orange)
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(draft.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                    DraftWhen(draft: draft, dayLabel: dayLabel)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if draft.issues.contains(.multipleRooms) {
                Text("Which room?").font(.subheadline.weight(.semibold))
                chips(draft.roomOptions.map { ($0, $0) }, selected: draft.room) { onRoom($0) }
            }
            if draft.issues.contains(.multipleTimes) {
                Text("Which start time?").font(.subheadline.weight(.semibold))
                chips(draft.startOptions.map { (PeekFormat.minutes($0), $0) }, selected: nil) { onTime($0) }
            }
            Text(verbatim: draft.sourceText)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .peekCard()
    }

    private func chips<Value: Hashable>(_ options: [(String, Value)], selected: Value?, action: @escaping (Value) -> Void) -> some View {
        FlowRow {
            ForEach(options, id: \.1) { option in
                Button { action(option.1) } label: {
                    Text(verbatim: option.0)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background {
                            if selected == option.1 {
                                Capsule().fill(Color.accentSoft).matchedGeometryEffect(id: "chosen", in: selection)
                            } else {
                                Capsule().strokeBorder(Color.hairline, lineWidth: 1.5)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: option.0))
            }
        }
    }
}

/// Something Peek wasn't sure about. One tap to accept, or open it to fix.
struct CheckCard: View {
    let draft: SessionDraft
    let dayLabel: String
    var onConfirm: () -> Void
    var onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            StatusLabel(title: "Check this", systemImage: "exclamationmark.magnifyingglass", tint: .orange)
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(draft.title.isEmpty ? String(localized: "Untitled session") : draft.title)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    DraftWhen(draft: draft, dayLabel: dayLabel)
                    if let room = draft.room {
                        Label { Text(verbatim: room) } icon: { Image(systemName: "mappin") }
                            .labelStyle(TightLabelStyle())
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if let issue = draft.issues.first(where: { !$0.isConflict }) {
                Text(issue.explanation)
                    .font(.subheadline)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Text(verbatim: draft.sourceText)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(3)
            HStack(spacing: 10) {
                Button(action: onConfirm) {
                    Label("Looks right", systemImage: "checkmark")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .foregroundStyle(.white)
                        .background(Color.brandBlue, in: Capsule())
                }
                Button(action: onOpen) {
                    Text("Edit")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1.5))
                }
            }
            .buttonStyle(.plain)
        }
        .peekCard()
    }
}

/// A session that's ready, in the folded list.
struct ReadyRow: View {
    let draft: SessionDraft
    let dayLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(draft.title).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            DraftWhen(draft: draft, dayLabel: dayLabel)
            if let room = draft.room ?? draft.roomOptions.first {
                Label { Text(verbatim: room) } icon: { Image(systemName: "mappin") }
                    .labelStyle(TightLabelStyle())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Lays chips out in rows, wrapping when they don't fit.
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let added = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += added
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

/// Searchable list of time zones, shown by city name.
struct TimeZonePicker: View {
    @Binding var selection: TimeZone
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var zones: [TimeZone] {
        TimeZone.knownTimeZoneIdentifiers.compactMap(TimeZone.init(identifier:)).filter { zone in
            query.isEmpty || PeekFormat.timeZoneName(zone).localizedStandardContains(query)
                || zone.identifier.localizedStandardContains(query)
        }
    }

    var body: some View {
        List(zones, id: \.identifier) { zone in
            Button {
                selection = zone
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading) {
                        Text(verbatim: PeekFormat.timeZoneName(zone))
                        Text(verbatim: zone.identifier.replacingOccurrences(of: "_", with: " "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if zone.identifier == selection.identifier {
                        Image(systemName: "checkmark").foregroundStyle(Color.brandBlue)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .searchable(text: $query)
        .navigationTitle("Time zone")
    }
}

#if DEBUG
#Preview {
    NavigationStack { ReviewView(model: PreviewData.reviewModel, onSaved: {}) }
        .previewEnvironment()
}
#endif
