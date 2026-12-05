import AppKit
import CoreGraphics
import Foundation

// MARK: - Math & Helpers

@inline(__always)
func clamp01(_ x: Float) -> Float {
    min(1.0, max(0.0, x))
}

@inline(__always)
func mixf(_ a: Float, _ b: Float, _ t: Float) -> Float {
    a + (b - a) * t
}

@inline(__always)
func smoothstep(_ edge0: Float, _ edge1: Float, _ x: Float) -> Float {
    let t = clamp01((x - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)
}

@inline(__always)
func easeInOutCubic(_ t: Float) -> Float {
    let x = clamp01(t)
    return x < 0.5 ? 4.0 * x * x * x : 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0
}

@inline(__always)
func easeOutBack(_ t: Float) -> Float {
    let x = clamp01(t)
    let c1: Float = 1.70158
    let c3 = c1 + 1.0
    let xm1 = x - 1.0
    return 1.0 + c3 * xm1 * xm1 * xm1 + c1 * xm1 * xm1
}

struct Vec3 {
    var x: Float
    var y: Float
    var z: Float

    @inline(__always)
    static func + (l: Vec3, r: Vec3) -> Vec3 { Vec3(x: l.x + r.x, y: l.y + r.y, z: l.z + r.z) }
    @inline(__always)
    static func - (l: Vec3, r: Vec3) -> Vec3 { Vec3(x: l.x - r.x, y: l.y - r.y, z: l.z - r.z) }
    @inline(__always)
    static func * (l: Vec3, s: Float) -> Vec3 { Vec3(x: l.x * s, y: l.y * s, z: l.z * s) }
    @inline(__always)
    func dot(_ o: Vec3) -> Float { x * o.x + y * o.y + z * o.z }
    @inline(__always)
    func normalized() -> Vec3 {
        let len = sqrt(x * x + y * y + z * z)
        return len > 1e-6 ? Vec3(x: x / len, y: y / len, z: z / len) : self
    }
    @inline(__always)
    func length() -> Float {
        sqrt(x * x + y * y + z * z)
    }
    @inline(__always)
    func cross(_ o: Vec3) -> Vec3 {
        Vec3(x: y * o.z - z * o.y, y: z * o.x - x * o.z, z: x * o.y - y * o.x)
    }
}

struct CameraParams {
    var eye: Vec3
    var target: Vec3
    var roll: Float
    var fovScale: Float
    var aperture: Float
    var subpixelAmount: Float
    var keyLightStrength: Float
    var bloomStrength: Float
}

// MARK: - 2D Canvas Drawing Helpers (Top-Left Flipped Coordinates)

final class StageSurface {
    let width: Int
    let height: Int
    var rawRGBA: [UInt8]
    var mip1: [UInt8] // 1/2
    var mip2: [UInt8] // 1/4
    var mip3: [UInt8] // 1/8

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.rawRGBA = [UInt8](repeating: 0, count: width * height * 4)
        self.mip1 = [UInt8](repeating: 0, count: (width / 2) * (height / 2) * 4)
        self.mip2 = [UInt8](repeating: 0, count: (width / 4) * (height / 4) * 4)
        self.mip3 = [UInt8](repeating: 0, count: (width / 8) * (height / 8) * 4)
    }

    func draw(_ block: (CGContext) -> Void) {
        let cs = CGColorSpaceCreateDeviceRGB()
        rawRGBA.withUnsafeMutableBytes { buf in
            guard let base = buf.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                return
            }
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)

            let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = nsCtx
            block(ctx)
            NSGraphicsContext.restoreGraphicsState()
        }
        buildMipmaps()
    }

    private func buildMipmaps() {
        downsample2x(src: rawRGBA, srcW: width, srcH: height, dst: &mip1)
        downsample2x(src: mip1, srcW: width / 2, srcH: height / 2, dst: &mip2)
        downsample2x(src: mip2, srcW: width / 4, srcH: height / 4, dst: &mip3)
    }

    private func downsample2x(src: [UInt8], srcW: Int, srcH: Int, dst: inout [UInt8]) {
        let dstW = srcW / 2
        let dstH = srcH / 2
        src.withUnsafeBufferPointer { s in
            dst.withUnsafeMutableBufferPointer { d in
                DispatchQueue.concurrentPerform(iterations: dstH) { y in
                    let sy0 = y * 2
                    let sy1 = sy0 + 1
                    let row0 = sy0 * srcW * 4
                    let row1 = sy1 * srcW * 4
                    let dRow = y * dstW * 4
                    for x in 0..<dstW {
                        let sx0 = x * 4 * 2
                        let sx1 = sx0 + 4
                        let i00 = row0 + sx0
                        let i10 = row0 + sx1
                        let i01 = row1 + sx0
                        let i11 = row1 + sx1
                        let di = dRow + x * 4
                        d[di]     = UInt8((Int(s[i00])     + Int(s[i10])     + Int(s[i01])     + Int(s[i11])) >> 2)
                        d[di + 1] = UInt8((Int(s[i00 + 1]) + Int(s[i10 + 1]) + Int(s[i01 + 1]) + Int(s[i11 + 1])) >> 2)
                        d[di + 2] = UInt8((Int(s[i00 + 2]) + Int(s[i10 + 2]) + Int(s[i01 + 2]) + Int(s[i11 + 2])) >> 2)
                        d[di + 3] = UInt8((Int(s[i00 + 3]) + Int(s[i10 + 3]) + Int(s[i01 + 3]) + Int(s[i11 + 3])) >> 2)
                    }
                }
            }
        }
    }

    @inline(__always)
    func sampleMip(level: Int, u: Float, v: Float) -> (Float, Float, Float, Float) {
        if u < 0 || u >= 1 || v < 0 || v >= 1 {
            return (0, 0, 0, 0)
        }
        switch level {
        case 0: return sampleBilinear(rawRGBA, w: width, h: height, u: u, v: v)
        case 1: return sampleBilinear(mip1, w: width / 2, h: height / 2, u: u, v: v)
        case 2: return sampleBilinear(mip2, w: width / 4, h: height / 4, u: u, v: v)
        default: return sampleBilinear(mip3, w: width / 8, h: height / 8, u: u, v: v)
        }
    }

    @inline(__always)
    private func sampleBilinear(_ buf: [UInt8], w: Int, h: Int, u: Float, v: Float) -> (Float, Float, Float, Float) {
        let fx = u * Float(w - 1)
        let fy = v * Float(h - 1)
        let x0 = Int(fx)
        let y0 = Int(fy)
        let x1 = min(w - 1, x0 + 1)
        let y1 = min(h - 1, y0 + 1)
        let tx = fx - Float(x0)
        let ty = fy - Float(y0)
        let itx = 1.0 - tx
        let ity = 1.0 - ty

        let w00 = itx * ity
        let w10 = tx * ity
        let w01 = itx * ty
        let w11 = tx * ty

        let i00 = (y0 * w + x0) * 4
        let i10 = (y0 * w + x1) * 4
        let i01 = (y1 * w + x0) * 4
        let i11 = (y1 * w + x1) * 4

        let inv: Float = 1.0 / 255.0
        let r = (Float(buf[i00]) * w00 + Float(buf[i10]) * w10 + Float(buf[i01]) * w01 + Float(buf[i11]) * w11) * inv
        let g = (Float(buf[i00 + 1]) * w00 + Float(buf[i10 + 1]) * w10 + Float(buf[i01 + 1]) * w01 + Float(buf[i11 + 1]) * w11) * inv
        let b = (Float(buf[i00 + 2]) * w00 + Float(buf[i10 + 2]) * w10 + Float(buf[i01 + 2]) * w01 + Float(buf[i11 + 2]) * w11) * inv
        let a = (Float(buf[i00 + 3]) * w00 + Float(buf[i10 + 3]) * w10 + Float(buf[i01 + 3]) * w01 + Float(buf[i11 + 3]) * w11) * inv
        return (r, g, b, a)
    }
}

func fillRoundedRect(_ rect: CGRect, radius: CGFloat, color: NSColor) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    color.setFill()
    path.fill()
}

func strokeRoundedRect(_ rect: CGRect, radius: CGFloat, color: NSColor, width: CGFloat) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    path.lineWidth = width
    color.setStroke()
    path.stroke()
}

func drawText(_ text: String, at rect: CGRect, font: NSFont, color: NSColor, align: NSTextAlignment = .left) {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.lineBreakMode = .byTruncatingTail
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: para
    ]
    NSAttributedString(string: text, attributes: attrs).draw(in: rect)
}

func drawSymbol(_ name: String, in rect: CGRect, pointSize: CGFloat, weight: NSFont.Weight, color: NSColor) {
    let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
    guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) else {
        return
    }
    let tinted = NSImage(size: base.size)
    tinted.lockFocus()
    color.set()
    let b = NSRect(origin: .zero, size: base.size)
    base.draw(in: b)
    b.fill(using: .sourceAtop)
    tinted.unlockFocus()

    let aspect = base.size.width / max(1, base.size.height)
    let drawW = min(rect.width, rect.height * aspect)
    let drawH = drawW / aspect
    let target = CGRect(
        x: rect.midX - drawW / 2,
        y: rect.midY - drawH / 2,
        width: drawW,
        height: drawH
    )
    tinted.draw(in: target)
}

