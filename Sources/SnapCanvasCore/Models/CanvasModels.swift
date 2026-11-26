import CoreGraphics
import Foundation

public struct NormPoint: Codable, Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = min(max(x, 0.0), 1.0)
        self.y = min(max(y, 0.0), 1.0)
    }
}

public struct NormRect: Codable, Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = min(max(x, 0.0), 1.0)
        self.y = min(max(y, 0.0), 1.0)
        self.width = min(max(width, 0.0), 1.0 - self.x)
        self.height = min(max(height, 0.0), 1.0 - self.y)
    }

    public init(from start: NormPoint, to end: NormPoint) {
        let minX = min(start.x, end.x)
        let minY = min(start.y, end.y)
        let maxX = max(start.x, end.x)
        let maxY = max(start.y, end.y)
        self.init(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

public struct RGBAColor: Codable, Equatable, Hashable, Sendable {
    public var r: Double
    public var g: Double
    public var b: Double
    public var a: Double

    public init(r: Double, g: Double, b: Double, a: Double = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    public var cgColor: CGColor {
        CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
    }

    public static let red = RGBAColor(r: 0.96, g: 0.28, b: 0.34)
    public static let orange = RGBAColor(r: 0.98, g: 0.56, b: 0.18)
    public static let amber = RGBAColor(r: 0.99, g: 0.80, b: 0.18)
    public static let green = RGBAColor(r: 0.18, g: 0.82, b: 0.48)
    public static let sky = RGBAColor(r: 0.22, g: 0.68, b: 0.99)
    public static let indigo = RGBAColor(r: 0.46, g: 0.42, b: 0.99)
    public static let white = RGBAColor(r: 0.98, g: 0.99, b: 1.0)
    public static let dark = RGBAColor(r: 0.09, g: 0.10, b: 0.13)

    public static let palette: [(name: String, color: RGBAColor)] = [
        ("Red", .red),
        ("Orange", .orange),
        ("Amber", .amber),
        ("Green", .green),
        ("Sky", .sky),
        ("Indigo", .indigo),
        ("White", .white)
    ]
}

public enum AnnotationTool: String, Codable, CaseIterable, Identifiable, Sendable {
    case arrow = "Arrow"
    case rectangle = "Box"
    case highlighter = "Highlight"
    case pixelate = "Redact"
    case counter = "Step"
    case text = "Text"
    case spotlight = "Spotlight"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .arrow: return "arrow.up.right"
        case .rectangle: return "rectangle"
        case .highlighter: return "highlighter"
        case .pixelate: return "eye.slash"
        case .counter: return "1.circle.fill"
        case .text: return "textformat"
        case .spotlight: return "scope"
        }
    }
}

public struct AnnotationItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var tool: AnnotationTool
    public var start: NormPoint
    public var end: NormPoint
    public var color: RGBAColor
    public var strokeWidth: Double
    public var text: String
    public var stepNumber: Int
    public var pixelateScale: Double

    public init(
        id: UUID = UUID(),
        tool: AnnotationTool,
        start: NormPoint,
        end: NormPoint,
        color: RGBAColor = .red,
        strokeWidth: Double = 4.5,
        text: String = "Note",
        stepNumber: Int = 1,
        pixelateScale: Double = 18.0
    ) {
        self.id = id
        self.tool = tool
        self.start = start
        self.end = end
        self.color = color
        self.strokeWidth = strokeWidth
        self.text = text
        self.stepNumber = stepNumber
        self.pixelateScale = pixelateScale
    }

    public var rect: NormRect {
        NormRect(from: start, to: end)
    }
}

