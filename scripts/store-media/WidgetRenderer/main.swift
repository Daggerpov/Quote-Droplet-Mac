// Renders the desktop widget offscreen at each size, dark and light, with live quotes:
//   scripts/store-media/render_widget.sh <out dir>
import AppKit
import SwiftUI
import WidgetKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let sizes: [(WidgetFamily, CGSize, String)] = [
    (.systemSmall, CGSize(width: 170, height: 170), "small"),
    (.systemMedium, CGSize(width: 364, height: 170), "medium"),
    (.systemLarge, CGSize(width: 364, height: 382), "large"),
]

@MainActor
func render() async {
    for (family, size, name) in sizes {
        let entry = await QuoteFetcher.randomQuote(category: name == "medium" ? .wisdom : .all, family: family)
        for (scheme, palette) in [(ColorScheme.dark, WidgetPalette.espresso), (.light, .linen)] {
            let view = QuoteWidgetView(entry: entry, familyOverride: family)
                .padding(16)
                .frame(width: size.width, height: size.height)
                .background(palette.background)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { continue }
            try? png.write(to: out.appendingPathComponent("widget_\(name)_\(scheme == .dark ? "dark" : "light").png"))
        }
    }
}

Task { await render(); exit(0) }
RunLoop.main.run()
