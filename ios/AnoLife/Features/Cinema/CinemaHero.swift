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
            NavigationLink { MovieDetailView(movie: movie).inCinema() } label: {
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
                Button { Task { await markSeen() } } label: {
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
                    LighthouseArt()
                }
                LinearGradient(stops: [.init(color: .clear, location: 0),
                                       .init(color: page.opacity(0.1), location: 0.46), .init(color: page.opacity(0.92), location: 0.8), .init(color: page, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .reachingTheTop(Color(rgb: palette.cinema[2]))
            .accessibilityHidden(true)
        }
        .shadingTheBar()
        .task(id: movie.posterPath) { image = await PosterLoader.image(movie.posterPath, .wide) }
        .errorAlert($errorMessage)
    }

    /// Ticking a whole series needs its list of seasons.
    private func markSeen() async {
        do {
            let details = movie.isSeries ? try await CinemaService().details(movie.id) : nil
            perform { try $0.addViewing(movie, on: Date(), details: details) }
        } catch where error.isCancelled {
        } catch {
            errorMessage = error.cinemaMessage
        }
    }

    private func perform(_ action: (CinemaStore) throws -> Void) {
        do { try action(CinemaStore(context: context)) } catch { errorMessage = error.cinemaMessage }
        Task { await changed() }
    }
}

/// A lighthouse at sunset, while there is no poster.
struct LighthouseArt: View {
    @Environment(\.palette) private var palette
    @Environment(\.barRoom) private var room

    var body: some View {
        Canvas { context, size in
            // Drawn on 390 by 520 points.
            let k = max(size.width / 390, 0.1)
            context.translateBy(x: (size.width - 390 * k) / 2, y: room - 40 * k)
            context.scaleBy(x: k, y: k)
            func shape(_ points: [(CGFloat, CGFloat)], _ color: Color) {
                context.fill(Path { $0.addLines(points.map { CGPoint(x: $0.0, y: $0.1) }); $0.closeSubpath() }, with: .color(color))
            }
            func circle(_ radius: CGFloat, _ color: Color) {
                context.fill(Path(ellipseIn: CGRect(x: 195 - radius, y: 196 - radius, width: radius * 2, height: radius * 2)), with: .color(color))
            }
            let sun = Color(rgb: 0xFFD98A), light = Color(rgb: 0xFFF3C4), navy = Color(rgb: Palette.navy), red = Color(rgb: palette.cinema[1])
            circle(130, sun.opacity(0.18)); circle(96, sun)
            for (y, tint) in [(CGFloat(318), 0.45), (356, 0.2)] {
                let sea = Path { wave in
                    wave.move(to: CGPoint(x: 0, y: y))
                    for start in stride(from: CGFloat(0), to: 392, by: 98) {
                        wave.addQuadCurve(to: CGPoint(x: start + 98, y: y), control: CGPoint(x: start + 49, y: y + (Int(start / 98).isMultiple(of: 2) ? -22 : 22)))
                    }
                    wave.addLine(to: CGPoint(x: 392, y: 900)); wave.addLine(to: CGPoint(x: 0, y: 900)); wave.closeSubpath()
                }
                context.fill(sea, with: .color(Color(rgb: Palette.mix(palette.cinema[2], palette.cinema[1], tint))))
            }
            shape([(181, 212), (209, 212), (222, 338), (168, 338)], .white)
            shape([(181, 232), (209, 232), (212, 258), (178, 258)], red)
            shape([(176, 284), (214, 284), (217, 310), (173, 310)], red)
            shape([(177, 186), (213, 186), (213, 213), (177, 213)], navy)
            shape([(173, 186), (195, 164), (217, 186)], navy)
            shape([(213, 192), (443, 122), (443, 240)], light.opacity(0.5))
            shape([(177, 192), (-53, 122), (-53, 240)], light.opacity(0.32))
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
