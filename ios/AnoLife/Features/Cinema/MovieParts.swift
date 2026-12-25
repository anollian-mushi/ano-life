import AnoCore
import SwiftUI

/// A poster, or the title on a navy card while there is no picture.
struct PosterView: View {
    let movie: Movie
    var width: CGFloat = 110
    var size: TMDB.ImageSize = .poster

    @State private var image: UIImage?

    var body: some View {
        let shown = image ?? PosterLoader.inMemory(movie.posterPath, size)
        ZStack {
            if let shown {
                Image(uiImage: shown).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Theme.navy, Theme.navy.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                if width > 70 {
                    Text(movie.title).font(.caption.bold()).foregroundStyle(.white).multilineTextAlignment(.center).lineLimit(4).padding(6)
                } else {
                    Image(systemName: "film").foregroundStyle(Theme.highlight)
                }
            }
        }
        .frame(width: width, height: width * 1.5)
        .clipShape(RoundedRectangle(cornerRadius: width > 70 ? 12 : 6))
        .accessibilityHidden(true)
        .task(id: movie.posterPath) { image = await PosterLoader.image(movie.posterPath, size) }
    }
}

/// A poster with the title below, for rows and grids.
struct MovieTile: View {
    let movie: Movie
    var note: String?

    var body: some View {
        NavigationLink {
            MovieDetailView(movie: movie).inCinema()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                PosterView(movie: movie)
                Text(movie.title).font(.footnote.weight(.semibold)).lineLimit(1)
                Text(note ?? [movie.isSeries ? "Series" : nil, movie.year.map { "\($0)" }].compactMap { $0 }.joined(separator: ", ")).font(.caption2).foregroundStyle(Color.secondary).lineLimit(2, reservesSpace: note != nil)
            }
            .frame(width: 110, alignment: .leading)
            .multilineTextAlignment(.leading)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }
}

struct MovieGrid: View {
    let movies: [Movie]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 12, alignment: .top)], spacing: 16) {
            ForEach(movies) { MovieTile(movie: $0) }
        }
    }
}

/// A row for lists of the user's own movies.
struct MovieRow: View {
    @ObservedObject var record: MovieRecord

    var body: some View {
        HStack(spacing: 12) {
            PosterView(movie: record.movie, width: 44, size: .small)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.title).lineLimit(2)
                Text(detail).font(.footnote).foregroundStyle(Color.secondary)
                if record.stars > 0 { StarsLabel(stars: Int(record.stars)).font(.caption) }
            }
            Spacer(minLength: 0)
            if record.isFavourite { Image(systemName: "heart.fill").foregroundStyle(.red).accessibilityLabel("Favourite") }
        }
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        [record.isSeries ? "Series" : nil, record.year > 0 ? "\(record.year)" : nil,
         record.isStarted && !record.isFinished ? "\(record.episodes?.count ?? 0) episodes seen" : nil, record.history.first?.date.map { "watched \($0.formatted(date: .abbreviated, time: .omitted))" }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

struct StarsLabel: View {
    let stars: Int

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...5, id: \.self) { Image(systemName: $0 <= stars ? "star.fill" : "star") }
        }
        .foregroundStyle(Theme.highlight)
        .accessibilityElement()
        .accessibilityLabel("\(stars) of 5 stars")
    }
}

/// Five large stars. Tapping the current rating removes it.
struct StarsPicker: View {
    let stars: Int
    /// Points; nil for the size in a list.
    var size: CGFloat?
    let choose: (Int?) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { value in
                Button {
                    choose(value == stars ? nil : value)
                } label: {
                    Image(systemName: value <= stars ? "star.fill" : "star").font(size.map { .system(size: $0) } ?? .title2)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.highlight)
                .accessibilityLabel("\(value) \(value == 1 ? "star" : "stars")")
                .accessibilityAddTraits(value == stars ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: stars)
    }
}

/// Required by TMDB's terms.
struct TMDBNotice: View {
    var body: some View {
        VStack(spacing: 8) {
            Image("TMDBLogo").resizable().scaledToFit().frame(width: 110).accessibilityLabel("TMDB")
            Text("This application uses TMDB and the TMDB APIs but is not endorsed, certified, or otherwise approved by TMDB.")
                .font(.caption2).foregroundStyle(Color.secondary).multilineTextAlignment(.center)
                // The terms ask for the whole sentence.
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}