// MARK: - Studio Renderer

final class SnipperVideoStudio {
    let outW = 1920
    let outH = 1080
    let stageW = 2048
    let stageH = 1408

    let stageSurface: StageSurface
    let endCardSurface: StageSurface
    let logoImage: NSImage?

    var hdrBuffer: [Float]
    var brightQuarter: [Float]
    var blurTempQuarter: [Float]
    var outRGBA: [UInt8]

    let qW = 1920 / 4
    let qH = 1080 / 4

    init(logoPath: String) {
        self.stageSurface = StageSurface(width: stageW, height: stageH)
        self.endCardSurface = StageSurface(width: outW, height: outH)
        self.logoImage = NSImage(contentsOfFile: logoPath)
        self.hdrBuffer = [Float](repeating: 0, count: outW * outH * 3)
        self.brightQuarter = [Float](repeating: 0, count: qW * qH * 3)
        self.blurTempQuarter = [Float](repeating: 0, count: qW * qH * 3)
        self.outRGBA = [UInt8](repeating: 255, count: outW * outH * 4)
    }

    // MARK: Timeline & Camera

    func cameraForTime(_ t: Float) -> CameraParams {
        if t < 5.2 {
            // Scene 1: Macro RGB Subpixel close-up looking at center (0, 0, 0) at a crisp 3D angle
            let p = easeInOutCubic(t / 5.2)
            let eye = Vec3(x: mixf(-0.18, 0.14, p), y: mixf(-0.07, 0.05, p), z: mixf(0.28, 0.31, p))
            let target = Vec3(x: mixf(-0.02, 0.03, p), y: mixf(-0.02, -0.025, p), z: 0)
            return CameraParams(
                eye: eye,
                target: target,
                roll: -0.055,
                fovScale: 1.55,
                aperture: 0.042,
                subpixelAmount: 1.0,
                keyLightStrength: 1.25,
                bloomStrength: 0.92
            )
        } else if t < 12.8 {
            // Scene 2: Smooth pullback from macro to angled 3D Snipper window + gentle orbit
            let pullT = easeInOutCubic(clamp01((t - 5.2) / 2.3))
            let driftT = smoothstep(7.5, 12.8, t)
            let eye = Vec3(
                x: mixf(0.14, -0.58, pullT) + 0.34 * driftT,
                y: mixf(0.05, 0.22, pullT) - 0.10 * driftT,
                z: mixf(0.31, 1.66, pullT) - 0.08 * driftT
            )
            let target = Vec3(
                x: mixf(0.03, 0.0, pullT),
                y: mixf(-0.025, 0.01, pullT),
                z: 0
            )
            let subpixel = 1.0 - smoothstep(5.2, 6.7, t)

            return CameraParams(
                eye: eye,
                target: target,
                roll: mixf(-0.055, -0.018, pullT),
                fovScale: mixf(1.55, 1.44, pullT),
                aperture: mixf(0.042, 0.011, pullT),
                subpixelAmount: subpixel,
                keyLightStrength: 1.24,
                bloomStrength: mixf(0.92, 0.40, pullT)
            )
        } else {
            // Scene 3: Frame both Source UI (left) and Snipper (right) for Cmd+Shift+4 capture
            let panT = easeInOutCubic(clamp01((t - 12.8) / 1.3))
            let heroT = smoothstep(14.2, 18.8, t)
            let eye = Vec3(
                x: mixf(-0.24, -0.26, panT) + 0.42 * heroT,
                y: mixf(0.12, 0.14, panT) - 0.07 * heroT,
                z: mixf(1.58, 1.84, panT) - 0.14 * heroT
            )
            let target = Vec3(
                x: mixf(0.0, 0.02, panT) + 0.12 * heroT,
                y: 0.01,
                z: 0
            )

            return CameraParams(
                eye: eye,
                target: target,
                roll: mixf(-0.018, 0.010, heroT),
                fovScale: 1.42,
                aperture: 0.010,
                subpixelAmount: 0.0,
                keyLightStrength: 1.26,
                bloomStrength: 0.44
            )
        }
    }

    // MARK: 2D Scene Drawing

    func drawStageForTime(_ t: Float) {
        if t < 5.2 {
            stageSurface.draw { ctx in
                drawMacroCursorScene(ctx: ctx, t: t, alpha: 1.0)
            }
            return
        }

        if t < 6.0 {
            let blend = smoothstep(5.2, 5.95, t)
            stageSurface.draw { ctx in
                drawMacroCursorScene(ctx: ctx, t: t, alpha: 1.0 - blend)
                ctx.saveGState()
                ctx.setAlpha(CGFloat(blend))
                drawSnipperPopover(
                    ctx: ctx,
                    origin: CGPoint(x: 484, y: 14),
                    t: t,
                    selectedIndex: 0,
                    isPinnedFirst: false,
                    pinPulse: 0,
                    searchText: "",
                    activeTab: 0,
                    showCapturedShot: false,
                    shotSpring: 0,
                    toastAlpha: 0
                )
                ctx.restoreGState()
            }
            return
        }

        if t < 12.8 {
            // Scene 2 animations:
            // 7.2-8.4: select index 1 then back to 0
            // 8.6: pin item 0
            // 9.8-11.2: type "snip" then clear
            // 11.6-12.7: Emoji tab preview
            let selectedIdx: Int
            if t >= 7.1 && t < 7.8 {
                selectedIdx = 1
            } else if t >= 7.8 && t < 8.3 {
                selectedIdx = 2
            } else {
                selectedIdx = 0
            }

            let isPinned = t >= 8.55
            let pinPulse = isPinned ? max(0, 1.0 - (t - 8.55) / 0.55) : 0

            let searchQuery: String
            if t >= 9.75 && t < 9.95 {
                searchQuery = "s"
            } else if t >= 9.95 && t < 10.15 {
                searchQuery = "sn"
            } else if t >= 10.15 && t < 10.35 {
                searchQuery = "sni"
            } else if t >= 10.35 && t < 11.25 {
                searchQuery = "snip"
            } else {
                searchQuery = ""
            }

            let activeTab = (t >= 11.55 && t < 12.65) ? 1 : 0

            stageSurface.draw { ctx in
                drawSnipperPopover(
                    ctx: ctx,
                    origin: CGPoint(x: 484, y: 14),
                    t: t,
                    selectedIndex: selectedIdx,
                    isPinnedFirst: isPinned,
                    pinPulse: pinPulse,
                    searchText: searchQuery,
                    activeTab: activeTab,
                    showCapturedShot: false,
                    shotSpring: 0,
                    toastAlpha: 0
                )
            }
            return
        }

        // Scene 3 (12.8 - 18.8): Source UI card on left + Snipper sliding cleanly right + Cmd+Shift+4 marquee -> Screenshot Card!
        let slideT = easeInOutCubic(clamp01((t - 12.8) / 0.9))
        let snipperX = mixf(484, 960, slideT)
        let sourceAlpha = smoothstep(12.9, 13.7, t)

        let marqueeProgress = easeInOutCubic(clamp01((t - 13.95) / 1.0))
        let showMarquee = t >= 13.75 && t < 15.12
        let flashAlpha = (t >= 15.08 && t < 15.32) ? (1.0 - (t - 15.08) / 0.24) : 0.0

        let hasShot = t >= 15.22
        let shotSpring = hasShot ? easeOutBack(clamp01((t - 15.22) / 0.50)) : 0.0
        let toastAlpha = hasShot ? smoothstep(15.30, 15.55, t) * (1.0 - smoothstep(17.9, 18.5, t)) : 0.0

        stageSurface.draw { ctx in
            if sourceAlpha > 0.01 {
                ctx.saveGState()
                ctx.setAlpha(CGFloat(sourceAlpha))
                drawSourceCodeWindow(
                    ctx: ctx,
                    origin: CGPoint(x: 110, y: 310),
                    showMarquee: showMarquee,
                    marqueeProgress: marqueeProgress,
                    flashAlpha: flashAlpha,
                    t: t
                )
                ctx.restoreGState()
            }

            drawSnipperPopover(
                ctx: ctx,
                origin: CGPoint(x: CGFloat(snipperX), y: 14),
                t: t,
                selectedIndex: 0,
                isPinnedFirst: true,
                pinPulse: 0,
                searchText: "",
                activeTab: 0,
                showCapturedShot: hasShot,
                shotSpring: shotSpring,
                toastAlpha: toastAlpha
            )
        }
    }

