import SwiftUI

/// The first-screen illustration: one loose, squiggly white line that draws itself, a tree, a sprout, and a Shih Tzu on a lead.
/// Drawn in a 1774 x 887 space (taken from the reference) and scaled to the width of the screen.
struct OneLineScene: View {
    var start: Date?
    var showDog = true            // false: only the ground, tree and sprout (the animated dog is drawn on top)

    private struct Stroke { let path: Path; let from: Double; let dur: Double; let weight: CGFloat; let alpha: Double; let dog: Bool }

    private static func p(_ f: (inout Path) -> Void) -> Path { var x = Path(); f(&x); return x }
    private typealias P = CGPoint
    private static func pt(_ x: CGFloat, _ y: CGFloat) -> P { P(x: x, y: y) }

    private static let strokes: [Stroke] = {
        func c(_ x: inout Path, _ a: P, _ b: P, _ e: P) { x.addCurve(to: e, control1: a, control2: b) }
        var s: [Stroke] = []
        // ground, left, into the tree trunk
        s.append(Stroke(path: p { x in
            x.move(to: pt(0, 665)); c(&x, pt(70, 655), pt(150, 678), pt(205, 640)); c(&x, pt(250, 600), pt(240, 540), pt(205, 490))
            c(&x, pt(185, 450), pt(215, 405), pt(235, 425)); c(&x, pt(250, 445), pt(215, 470), pt(205, 488))
        }, from: 0, dur: 0.9, weight: 3.4, alpha: 0.95, dog: false))
        // tree canopy, down the other side and onto the ground
        s.append(Stroke(path: p { x in
            x.move(to: pt(192, 484)); c(&x, pt(110, 498), pt(68, 450), pt(86, 400)); c(&x, pt(98, 350), pt(150, 332), pt(190, 330))
            c(&x, pt(196, 290), pt(250, 240), pt(305, 243)); c(&x, pt(362, 248), pt(388, 290), pt(370, 330))
            c(&x, pt(345, 335), pt(325, 352), pt(340, 366)); c(&x, pt(352, 372), pt(366, 350), pt(372, 328))
            c(&x, pt(440, 308), pt(502, 350), pt(486, 402)); c(&x, pt(470, 452), pt(420, 450), pt(385, 453))
            c(&x, pt(300, 456), pt(255, 520), pt(265, 592)); c(&x, pt(270, 650), pt(300, 668), pt(335, 668))
        }, from: 0.7, dur: 1.5, weight: 3.4, alpha: 0.95, dog: false))
        // the rock and the ground running on, with a little loop in it
        s.append(Stroke(path: p { x in
            x.move(to: pt(332, 668)); c(&x, pt(318, 620), pt(362, 590), pt(412, 592)); c(&x, pt(452, 596), pt(478, 628), pt(462, 665))
            c(&x, pt(520, 660), pt(560, 620), pt(622, 628)); c(&x, pt(690, 638), pt(730, 656), pt(772, 652))
            c(&x, pt(800, 646), pt(790, 592), pt(815, 604)); c(&x, pt(838, 620), pt(800, 662), pt(776, 640))
            c(&x, pt(800, 668), pt(880, 678), pt(940, 628))
        }, from: 1.9, dur: 1.1, weight: 3.4, alpha: 0.95, dog: false))
        // sprout
        s.append(Stroke(path: p { x in
            x.move(to: pt(540, 642)); c(&x, pt(545, 600), pt(556, 572), pt(570, 546))
            c(&x, pt(540, 556), pt(505, 542), pt(510, 520)); c(&x, pt(520, 504), pt(560, 520), pt(570, 542))
            c(&x, pt(566, 500), pt(582, 470), pt(600, 480)); c(&x, pt(616, 500), pt(602, 540), pt(572, 546))
            c(&x, pt(610, 540), pt(636, 556), pt(625, 572)); c(&x, pt(610, 586), pt(580, 566), pt(572, 548))
        }, from: 2.6, dur: 0.8, weight: 3.2, alpha: 0.7, dog: false))
        // dog: rump and tail curl
        s.append(Stroke(path: p { x in
            x.move(to: pt(1098, 482)); c(&x, pt(1072, 492), pt(1040, 492), pt(1044, 484)); c(&x, pt(1070, 478), pt(1092, 470), pt(1102, 455))
            c(&x, pt(1112, 415), pt(1062, 386), pt(1016, 392)); c(&x, pt(960, 402), pt(934, 452), pt(945, 502))
            c(&x, pt(955, 542), pt(988, 546), pt(1002, 520)); c(&x, pt(984, 518), pt(990, 542), pt(974, 546))
            x.move(to: pt(1044, 484)); c(&x, pt(1110, 474), pt(1170, 500), pt(1226, 520))
        }, from: 3.0, dur: 0.9, weight: 3.4, alpha: 0.95, dog: true))
        // dog: head, ears, hair tufts
        s.append(Stroke(path: p { x in
            x.move(to: pt(1226, 520)); c(&x, pt(1190, 500), pt(1150, 450), pt(1176, 400)); c(&x, pt(1196, 350), pt(1260, 330), pt(1320, 346))
            c(&x, pt(1370, 360), pt(1386, 386), pt(1400, 420)); c(&x, pt(1415, 452), pt(1400, 482), pt(1386, 498))
            x.move(to: pt(1190, 415)); c(&x, pt(1164, 452), pt(1186, 502), pt(1230, 514)); c(&x, pt(1270, 500), pt(1280, 470), pt(1256, 430))
            x.move(to: pt(1332, 430)); c(&x, pt(1348, 470), pt(1336, 520), pt(1320, 542)); c(&x, pt(1300, 516), pt(1290, 470), pt(1332, 430))
            x.move(to: pt(1160, 356)); c(&x, pt(1190, 310), pt(1250, 296), pt(1262, 346))
            x.move(to: pt(1176, 350)); c(&x, pt(1200, 322), pt(1240, 312), pt(1250, 340))
        }, from: 3.7, dur: 1.2, weight: 3.4, alpha: 0.95, dog: true))
        // dog: happy eye, nose
        s.append(Stroke(path: p { x in
            x.move(to: pt(1284, 412)); c(&x, pt(1294, 390), pt(1316, 390), pt(1326, 412))
            x.move(to: pt(1362, 392)); c(&x, pt(1372, 386), pt(1384, 392), pt(1378, 402)); c(&x, pt(1370, 408), pt(1360, 402), pt(1362, 392))
        }, from: 4.5, dur: 0.5, weight: 5, alpha: 1, dog: true))
        // dog: chest, legs, belly
        s.append(Stroke(path: p { x in
            x.move(to: pt(1226, 520)); c(&x, pt(1320, 566), pt(1316, 600), pt(1352, 612)); c(&x, pt(1388, 626), pt(1380, 662), pt(1340, 668))
            c(&x, pt(1300, 670), pt(1282, 642), pt(1268, 626))
            x.move(to: pt(962, 606)); c(&x, pt(1040, 600), pt(1100, 616), pt(1150, 606)); c(&x, pt(1180, 590), pt(1196, 600), pt(1190, 610))
            x.move(to: pt(1066, 626)); c(&x, pt(1060, 656), pt(1100, 680), pt(1116, 652)); c(&x, pt(1120, 630), pt(1102, 616), pt(1100, 622))
            x.move(to: pt(1182, 598)); c(&x, pt(1166, 640), pt(1166, 672), pt(1190, 678)); c(&x, pt(1230, 670), pt(1250, 630), pt(1266, 604))
            x.move(to: pt(962, 606)); c(&x, pt(930, 640), pt(936, 674), pt(978, 670)); c(&x, pt(1010, 664), pt(1020, 640), pt(1004, 612))
        }, from: 4.0, dur: 1.2, weight: 3.4, alpha: 0.95, dog: true))
        // the ground under where the dog stands
        s.append(Stroke(path: p { x in
            x.move(to: pt(936, 636)); c(&x, pt(1000, 676), pt(1200, 676), pt(1342, 668))
        }, from: 3.0, dur: 0.6, weight: 3.4, alpha: 0.95, dog: false))
        // ground after the dog
        s.append(Stroke(path: p { x in
            x.move(to: pt(1340, 668)); c(&x, pt(1420, 654), pt(1500, 660), pt(1562, 672)); c(&x, pt(1650, 686), pt(1710, 676), pt(1774, 664))
        }, from: 4.6, dur: 0.8, weight: 3.4, alpha: 0.95, dog: false))
        // the lead
        s.append(Stroke(path: p { x in
            x.move(to: pt(1228, 522)); c(&x, pt(1300, 562), pt(1420, 578), pt(1530, 520)); c(&x, pt(1640, 462), pt(1722, 350), pt(1774, 262))
        }, from: 4.8, dur: 0.9, weight: 3, alpha: 0.7, dog: true))
        return s
    }()

    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                guard let start else { return }
                let t = (tl.date.timeIntervalSince(start) - 0.2) * (showDog ? 1 : 2.2)   // let the screen settle first
                let k = size.width / 1774
                let top: CGFloat = 230
                let y0 = size.height * 160 / 190 - 665 * k + (showDog ? 0 : 0); _ = top
                let bob = CGFloat(sin(t * 3.4)) * 2.2
                for st in Self.strokes where showDog || !st.dog {
                    let prog = min(1, max(0, (t - st.from) / st.dur))
                    guard prog > 0 else { continue }
                    var tr = CGAffineTransform(translationX: 0, y: y0 + (st.dog && t > 5.2 ? bob * k * 2 : 0)).scaledBy(x: k, y: k)
                    let scaled = st.path.trimmedPath(from: 0, to: prog).applying(tr)
                    ctx.stroke(scaled, with: .color(.white.opacity(st.alpha)), style: StrokeStyle(lineWidth: st.weight * max(0.8, k * 3), lineCap: .round, lineJoin: .round))
                    _ = tr; tr = .identity
                }
            }
        }
        .accessibilityHidden(true)
    }
}
