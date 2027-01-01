import SwiftUI

struct Controls: View {
    @ObservedObject var engine: Player
    private let colors: [(name: String, rgb: Int)] = [
        ("珍珠白", 0xEEECE6), ("薄荷绿", 0xA8D5C4), ("雾蓝", 0xAECDE2), ("浅靛蓝", 0xAFBDE2),
        ("灰紫", 0xCBBDE0), ("藕粉", 0xE3B9C8), ("杏桃", 0xEEC5AB), ("奶油黄", 0xEADBA9),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "waveform").font(.title2).foregroundStyle(Color(nsColor: engine.ink.color))
                Text("SoundStrip").font(.headline)
                Spacer()
                Circle().fill(engine.playing ? Color(nsColor: engine.ink.color) : Color.secondary).frame(
                    width: 7, height: 7)
                Text(
                    engine.error != nil
                        ? "启动失败" : (!engine.running ? "已暂停" : (engine.playing ? "播放中" : "等待声音"))
                )
                .font(.callout).foregroundStyle(.secondary).help("播放时无反应？请检查系统音频录制权限。")
            }
            Canvas { (context: inout GraphicsContext, size: CGSize) in
                let count: Int = max(engine.levels.count, 1)
                let step: CGFloat = size.width / CGFloat(count)
                for i: Int in engine.levels.indices {
                    let h: CGFloat = 2 + CGFloat(engine.levels[i]) * (size.height - 2)
                    let rect: CGRect = CGRect(
                        x: CGFloat(i) * step + 1, y: size.height - h, width: step - 2, height: h)
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: 2),
                        with: .color(Color(nsColor: engine.ink.color)))
                }
            }.frame(height: 55).padding(12).background(
                Color(red: 0.085, green: 0.10, blue: 0.135), in: RoundedRectangle(cornerRadius: 12))
            if let failure: String = engine.error {
                Text(failure).foregroundStyle(.red).font(.callout)
            }
            HStack(spacing: 0) {
                ForEach(colors.indices, id: \.self) { (index: Int) in
                    let ink: Ink = Ink(colors[index].rgb)
                    Button {
                        engine.ink = ink
                    } label: {
                        Circle().fill(Color(nsColor: ink.color))
                            .overlay(Circle().stroke(.primary.opacity(0.13), lineWidth: 0.7))
                            .frame(width: 21, height: 21)
                            .padding(3)
                            .overlay(
                                Circle().stroke(.primary.opacity(engine.ink == ink ? 0.8 : 0), lineWidth: 1.5)
                            )
                            .contentShape(Circle())
                    }.buttonStyle(.plain).help(colors[index].name)
                        .accessibilityLabel(colors[index].name)
                        .accessibilityAddTraits(engine.ink == ink ? .isSelected : [])
                    Spacer(minLength: 1)
                }
                Button {
                    engine.showPalette()
                } label: {
                    Image(systemName: "paintpalette.fill").font(.system(size: 17))
                        .foregroundStyle(
                            colors.contains { $0.rgb == engine.ink.rgb }
                                ? Color.secondary : Color(nsColor: engine.ink.color)
                        )
                        .frame(width: 27, height: 27)
                }.buttonStyle(.plain).help("自选颜色").accessibilityLabel("自选颜色")
            }
            Grid(horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Text("宽度")
                    Slider(value: $engine.width, in: 44...220, step: 1).accessibilityLabel("菜单栏宽度")
                    Text("\(Int(engine.width)) pt").monospacedDigit().frame(width: 52, alignment: .trailing)
                }
                GridRow {
                    Text("灵敏度")
                    Slider(value: $engine.gain, in: -12...12, step: 1).accessibilityLabel("频谱灵敏度")
                    Text(String(format: "%+.0f dB", engine.gain)).monospacedDigit().frame(
                        width: 52, alignment: .trailing)
                }
            }.tint(Color(nsColor: engine.ink.color))
            Divider()
            HStack {
                Button(engine.running ? "暂停分析" : "启动分析") {
                    if engine.running { engine.stop() } else { engine.start() }
                }
                Spacer()
                Button("退出") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }.controlSize(.small)
        }.padding(18).frame(width: 330).fixedSize(horizontal: false, vertical: true)
    }
}