    func drawMacroCursorScene(ctx: CGContext, t: Float, alpha: Float) {
        ctx.saveGState()
        ctx.setAlpha(CGFloat(alpha))

        let cx = CGFloat(stageW) / 2.0
        let cy = CGFloat(stageH) / 2.0

        // Beat every 0.5s (120 BPM)
        let beatPhase = t.truncatingRemainder(dividingBy: 0.5) / 0.5
        let cursorOn = beatPhase < 0.62
        let tickPulse = exp(-beatPhase * 5.0)

        // Prompt glyph '>' crisp & bright
        let promptFont = NSFont.monospacedSystemFont(ofSize: 96, weight: .bold)
        drawText(
            ">",
            at: CGRect(x: cx - 185, y: cy - 64, width: 80, height: 115),
            font: promptFont,
            color: NSColor(calibratedRed: 0.94, green: 0.97, blue: 1.0, alpha: 0.96)
        )

        // Glowing vertical cursor (ticks in brightness on beat)
        if cursorOn {
            let cursorAlpha = CGFloat(0.75 + 0.25 * tickPulse)
            fillRoundedRect(
                CGRect(x: cx - 72, y: cy - 68, width: 18, height: 122),
                radius: 4,
                color: NSColor(calibratedRed: 1.0, green: 0.92, blue: 0.78, alpha: cursorAlpha)
            )
        }

        // Precision cyan snip crosshair bracket [ + ] beside cursor
        let bracketColor = NSColor(calibratedRed: 0.28, green: 0.84, blue: 1.0, alpha: CGFloat(0.72 + 0.28 * tickPulse))
        let rx = cx + 48
        let ry = cy - 52
        let rw: CGFloat = 94
        let rh: CGFloat = 94
        let arm: CGFloat = 24
        let stroke: CGFloat = 8

        let cornerPath = NSBezierPath()
        cornerPath.lineWidth = stroke
        cornerPath.lineCapStyle = .round
        // Top-left
        cornerPath.move(to: CGPoint(x: rx, y: ry + arm)); cornerPath.line(to: CGPoint(x: rx, y: ry)); cornerPath.line(to: CGPoint(x: rx + arm, y: ry))
        // Top-right
        cornerPath.move(to: CGPoint(x: rx + rw - arm, y: ry)); cornerPath.line(to: CGPoint(x: rx + rw, y: ry)); cornerPath.line(to: CGPoint(x: rx + rw, y: ry + arm))
        // Bottom-left
        cornerPath.move(to: CGPoint(x: rx, y: ry + rh - arm)); cornerPath.line(to: CGPoint(x: rx, y: ry + rh)); cornerPath.line(to: CGPoint(x: rx + arm, y: ry + rh))
        // Bottom-right
        cornerPath.move(to: CGPoint(x: rx + rw - arm, y: ry + rh)); cornerPath.line(to: CGPoint(x: rx + rw, y: ry + rh)); cornerPath.line(to: CGPoint(x: rx + rw, y: ry + rh - arm))
        // Center '+'
        cornerPath.move(to: CGPoint(x: rx + rw/2 - 14, y: ry + rh/2)); cornerPath.line(to: CGPoint(x: rx + rw/2 + 14, y: ry + rh/2))
        cornerPath.move(to: CGPoint(x: rx + rw/2, y: ry + rh/2 - 14)); cornerPath.line(to: CGPoint(x: rx + rw/2, y: ry + rh/2 + 14))
        bracketColor.setStroke()
        cornerPath.stroke()

        // Subtle keycap badge "⌃V" slightly lower center
        let capRect = CGRect(x: cx - 44, y: cy + 68, width: 88, height: 42)
        fillRoundedRect(capRect, radius: 10, color: NSColor(white: 0.14, alpha: 0.92))
        strokeRoundedRect(capRect, radius: 10, color: NSColor(white: 0.45, alpha: 0.65), width: 2.5)
        drawText(
            "⌃V",
            at: CGRect(x: capRect.minX, y: capRect.minY + 6, width: capRect.width, height: 30),
            font: NSFont.monospacedSystemFont(ofSize: 22, weight: .semibold),
            color: NSColor(white: 0.95, alpha: 0.9),
            align: .center
        )

        ctx.restoreGState()
    }

    func drawSnipperPopover(
        ctx: CGContext,
        origin: CGPoint,
        t: Float,
        selectedIndex: Int,
        isPinnedFirst: Bool,
        pinPulse: Float,
        searchText: String,
        activeTab: Int,
        showCapturedShot: Bool,
        shotSpring: Float,
        toastAlpha: Float
    ) {
        // 3x scale of 360 x 460 -> 1080 x 1380
        let s: CGFloat = 3.0
        let panelW = 360 * s
        let panelH = 460 * s
        let panelRect = CGRect(x: origin.x, y: origin.y, width: panelW, height: panelH)

        // Subtle drop glow behind popover
        fillRoundedRect(
            panelRect.insetBy(dx: -8, dy: -8),
            radius: 16 * s,
            color: NSColor(calibratedRed: 0.08, green: 0.14, blue: 0.28, alpha: 0.35)
        )

        // Main dark frosted popover
        fillRoundedRect(panelRect, radius: 12 * s, color: NSColor(calibratedRed: 0.10, green: 0.105, blue: 0.125, alpha: 0.98))
        strokeRoundedRect(panelRect, radius: 12 * s, color: NSColor(white: 1.0, alpha: 0.16), width: 1.2 * s)

        // Top drag pill
        fillRoundedRect(
            CGRect(x: origin.x + (panelW - 36 * s) / 2, y: origin.y + 7 * s, width: 36 * s, height: 4 * s),
            radius: 2 * s,
            color: NSColor(white: 1.0, alpha: 0.22)
        )

        // Top tab bar
        let tabY = origin.y + 16 * s
        let tabPositions: [CGFloat] = [10 * s, 54 * s, 98 * s, 142 * s]
        for idx in 0..<4 {
            let tx = origin.x + tabPositions[idx]
            let tabRect = CGRect(x: tx, y: tabY, width: 40 * s, height: 32 * s)
            let isSel = (idx == activeTab)
            if isSel {
                fillRoundedRect(tabRect, radius: 8 * s, color: NSColor(calibratedRed: 0.22, green: 0.58, blue: 1.0, alpha: 0.18))
                fillRoundedRect(
                    CGRect(x: tx + 11 * s, y: tabY + 28 * s, width: 18 * s, height: 2.5 * s),
                    radius: 1.25 * s,
                    color: NSColor(calibratedRed: 0.28, green: 0.65, blue: 1.0, alpha: 1.0)
                )
            }
            let fg = isSel ? NSColor(calibratedRed: 0.36, green: 0.72, blue: 1.0, alpha: 1.0) : NSColor(white: 0.65, alpha: 1.0)
            switch idx {
            case 0:
                drawSymbol("list.clipboard", in: tabRect.insetBy(dx: 10 * s, dy: 7 * s), pointSize: 15 * s, weight: .medium, color: fg)
            case 1:
                drawSymbol("face.smiling", in: tabRect.insetBy(dx: 10 * s, dy: 7 * s), pointSize: 15 * s, weight: .medium, color: fg)
            case 2:
                drawText(";)", at: CGRect(x: tx, y: tabY + 7 * s, width: 40 * s, height: 20 * s), font: NSFont.systemFont(ofSize: 13 * s, weight: .semibold), color: fg, align: .center)
            default:
                drawText("Ω", at: CGRect(x: tx, y: tabY + 5 * s, width: 40 * s, height: 22 * s), font: NSFont.systemFont(ofSize: 15 * s, weight: .semibold), color: fg, align: .center)
            }
        }

        // Top-right icons: Snip, Settings, Close
        let rightColor = NSColor(white: 0.65, alpha: 1.0)
        drawSymbol("viewfinder", in: CGRect(x: origin.x + 252 * s, y: tabY + 7 * s, width: 18 * s, height: 18 * s), pointSize: 14 * s, weight: .medium, color: rightColor)
        drawSymbol("gearshape", in: CGRect(x: origin.x + 288 * s, y: tabY + 7 * s, width: 18 * s, height: 18 * s), pointSize: 14 * s, weight: .medium, color: rightColor)
        drawSymbol("xmark", in: CGRect(x: origin.x + 324 * s, y: tabY + 8 * s, width: 16 * s, height: 16 * s), pointSize: 12.5 * s, weight: .semibold, color: rightColor)

        // Divider
        fillRoundedRect(CGRect(x: origin.x, y: origin.y + 54 * s, width: panelW, height: 1 * s), radius: 0, color: NSColor(white: 1.0, alpha: 0.08))

        if activeTab == 1 {
            drawEmojiTabContent(origin: origin, s: s)
            return
        }

        // Header: "Clipboard" + "Clear all"
        drawText(
            "Clipboard",
            at: CGRect(x: origin.x + 14 * s, y: origin.y + 64 * s, width: 180 * s, height: 22 * s),
            font: NSFont.systemFont(ofSize: 14.5 * s, weight: .semibold),
            color: NSColor(white: 0.96, alpha: 1.0)
        )

        let clearRect = CGRect(x: origin.x + 276 * s, y: origin.y + 62 * s, width: 70 * s, height: 22 * s)
        fillRoundedRect(clearRect, radius: 6 * s, color: NSColor(white: 1.0, alpha: 0.08))
        strokeRoundedRect(clearRect, radius: 6 * s, color: NSColor(white: 1.0, alpha: 0.12), width: 1 * s)
        drawText(
            "Clear all",
            at: CGRect(x: clearRect.minX, y: clearRect.minY + 3.5 * s, width: clearRect.width, height: 16 * s),
            font: NSFont.systemFont(ofSize: 11 * s, weight: .medium),
            color: NSColor(white: 0.88, alpha: 1.0),
            align: .center
        )

        // Search bar
        let searchRect = CGRect(x: origin.x + 12 * s, y: origin.y + 92 * s, width: 336 * s, height: 30 * s)
        fillRoundedRect(searchRect, radius: 8 * s, color: NSColor(white: 1.0, alpha: 0.06))
        strokeRoundedRect(
            searchRect,
            radius: 8 * s,
            color: searchText.isEmpty ? NSColor(white: 1.0, alpha: 0.10) : NSColor(calibratedRed: 0.30, green: 0.66, blue: 1.0, alpha: 0.7),
            width: 1 * s
        )
        drawSymbol("magnifyingglass", in: CGRect(x: searchRect.minX + 9 * s, y: searchRect.minY + 8 * s, width: 14 * s, height: 14 * s), pointSize: 12 * s, weight: .regular, color: NSColor(white: 0.58, alpha: 1.0))

        if searchText.isEmpty {
            drawText(
                "Search clipboard...",
                at: CGRect(x: searchRect.minX + 29 * s, y: searchRect.minY + 7 * s, width: 260 * s, height: 18 * s),
                font: NSFont.systemFont(ofSize: 12.5 * s, weight: .regular),
                color: NSColor(white: 0.48, alpha: 1.0)
            )
        } else {
            drawText(
                searchText,
                at: CGRect(x: searchRect.minX + 29 * s, y: searchRect.minY + 7 * s, width: 260 * s, height: 18 * s),
                font: NSFont.systemFont(ofSize: 12.5 * s, weight: .medium),
                color: NSColor(white: 0.96, alpha: 1.0)
            )
        }

        // Clipboard Cards
        var curY = origin.y + 132 * s
        let cardW = 336 * s

        if showCapturedShot {
            let shotH = 114 * s * CGFloat(clamp01(shotSpring))
            if shotH > 12 * s {
                let cardRect = CGRect(x: origin.x + 12 * s, y: curY, width: cardW, height: shotH)
                fillRoundedRect(cardRect, radius: 9 * s, color: NSColor(white: 1.0, alpha: 0.085))
                strokeRoundedRect(cardRect, radius: 9 * s, color: NSColor(calibratedRed: 0.28, green: 0.82, blue: 1.0, alpha: 0.90), width: 1.6 * s)

                if shotSpring > 0.45 {
                    let thumbRect = CGRect(x: cardRect.minX + 10 * s, y: cardRect.minY + 9 * s, width: 168 * s, height: 68 * s)
                    fillRoundedRect(thumbRect, radius: 6 * s, color: NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.16, alpha: 1.0))
                    strokeRoundedRect(thumbRect, radius: 6 * s, color: NSColor(calibratedRed: 0.30, green: 0.82, blue: 1.0, alpha: 0.45), width: 1 * s)
                    // Mini code lines inside thumbnail
                    fillRoundedRect(CGRect(x: thumbRect.minX + 10 * s, y: thumbRect.minY + 12 * s, width: 92 * s, height: 6 * s), radius: 3 * s, color: NSColor(calibratedRed: 0.42, green: 0.72, blue: 1.0, alpha: 0.9))
                    fillRoundedRect(CGRect(x: thumbRect.minX + 10 * s, y: thumbRect.minY + 25 * s, width: 132 * s, height: 6 * s), radius: 3 * s, color: NSColor(white: 0.86, alpha: 0.75))
                    fillRoundedRect(CGRect(x: thumbRect.minX + 10 * s, y: thumbRect.minY + 38 * s, width: 108 * s, height: 6 * s), radius: 3 * s, color: NSColor(calibratedRed: 0.40, green: 0.90, blue: 0.68, alpha: 0.8))
                    fillRoundedRect(CGRect(x: thumbRect.minX + 10 * s, y: thumbRect.minY + 51 * s, width: 74 * s, height: 6 * s), radius: 3 * s, color: NSColor(white: 0.72, alpha: 0.6))

                    drawBadge("IMG", at: CGPoint(x: cardRect.minX + 10 * s, y: cardRect.minY + 86 * s), s: s)
                    drawText(
                        "1280 × 720 • 184 KB",
                        at: CGRect(x: cardRect.minX + 46 * s, y: cardRect.minY + 87 * s, width: 180 * s, height: 15 * s),
                        font: NSFont.systemFont(ofSize: 10.5 * s, weight: .medium),
                        color: NSColor(white: 0.72, alpha: 1.0)
                    )
                    drawCardActions(cardRect: cardRect, isPinned: false, s: s)
                }
            }
            curY += shotH + 8 * s
        }

