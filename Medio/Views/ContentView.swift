import SwiftUI

struct ContentView: View {
    @StateObject private var session = ComparisonSession()

    var body: some View {
        HStack(spacing: 0) {
            pane(.left)
            changeMap
            pane(.right)
        }
        .frame(minWidth: 680, minHeight: 320)
        .background(Color(nsColor: .textBackgroundColor))
        .focusedSceneObject(session)
        .toolbar {
            ToolbarItem(placement: .principal) {
                navigation.disabled(session.isUpdating)
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Toggle(isOn: $session.linked) {
                    Label("Link Scrolling", systemImage: "link")
                }
                .help("Scroll both editors together")
                Button(action: session.swap) {
                    Label("Swap Sides", systemImage: "arrow.left.arrow.right")
                }
                .disabled(empty)
                .help("Swap original and revised text (⇧⌘S)")
                TitleBarAccessory()
            }
        }
    }

    private var empty: Bool {
        session.comparison.original.isEmpty && session.comparison.revised.isEmpty
    }

    private var status: String {
        let result = session.comparison
        if result.changes.isEmpty && session.isUpdating { return "Comparing…" }
        if empty { return "Medio" }
        if result.changes.isEmpty { return "Texts match" }
        if let index = session.current { return "Change \(index + 1) of \(result.changes.count)" }
        return result.changes.count == 1 ? "1 change" : "\(result.changes.count) changes"
    }

    @ViewBuilder private var navigation: some View {
        let result = session.comparison
        if !result.changes.isEmpty {
            HStack(spacing: 6) {
                Button { session.step(forward: false) } label: {
                    Label("Previous Change", systemImage: "chevron.up")
                }
                .labelStyle(.iconOnly)
                .help("Previous change (⇧⌘G)")
                Menu {
                    ForEach(result.changes.indices, id: \.self) { index in
                        Button {
                            session.go(to: index)
                        } label: {
                            let name = result.changes[index].description
                            if index == session.current {
                                Label(name, systemImage: "checkmark")
                            } else {
                                Text(name)
                            }
                        }
                    }
                } label: {
                    Text(status).monospacedDigit()
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Jump to a change")
                Button { session.step(forward: true) } label: {
                    Label("Next Change", systemImage: "chevron.down")
                }
                .labelStyle(.iconOnly)
                .help("Next change (⌘G)")
            }
        } else {
            HStack(spacing: 5) {
                if !empty && !session.isUpdating {
                    Image(systemName: "checkmark.circle").foregroundStyle(.green)
                }
                Text(status).fontWeight(.medium)
            }
        }
    }

    private func pane(_ side: DiffSide) -> some View {
        let left = side == .left
        let name = left ? "Original" : "Revised"
        let lines = session.comparison.lines(on: side)
        let isEmpty = session.editor(side)?.string.isEmpty ?? true
        let focused = session.focused == side
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { session.focus(side) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: left ? "minus" : "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(left ? Color.red : .green)
                        Text(name).fontWeight(.semibold)
                    }
                }
                .buttonStyle(.plain)
                .help(left ? "Focus original (⌘1)" : "Focus revised (⌘2)")
                if !lines.isEmpty {
                    let count = lines.count
                    Text(count == 1 ? "1 line" : "\(count) lines")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { session.paste(side) } label: {
                    HStack(spacing: 5) {
                        Label(isEmpty ? "Paste" : "Replace", systemImage: "doc.on.clipboard")
                        if isEmpty {
                            Text(left ? "⇧⌘1" : "⇧⌘2").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityLabel(isEmpty ? "Paste into \(name)" : "Replace \(name) from clipboard")
                .help(left ? "Replace original from clipboard (⇧⌘1)" : "Replace revision from clipboard (⇧⌘2)")
                Button { session.copy(side) } label: {
                    Label("Copy \(name)", systemImage: "doc.on.doc")
                        .labelStyle(.iconOnly)
                        .frame(width: 24, height: 24)
                }
                .disabled(isEmpty)
                .help("Copy all \(name.lowercased()) text")
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 16)
            .frame(height: 42)
            .background(Color(nsColor: .windowBackgroundColor))
            .overlay(alignment: .bottom) {
                Divider()
                if focused { Rectangle().fill(Color.accentColor).frame(height: 2) }
            }
            DiffTextView(session: session, side: side, comparison: session.comparison, current: session.current)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .topLeading) {
                    if isEmpty {
                        Text(left ? "Type or paste original text" : "Type or paste revised text")
                            .font(.system(size: 14, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 69)
                            .padding(.top, 15)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
        }
        .frame(minWidth: 0, maxWidth: .infinity)
    }

    // Each half of a tick denotes changes on that side. The map stays in
    // document order even when additions shift the line numbers apart.
    private var changeMap: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 42)
            GeometryReader { proxy in
                let markers = session.comparison.markers(height: proxy.size.height)
                Canvas { context, size in
                    for (index, marker) in markers.enumerated() {
                        let change = marker.change
                        let y = marker.top
                        let height = marker.height
                        if index == session.current {
                            let box = CGRect(x: 0, y: y - 2, width: size.width, height: height + 4)
                            context.stroke(Path(roundedRect: box.insetBy(dx: 0.5, dy: 0), cornerRadius: 2),
                                           with: .color(.primary), lineWidth: 1)
                        }
                        if !change.original.isEmpty {
                            context.fill(Path(CGRect(x: 2, y: y, width: 4, height: height)), with: .color(.red))
                        }
                        if !change.revised.isEmpty {
                            context.fill(Path(CGRect(x: 8, y: y, width: 4, height: height)), with: .color(.green))
                        }
                    }
                }
                .contentShape(Rectangle())
                .allowsHitTesting(!session.isUpdating && !markers.isEmpty)
                .onTapGesture { location in
                    let nearest = markers.indices.min {
                        markers[$0].distance(to: location.y) < markers[$1].distance(to: location.y)
                    }
                    if let nearest { session.go(to: nearest) }
                }
                .help("Click to jump to the nearest change")
                .accessibilityHidden(true) // All destinations are available in the toolbar menu.
            }
        }
        .frame(width: 14)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .leading) { Divider() }
        .overlay(alignment: .trailing) { Divider() }
    }
}
