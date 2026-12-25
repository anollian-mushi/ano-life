import AnoCore
import PDFKit
import SwiftUI

enum BookTool: String, CaseIterable, Identifiable {
    case read, marker, pen, eraser

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .read: "book"
        case .marker: "highlighter"
        case .pen: "pencil.tip"
        case .eraser: "eraser"
        }
    }
}

enum BookColors {
    static let marker: [(name: String, rgb: UInt32)] = [("Yellow", 0xFFD84D), ("Green", 0x8FDCB4), ("Pink", 0xF7A8C0), ("Blue", 0x9CC4FF)]
    static let pen: [(name: String, rgb: UInt32)] = [("Red", 0xC4123F), ("Blue", 0x2B4BA3), ("Black", 0x130E43), ("Green", 0x1D7A68)]

    static func color(_ kind: BookMark.Kind, _ index: Int) -> UIColor {
        let list = kind == .pen ? pen : marker
        return UIColor(rgb: list[min(max(0, index), list.count - 1)].rgb)
    }
}

/// Lets the SwiftUI screen talk to the PDF view.
@MainActor
final class BookController: ObservableObject {
    struct Selection: Equatable {
        /// Where the words are on the screen.
        var frame: CGRect
        var text: String
    }

    @Published var page = 0
    @Published var selection: Selection?
    let document: PDFDocument?
    private weak var view: PDFView?

    init(file: URL?, page: Int) {
        document = file.flatMap { PDFDocument(url: $0) }
        self.page = page
    }

    func attach(_ view: PDFView) { self.view = view }

    func go(to index: Int, highlighting range: NSRange? = nil) {
        guard let page = document?.page(at: index), let view else { return }
        view.go(to: page)
        view.highlightedSelections = nil
        if let range, let found = page.selection(for: range) {
            found.color = .systemOrange.withAlphaComponent(0.45)
            view.highlightedSelections = [found]
            view.go(to: found)
        }
    }

    /// One mark for each page the selected words are on.
    func marksFromSelection(color: Int, note: String = "") -> [BookMark] {
        guard let document, let selection = view?.currentSelection else { return [] }
        let lines = selection.selectionsByLine()
        return selection.pages.compactMap { page in
            let own = lines.filter { $0.pages.first == page }, box = page.bounds(for: .cropBox)
            let shape = own.map { $0.bounds(for: page) }.filter { $0.width > 0 && $0.height > 0 }.flatMap { rect in
                [(rect.minX - box.minX) / box.width, (rect.minY - box.minY) / box.height, rect.width / box.width, rect.height / box.height].map(Double.init)
            }
            guard BookMark.isValid(shape, for: .highlight) else { return nil }
            let text = own.compactMap(\.string).joined(separator: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return BookMark(kind: .highlight, page: document.index(for: page), color: color, shape: shape, text: text, note: note)
        }
    }

    func clearSelection() {
        view?.clearSelection()
        selection = nil
    }
}

/// Draws one mark. Multiplied with the page, so the words below stay readable.
private final class MarkAnnotation: PDFAnnotation {
    let mark: BookMark
    private let box: CGRect