        struct CardSpec {
            let text: String
            let badge: String?
            let shortcut: String
            let time: String
            let pinned: Bool
        }

        let allCards: [CardSpec] = [
            CardSpec(text: "swift build -c release --product Snipper", badge: nil, shortcut: "⌘1", time: "now", pinned: isPinnedFirst),
            CardSpec(text: "https://github.com/TheyCallMeCheng/Snipper", badge: nil, shortcut: "⌘2", time: "1m", pinned: false),
            CardSpec(text: "Snipper v1.2 — Auto-update & Launch at Login", badge: "RTF", shortcut: "⌘3", time: "4m", pinned: false),
            CardSpec(text: "Snipper-1.1.2-arm64.dmg", badge: "FILE", shortcut: "⌘4", time: "9m", pinned: false)
        ]

        let visibleCards = searchText.isEmpty ? [allCards[0], allCards[1], allCards[2], allCards[3]] : [allCards[0], allCards[1], allCards[2]]

        for (idx, card) in visibleCards.enumerated() {
            let cardH: CGFloat = (card.badge == "FILE") ? 72 * s : 68 * s
            if curY + cardH > origin.y + panelH - 12 * s { break }

            let cardRect = CGRect(x: origin.x + 12 * s, y: curY, width: cardW, height: cardH)
            let isSel = (!showCapturedShot && idx == selectedIndex)
            let bgAlpha: CGFloat = isSel ? 0.095 : 0.05
            fillRoundedRect(cardRect, radius: 9 * s, color: NSColor(white: 1.0, alpha: bgAlpha))

            let borderCol: NSColor
            if isSel {
                borderCol = NSColor(calibratedRed: 0.30, green: 0.66, blue: 1.0, alpha: 0.90)
            } else if card.pinned {
                borderCol = NSColor(calibratedRed: 0.30, green: 0.66, blue: 1.0, alpha: 0.35)
            } else {
                borderCol = NSColor(white: 1.0, alpha: 0.09)
            }
            strokeRoundedRect(cardRect, radius: 9 * s, color: borderCol, width: (isSel ? 1.5 : 1.0) * s)

            if card.badge == "FILE" {
                drawSymbol("doc.fill", in: CGRect(x: cardRect.minX + 10 * s, y: cardRect.minY + 12 * s, width: 18 * s, height: 18 * s), pointSize: 16 * s, weight: .medium, color: NSColor(calibratedRed: 0.34, green: 0.68, blue: 1.0, alpha: 1.0))
                drawText(card.text, at: CGRect(x: cardRect.minX + 35 * s, y: cardRect.minY + 10 * s, width: 248 * s, height: 18 * s), font: NSFont.systemFont(ofSize: 12.5 * s, weight: .medium), color: NSColor(white: 0.95, alpha: 1.0))
                drawText("/Applications/Snipper", at: CGRect(x: cardRect.minX + 35 * s, y: cardRect.minY + 29 * s, width: 248 * s, height: 15 * s), font: NSFont.systemFont(ofSize: 10.5 * s, weight: .regular), color: NSColor(white: 0.56, alpha: 1.0))
                drawBadge("FILE", at: CGPoint(x: cardRect.minX + 35 * s, y: cardRect.minY + 48 * s), s: s)
            } else {
                drawText(card.text, at: CGRect(x: cardRect.minX + 10 * s, y: cardRect.minY + 10 * s, width: 274 * s, height: 28 * s), font: NSFont.systemFont(ofSize: 12.5 * s, weight: .regular), color: NSColor(white: 0.94, alpha: 1.0))
                var metaX = cardRect.minX + 10 * s
                if let badge = card.badge {
                    drawBadge(badge, at: CGPoint(x: metaX, y: cardRect.minY + 42 * s), s: s)
                    metaX += 38 * s
                }
                drawText(card.shortcut, at: CGRect(x: metaX, y: cardRect.minY + 43 * s, width: 26 * s, height: 14 * s), font: NSFont.monospacedSystemFont(ofSize: 10 * s, weight: .medium), color: NSColor(white: 0.44, alpha: 1.0))
                drawText(card.time, at: CGRect(x: metaX + 26 * s, y: cardRect.minY + 43 * s, width: 40 * s, height: 14 * s), font: NSFont.systemFont(ofSize: 10 * s, weight: .regular), color: NSColor(white: 0.44, alpha: 1.0))
            }

            drawCardActions(cardRect: cardRect, isPinned: card.pinned, s: s, pinPulse: card.pinned ? pinPulse : 0)
            curY += cardH + 8 * s
        }

