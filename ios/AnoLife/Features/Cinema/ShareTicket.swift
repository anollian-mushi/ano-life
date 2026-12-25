import AnoCore
import SwiftUI

/// A movie or series as a cinema ticket, to send to someone.
struct Ticket {
    var title: String
    var kind: String
    var genres: String
    var stars: Int?
    /// Such as "4.3, from 12 episodes".
    var average: String?
    var words: String
    var dayTitle: String
    var day: Date?

    init(movie: Movie, record: MovieRecord?) {
        title = movie.title
        kind = [movie.isSeries ? "Series" : "Movie", movie.year.map { "\($0)" }].compactMap { $0 }.joined(separator: ", ")
        let names = CinemaCache.genreNames
        genres = movie.genreIDs.compactMap { names[$0] }.prefix(3).joined(separator: ", ")
        stars = record.flatMap { $0.stars > 0 ? Int($0.stars) : nil }
        words = record?.review ?? ""
        day = record?.lastWatched
        dayTitle = movie.isSeries && record?.isFinished != true ? "Last episode" : "Watched"
        let episodes = (record?.episodes ?? []).map { Int($0.stars) }.filter { $0 > 0 }
        if stars == nil, let mean = StarRating.average(episodes) {
            stars = Int(mean.rounded())
            average = "\(mean.formatted(.number.precision(.fractionLength(1)))), from \(episodes.count) \(episodes.count == 1 ? "episode" : "episodes")"
        }
    }
}

/// Always 540 by 675 points, whatever the text size: it becomes a picture.
struct TicketView: View {
    static let size = CGSize(width: 540, height: 675)
    let ticket: Ticket
    let poster: UIImage?

    private static let ink = Color(rgb: 0x3A0517), paper = Color(rgb: 0xFFF1D6)
    private static let stub: CGFloat = 128

    var body: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                LinearGradient(stops: [.init(color: Color(rgb: 0xD4553F), location: 0), .init(color: Color(rgb: 0x8E1C3C), location: 0.45), .init(color: Color(rgb: 0x4A0A28), location: 1)],
                               startPoint: .topLeading, endPoint: .bottomTrailing).frame(height: 292)
                Self.paper
                bottom
            }
            HStack(alignment: .bottom, spacing: 28) {
                picture
                VStack(alignment: .leading, spacing: 10) {
                    Text(ticket.title).font(.custom("Unbounded-ExtraBold", fixedSize: 39)).lineLimit(4).minimumScaleFactor(0.45)
                    Text(ticket.kind).font(.system(size: 20)).opacity(0.85)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: 226, alignment: .bottomLeading)
                .padding(.bottom, 58)
            }
            .padding(.horizontal, 32)
            .padding(.top, 30)
            opinion.padding(.horizontal, 36).padding(.top, 342)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(TicketShape(fold: Self.stub))
        .background(Color(rgb: 0x200C1E))
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([ticket.title, ticket.kind, ticket.stars.map { "\($0) of 5 stars" }, ticket.words].compactMap { $0 }.joined(separator: ", "))
    }

    private var picture: some View {
        ZStack {
            if let poster {
                Image(uiImage: poster).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color(rgb: 0x23318F), Color(rgb: Palette.navy)], startPoint: .top, endPoint: .bottom)
                Image(systemName: "film").font(.system(size: 60)).foregroundStyle(Color(rgb: 0xE8A02F))
            }
        }
        .frame(width: 196, height: 294)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: Color(rgb: 0x1E000F).opacity(0.45), radius: 15, y: 12)
    }

    private var opinion: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let stars = ticket.stars {
                HStack(spacing: 8) {
                    ForEach(1...5, id: \.self) { Image(systemName: "star.fill").foregroundStyle($0 <= stars ? Color(rgb: 0xC98412) : Self.ink.opacity(0.16)) }
                    if let average = ticket.average { Text(average).font(.system(size: 19, weight: .semibold)).padding(.leading, 6) }
                }
                .font(.system(size: 36))
            }
            if !ticket.words.isEmpty {
                Text(ticket.words).font(.custom("GrenzeGotisch-Medium", fixedSize: 34)).minimumScaleFactor(0.5).truncationMode(.tail)
            } else if ticket.stars == nil {
                Text(ticket.genres).font(.custom("GrenzeGotisch-Medium", fixedSize: 34))
            }
        }
        .foregroundStyle(Self.ink)
        .frame(maxWidth: .infinity, maxHeight: Self.size.height - 342 - Self.stub - 20, alignment: .topLeading)
    }

    private var bottom: some View {
        HStack {
            // The owner's logo needs a dark ground: its letters are white.
            Image("BrandLockup").resizable().scaledToFit().frame(height: 100)
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                if let day = ticket.day {
                    Text(ticket.dayTitle).font(.system(size: 18)).foregroundStyle(Color(rgb: 0xE5C3C9))
                    Text(day.formatted(date: .abbreviated, time: .omitted)).font(.custom("Unbounded-Bold", fixedSize: 22)).foregroundStyle(.white)
                }
                if poster != nil { Text("Poster: TMDB").font(.system(size: 14)).foregroundStyle(Color(rgb: 0xB98D98)) }
            }
        }
        .padding(.horizontal, 34)
        .frame(height: Self.stub)
        .background(Color(rgb: 0x2A0818))
        .overlay(alignment: .top) {
            Line().stroke(Self.paper, style: StrokeStyle(lineWidth: 4, dash: [9, 7])).frame(height: 1).padding(.horizontal, 34)
        }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path { Path { $0.move(to: rect.origin); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)) } }
    }
}

