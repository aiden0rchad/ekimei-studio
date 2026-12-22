import SignKit
import SwiftUI

/// The way from nothing to a printed sign.
enum Step: Int, CaseIterable, Identifiable {
    case station, words, look, size, print
    var id: Int { rawValue }
    var name: String { ["Station", "Words", "Look", "Size", "Print"][rawValue] }
    var next: Step? { Step(rawValue: rawValue + 1) }
    var previous: Step? { Step(rawValue: rawValue - 1) }
}

/// Ways to find a station in step one.
enum Finder: String, CaseIterable { case famous, line, railways, areas }

enum LookTab: CaseIterable { case style, colour, type }

/// The top of the window: the steps as stops on an orange line. The yellow oval is the train.
struct RouteHeader: View {
    @Bindable var model: AppModel
    @Namespace private var train
    @Environment(\.accessibilityReduceMotion) private var still
    static let height: CGFloat = 76

    var body: some View {
        ZStack {
            Color.stage.contentShape(Rectangle()).gesture(WindowDragGesture()).allowsWindowActivationEvents()
            HStack(alignment: .center) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text("駅名").font(.kanji(17))
                    Text("Ekimei").font(.sign(18))
                }
                .foregroundStyle(.white)
                .padding(.leading, 86)
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore).accessibilityLabel("Ekimei Studio")
                Spacer()
                HStack(spacing: 8) {
                    Button("My signs") { model.go(to: model.place == .mySigns ? model.signPlace : .mySigns) }
                        .buttonStyle(StageButtonStyle(selected: model.place == .mySigns))
                    Button { model.go(to: model.place == .sheet ? model.signPlace : .sheet) } label: {
                        HStack(spacing: 6) {
                            Text("Print sheet")
                            if model.library.sheet.total > 0 {
                                Text("\(model.library.sheet.total)").font(.callout.bold()).monospacedDigit().foregroundStyle(.white)
                                    .padding(.horizontal, 6).frame(minWidth: 20, minHeight: 18).background(Color.stripe, in: .capsule)
                            }
                        }
                    }
                    .buttonStyle(StageButtonStyle(selected: model.place == .sheet))
                }
                .padding(.trailing, 16)
            }
            .frame(height: 40).frame(maxHeight: .infinity, alignment: .top).padding(.top, 13)
            stops
        }
        .frame(height: Self.height)
        .background(alignment: .bottom) { Color.stripe.frame(height: 6) }
        .overlay(alignment: .bottom) { Color.stripe.frame(height: 6).allowsHitTesting(false).overlay { dots } }
    }

    private var stops: some View {
        HStack(spacing: 0) {
            ForEach(Step.allCases) { step in
                let here = model.isMakingSign && model.step == step
                Button { model.show(step) } label: {
                    Text(step.name).font(.sign(16)).foregroundStyle(here ? Color.onOval : .white)
                        .frame(width: Self.spacing, height: 38)
                        .background { if here { Ellipse().fill(Color.oval).frame(width: 94, height: 36).matchedGeometryEffect(id: "train", in: train) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Step \(step.rawValue + 1) of \(Step.allCases.count): \(step.name)")
                .accessibilityLabel("Step \(step.rawValue + 1), \(step.name)")
                .accessibilityAddTraits(here ? .isSelected : [])
            }
        }
        .frame(maxHeight: .infinity, alignment: .top).padding(.top, 14)
        .animation(still ? nil : .spring(duration: 0.45, bounce: 0.18), value: model.step)
    }
    private static let spacing: CGFloat = 104

    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(Step.allCases) { step in
                let here = model.isMakingSign && model.step == step, passed = step.rawValue < model.step.rawValue
                Circle().fill(here ? Color.oval : passed ? .stripe : .white)
                    .overlay { Circle().strokeBorder(here || !passed ? Color.stage : .white, lineWidth: 3) }
                    .frame(width: here ? 20 : 16, height: here ? 20 : 16)
                    .frame(width: Self.spacing)
            }
        }
        .fixedSize()
        .animation(still ? nil : .easeOut(duration: 0.3), value: model.step)
        .accessibilityHidden(true)
    }
}

/// Back, and the next stop by name.
struct StepFooter: View {
    var model: AppModel
    var body: some View {
        if let back = model.step.previous {
            Button { model.show(back) } label: { Label("Back", systemImage: "arrow.left") }.buttonStyle(PlateButtonStyle())
                .help("Back to \(back.name)")
        }
        Spacer()
        if let next = model.step.next {
            Button { model.show(next) } label: {
                HStack(spacing: 8) { Text("Next: \(next.name)"); Image(systemName: "arrow.right").font(.system(size: 13, weight: .bold)) }
            }
            .buttonStyle(OvalButtonStyle())
        }
    }
}