        // Toast notification
        if toastAlpha > 0.01 {
            let toastW = 210 * s
            let toastH = 26 * s
            let toastRect = CGRect(x: origin.x + (panelW - toastW) / 2, y: origin.y + panelH - 38 * s, width: toastW, height: toastH)
            fillRoundedRect(toastRect, radius: 13 * s, color: NSColor(calibratedRed: 0.06, green: 0.08, blue: 0.12, alpha: CGFloat(0.92 * toastAlpha)))
            strokeRoundedRect(toastRect, radius: 13 * s, color: NSColor(calibratedRed: 0.30, green: 0.82, blue: 1.0, alpha: CGFloat(0.55 * toastAlpha)), width: 1 * s)
            drawText("Screenshot saved to clipboard", at: CGRect(x: toastRect.minX, y: toastRect.minY + 5 * s, width: toastW, height: 16 * s), font: NSFont.systemFont(ofSize: 11 * s, weight: .medium), color: NSColor(white: 1.0, alpha: CGFloat(toastAlpha)), align: .center)
        }
    }

    func drawEmojiTabContent(origin: CGPoint, s: CGFloat) {
        let searchRect = CGRect(x: origin.x + 12 * s, y: origin.y + 64 * s, width: 336 * s, height: 30 * s)
        fillRoundedRect(searchRect, radius: 8 * s, color: NSColor(white: 1.0, alpha: 0.06))
        strokeRoundedRect(searchRect, radius: 8 * s, color: NSColor(white: 1.0, alpha: 0.10), width: 1 * s)
        drawSymbol("magnifyingglass", in: CGRect(x: searchRect.minX + 9 * s, y: searchRect.minY + 8 * s, width: 14 * s, height: 14 * s), pointSize: 12 * s, weight: .regular, color: NSColor(white: 0.58, alpha: 1.0))
        drawText("Search emoji...", at: CGRect(x: searchRect.minX + 29 * s, y: searchRect.minY + 7 * s, width: 220 * s, height: 18 * s), font: NSFont.systemFont(ofSize: 12.5 * s, weight: .regular), color: NSColor(white: 0.48, alpha: 1.0))

        drawText("Recently used", at: CGRect(x: origin.x + 14 * s, y: origin.y + 104 * s, width: 180 * s, height: 16 * s), font: NSFont.systemFont(ofSize: 11.5 * s, weight: .semibold), color: NSColor(white: 0.62, alpha: 1.0))

        let recentEmojis = ["🚀", "✨", "🔥", "❤️", "😎", "👍", "💡", "🎉"]
        for (i, emo) in recentEmojis.enumerated() {
            let ex = origin.x + 12 * s + CGFloat(i) * 42 * s
            let ey = origin.y + 126 * s
            let tile = CGRect(x: ex, y: ey, width: 38 * s, height: 36 * s)
            fillRoundedRect(tile, radius: 7 * s, color: i == 1 ? NSColor(calibratedRed: 0.24, green: 0.60, blue: 1.0, alpha: 0.22) : NSColor(white: 1.0, alpha: 0.05))
            drawText(emo, at: CGRect(x: tile.minX, y: tile.minY + 5 * s, width: tile.width, height: 28 * s), font: NSFont.systemFont(ofSize: 21 * s), color: .white, align: .center)
        }

        drawText("😊 Smileys & Emotion", at: CGRect(x: origin.x + 14 * s, y: origin.y + 174 * s, width: 220 * s, height: 16 * s), font: NSFont.systemFont(ofSize: 11.5 * s, weight: .semibold), color: NSColor(white: 0.62, alpha: 1.0))
        let rows = [
            ["😀", "😃", "😄", "😁", "😅", "🤣", "😂", "🙂"],
            ["😉", "😊", "😇", "🥰", "😍", "🤩", "😘", "😎"],
            ["🥳", "🤔", "🤯", "🥺", "😭", "🫡", "🫠", "🫶"]
        ]
        for (r, row) in rows.enumerated() {
            for (c, emo) in row.enumerated() {
                let ex = origin.x + 12 * s + CGFloat(c) * 42 * s
                let ey = origin.y + 196 * s + CGFloat(r) * 40 * s
                let tile = CGRect(x: ex, y: ey, width: 38 * s, height: 36 * s)
                fillRoundedRect(tile, radius: 7 * s, color: NSColor(white: 1.0, alpha: 0.05))
                drawText(emo, at: CGRect(x: tile.minX, y: tile.minY + 5 * s, width: tile.width, height: 28 * s), font: NSFont.systemFont(ofSize: 21 * s), color: .white, align: .center)
            }
        }
    }

    func drawBadge(_ label: String, at point: CGPoint, s: CGFloat) {
        let rect = CGRect(x: point.x, y: point.y, width: 32 * s, height: 15 * s)
        fillRoundedRect(rect, radius: 4 * s, color: NSColor(white: 1.0, alpha: 0.10))
        drawText(label, at: CGRect(x: rect.minX, y: rect.minY + 1.5 * s, width: rect.width, height: 12 * s), font: NSFont.systemFont(ofSize: 9.5 * s, weight: .semibold), color: NSColor(white: 0.72, alpha: 1.0), align: .center)
    }

    func drawCardActions(cardRect: CGRect, isPinned: Bool, s: CGFloat, pinPulse: Float = 0) {
        let pinRect = CGRect(x: cardRect.maxX - 34 * s, y: cardRect.minY + 9 * s, width: 24 * s, height: 24 * s)
        let pinColor = isPinned ? NSColor(calibratedRed: 0.34, green: 0.70, blue: 1.0, alpha: 1.0) : NSColor(white: 0.56, alpha: 0.85)
        if isPinned {
            fillRoundedRect(pinRect, radius: 6 * s, color: NSColor(calibratedRed: 0.25, green: 0.62, blue: 1.0, alpha: CGFloat(0.18 + 0.28 * pinPulse)))
        }
        drawSymbol(isPinned ? "pin.fill" : "pin", in: pinRect.insetBy(dx: 5 * s, dy: 5 * s), pointSize: 12 * s, weight: .medium, color: pinColor)

        let moreRect = CGRect(x: cardRect.maxX - 34 * s, y: cardRect.minY + 37 * s, width: 24 * s, height: 24 * s)
        drawSymbol("ellipsis", in: moreRect.insetBy(dx: 5 * s, dy: 5 * s), pointSize: 12 * s, weight: .semibold, color: NSColor(white: 0.56, alpha: 0.85))
    }

    func drawSourceCodeWindow(
        ctx: CGContext,
        origin: CGPoint,
        showMarquee: Bool,
        marqueeProgress: Float,
        flashAlpha: Float,
        t: Float
    ) {
        let w: CGFloat = 780
        let h: CGFloat = 540
        let winRect = CGRect(x: origin.x, y: origin.y, width: w, height: h)

        fillRoundedRect(winRect, radius: 22, color: NSColor(calibratedRed: 0.085, green: 0.09, blue: 0.115, alpha: 0.96))
        strokeRoundedRect(winRect, radius: 22, color: NSColor(white: 1.0, alpha: 0.14), width: 2.5)

        // Window traffic lights
        let dots: [(CGFloat, NSColor)] = [
            (28, NSColor(calibratedRed: 1.0, green: 0.37, blue: 0.34, alpha: 0.9)),
            (54, NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.18, alpha: 0.9)),
            (80, NSColor(calibratedRed: 0.16, green: 0.80, blue: 0.26, alpha: 0.9))
        ]
        for (dx, col) in dots {
            fillRoundedRect(CGRect(x: origin.x + dx, y: origin.y + 22, width: 14, height: 14), radius: 7, color: col)
        }
        drawText("EventTapManager.swift", at: CGRect(x: origin.x, y: origin.y + 18, width: w, height: 24), font: NSFont.monospacedSystemFont(ofSize: 18, weight: .medium), color: NSColor(white: 0.58, alpha: 1.0), align: .center)

        // Code lines
        let mono = NSFont.monospacedSystemFont(ofSize: 21, weight: .regular)
        let lines: [(String, NSColor)] = [
            ("if Self.isCmdShift4(keyCode, flags) {", NSColor(calibratedRed: 0.45, green: 0.76, blue: 1.0, alpha: 1.0)),
            ("    screenshotService.captureToClipboard {", NSColor(white: 0.92, alpha: 1.0)),
            ("        pasteboardMonitor.checkForChanges()", NSColor(calibratedRed: 0.42, green: 0.90, blue: 0.68, alpha: 1.0)),
            ("    }", NSColor(white: 0.92, alpha: 1.0)),
            ("    return nil // straight to Snipper", NSColor(calibratedRed: 0.98, green: 0.72, blue: 0.36, alpha: 1.0)),
            ("}", NSColor(calibratedRed: 0.45, green: 0.76, blue: 1.0, alpha: 1.0))
        ]
        for (i, line) in lines.enumerated() {
            drawText(line.0, at: CGRect(x: origin.x + 42, y: origin.y + 92 + CGFloat(i) * 56, width: w - 84, height: 34), font: mono, color: line.1)
        }

        // Shortcut pill "⌘ ⇧ 4" above window when capturing
        if showMarquee {
            let pillRect = CGRect(x: origin.x + w - 196, y: origin.y - 64, width: 170, height: 46)
            fillRoundedRect(pillRect, radius: 14, color: NSColor(calibratedRed: 0.12, green: 0.22, blue: 0.36, alpha: 0.95))
            strokeRoundedRect(pillRect, radius: 14, color: NSColor(calibratedRed: 0.32, green: 0.85, blue: 1.0, alpha: 0.85), width: 2.5)
            drawText("⌘  ⇧  4", at: CGRect(x: pillRect.minX, y: pillRect.minY + 9, width: pillRect.width, height: 28), font: NSFont.monospacedSystemFont(ofSize: 22, weight: .bold), color: NSColor(calibratedRed: 0.65, green: 0.94, blue: 1.0, alpha: 1.0), align: .center)

            let startPt = CGPoint(x: origin.x + 28, y: origin.y + 72)
            let fullW: CGFloat = 716
            let fullH: CGFloat = 396
            let curW = max(16, fullW * CGFloat(marqueeProgress))
            let curH = max(16, fullH * CGFloat(marqueeProgress))
            let selRect = CGRect(x: startPt.x, y: startPt.y, width: curW, height: curH)

            fillRoundedRect(selRect, radius: 10, color: NSColor(calibratedRed: 0.28, green: 0.84, blue: 1.0, alpha: 0.14))
            strokeRoundedRect(selRect, radius: 10, color: NSColor(calibratedRed: 0.42, green: 0.90, blue: 1.0, alpha: 0.96), width: 3.5)

            // Crosshair at bottom-right of marquee
            let cx = selRect.maxX
            let cy = selRect.maxY
            let cross = NSBezierPath()
            cross.lineWidth = 3.0
            cross.move(to: CGPoint(x: cx - 18, y: cy)); cross.line(to: CGPoint(x: cx + 18, y: cy))
            cross.move(to: CGPoint(x: cx, y: cy - 18)); cross.line(to: CGPoint(x: cx, y: cy + 18))
            NSColor.white.setStroke()
            cross.stroke()

            if marqueeProgress > 0.25 {
                let dimBadge = CGRect(x: cx - 134, y: cy + 12, width: 130, height: 30)
                fillRoundedRect(dimBadge, radius: 8, color: NSColor(white: 0.06, alpha: 0.92))
                drawText("1280 × 720", at: CGRect(x: dimBadge.minX, y: dimBadge.minY + 6, width: dimBadge.width, height: 18), font: NSFont.monospacedSystemFont(ofSize: 15, weight: .semibold), color: NSColor(calibratedRed: 0.55, green: 0.92, blue: 1.0, alpha: 1.0), align: .center)
            }
        }

        if flashAlpha > 0.01 {
            fillRoundedRect(winRect, radius: 22, color: NSColor(calibratedRed: 0.72, green: 0.94, blue: 1.0, alpha: CGFloat(flashAlpha * 0.75)))
        }
    }

    // MARK: End Cards (20.0 - 25.0s)

    func renderEndCardFrame(t: Float) {
        let fadeOut = 1.0 - smoothstep(24.25, 25.0, t)

        endCardSurface.draw { ctx in
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: outW, height: outH))

            if t < 20.0 { return }

            if t < 22.5 {
                let fadeIn = smoothstep(20.0, 20.45, t)
                let fadeCardOut = 1.0 - smoothstep(22.15, 22.5, t)
                let a = CGFloat(fadeIn * fadeCardOut * fadeOut)

                ctx.saveGState()
                ctx.setAlpha(a)

                let cx = CGFloat(outW) / 2
                let cy = CGFloat(outH) / 2

                // Subtle indigo/cyan radial ambient glow behind logo
                if let grad = NSGradient(colors: [
                    NSColor(calibratedRed: 0.16, green: 0.42, blue: 0.96, alpha: 0.24),
                    NSColor(calibratedRed: 0.16, green: 0.42, blue: 0.96, alpha: 0.0)
                ]) {
                    grad.draw(fromCenter: CGPoint(x: cx, y: cy - 105), radius: 10, toCenter: CGPoint(x: cx, y: cy - 105), radius: 280, options: [])
                }

                if let logoImage {
                    let logoRect = CGRect(x: cx - 115, y: cy - 220, width: 230, height: 230)
                    logoImage.draw(in: logoRect)
                }

                drawText(
                    "Snipper",
                    at: CGRect(x: 0, y: cy + 28, width: CGFloat(outW), height: 84),
                    font: NSFont.systemFont(ofSize: 70, weight: .bold),
                    color: NSColor(white: 0.98, alpha: 1.0),
                    align: .center
                )
                drawText(
                    "Copy once. Snip fast.",
                    at: CGRect(x: 0, y: cy + 114, width: CGFloat(outW), height: 42),
                    font: NSFont.systemFont(ofSize: 30, weight: .medium),
                    color: NSColor(white: 0.62, alpha: 1.0),
                    align: .center
                )
                ctx.restoreGState()
            } else {
                let fadeIn = smoothstep(22.5, 22.85, t)
                let a = CGFloat(fadeIn * fadeOut)

                ctx.saveGState()
                ctx.setAlpha(a)
                let cy = CGFloat(outH) / 2
                drawText(
                    "github.com/TheyCallMeCheng/Snipper",
                    at: CGRect(x: 0, y: cy - 34, width: CGFloat(outW), height: 52),
                    font: NSFont.monospacedSystemFont(ofSize: 40, weight: .medium),
                    color: NSColor(white: 0.96, alpha: 1.0),
                    align: .center
                )
                drawText(
                    "macOS 14+  ·  Free & Open Source",
                    at: CGRect(x: 0, y: cy + 32, width: CGFloat(outW), height: 32),
                    font: NSFont.systemFont(ofSize: 20, weight: .regular),
                    color: NSColor(white: 0.48, alpha: 1.0),
                    align: .center
                )
                ctx.restoreGState()
            }
        }

        // Convert endCardSurface -> hdrBuffer + optical bloom + subtle grain
        endCardSurface.rawRGBA.withUnsafeBufferPointer { src in
            hdrBuffer.withUnsafeMutableBufferPointer { hdr in
                DispatchQueue.concurrentPerform(iterations: outH) { y in
                    let row = y * outW
                    for x in 0..<outW {
                        let si = (row + x) * 4
                        let hi = (row + x) * 3
                        let inv: Float = 1.0 / 255.0
                        hdr[hi]     = Float(src[si]) * inv
                        hdr[hi + 1] = Float(src[si + 1]) * inv
                        hdr[hi + 2] = Float(src[si + 2]) * inv
                    }
                }
            }
        }
        applyBloomAndToneMap(bloomStrength: 0.35, t: t)
    }

    // MARK: 3D Projection + Subpixel + DoF + Bloom Shader

    func renderFrame(at time: Float, frameIndex: Int) {
        if time >= 18.8 {
            renderEndCardFrame(t: time)
            return
        }

        drawStageForTime(time)
        let cam = cameraForTime(time)

        let toTarget = cam.target - cam.eye
        let focusDepth = toTarget.length()
        let f0 = toTarget.normalized()
        let worldUp = Vec3(x: 0, y: 1, z: 0)
        let baseRight = f0.cross(worldUp).normalized()
        let baseUp = baseRight.cross(f0).normalized()

        let cr = cos(cam.roll), sr = sin(cam.roll)
        let r0 = baseRight * cr + baseUp * sr
        let u0 = baseUp * cr - baseRight * sr

        let planeHalfW: Float = 1.46
        let planeHalfH: Float = planeHalfW * Float(stageH) / Float(stageW) // ~1.004
        let invW: Float = 1.0 / Float(outW)
        let invH: Float = 1.0 / Float(outH)
        let aspect: Float = Float(outW) / Float(outH)

        // Poisson DoF offsets
        let dofOffsets: [(Float, Float)] = [
            (0.0, 0.0),
            (0.85, 0.25),
            (-0.75, 0.45),
            (0.25, -0.85),
            (-0.55, -0.65)
        ]

        let fadeBlack = 1.0 - smoothstep(18.35, 18.80, time)

        hdrBuffer.withUnsafeMutableBufferPointer { hdr in
            DispatchQueue.concurrentPerform(iterations: outH) { py in
                let ndcY = (0.5 - (Float(py) + 0.5) * invH) * 2.0
                let rowBase = py * outW * 3

                for px in 0..<outW {
                    let ndcX = ((Float(px) + 0.5) * invW - 0.5) * 2.0 * aspect
                    let rayDir = (f0 + r0 * (ndcX / cam.fovScale) + u0 * (ndcY / cam.fovScale)).normalized()

                    var outR: Float = 0
                    var outG: Float = 0
                    var outB: Float = 0

                    // Plane z = 0: cam.eye.z + hitT * rayDir.z = 0 => hitT = -cam.eye.z / rayDir.z
                    if rayDir.z < -0.001 {
                        let hitT = -cam.eye.z / rayDir.z
                        if hitT > 0.02 {
                            let hx = cam.eye.x + hitT * rayDir.x
                            let hy = cam.eye.y + hitT * rayDir.y
                            let u = (hx / planeHalfW) * 0.5 + 0.5
                            let v = 0.5 - (hy / planeHalfH) * 0.5

                            // Subtle key spotlight onto stage
                            let spotDx = (hx + 0.12) * 0.72
                            let spotDy = (hy - 0.35) * 0.90
                            let spotFalloff = exp(-(spotDx * spotDx + spotDy * spotDy) * 1.15)
                            let keyLight = 0.62 + cam.keyLightStrength * 0.50 * spotFalloff

                            if u >= -0.1 && u <= 1.1 && v >= -0.1 && v <= 1.1 {
                                let coc = abs(hitT - focusDepth) * cam.aperture
                                let mipLevel: Int
                                if coc < 0.0022 {
                                    mipLevel = 0
                                } else if coc < 0.0055 {
                                    mipLevel = 1
                                } else if coc < 0.011 {
                                    mipLevel = 2
                                } else {
                                    mipLevel = 3
                                }

                                var sr: Float = 0, sg: Float = 0, sb: Float = 0, sa: Float = 0
                                if coc < 0.0014 {
                                    (sr, sg, sb, sa) = stageSurface.sampleMip(level: 0, u: u, v: v)
                                } else {
                                    let blurRadius = min(0.016, coc * 0.55)
                                    for (ox, oy) in dofOffsets {
                                        let (tr, tg, tb, ta) = stageSurface.sampleMip(
                                            level: mipLevel,
                                            u: u + ox * blurRadius,
                                            v: v + oy * blurRadius * aspect
                                        )
                                        sr += tr; sg += tg; sb += tb; sa += ta
                                    }
                                    let invTaps: Float = 0.2
                                    sr *= invTaps; sg *= invTaps; sb *= invTaps; sa *= invTaps
                                }

                                // RGB Subpixel Phosphor Grid shader for macro shots
                                if cam.subpixelAmount > 0.005 && u >= 0 && u < 1 && v >= 0 && v < 1 {
                                    let gridW: Float = 480.0
                                    let gridH: Float = 330.0
                                    let gx = u * gridW
                                    let gy = v * gridH
                                    let fx = gx - floor(gx)
                                    let fy = gy - floor(gy)

                                    // Vertical RGB phosphor triads + subtle dark scanline gap
                                    let scanY = smoothstep(0.05, 0.20, fy) * (1.0 - smoothstep(0.80, 0.95, fy))
                                    let rSub = exp(-pow((fx - 0.17) * 5.2, 2.0))
                                    let gSub = exp(-pow((fx - 0.50) * 5.2, 2.0))
                                    let bSub = exp(-pow((fx - 0.83) * 5.2, 2.0))

                                    let gain: Float = 2.45 * scanY
                                    let subR = sr * (0.08 + rSub * gain)
                                    let subG = sg * (0.08 + gSub * gain)
                                    let subB = sb * (0.08 + bSub * gain)

                                    sr = mixf(sr, subR, cam.subpixelAmount)
                                    sg = mixf(sg, subG, cam.subpixelAmount)
                                    sb = mixf(sb, subB, cam.subpixelAmount)
                                }

                                // Subtle surface reflection / obsidian backdrop under UI
                                let edgeGlow = sa * keyLight
                                outR = sr * edgeGlow
                                outG = sg * edgeGlow
                                outB = sb * edgeGlow
                            }
                        }
                    }

                    // Vignette
                    let vx = (Float(px) * invW - 0.5)
                    let vy = (Float(py) * invH - 0.5)
                    let vig = 1.0 - (vx * vx + vy * vy) * 0.52

                    let idx = rowBase + px * 3
                    hdr[idx]     = outR * vig * fadeBlack
                    hdr[idx + 1] = outG * vig * fadeBlack
                    hdr[idx + 2] = outB * vig * fadeBlack
                }
            }
        }

        applyBloomAndToneMap(bloomStrength: cam.bloomStrength, t: time)
    }

    private func applyBloomAndToneMap(bloomStrength: Float, t: Float) {
        // 1. Extract bright pixels into quarter-res buffer
        hdrBuffer.withUnsafeBufferPointer { hdr in
            brightQuarter.withUnsafeMutableBufferPointer { bq in
                DispatchQueue.concurrentPerform(iterations: qH) { qy in
                    let sy = qy * 4
                    for qx in 0..<qW {
                        let sx = qx * 4
                        var accR: Float = 0, accG: Float = 0, accB: Float = 0
                        for dy in 0..<2 {
                            let row = (sy + dy * 2) * outW * 3
                            for dx in 0..<2 {
                                let i = row + (sx + dx * 2) * 3
                                accR += hdr[i]
                                accG += hdr[i + 1]
                                accB += hdr[i + 2]
                            }
                        }
                        accR *= 0.25; accG *= 0.25; accB *= 0.25
                        let lum = 0.2126 * accR + 0.7152 * accG + 0.0722 * accB
                        let excess = max(0, lum - 0.42) / max(1e-4, lum)
                        let qi = (qy * qW + qx) * 3
                        bq[qi]     = accR * excess
                        bq[qi + 1] = accG * excess
                        bq[qi + 2] = accB * excess
                    }
                }
            }
        }

        // 2. Separable 9-tap Gaussian blur (Horizontal then Vertical)
        let weights: [Float] = [0.227027, 0.1945946, 0.1216216, 0.054054, 0.016216]
        brightQuarter.withUnsafeBufferPointer { src in
            blurTempQuarter.withUnsafeMutableBufferPointer { dst in
                DispatchQueue.concurrentPerform(iterations: qH) { y in
                    let row = y * qW * 3
                    for x in 0..<qW {
                        var r = src[row + x * 3] * weights[0]
                        var g = src[row + x * 3 + 1] * weights[0]
                        var b = src[row + x * 3 + 2] * weights[0]
                        for k in 1..<5 {
                            let xl = max(0, x - k * 2)
                            let xr = min(qW - 1, x + k * 2)
                            let w = weights[k]
                            r += (src[row + xl * 3] + src[row + xr * 3]) * w
                            g += (src[row + xl * 3 + 1] + src[row + xr * 3 + 1]) * w
                            b += (src[row + xl * 3 + 2] + src[row + xr * 3 + 2]) * w
                        }
                        let di = row + x * 3
                        dst[di] = r; dst[di + 1] = g; dst[di + 2] = b
                    }
                }
            }
        }

        blurTempQuarter.withUnsafeBufferPointer { src in
            brightQuarter.withUnsafeMutableBufferPointer { dst in
                DispatchQueue.concurrentPerform(iterations: qH) { y in
                    for x in 0..<qW {
                        let cIdx = (y * qW + x) * 3
                        var r = src[cIdx] * weights[0]
                        var g = src[cIdx + 1] * weights[0]
                        var b = src[cIdx + 2] * weights[0]
                        for k in 1..<5 {
                            let yu = max(0, y - k * 2)
                            let yd = min(qH - 1, y + k * 2)
                            let w = weights[k]
                            let iu = (yu * qW + x) * 3
                            let id = (yd * qW + x) * 3
                            r += (src[iu] + src[id]) * w
                            g += (src[iu + 1] + src[id + 1]) * w
                            b += (src[iu + 2] + src[id + 2]) * w
                        }
                        dst[cIdx] = r; dst[cIdx + 1] = g; dst[cIdx + 2] = b
                    }
                }
            }
        }

        // 3. Composite bloom + subtle animated film grain -> RGBA8 output
        let frameSeed = UInt32((t * 60.0).rounded()) &+ 1337
        hdrBuffer.withUnsafeBufferPointer { hdr in
            brightQuarter.withUnsafeBufferPointer { bloom in
                outRGBA.withUnsafeMutableBufferPointer { out in
                    DispatchQueue.concurrentPerform(iterations: outH) { py in
                        let qy = min(qH - 1, py >> 2)
                        let row = py * outW
                        for px in 0..<outW {
                            let qx = min(qW - 1, px >> 2)
                            let hi = (row + px) * 3
                            let bi = (qy * qW + qx) * 3
                            let oi = (row + px) * 4

                            // Fast deterministic hash grain
                            var h = UInt32(px) &* 374761393 &+ UInt32(py) &* 668265263 &+ frameSeed &* 1274126177
                            h = (h ^ (h >> 13)) &* 1274126177
                            let grain = (Float(h & 255) / 255.0 - 0.5) * 0.018

                            var r = hdr[hi]     + bloom[bi] * bloomStrength + grain
                            var g = hdr[hi + 1] + bloom[bi + 1] * bloomStrength + grain
                            var b = hdr[hi + 2] + bloom[bi + 2] * bloomStrength + grain

                            // Soft highlight rolloff
                            r = r / (1.0 + max(0, r - 0.85) * 0.45)
                            g = g / (1.0 + max(0, g - 0.85) * 0.45)
                            b = b / (1.0 + max(0, b - 0.85) * 0.45)

                            out[oi]     = UInt8(clamp01(r) * 255.0)
                            out[oi + 1] = UInt8(clamp01(g) * 255.0)
                            out[oi + 2] = UInt8(clamp01(b) * 255.0)
                            out[oi + 3] = 255
                        }
                    }
                }
            }
        }
    }

    func saveCurrentFramePNG(to path: String) throws {
        let cs = CGColorSpaceCreateDeviceRGB()
        var wrote = false
        outRGBA.withUnsafeMutableBytes { buf in
            guard let base = buf.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: outW,
                    height: outH,
                    bitsPerComponent: 8,
                    bytesPerRow: outW * 4,
                    space: cs,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
                  ),
                  let cgImage = ctx.makeImage() else {
                return
            }
            let rep = NSBitmapImageRep(cgImage: cgImage)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: path))
                wrote = true
            }
        }
        if !wrote {
            throw NSError(domain: "SnipperVideoStudio", code: 1)
        }
    }
}