/// Round corners, and a half circle on both sides where it would be torn.
private struct TicketShape: Shape {
    let fold: CGFloat

    func path(in rect: CGRect) -> Path {
        let y = rect.maxY - fold, r: CGFloat = 21
        let holes = Path { path in
            for x in [rect.minX, rect.maxX] { path.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
        }
        return Path(roundedRect: rect, cornerRadius: 34).subtracting(holes)
    }
}

struct ShareTicketView: View {
    let movie: Movie
    let ticket: Ticket

    @Environment(\.dismiss) private var dismiss
    @State private var poster: UIImage?
    @State private var showsStars = true
    @State private var showsWords = true
    @State private var showsDay = true
    @State private var file: URL?
    @State private var isReady = false

    private var shown: Ticket {
        var copy = ticket
        if !showsStars { (copy.stars, copy.average) = (nil, nil) }
        if !showsWords { copy.words = "" }
        if !showsDay { copy.day = nil }
        return copy
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    let width: CGFloat = 300, scale = width / TicketView.size.width
                    TicketView(ticket: shown, poster: poster).scaleEffect(scale).frame(width: width, height: TicketView.size.height * scale)
                    VStack(spacing: 0) {
                        if ticket.stars != nil { Toggle("My stars", isOn: $showsStars).frame(minHeight: 50) }
                        if !ticket.words.isEmpty { Toggle("My words", isOn: $showsWords).frame(minHeight: 50) }
                        if ticket.day != nil { Toggle("The day", isOn: $showsDay).frame(minHeight: 50) }
                    }
                    .tint(Theme.highlight)
                    .padding(.horizontal, 18)
                    .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
                    if let file {
                        ShareLink(item: file) { Label("Share the picture", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 30) }
                            .buttonStyle(.brand).tint(Theme.highlight)
                    } else if isReady {
                        Text("The picture could not be made. Close this page and try again.").font(.footnote).foregroundStyle(Color.secondary)
                    } else {
                        ProgressView().frame(minHeight: 44)
                    }
                }
                .padding(16)
            }
            .navigationTitle("Share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .task {
            poster = await PosterLoader.image(movie.posterPath, .wide)
            isReady = true
            draw()
        }
        .onChange(of: [showsStars, showsWords, showsDay]) { if isReady { draw() } }
    }

    private func draw() {
        let renderer = ImageRenderer(content: TicketView(ticket: shown, poster: poster))
        renderer.scale = 2
        renderer.isOpaque = true
        file = renderer.uiImage?.pngData().flatMap { data in
            let folder = URL.temporaryDirectory.appending(path: "Ticket", directoryHint: .isDirectory)
            // The name can appear where it is sent to; characters that a file name cannot have are left out.
            let name = ticket.title.components(separatedBy: CharacterSet(charactersIn: "/:\\")).joined(separator: " ").prefix(60)
            let target = folder.appending(path: "\(name).png")
            do {
                try? FileManager.default.removeItem(at: folder)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try data.write(to: target)
                return target
            } catch {
                return nil
            }
        }
    }
}
