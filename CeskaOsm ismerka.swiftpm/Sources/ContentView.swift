import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: GameStore

    private let mapColumns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                VStack(spacing: 10) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("SPOKOJENÉ HRY")
                                .font(.caption.weight(.heavy))
                                .tracking(1.8)
                                .foregroundStyle(.secondary)
                            Text("Dobrodružná mapa")
                                .font(.largeTitle.bold())
                        }
                        Spacer()
                        NavigationLink {
                            AccountView()
                        } label: {
                            Image(systemName: "person.crop.circle")
                                .font(.title2)
                                .padding(10)
                                .background(.thinMaterial, in: Circle())
                        }
                    }
                    .padding(.horizontal, 4)

                    if let catalog = store.catalog {
                        LazyVGrid(columns: mapColumns, spacing: 10) {
                            ForEach(catalog.areas.indices, id: \.self) { index in
                                MapRegionCard(area: catalog.areas[index], index: index)
                            }
                        }
                        .frame(maxWidth: 980, maxHeight: .infinity, alignment: .top)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ContentUnavailableView(
                            "Mapa není dostupná",
                            systemImage: "map",
                            description: Text(store.errorMessage ?? "Katalog úrovní se nepodařilo načíst.")
                        )
                    }
                }
                .padding(.horizontal, proxy.size.width > 700 ? 22 : 12)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.91, green: 0.94, blue: 0.89))
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: GameLevel.self) { level in
                GameScreen(level: level)
                    .environmentObject(store)
            }
        }
        .tint(Color(red: 0.12, green: 0.27, blue: 0.43))
    }
}

private struct MapRegionCard: View {
    let area: GameArea
    let index: Int