// MARK: - Procedural Synchronized Audio (48 kHz Stereo WAV)

func generateSoundtrackWAV(to path: String, duration: Double = 25.0) throws {
    let sampleRate = 48_000
    let totalSamples = Int(duration * Double(sampleRate))
    var left = [Float](repeating: 0, count: totalSamples)
    var right = [Float](repeating: 0, count: totalSamples)

    // 1. Subtle warm dark-ambient pad (55 Hz + 110 Hz + 165 Hz)
    for i in 0..<totalSamples {
        let t = Double(i) / Double(sampleRate)
        let envIn = min(1.0, t / 1.8)
        let envMid = t > 18.8 ? max(0.08, 1.0 - (t - 18.8) / 0.8) : 1.0
        let envLogo = (t >= 20.0) ? min(1.0, (t - 20.0) / 0.4) * max(0.0, 1.0 - max(0.0, t - 23.2) / 1.8) : envMid
        let env = (t >= 20.0) ? envLogo : envMid
        let pad = (sin(2.0 * .pi * 55.0 * t) * 0.055
                 + sin(2.0 * .pi * 110.0 * t) * 0.025
                 + sin(2.0 * .pi * 164.81 * t) * 0.012) * envIn * env
        left[i] += Float(pad)
        right[i] += Float(pad)
    }

    func addClick(at timeSec: Double, freq: Double, amp: Double, decay: Double, pan: Double = 0.0) {
        let start = Int(timeSec * Double(sampleRate))
        let len = Int(0.18 * Double(sampleRate))
        let lGain = amp * (0.5 - pan * 0.25)
        let rGain = amp * (0.5 + pan * 0.25)
        for j in 0..<len {
            let idx = start + j
            if idx < 0 || idx >= totalSamples { continue }
            let dt = Double(j) / Double(sampleRate)
            let env = exp(-dt * decay)
            let sig = sin(2.0 * .pi * freq * dt) * env + sin(2.0 * .pi * (freq * 2.3) * dt) * 0.35 * exp(-dt * decay * 1.8)
            left[idx] += Float(sig * lGain)
            right[idx] += Float(sig * rGain)
        }
    }

    func addChime(at timeSec: Double, freqs: [Double], amp: Double, decay: Double) {
        let start = Int(timeSec * Double(sampleRate))
        let len = Int(1.5 * Double(sampleRate))
        for j in 0..<len {
            let idx = start + j
            if idx < 0 || idx >= totalSamples { continue }
            let dt = Double(j) / Double(sampleRate)
            let env = exp(-dt * decay) * min(1.0, dt / 0.012)
            var sum = 0.0
            for f in freqs {
                sum += sin(2.0 * .pi * f * dt)
            }
            let sample = Float((sum / Double(freqs.count)) * amp * env)
            left[idx] += sample
            right[idx] += sample
        }
    }

    // Scene 1: 120 BPM mechanical cursor ticks (0.5s intervals)
    for step in 0..<11 {
        addClick(at: Double(step) * 0.5, freq: 1180, amp: 0.22, decay: 68.0)
    }

    // Scene 2: UI navigation clicks, Pin chime, Search typing ticks, Emoji switch
    addClick(at: 7.1, freq: 920, amp: 0.16, decay: 75.0, pan: -0.2)
    addClick(at: 7.8, freq: 980, amp: 0.16, decay: 75.0, pan: -0.1)
    addClick(at: 8.3, freq: 1040, amp: 0.16, decay: 75.0, pan: 0.0)
    addChime(at: 8.55, freqs: [523.25, 659.25, 783.99], amp: 0.24, decay: 4.5) // Pin chime

    for k in 0..<4 {
        addClick(at: 9.75 + Double(k) * 0.20, freq: 1380 + Double(k) * 60, amp: 0.14, decay: 90.0)
    }
    addClick(at: 11.55, freq: 860, amp: 0.18, decay: 60.0) // Emoji tab

    // Scene 3: Cmd+Shift+4 shutter snap + crystalline capture chime
    addClick(at: 13.95, freq: 720, amp: 0.15, decay: 55.0, pan: -0.3)
    addClick(at: 15.08, freq: 2100, amp: 0.34, decay: 85.0, pan: 0.0)
    addChime(at: 15.22, freqs: [587.33, 880.0, 1174.66], amp: 0.28, decay: 3.4)

    // Scene 5: Minimalist brand reveal hit
    addChime(at: 20.0, freqs: [110.0, 220.0, 329.63, 440.0], amp: 0.30, decay: 2.2)

    // Encode 16-bit PCM WAV
    var wav = Data()
    let dataBytes = totalSamples * 4
    let riffSize = UInt32(36 + dataBytes)
    wav.append(contentsOf: "RIFF".utf8)
    wav.append(contentsOf: withUnsafeBytes(of: riffSize.littleEndian) { Array($0) })
    wav.append(contentsOf: "WAVEfmt ".utf8)
    wav.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian) { Array($0) })
    wav.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Array($0) })
    wav.append(contentsOf: withUnsafeBytes(of: UInt16(2).littleEndian) { Array($0) })
    wav.append(contentsOf: withUnsafeBytes(of: UInt32(sampleRate).littleEndian) { Array($0) })
    wav.append(contentsOf: withUnsafeBytes(of: UInt32(sampleRate * 4).littleEndian) { Array($0) })
    wav.append(contentsOf: withUnsafeBytes(of: UInt16(4).littleEndian) { Array($0) })
    wav.append(contentsOf: withUnsafeBytes(of: UInt16(16).littleEndian) { Array($0) })
    wav.append(contentsOf: "data".utf8)
    wav.append(contentsOf: withUnsafeBytes(of: UInt32(dataBytes).littleEndian) { Array($0) })

    var pcm = [Int16](repeating: 0, count: totalSamples * 2)
    for i in 0..<totalSamples {
        let l = max(-0.98, min(0.98, left[i]))
        let r = max(-0.98, min(0.98, right[i]))
        pcm[i * 2] = Int16(l * 32767.0)
        pcm[i * 2 + 1] = Int16(r * 32767.0)
    }
    pcm.withUnsafeBytes { raw in
        wav.append(raw.bindMemory(to: UInt8.self))
    }
    try wav.write(to: URL(fileURLWithPath: path))
}