    init(_ mark: BookMark, on page: PDFPage) {
        self.mark = mark
        box = page.bounds(for: .cropBox)
        super.init(bounds: box, forType: .stamp, withProperties: nil)
        isReadOnly = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Never stored") }

    override func draw(with displayBox: PDFDisplayBox, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        let color = BookColors.color(mark.kind, mark.color), shape = mark.shape
        if mark.kind != .pen { context.setBlendMode(.multiply) }
        if mark.kind == .highlight {
            context.setFillColor(color.withAlphaComponent(0.7).cgColor)
            for i in stride(from: 0, to: shape.count - 3, by: 4) {
                context.fill(CGRect(x: box.minX + shape[i] * box.width, y: box.minY + shape[i + 1] * box.height, width: shape[i + 2] * box.width, height: shape[i + 3] * box.height))
            }
        } else {
            context.setStrokeColor(color.withAlphaComponent(mark.kind == .marker ? 0.7 : 1).cgColor)
            context.setLineWidth(mark.lineWidth * box.width)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.addPath(StrokePath.make(stride(from: 0, to: shape.count - 1, by: 2).map { CGPoint(x: box.minX + shape[$0] * box.width, y: box.minY + shape[$0 + 1] * box.height) }))
            context.strokePath()
        }
    }
}

private enum StrokePath {
    /// Rounded through the middles of the points, so a quick finger does not make corners.
    static func make(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        guard let first = points.first, let last = points.last else { return path }
        path.move(to: first)
        for (a, b) in zip(points, points.dropFirst()).dropFirst() { path.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a) }
        // Also a single point becomes a dot.
        path.addLine(to: last)
        return path
    }
}

/// iOS shows a menu of its own on selected words; the app's own takes its place.
private final class QuietPDFView: PDFView {
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool { false }
    override func buildMenu(with builder: UIMenuBuilder) {}
}

struct BookPages: UIViewRepresentable {
    let controller: BookController
    let startPage: Int
    let marks: [BookMark]
    let tool: BookTool
    let color: Int
    let draw: (BookMark) -> Void
    let erase: ([UUID]) -> Void
    let open: (UUID) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let container = UIView(), view = QuietPDFView(), canvas = DrawingCanvas()
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.autoScales = true
        view.backgroundColor = .clear
        view.pageShadowsEnabled = true
        view.document = controller.document
        view.accessibilityIdentifier = "bookPages"
        for child in [view, canvas] {
            child.frame = container.bounds
            child.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.addSubview(child)
        }
        canvas.pdf = view
        canvas.isUserInteractionEnabled = false
        controller.attach(view)
        context.coordinator.connect(view, canvas)
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        coordinator.show(marks)
        guard let canvas = coordinator.canvas else { return }
        canvas.isUserInteractionEnabled = tool != .read
        canvas.kind = tool == .marker ? .marker : tool == .pen ? .pen : nil
        canvas.color = color
    }

    static func dismantleUIView(_ container: UIView, coordinator: Coordinator) { NotificationCenter.default.removeObserver(coordinator) }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: BookPages
        private(set) weak var canvas: DrawingCanvas?
        private weak var view: PDFView?
        /// Before the first page is found again, the view reports page one.
        private var isReady = false
        private var shown: [UUID: (mark: BookMark, annotation: PDFAnnotation, page: PDFPage)] = [:]

        init(_ parent: BookPages) { self.parent = parent }

        func connect(_ view: PDFView, _ canvas: DrawingCanvas) {
            (self.view, self.canvas) = (view, canvas)
            canvas.finished = { [weak self] in self?.parent.draw($0) }
            canvas.erased = { [weak self] point in self?.erase(at: point) }
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
            tap.delegate = self
            view.addGestureRecognizer(tap)
            let center = NotificationCenter.default
            center.addObserver(self, selector: #selector(pageChanged), name: .PDFViewPageChanged, object: view)
            center.addObserver(self, selector: #selector(selectionChanged), name: .PDFViewSelectionChanged, object: view)
            center.addObserver(self, selector: #selector(selectionChanged), name: .PDFViewVisiblePagesChanged, object: view)
            // The view knows its size only after the first layout.
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                view.layoutIfNeeded()
                view.minScaleFactor = view.scaleFactorForSizeToFit
                view.maxScaleFactor = view.scaleFactorForSizeToFit * 6
                if parent.startPage > 0 { parent.controller.go(to: parent.startPage) }
                isReady = true
            }
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        /// Adds and removes only what changed.
        func show(_ marks: [BookMark]) {
            let wanted = Dictionary(marks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for (id, old) in shown where wanted[id] != old.mark {
                old.page.removeAnnotation(old.annotation)
                shown[id] = nil
            }
            for mark in marks where shown[mark.id] == nil && mark.kind != .bookmark {
                guard let page = parent.controller.document?.page(at: mark.page) else { continue }
                let annotation = MarkAnnotation(mark, on: page)
                page.addAnnotation(annotation)
                shown[mark.id] = (mark, annotation, page)
            }
        }

        /// The marks under a finger, the newest first.
        private func marks(at point: CGPoint, kinds: [BookMark.Kind]) -> [BookMark] {
            guard let view, let page = view.page(for: point, nearest: false), let index = parent.controller.document?.index(for: page) else { return [] }
            let box = page.bounds(for: .cropBox), place = view.convert(point, to: page), reach = 10 / (view.scaleFactor * box.width)
            return parent.marks.reversed().filter { mark in
                mark.page == index && kinds.contains(mark.kind)
                    && mark.isTouched(x: (place.x - box.minX) / box.width, y: (place.y - box.minY) / box.height, reach: reach, ratio: box.height / box.width)
            }
        }

        private func erase(at point: CGPoint) {
            let found = marks(at: point, kinds: [.pen, .marker, .highlight])
            if !found.isEmpty { parent.erase(found.map(\.id)) }
        }

        @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
            guard let view, view.currentSelection == nil, let mark = marks(at: recognizer.location(in: view), kinds: [.highlight]).first else { return }
            parent.open(mark.id)
        }

        @objc private func pageChanged() {
            guard isReady, let view, let page = view.currentPage, let index = parent.controller.document?.index(for: page) else { return }
            parent.controller.page = index
        }

        @objc private func selectionChanged() {
            guard let view, let selection = view.currentSelection, let page = selection.pages.first, let text = selection.string,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                if parent.controller.selection != nil { parent.controller.selection = nil }
                return
            }
            parent.controller.selection = .init(frame: view.convert(selection.bounds(for: page), from: page), text: text)
        }
    }
}

/// Lies over the pages while the marker, pen or eraser is chosen. One finger draws, two fingers scroll.
final class DrawingCanvas: UIView {
    weak var pdf: PDFView?
    /// Nil for the eraser.
    var kind: BookMark.Kind?
    var color = 0
    var finished: (BookMark) -> Void = { _ in }
    var erased: (CGPoint) -> Void = { _ in }