public struct BackdropPreset: Codable, Equatable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var topLeading: RGBAColor
    public var bottomTrailing: RGBAColor
    public var glow: RGBAColor
    public var isTransparent: Bool

    public init(
        id: String,
        name: String,
        topLeading: RGBAColor,
        bottomTrailing: RGBAColor,
        glow: RGBAColor,
        isTransparent: Bool = false
    ) {
        self.id = id
        self.name = name
        self.topLeading = topLeading
        self.bottomTrailing = bottomTrailing
        self.glow = glow
        self.isTransparent = isTransparent
    }

    public static let allPresets: [BackdropPreset] = [
        BackdropPreset(
            id: "ocean-indigo",
            name: "Ocean Indigo",
            topLeading: RGBAColor(r: 0.10, g: 0.18, b: 0.44),
            bottomTrailing: RGBAColor(r: 0.25, g: 0.13, b: 0.46),
            glow: RGBAColor(r: 0.28, g: 0.72, b: 1.0, a: 0.42)
        ),
        BackdropPreset(
            id: "sunset-peach",
            name: "Sunset Peach",
            topLeading: RGBAColor(r: 0.97, g: 0.47, b: 0.36),
            bottomTrailing: RGBAColor(r: 0.56, g: 0.20, b: 0.54),
            glow: RGBAColor(r: 1.0, g: 0.80, b: 0.44, a: 0.42)
        ),
        BackdropPreset(
            id: "mint-glass",
            name: "Mint Glass",
            topLeading: RGBAColor(r: 0.06, g: 0.42, b: 0.44),
            bottomTrailing: RGBAColor(r: 0.07, g: 0.18, b: 0.30),
            glow: RGBAColor(r: 0.22, g: 0.90, b: 0.68, a: 0.36)
        ),
        BackdropPreset(
            id: "lavender-dusk",
            name: "Lavender Dusk",
            topLeading: RGBAColor(r: 0.48, g: 0.36, b: 0.92),
            bottomTrailing: RGBAColor(r: 0.18, g: 0.14, b: 0.38),
            glow: RGBAColor(r: 0.92, g: 0.48, b: 0.86, a: 0.38)
        ),
        BackdropPreset(
            id: "warm-paper",
            name: "Warm Paper",
            topLeading: RGBAColor(r: 0.94, g: 0.88, b: 0.80),
            bottomTrailing: RGBAColor(r: 0.82, g: 0.74, b: 0.68),
            glow: RGBAColor(r: 1.0, g: 0.97, b: 0.92, a: 0.40)
        ),
        BackdropPreset(
            id: "midnight-slate",
            name: "Midnight Slate",
            topLeading: RGBAColor(r: 0.13, g: 0.16, b: 0.23),
            bottomTrailing: RGBAColor(r: 0.07, g: 0.08, b: 0.12),
            glow: RGBAColor(r: 0.42, g: 0.54, b: 0.78, a: 0.24)
        ),
        BackdropPreset(
            id: "carbon",
            name: "Carbon",
            topLeading: RGBAColor(r: 0.07, g: 0.07, b: 0.09),
            bottomTrailing: RGBAColor(r: 0.03, g: 0.03, b: 0.04),
            glow: RGBAColor(r: 0.26, g: 0.28, b: 0.34, a: 0.20)
        ),
        BackdropPreset(
            id: "none",
            name: "No Backdrop",
            topLeading: RGBAColor(r: 0, g: 0, b: 0, a: 0),
            bottomTrailing: RGBAColor(r: 0, g: 0, b: 0, a: 0),
            glow: RGBAColor(r: 0, g: 0, b: 0, a: 0),
            isTransparent: true
        )
    ]

    public static func find(_ id: String) -> BackdropPreset {
        allPresets.first(where: { $0.id == id }) ?? allPresets[0]
    }
}

public enum CanvasAspect: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto = "Auto"
    case wide16x9 = "16:9"
    case classic4x3 = "4:3"
    case square1x1 = "1:1"

    public var id: String { rawValue }

    public var ratio: Double? {
        switch self {
        case .auto: return nil
        case .wide16x9: return 16.0 / 9.0
        case .classic4x3: return 4.0 / 3.0
        case .square1x1: return 1.0
        }
    }
}

public struct BackdropStyle: Codable, Equatable, Sendable {
    public var presetID: String
    public var padding: Double
    public var cornerRadius: Double
    public var shadowIntensity: Double
    public var inset: Double
    public var aspect: CanvasAspect

    public init(
        presetID: String = "ocean-indigo",
        padding: Double = 76,
        cornerRadius: Double = 16,
        shadowIntensity: Double = 0.72,
        inset: Double = 0,
        aspect: CanvasAspect = .auto
    ) {
        self.presetID = presetID
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.shadowIntensity = shadowIntensity
        self.inset = inset
        self.aspect = aspect
    }

    public var preset: BackdropPreset {
        BackdropPreset.find(presetID)
    }
}

public struct SnapDocument: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var style: BackdropStyle
    public var annotations: [AnnotationItem]

    public init(
        id: UUID = UUID(),
        title: String = "Untitled Capture",
        style: BackdropStyle = BackdropStyle(),
        annotations: [AnnotationItem] = []
    ) {
        self.id = id
        self.title = title
        self.style = style
        self.annotations = annotations
    }
}