// MARK: - CLI Entry

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("Usage: render --preview <outDir> <logoPath> | --audio <outWav> | --stream <logoPath>\n", stderr)
    exit(1)
}

let mode = args[1]
switch mode {
case "--audio":
    try generateSoundtrackWAV(to: args[2], duration: 25.0)
    fputs("Generated soundtrack WAV at \(args[2])\n", stderr)

case "--preview":
    guard args.count >= 4 else { exit(1) }
    let outDir = args[2]
    let logoPath = args[3]
    try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
    let studio = SnipperVideoStudio(logoPath: logoPath)
    let times: [(String, Float)] = [
        ("frame_01_50.png", 1.50),
        ("frame_08_80.png", 8.80),
        ("frame_11_90.png", 11.90),
        ("frame_15_00.png", 15.00),
        ("frame_15_90.png", 15.90),
        ("frame_21_20.png", 21.20),
        ("frame_23_20.png", 23.20)
    ]
    for (name, t) in times {
        studio.renderFrame(at: t, frameIndex: Int(t * 60))
        try studio.saveCurrentFramePNG(to: "\(outDir)/\(name)")
        fputs("Saved preview \(name) (t=\(t)s)\n", stderr)
    }

case "--stream":
    let logoPath = args[2]
    let studio = SnipperVideoStudio(logoPath: logoPath)
    let fps: Float = 60.0
    let totalFrames = 25 * 60 // 1500 frames
    let stdoutHandle = FileHandle.standardOutput

    for frame in 0..<totalFrames {
        autoreleasepool {
            let t = Float(frame) / fps
            studio.renderFrame(at: t, frameIndex: frame)
            studio.outRGBA.withUnsafeBytes { ptr in
                stdoutHandle.write(Data(bytesNoCopy: UnsafeMutableRawPointer(mutating: ptr.baseAddress!), count: ptr.count, deallocator: .none))
            }
        }
        if frame % 150 == 0 {
            fputs("Rendered frame \(frame)/\(totalFrames)\n", stderr)
        }
    }
    fputs("Rendered all \(totalFrames) frames.\n", stderr)

default:
    fputs("Unknown mode: \(mode)\n", stderr)
    exit(1)
}
