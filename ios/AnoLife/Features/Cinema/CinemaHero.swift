import AnoCore
import SwiftUI

/// One movie filling the top of AnoCinema.
struct CinemaHero: View {
    let movie: Movie
    let reason: String
    let changed: () async -> Void

    @Environment(\.palette) private var palette
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: []) private var records: FetchedResults<MovieRecord>
    @State private var image: UIImage?
    @State private var errorMessage: String?

    var body: some View {
        let page = Color(rgb: palette.cinema[2])
        let isWaiting = records.first { $0.tmdbID == Int64(movie.id) }?.isWatchlisted ?? false
        VStack(spacing: 14) {
            NavigationLink { MovieDetailView(movie: movie) } label: {
                VStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Text(movie.title).font(.brand(27, relativeTo: .largeTitle)).lineLimit(3).minimumScaleFactor(0.7)
                    Text(reason).font(.subheadline).opacity(0.9)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .frame(height: 400)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 10) {
                Button { perform { try $0.setWatchlisted(movie, !isWaiting) } } label: {
                    Label(isWaiting ? "On watchlist" : "Watchlist", systemImage: isWaiting ? "checkmark" : "plus")
                        .foregroundStyle(page).padding(.horizontal, 20).frame(minHeight: 46).background(Color(rgb: 0xFFD98A), in: Capsule())
                }
                .accessibilityLabel(isWaiting ? "Remove from watchlist" : "Add to watchlist")
                Button { perform { try $0.addViewing(movie, on: Date()) } } label: {
                    Text("Seen it").padding(.horizontal, 20).frame(minHeight: 46).background(.white.opacity(0.18), in: Capsule())
                }
            }
            .font(.subheadline.weight(.bold))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                SectionArt(section: .cinema)
                if let shown = image ?? PosterLoader.inMemory(movie.posterPath, .wide) {
                    Color.clear.overlay(alignment: .top) { Image(uiImage: shown).resizable().scaledToFill() }.clipped()
                } else {
                    Projector()
                }
                LinearGradient(stops: [.init(color: SectionArt.top(.cinema, palette).opacity(0.85), location: 0), .init(color: .clear, location: 0.14),
                                       .init(color: page.opacity(0.1), location: 0.42), .init(color: page.opacity(0.92), location: 0.76), .init(color: page, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .background(alignment: .top) { SectionArt.top(.cinema, palette).frame(height: 900).offset(y: -899) }
            .accessibilityHidden(true)
        }
        .task(id: movie.posterPath) { image = await PosterLoader.image(movie.posterPath, .wide) }
        .errorAlert($errorMessage)
    }

    private func perform(_ action: (CinemaStore) throws -> Void) {
        do { try action(CinemaStore(context: context)) } catch { errorMessage = error.userMessage }
        Task { await changed() }
    }
}

/// Light falling on a screen, while there is no picture.
struct Projector: View {
    var body: some View {
        GeometryReader { area in
            let (w, h) = (area.size.width, area.size.height)
            Path { $0.addLines([CGPoint(x: w * 0.46, y: h * 0.62), CGPoint(x: w * 0.54, y: h * 0.62), CGPoint(x: w * 0.92, y: 0), CGPoint(x: w * 0.08, y: 0)]) }
                .fill(LinearGradient(colors: [Color(rgb: 0xFFE9A8).opacity(0.45), Color(rgb: 0xFFE9A8).opacity(0.05)], startPoint: .bottom, endPoint: .top))
            Image(systemName: "movieclapper.fill").font(.system(size: 74)).foregroundStyle(Color(rgb: 0xFFE9A8)).position(x: w / 2, y: h * 0.34)
        }
        .accessibilityHidden(true)
    }
}

/// The next movie night, as a cinema ticket.
struct NightTicket: View {
    @ObservedObject var night: NightRecord

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(night.title).font(.brand(15, relativeTo: .headline)).lineLimit(1)
                Text(night.date ?? .now, format: .dateTime.weekday(.wide).day().month().hour().minute()).font(.footnote)
            }
            Spacer()
            Image(systemName: "ticket").font(.title2).accessibilityHidden(true)
        }
        .foregroundStyle(Color(rgb: 0x3A0517))
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(Color(rgb: 0xFFF1D6), in: TicketShape())
        .overlay(alignment: .trailing) {
            Rectangle().fill(.clear).frame(width: 1).overlay {
                Path { $0.move(to: CGPoint(x: 0, y: 12)); $0.addLine(to: CGPoint(x: 0, y: 60)) }
                    .stroke(Color(rgb: 0x3A0517).opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [4, 5]))
            }
            .padding(.trailing, 70)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TicketShape: Shape {
    func path(in rect: CGRect) -> Path {
        let notch: CGFloat = 9, x = rect.maxX - 70
        let holes = [rect.minY, rect.maxY].reduce(into: Path()) {
            $0.addEllipse(in: CGRect(x: x - notch, y: $1 - notch, width: notch * 2, height: notch * 2))
        }
        return Path(roundedRect: rect, cornerRadius: 14).subtracting(holes)
    }
}