    private let line = CAShapeLayer()
    private var points: [CGPoint] = []
    private var page: PDFPage?
    private var finger: UITouch?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        (line.fillColor, line.lineCap, line.lineJoin) = (nil, .round, .round)
        layer.addSublayer(line)
        let scroll = UIPanGestureRecognizer(target: self, action: #selector(scrolled))
        (scroll.minimumNumberOfTouches, scroll.maximumNumberOfTouches) = (2, 2)
        addGestureRecognizer(scroll)
        accessibilityIdentifier = "bookCanvas"
        isAccessibilityElement = true
        accessibilityLabel = "Page to draw on"
        accessibilityTraits = .allowsDirectInteraction
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Made in code") }

    @objc private func scrolled(_ recognizer: UIPanGestureRecognizer) {
        guard let scroll = pdf?.subviews.compactMap({ $0 as? UIScrollView }).first else { return }
        let move = recognizer.translation(in: self), inset = scroll.adjustedContentInset
        recognizer.setTranslation(.zero, in: self)
        let x = min(max(scroll.contentOffset.x - move.x, -inset.left), max(-inset.left, scroll.contentSize.width + inset.right - scroll.bounds.width))
        let y = min(max(scroll.contentOffset.y - move.y, -inset.top), max(-inset.top, scroll.contentSize.height + inset.bottom - scroll.bounds.height))
        scroll.contentOffset = CGPoint(x: x, y: y)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        // A second finger means scrolling.
        guard finger == nil, (event?.allTouches?.count ?? 1) == 1, let touch = touches.first, let pdf else { return stop() }
        let point = touch.location(in: self)
        guard kind != nil else {
            finger = touch
            return erased(point)
        }
        guard let page = pdf.page(for: point, nearest: false) else { return }
        (finger, self.page, points) = (touch, page, [point])
        show()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let finger, touches.contains(finger) else { return }
        guard kind != nil else { return erased(finger.location(in: self)) }
        for touch in event?.coalescedTouches(for: finger) ?? [finger] {
            let point = touch.location(in: self)
            if let last = points.last, hypot(point.x - last.x, point.y - last.y) >= 1.5 { points.append(point) }
        }
        show()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let finger, touches.contains(finger) else { return }
        defer { stop() }
        guard let kind, let page, let pdf, let document = pdf.document else { return }
        let box = page.bounds(for: .cropBox)
        let shape = points.flatMap { point -> [Double] in
            // What goes over the edge stays on the page where it began.
            let place = pdf.convert(point, to: page)
            return [Double((place.x - box.minX) / box.width), Double((place.y - box.minY) / box.height)].map { min(1, max(0, $0)) }
        }
        guard BookMark.isValid(shape, for: kind) else { return }
        finished(BookMark(kind: kind, page: document.index(for: page), color: color, shape: BookMark.rounded(shape)))
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { stop() }

    private func stop() {
        (finger, page, points) = (nil, nil, [])
        line.path = nil
    }

    private func show() {
        guard let kind, let page, let pdf else { return }
        line.strokeColor = BookColors.color(kind, color).withAlphaComponent(kind == .marker ? 0.5 : 1).cgColor
        line.lineWidth = BookMark(kind: kind, page: 0).lineWidth * page.bounds(for: .cropBox).width * pdf.scaleFactor
        line.path = StrokePath.make(points)
    }
}