    private let symbols = ["tree.fill", "building.2.fill", "mountain.2.fill", "snowflake", "water.waves", "moon.stars.fill", "gearshape.2.fill"]
    private let colors: [Color] = [
        Color(red: 0.25, green: 0.48, blue: 0.31),
        Color(red: 0.35, green: 0.43, blue: 0.57),
        Color(red: 0.66, green: 0.49, blue: 0.29),
        Color(red: 0.38, green: 0.57, blue: 0.68),
        Color(red: 0.23, green: 0.55, blue: 0.65),
        Color(red: 0.43, green: 0.42, blue: 0.58),
        Color(red: 0.57, green: 0.48, blue: 0.34)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(systemName: symbols[index % symbols.count])
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(colors[index % colors.count], in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(area.title)
                        .font(.subheadline.weight(.heavy))
                        .lineLimit(1)
                    Text(area.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text("\(area.levels.count) míst")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            // Six fixed columns keep every stop inside its region card.
            // Longer regions (currently ZA MĚSTEM) wrap into a second row.
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6),
                alignment: .center,
                spacing: 8
            ) {
                ForEach(area.levels) { level in
                    NavigationLink(value: level) {
                        VStack(spacing: 4) {
                            ZStack {
                                Circle()
                                    .fill(colors[index % colors.count].opacity(0.16))
                                    .frame(width: 34, height: 34)
                                Circle()
                                    .stroke(colors[index % colors.count], lineWidth: 2)
                                    .frame(width: 34, height: 34)
                                Text("\(level.sublevel)")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(colors[index % colors.count])
                            }
                            Text(level.mapLabel ?? level.title)
                                .font(.system(size: 9, weight: .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity)
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, minHeight: area.levels.count > 6 ? 158 : 112, alignment: .leading)
        .background(Color.white.opacity(0.88), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(colors[index % colors.count].opacity(0.22), lineWidth: 1))
    }
}

private struct GameScreen: View {
    let level: GameLevel
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss
    @State private var dragStart: CellPoint?

    var body: some View {
        GeometryReader { proxy in
            let landscape = proxy.size.width > proxy.size.height
            let horizontalPadding: CGFloat = landscape ? 16 : 12
            let availableWidth = proxy.size.width - horizontalPadding * 2

            Group {
                if landscape {
                    HStack(spacing: 18) {
                        VStack(spacing: 8) {
                            gameHeader
                            board(side: min(proxy.size.height - 105, availableWidth * 0.72))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        wordPanel
                            .frame(width: min(availableWidth * 0.34, 300))
                    }
                } else {
                    VStack(spacing: 8) {
                        gameHeader
                        board(side: min(availableWidth, proxy.size.height - 220))
                        wordPanel
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.97, green: 0.96, blue: 0.92))
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.headline.weight(.bold))
                }
            }
            ToolbarItem(placement: .principal) {
                Text(level.mapLabel ?? level.title)
                    .font(.headline)
                    .lineLimit(1)
            }
        }
        .onAppear { store.start(level) }
        .alert("Úroveň dokončena!", isPresented: Binding(
            get: { store.completionStars != nil },
            set: { if !$0 { store.completionStars = nil } }
        )) {
            Button("Pokračovat", role: .cancel) { store.completionStars = nil }
        } message: {
            Text("Získáváš \(store.completionStars ?? 0) z 3 hvězdiček.")
        }
        .alert("Chyba", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    private var gameHeader: some View {
        VStack(spacing: 3) {
            Text("KAPITOLA \(level.chapter) · \(level.title)")
                .font(.caption2.weight(.bold))
                .tracking(1)
                .foregroundStyle(.secondary)
            Text(level.name)
                .font(.title3.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if let state = store.currentState {
                Text("NALEZENO \(state.foundWords.count)/\(level.words.count)   ·   CHYBNÉ TAHY \(state.mistakes)")
                    .font(.caption2.monospaced().weight(.semibold))
                    .foregroundStyle(.secondary)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func board(side: CGFloat) -> some View {
        let safeSide = max(220, side)
        let cellSide = safeSide / CGFloat(GameEngine.size)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: GameEngine.size)
        return ZStack {
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(0..<(GameEngine.size * GameEngine.size), id: \.self) { index in
                    let row = index / GameEngine.size
                    let column = index % GameEngine.size
                    let letter = store.currentState?.board[safe: row]?[safe: column] ?? " "
                    Text(letter)
                        .font(.system(size: max(12, safeSide / 10 * 0.55), weight: .semibold, design: .rounded))
                        .minimumScaleFactor(0.55)
                        .lineLimit(1)
                        .frame(width: cellSide, height: cellSide)
                        .background(Color(red: 0.98, green: 0.96, blue: 0.91))
                        .overlay(Rectangle().stroke(Color(red: 0.78, green: 0.75, blue: 0.68), lineWidth: 0.45))
                }
            }
            Canvas { context, canvasSize in
                guard let state = store.currentState else { return }
                let lines = state.lines + (store.previewLine.map { [$0] } ?? [])
                for line in lines {
                    var path = Path()
                    path.move(to: CGPoint(
                        x: (CGFloat(line.start.column) + 0.5) * canvasSize.width / 10,
                        y: (CGFloat(line.start.row) + 0.5) * canvasSize.height / 10
                    ))
                    path.addLine(to: CGPoint(
                        x: (CGFloat(line.end.column) + 0.5) * canvasSize.width / 10,
                        y: (CGFloat(line.end.row) + 0.5) * canvasSize.height / 10
                    ))
                    context.stroke(
                        path,
                        with: .color(Color(red: 0.10, green: 0.25, blue: 0.43).opacity(0.72)),
                        style: StrokeStyle(lineWidth: canvasSize.width / 10 * 0.58, lineCap: .round)
                    )
                }
            }
            .allowsHitTesting(false)
        }
        .frame(width: safeSide, height: safeSide)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    let start = cell(at: value.startLocation, side: safeSide)
                    let end = cell(at: value.location, side: safeSide)
                    if dragStart == nil { dragStart = start }
                    if let dragStart { store.setPreview(start: dragStart, end: end) }
                }
                .onEnded { value in
                    let start = dragStart ?? cell(at: value.startLocation, side: safeSide)
                    let end = cell(at: value.location, side: safeSide)
                    store.submit(start: start, end: end)
                    dragStart = nil
                }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .layoutPriority(1)
    }

    private var wordPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("HLEDEJ SLOVA")
                    .font(.caption.weight(.heavy))
                    .tracking(1)
                Spacer()
                Button {
                    store.restart()
                } label: {
                    Label("Nová mřížka", systemImage: "arrow.clockwise")
                        .labelStyle(.iconOnly)
                }
                .accessibilityLabel("Nová mřížka")
            }
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 5) {
                ForEach(level.words, id: \.self) { word in
                    let found = store.currentState?.foundWords.contains(word) == true
                    HStack(spacing: 5) {
                        Image(systemName: found ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(found ? Color.green : Color.gray)
                            .font(.caption)
                        Text(word)
                            .font(.system(.caption, design: .rounded).weight(.medium))
                            .strikethrough(found)
                            .foregroundStyle(found ? Color.gray : Color.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .padding(10)
        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 14))
    }

    private func cell(at point: CGPoint, side: CGFloat) -> CellPoint {
        let cellSize = side / CGFloat(GameEngine.size)
        return CellPoint(
            row: min(9, max(0, Int(point.y / cellSize))),
            column: min(9, max(0, Int(point.x / cellSize)))
        )
    }
}

private extension Array {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
